import Foundation

enum ConcordBridgeError: Error {
    case start
    case session
    case send
    case cancelled
    case timeout(String)
    case response(String)
}

final class ConcordBridge {
    private struct Pending {
        let continuation: CheckedContinuation<Data, Error>
        let timeout: DispatchWorkItem
    }

    private let lock = NSLock()
    private var pending: [Int: Pending] = [:]
    private var nextID = 0
    private var session: UInt64 = 0

    func open() throws {
        guard concord_ios_start() == 0 else { throw ConcordBridgeError.start }
        let context = Unmanaged.passRetained(self).toOpaque()
        let opened = concord_ios_open({ context, bytes, count in
            guard let context, let bytes else { return false }
            let bridge = Unmanaged<ConcordBridge>.fromOpaque(context).takeUnretainedValue()
            bridge.receive(Data(bytes: bytes, count: count))
            return true
        }, context, { context in
            guard let context else { return }
            Unmanaged<ConcordBridge>.fromOpaque(context).release()
        })
        guard opened != 0 else { throw ConcordBridgeError.session }
        lock.lock()
        session = opened
        lock.unlock()
    }

    func request(
        _ method: String,
        params: [String: Any] = [:],
        timeout: TimeInterval = 15
    ) async throws -> [String: Any] {
        let response = try await requestEnvelope(method, params: params, timeout: timeout)
        if let error = response["error"] as? [String: Any] {
            let message = error["message"] as? String ?? String(describing: error)
            let kind = (error["data"] as? [String: Any])?["kind"] as? String
            throw ConcordBridgeError.response(kind.map { "\(message) [\($0)]" } ?? message)
        }
        return response["result"] as? [String: Any] ?? [:]
    }

    private func requestEnvelope(
        _ method: String,
        params: [String: Any],
        timeout: TimeInterval
    ) async throws -> [String: Any] {
        let data = try await requestData(method, params: params, timeout: timeout)
        guard let response = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        else {
            throw ConcordBridgeError.response("Invalid JSON-RPC response")
        }
        return response
    }

    private func requestData(
        _ method: String,
        params: [String: Any],
        timeout: TimeInterval
    ) async throws -> Data {
        let id = allocateID()
        let data = try JSONSerialization.data(withJSONObject: [
            "id": id, "method": method, "params": params,
        ])
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let timer = DispatchWorkItem { [weak self] in
                    self?.complete(id, error: .timeout(method))
                }
                lock.lock()
                let currentSession = session
                guard currentSession != 0 else {
                    lock.unlock()
                    continuation.resume(throwing: ConcordBridgeError.session)
                    return
                }
                pending[id] = Pending(continuation: continuation, timeout: timer)
                lock.unlock()
                guard !Task.isCancelled else {
                    complete(id, error: .cancelled)
                    return
                }
                DispatchQueue.global(qos: .utility).asyncAfter(
                    deadline: .now() + timeout,
                    execute: timer)
                let sent = data.withUnsafeBytes { bytes in
                    concord_ios_send(
                        currentSession, bytes.bindMemory(to: UInt8.self).baseAddress, data.count)
                }
                if sent == 0 {
                    complete(id, error: .send)
                }
            }
        } onCancel: {
            complete(id, error: .cancelled)
        }
    }

    func forward(_ data: Data, timeout: TimeInterval = 30) async throws -> Data {
        guard let body = (try JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let method = body["method"] as? String else {
            throw ConcordBridgeError.response("Invalid JSON-RPC request")
        }
        if body["id"] == nil || method.hasPrefix("$/") {
            let currentSession = activeSession()
            guard currentSession != 0 else { throw ConcordBridgeError.session }
            let sent = data.withUnsafeBytes { bytes in
                concord_ios_send(currentSession,
                    bytes.bindMemory(to: UInt8.self).baseAddress, data.count)
            }
            guard sent != 0 else { throw ConcordBridgeError.send }
            return Data("{}".utf8)
        }
        let response = try await requestData(method,
            params: body["params"] as? [String: Any] ?? [:], timeout: timeout)
        return try replacingID(in: response, with: body["id"])
    }

    /// The watch fast path in CoreClient expects Concord's original key order
    /// (`id`, `result`, then `sub` and `snapshot`), so only the request id changes.
    private func replacingID(in response: Data, with id: Any?) throws -> Data {
        let head = Array("{\"jsonrpc\":\"2.0\",\"id\":".utf8)
        let bytes = Array(response)
        guard bytes.starts(with: head) else {
            throw ConcordBridgeError.response("Unexpected JSON-RPC response envelope")
        }
        var cursor = head.count
        while cursor < bytes.count, bytes[cursor] != 0x2C, bytes[cursor] != 0x7D {
            cursor += 1
        }
        let token: Data
        if let id = id as? Int {
            token = Data(String(id).utf8)
        } else {
            token = try JSONSerialization.data(
                withJSONObject: id ?? NSNull(), options: [.fragmentsAllowed])
        }
        var out = Data(head)
        out.append(token)
        out.append(contentsOf: bytes[cursor...])
        return out
    }

    private func allocateID() -> Int {
        lock.lock()
        defer { lock.unlock() }
        nextID += 1
        return nextID
    }

    private func activeSession() -> UInt64 {
        lock.lock()
        defer { lock.unlock() }
        return session
    }

    func adopt(_ descriptor: Int32) -> UInt64 {
        concord_ios_adopt_fd(descriptor)
    }

    func close() {
        lock.lock()
        let currentSession = session
        session = 0
        let waiting = Array(pending.values)
        pending.removeAll()
        lock.unlock()
        if currentSession != 0 {
            concord_ios_close(currentSession)
        }
        for entry in waiting {
            entry.timeout.cancel()
            entry.continuation.resume(throwing: ConcordBridgeError.session)
        }
    }

    private func receive(_ data: Data) {
        guard let response = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        else { return }
        guard let id = response["id"] as? Int else {
            if let frame = String(data: data, encoding: .utf8) {
                EventBuffer.shared.append(frame)
            }
            return
        }
        lock.lock()
        let entry = pending.removeValue(forKey: id)
        lock.unlock()
        guard let entry else { return }
        entry.timeout.cancel()
        entry.continuation.resume(returning: data)
    }

    private func complete(_ id: Int, error: ConcordBridgeError) {
        lock.lock()
        let entry = pending.removeValue(forKey: id)
        lock.unlock()
        guard let entry else { return }
        entry.timeout.cancel()
        entry.continuation.resume(throwing: error)
    }
}
