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
        let continuation: CheckedContinuation<[String: Any], Error>
        let timeout: DispatchWorkItem
    }

    private let lock = NSLock()
    private var pending: [Int: Pending] = [:]
    private var nextID = 0
    private var session: UInt64 = 0

    func open() throws {
        guard concord_ios_start() == 0 else { throw ConcordBridgeError.start }
        let context = Unmanaged.passRetained(self).toOpaque()
        let opened = concord_open_callback({ context, bytes, count in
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
                    concord_send(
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

    private func allocateID() -> Int {
        lock.lock()
        defer { lock.unlock() }
        nextID += 1
        return nextID
    }

    func adopt(_ descriptor: Int32) -> UInt64 {
        concord_adopt_fd(descriptor)
    }

    func close() {
        lock.lock()
        let currentSession = session
        session = 0
        let waiting = Array(pending.values)
        pending.removeAll()
        lock.unlock()
        if currentSession != 0 {
            concord_close(currentSession)
        }
        for entry in waiting {
            entry.timeout.cancel()
            entry.continuation.resume(throwing: ConcordBridgeError.session)
        }
    }

    private func receive(_ data: Data) {
        guard let response = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let id = response["id"] as? Int else { return }
        lock.lock()
        let entry = pending.removeValue(forKey: id)
        lock.unlock()
        guard let entry else { return }
        entry.timeout.cancel()
        if let error = response["error"] as? [String: Any] {
            entry.continuation.resume(
                throwing: ConcordBridgeError.response(String(describing: error)))
        } else {
            entry.continuation.resume(returning: response["result"] as? [String: Any] ?? [:])
        }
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
