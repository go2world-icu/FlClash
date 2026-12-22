import Foundation
import os.log

enum CoreIPCFailure: String, LocalizedError {
    case vpnNotConnected = "vpn_not_connected"
    case ipcSendFailed = "ipc_send_failed"
    case ipcEmptyReply = "ipc_empty_reply"
    case ipcInvalidReply = "ipc_invalid_reply"
    case ipcTimeout = "ipc_timeout"
    case coreTimeout = "core_timeout"
    case coreEmptyReply = "core_empty_reply"
    case coreUnavailable = "core_unavailable"
    case invalidRequest = "invalid_method_call"
    case reloadBusy = "config_setup_busy"
    case reloadPending = "config_setup_pending"
    case reloadUnknown = "config_setup_unknown"
    case reloadInput = "config_setup_input_unavailable"

    var message: String {
        switch self {
        case .vpnNotConnected: return "The iOS VPN session is disconnected"
        case .ipcSendFailed: return "iOS could not send the request to PacketTunnel"
        case .ipcEmptyReply: return "iOS returned an empty PacketTunnel reply"
        case .ipcInvalidReply: return "PacketTunnel returned an invalid reply"
        case .ipcTimeout: return "The iOS VPN message timed out"
        case .coreTimeout: return "The Core callback timed out inside PacketTunnel"
        case .coreEmptyReply: return "The Core callback returned no data"
        case .coreUnavailable: return "The Core has not started"
        case .invalidRequest: return "Invalid Core request"
        case .reloadBusy: return "Another Core configuration reload is still running"
        case .reloadPending: return "The Core configuration reload has no final result yet"
        case .reloadUnknown: return "PacketTunnel has no record of this configuration reload"
        case .reloadInput: return "PacketTunnel could not preserve the configuration input"
        }
    }

    var errorDescription: String? { message }
}

struct CoreIPCRequest {
    let method: String
    let id: String?

    func error(_ failure: CoreIPCFailure) -> Data {
        var object: [String: Any] = [
            "result": NSNull(),
            "error": ["code": failure.rawValue, "message": failure.message],
        ]
        object["id"] = id
        return Self.encode(object)
    }

    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "ToWorld", category: "core-ipc")
    private static let logTokenCharacters = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-")

    func trace(_ phase: String, lifecycle: TunnelLifecycle?, started: TimeInterval? = nil,
               failure: CoreIPCFailure? = nil, nativeError: NSError? = nil, persist: Bool = false) {
        let elapsed = started.map { " elapsed_ms=\(Int((ProcessInfo.processInfo.systemUptime - $0) * 1000))" } ?? ""
        let error = failure.map { " error=\($0.rawValue)" } ?? ""
        let native = nativeError.map { " domain=\(Self.logToken($0.domain)) code=\($0.code)" } ?? ""
        let message = "core_ipc \(phase) method=\(Self.logToken(method)) id=\(Self.logToken(id ?? "-"))\(elapsed)\(error)\(native)"
        Self.logger.debug("\(message, privacy: .public)")
        if persist || failure != nil { lifecycle?.record(message) }
    }

    static func encode(_ value: [String: Any]) -> Data {
        (try? JSONSerialization.data(withJSONObject: value)) ?? Data()
    }

    static func decode(_ data: Data) -> [String: Any]? {
        (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    private static func logToken(_ value: String) -> String {
        guard value.utf8.count <= 72,
              value.unicodeScalars.allSatisfy(logTokenCharacters.contains) else { return "-" }
        return value
    }

    func coreDeadline(arguments: Any? = nil) -> TimeInterval {
        switch method {
        case "getEvents":
            return 20
        case "core.initialized", "core.memory", "proxy.list", "proxy.definition",
             "provider.list", "provider.get", "traffic.current", "traffic.total",
             "connection.list", "connection.count", "route.watch":
            return 8
        case "config.update", "proxy.select", "dns.clearCache", "network.changed":
            return 18
        case "delay.test":
            return 27
        case "route.check":
            return 22
        case "probe.outboundIp", "probe.services":
            let timeout = (arguments as? [String: Any])?["timeout"] as? Int ?? 10_000
            let factor: Double = method == "probe.services" ? 6 : 2
            return Double(max(0, timeout)) / 1_000 * factor + 2
        case "mitm.runScript":
            return 3_650
        default:
            return 165
        }
    }

    static func discardSpill(_ data: Data) {
        guard data.count < 2_048, let response = decode(data) else { return }
        let directory = AppGroup.homeDirectory.appendingPathComponent("responses", isDirectory: true)
        for path in [response["file"], response["result"]].compactMap({ $0 as? String }) {
            let file = URL(fileURLWithPath: path)
            let name = file.deletingPathExtension().lastPathComponent
            guard file.deletingLastPathComponent().path == directory.path,
                  ["json", "yaml"].contains(file.pathExtension),
                  !name.isEmpty, name.allSatisfy({ $0.isASCII && $0.isNumber }) else { continue }
            try? FileManager.default.removeItem(at: file)
        }
    }
}

final class CoreIPCPending<Value> {
    private struct Entry {
        let timer: DispatchWorkItem
        let reply: (Result<Value, CoreIPCFailure>) -> Void
    }

    private let lock = NSLock()
    private var entries: [UUID: Entry] = [:]
    private var closed = false

    func open() {
        lock.lock()
        closed = false
        lock.unlock()
    }

    func begin(timeout: TimeInterval, failure: CoreIPCFailure,
               reply: @escaping (Result<Value, CoreIPCFailure>) -> Void) -> UUID? {
        let id = UUID()
        let timer = DispatchWorkItem { [weak self] in self?.finish(id, .failure(failure)) }
        lock.lock()
        guard !closed else {
            lock.unlock()
            reply(.failure(.vpnNotConnected))
            return nil
        }
        entries[id] = Entry(timer: timer, reply: reply)
        lock.unlock()
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + timeout, execute: timer)
        return id
    }

    @discardableResult
    func finish(_ id: UUID, _ result: Result<Value, CoreIPCFailure>) -> Bool {
        lock.lock()
        let entry = entries.removeValue(forKey: id)
        lock.unlock()
        guard let entry else { return false }
        entry.timer.cancel()
        entry.reply(result)
        return true
    }

    func close() {
        lock.lock()
        closed = true
        let pending = entries
        entries = [:]
        lock.unlock()
        for entry in pending.values {
            entry.timer.cancel()
            entry.reply(.failure(.vpnNotConnected))
        }
    }
}
