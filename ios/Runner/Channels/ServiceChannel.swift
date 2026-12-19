import Darwin
import Flutter
import Foundation
import NetworkExtension
import Network
import UIKit
import dnssd
import os.log

/// NE-backed implementation of the `com.follow.clash/service` channel.
///
/// Mirrors the android `ServicePlugin` semantics consumed by
/// `lib/plugins/service.dart`:
/// - `init` loads/creates the NETunnelProviderManager
/// - `invokeAction` forwards Action JSON over `sendProviderMessage`
/// - `start`/`stop` toggle the tunnel
/// - `syncState`/`saveState` persist SharedState JSON into the App Group
/// - inbound `event` delivers core events (pumped from the NE ring buffer),
///   `crash` reports fatal errors, `status` reports NEVPNStatus transitions
///
/// It serves two channels. Upstream split the core calls onto their own
/// `com.follow.clash/core` channel (on a background queue) so the android UI
/// does not stall behind them; iOS has to answer on both names or every core
/// call throws `MissingPluginException` — `proxies`, `getIsInit`, the event
/// pump — while `ping` and `getCoreState` keep working, which is what makes
/// that failure hard to place.
class ServiceChannel: NSObject {
    static let name = "com.follow.clash/service"
    static let coreName = "com.follow.clash/core"
    static let providerBundleIdentifier =
        (Bundle.main.bundleIdentifier ?? "") + ".PacketTunnel"

    /// What Settings → VPN shows for this configuration. Read from the app's
    /// own Info.plist so the entry cannot drift from the app name the way a
    /// second literal would.
    static let displayName =
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
        ?? "ToWorld"

    private let channel: FlutterMethodChannel
    private let coreChannel: FlutterMethodChannel
    private var manager: NETunnelProviderManager?
    private var statusObserver: NSObjectProtocol?
    private var eventTimer: Timer?
    private var eventSeq = 0
    private var eventStream = ""
    private var eventPumpGeneration = 0
    private var pumpInFlight = false
    private let pendingCoreReplies = CoreIPCPending<Data>()
    private var ipcGeneration = 0
    private var ipcConnected = false
    private var runIntentRevision = 0
    private var selfTestStarted = false
    private var onDemandSaveInFlight = false
    private var onDemandCompletions: [(Bool) -> Void] = []
    private var enableManagerRequested = false

    private var session: NETunnelProviderSession? {
        manager?.connection as? NETunnelProviderSession
    }

    var isVpnActive: Bool {
        session?.status == .connected || session?.status == .reasserting
    }

    init(messenger: FlutterBinaryMessenger) {
        channel = FlutterMethodChannel(name: Self.name, binaryMessenger: messenger)
        coreChannel = FlutterMethodChannel(
            name: Self.coreName,
            binaryMessenger: messenger
        )
        super.init()
        channel.setMethodCallHandler { [weak self] call, result in
            self?.handle(call, result: result)
        }
        // Core calls arrive here now; the android side drains them off the
        // main thread, which iOS cannot do for `sendProviderMessage` anyway.
        coreChannel.setMethodCallHandler { [weak self] call, result in
            guard let self else {
                result(FlutterMethodNotImplemented)
                return
            }
            switch call.method {
            case "invokeMethod":
                self.invokeMethod(call.arguments as? String, core: true, result: result)
            default:
                result(FlutterMethodNotImplemented)
            }
        }
    }

    deinit {
        if let observer = statusObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        eventTimer?.invalidate()
    }

    private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        os_log("ServiceChannel.%{public}@ called", call.method)
        switch call.method {
        case "init":
            initManager { [weak self] error in
                let succeeded = (error as? String)?.isEmpty == true
                result(error)
                if succeeded {
                    DispatchQueue.main.async {
                        self?.applyConcordTestIntent()
                    }
                }
            }
        case "syncState", "saveState":
            let json = call.arguments as? String ?? "{}"
            let error = persistSharedState(json)
            guard error.isEmpty else {
                result(error)
                return
            }
            applyOnDemandRules { saved in
                result(saved ? "" : "Failed to save VPN on-demand preferences")
            }
        case "invokeMethod":
            invokeMethod(call.arguments as? String, core: false, result: result)
        case "start":
            start(result: result)
        case "stop":
            stop(result: result)
        case "getRunTime":
            result(runTimeMilliseconds())
        case "shutdown":
            result(true)
        case "setXboardDirectAddresses":
            setXboardDirectAddresses(call.arguments as? [String], result: result)
        case "resolveXboardHost":
            guard let host = call.arguments as? String,
                  !host.isEmpty, host.utf8.count <= 253
            else {
                result([])
                return
            }
            XBoardPhysicalDNS.resolve(host) { addresses in
                DispatchQueue.main.async { result(addresses) }
            }
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - Manager lifecycle

    private func applyConcordTestIntent() {
        let environment = ProcessInfo.processInfo.environment
        if environment["CONCORD_IOS_START"] == "1" {
            start { [weak self] started in
                guard (started as? Bool) == true,
                      let delay = TimeInterval(environment["CONCORD_IOS_STOP_AFTER"] ?? ""),
                      delay > 0
                else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    self?.stop { _ in }
                }
            }
        } else if environment["CONCORD_IOS_STOP"] == "1" {
            stop { _ in }
        }
    }

    private func initManager(result: @escaping FlutterResult) {
        NETunnelProviderManager.loadAllFromPreferences { [weak self] managers, error in
            guard let self else { return }
            if let error {
                result(error.localizedDescription)
                return
            }
            if let existing = managers?.first(where: {
                ($0.protocolConfiguration as? NETunnelProviderProtocol)?
                    .providerBundleIdentifier == Self.providerBundleIdentifier
            }) {
                self.renameIfNeeded(existing)
                self.attach(existing)
                result("")
                return
            }
            let manager = NETunnelProviderManager()
            let proto = NETunnelProviderProtocol()
            proto.providerBundleIdentifier = Self.providerBundleIdentifier
            proto.serverAddress = Self.displayName
            manager.protocolConfiguration = proto
            manager.localizedDescription = Self.displayName
            manager.isEnabled = true
            manager.saveToPreferences { error in
                if let error {
                    result(error.localizedDescription)
                    return
                }
                // Reload so the connection object is usable.
                manager.loadFromPreferences { _ in
                    self.attach(manager)
                    result("")
                }
            }
        }
    }

    /// iOS persists the name with the configuration and reads it back from
    /// there, so an install that predates a rename keeps showing the old one in
    /// Settings until the profile is deleted. Rewrite it once instead — the
    /// in-memory manager carries the new values either way, so attach does not
    /// wait on the save.
    private func renameIfNeeded(_ manager: NETunnelProviderManager) {
        guard manager.localizedDescription != Self.displayName else { return }
        manager.localizedDescription = Self.displayName
        let proto = manager.protocolConfiguration as? NETunnelProviderProtocol
        proto?.serverAddress = Self.displayName
        manager.saveToPreferences { error in
            if let error {
                os_log(
                    "VPN rename failed: %{public}@",
                    error.localizedDescription
                )
            }
        }
    }

    private func attach(_ manager: NETunnelProviderManager) {
        if self.manager !== manager {
            disconnectIPC()
        }
        self.manager = manager
        let defaults = UserDefaults(suiteName: AppGroup.identifier)
        if defaults?.object(forKey: AppGroup.vpnRunRequestedKey) == nil,
           manager.connection.status == .connected ||
               manager.connection.status == .connecting ||
               manager.connection.status == .reasserting
        {
            defaults?.set(true, forKey: AppGroup.vpnRunRequestedKey)
        }
        if let observer = statusObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        statusObserver = NotificationCenter.default.addObserver(
            forName: .NEVPNStatusDidChange,
            object: manager.connection,
            queue: .main
        ) { [weak self] _ in
            self?.handleStatusChange()
        }
        handleStatusChange()
    }

    private func handleStatusChange() {
        guard let session else { return }
        let status: String
        switch session.status {
        case .connected: status = "connected"
        case .connecting: status = "connecting"
        case .disconnecting: status = "disconnecting"
        case .disconnected: status = "disconnected"
        case .reasserting: status = "reasserting"
        case .invalid: status = "invalid"
        @unknown default: status = "unknown"
        }
        let lifecycle = runnerLifecycle
        lifecycle.record("status=\(status)")
        if session.status == .connected || session.status == .reasserting {
            if !ipcConnected {
                ipcConnected = true
                pendingCoreReplies.open()
            }
        } else if ipcConnected {
            disconnectIPC()
        }
        if session.status == .connected {
            if !selfTestStarted,
               ProcessInfo.processInfo.environment["CONCORD_IOS_SELFTEST"] == "1"
            {
                selfTestStarted = true
                DispatchQueue.global().asyncAfter(deadline: .now() + 1) { [weak self] in
                    self?.runConcordSelfTest()
                }
            }
        } else if session.status == .disconnected || session.status == .invalid {
            selfTestStarted = false
        }
        updateEventPump(connected: session.status == .connected)
        // Surface the NE-side failure reason into Dart (crash channel).
        if session.status == .disconnected, #available(iOS 16.0, *) {
            session.fetchLastDisconnectError { [weak self] error in
                guard let error else { return }
                lifecycle.record("disconnect_error code=\((error as NSError).code)")
                DispatchQueue.main.async {
                    self?.reportCrash("tunnel: \(error.localizedDescription)")
                }
            }
        }
        let payload: [String: Any] = [
            "status": status,
            "runTime": runTimeMilliseconds(),
        ]
        DispatchQueue.main.async {
            (UIApplication.shared.delegate as? AppDelegate)?
                .appChannel?.vpnStatusDidChange()
        }
        if let data = try? JSONSerialization.data(withJSONObject: payload),
           let json = String(data: data, encoding: .utf8)
        {
            channel.invokeMethod("status", arguments: json)
        }
    }

    // MARK: - RPC bridge

    private func runConcordSelfTest() {
        logConcordSelfTest("BEGIN")
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 10
        configuration.timeoutIntervalForResource = 15
        configuration.waitsForConnectivity = false
        let session = URLSession(configuration: configuration)
        guard let url = URL(string: "https://www.baidu.com/") else { return }
        session.dataTask(with: url) { [weak self] data, response, error in
            if let error {
                self?.logConcordSelfTest("HTTP_FAIL \(error.localizedDescription)")
            } else if let response = response as? HTTPURLResponse {
                self?.logConcordSelfTest(
                    "HTTP_OK status=\(response.statusCode) bytes=\(data?.count ?? 0)")
            } else {
                self?.logConcordSelfTest("HTTP_FAIL no_response")
            }
            session.finishTasksAndInvalidate()
        }.resume()
        runConcordUDPDNSProbe()
    }

    private func runConcordUDPDNSProbe() {
        let query = Data([
            0x12, 0x34, 0x01, 0x00, 0, 1, 0, 0, 0, 0, 0, 0,
            3, 119, 119, 119, 5, 98, 97, 105, 100, 117, 3, 99, 111, 109, 0,
            0, 1, 0, 1,
        ])
        let connection = NWConnection(
            host: NWEndpoint.Host("223.5.5.5"), port: NWEndpoint.Port(rawValue: 53)!, using: .udp)
        let queue = DispatchQueue(label: "toworld.concord.selftest.udp")
        var finished = false
        let finish: (String) -> Void = { [weak self] message in
            queue.async {
                guard !finished else { return }
                finished = true
                connection.cancel()
                self?.logConcordSelfTest(message)
            }
        }
        connection.stateUpdateHandler = { state in
            switch state {
            case .ready:
                connection.send(
                    content: query,
                    completion: .contentProcessed { error in
                        if let error {
                            finish("UDP_DNS_FAIL send=\(error.localizedDescription)")
                        }
                    })
            case .failed(let error):
                finish("UDP_DNS_FAIL state=\(error.localizedDescription)")
            default:
                break
            }
        }
        connection.receiveMessage { data, _, _, error in
            if let error {
                finish("UDP_DNS_FAIL receive=\(error.localizedDescription)")
                return
            }
            guard let data, data.count >= 12 else {
                finish("UDP_DNS_FAIL short=\(data?.count ?? 0)")
                return
            }
            let bytes = [UInt8](data.prefix(12))
            let id = UInt16(bytes[0]) << 8 | UInt16(bytes[1])
            let answers = UInt16(bytes[6]) << 8 | UInt16(bytes[7])
            finish("UDP_DNS_OK id=\(id) answers=\(answers) response=\(bytes[2] & 0x80 != 0)")
        }
        queue.asyncAfter(deadline: .now() + 10) {
            finish("UDP_DNS_FAIL timeout")
        }
        connection.start(queue: queue)
    }

    private func logConcordSelfTest(_ message: String) {
        os_log("[ConcordSelfTest] %{public}@", message)
        let line = "[ConcordSelfTest] \(message)\n"
        guard let data = line.data(using: .utf8) else { return }
        try? FileManager.default.createDirectory(
            at: AppGroup.homeDirectory, withIntermediateDirectories: true)
        let path = AppGroup.homeDirectory.appendingPathComponent("ne_stderr.log").path
        let descriptor = open(path, O_WRONLY | O_CREAT | O_APPEND, S_IRUSR | S_IWUSR)
        guard descriptor >= 0 else { return }
        data.withUnsafeBytes { bytes in
            _ = Darwin.write(descriptor, bytes.baseAddress, bytes.count)
        }
        Darwin.close(descriptor)
    }

    private func setXboardDirectAddresses(
        _ addresses: [String]?, result: @escaping FlutterResult
    ) {
        guard let addresses,
              !addresses.isEmpty,
              addresses.allSatisfy(AppGroup.validIPAddress),
              let defaults = UserDefaults(suiteName: AppGroup.identifier)
        else {
            result(false)
            return
        }
        let existing = defaults.stringArray(forKey: AppGroup.xboardDirectAddressesKey) ?? []
        let combined = Array(Set(existing + addresses)).sorted()
        guard combined.count <= AppGroup.maxXboardDirectAddresses else {
            result(false)
            return
        }
        if combined == existing {
            result(true)
            return
        }

        if let session, session.status == .connected || session.status == .reasserting {
            let id = UUID().uuidString
            let call = CoreIPCRequest(method: "setXboardDirectAddresses", id: id)
            let data = CoreIPCRequest.encode(["method": call.method, "id": id, "data": combined])
            sendIPC(call, data: data, timeout: 8) { reply in
                let applied = (try? reply.get()).flatMap(CoreIPCRequest.decode)?["ok"] as? Bool == true
                if applied {
                    let persisted = defaults.stringArray(forKey: AppGroup.xboardDirectAddressesKey) ?? []
                    defaults.set(Array(Set(persisted + combined)).sorted(),
                                 forKey: AppGroup.xboardDirectAddressesKey)
                }
                result(applied)
            }
        } else if session?.status == .connecting {
            result(false)
        } else {
            defaults.set(combined, forKey: AppGroup.xboardDirectAddressesKey)
            result(true)
        }
    }

    private func disconnectIPC() {
        ipcConnected = false
        ipcGeneration += 1
        pendingCoreReplies.close()
    }

    private func invokeMethod(_ json: String?, core: Bool, result: @escaping FlutterResult) {
        guard let bytes = json.map({ Data($0.utf8) }), let body = CoreIPCRequest.decode(bytes),
              let method = body["method"] as? String
        else {
            let call = CoreIPCRequest(method: "-", id: nil)
            result(core ? FlutterStandardTypedData(bytes: call.error(.invalidRequest)) : nil)
            return
        }
        let call = CoreIPCRequest(method: method, id: body["id"] as? String ?? UUID().uuidString)
        let deliver: (Result<Data, CoreIPCFailure>) -> Void = { reply in
            switch reply {
            case .success(let data): result(FlutterStandardTypedData(bytes: data))
            case .failure(let error):
                result(core ? FlutterStandardTypedData(bytes: call.error(error)) : nil)
            }
        }
        if core && method == "config.setup" {
            submitReload(call, body: body, reply: deliver)
            return
        }
        var data = bytes
        if body["id"] == nil {
            var stamped = body
            stamped["id"] = call.id
            data = CoreIPCRequest.encode(stamped)
        }
        let timeout = core ? call.coreDeadline(arguments: body["arguments"]) + 2 : 5
        sendIPC(call, data: data, timeout: timeout, reply: deliver)
    }

    private func sendIPC(
        _ call: CoreIPCRequest, data: Data, timeout: TimeInterval,
        reply: @escaping (Result<Data, CoreIPCFailure>) -> Void
    ) {
        let lifecycle = runnerLifecycle
        guard let session, session.status == .connected || session.status == .reasserting else {
            call.trace("runner_rejected", lifecycle: lifecycle, failure: .vpnNotConnected)
            reply(.failure(.vpnNotConnected))
            return
        }
        let generation = ipcGeneration
        let started = ProcessInfo.processInfo.systemUptime
        call.trace("runner_send status=\(session.status.rawValue)", lifecycle: lifecycle,
                   persist: call.method == "config.setup")
        guard let ticket = pendingCoreReplies.begin(timeout: timeout, failure: .ipcTimeout, reply: { [weak self] response in
            DispatchQueue.main.async {
                let current = self?.ipcGeneration == generation
                if !current, case .success(let data) = response { CoreIPCRequest.discardSpill(data) }
                let replyValue: Result<Data, CoreIPCFailure> = current ? response : .failure(.vpnNotConnected)
                let failure: CoreIPCFailure?
                if case .failure(let error) = replyValue { failure = error } else { failure = nil }
                call.trace(failure == nil ? "runner_reply" : "runner_call_failed", lifecycle: lifecycle,
                           started: started, failure: failure,
                           persist: call.method == "config.setup")
                reply(replyValue)
            }
        }) else { return }
        do {
            try session.sendProviderMessage(data) { [pendingCoreReplies] data in
                if let data, !data.isEmpty {
                    if !pendingCoreReplies.finish(ticket, .success(data)) { CoreIPCRequest.discardSpill(data) }
                } else {
                    pendingCoreReplies.finish(ticket, .failure(.ipcEmptyReply))
                }
            }
        } catch {
            call.trace("runner_send_error", lifecycle: lifecycle, nativeError: error as NSError, persist: true)
            pendingCoreReplies.finish(ticket, .failure(.ipcSendFailed))
        }
    }

    private func submitReload(
        _ call: CoreIPCRequest, body: [String: Any],
        reply: @escaping (Result<Data, CoreIPCFailure>) -> Void
    ) {
        let operation = UUID().uuidString
        let generation = ipcGeneration
        let start = ProcessInfo.processInfo.systemUptime
        let expires = start + call.coreDeadline()
        let acceptanceTimeout: TimeInterval = 5
        var request = body
        request["id"] = call.id
        request["reloadOperation"] = operation
        request["reloadAcceptBefore"] = start + acceptanceTimeout
        sendIPC(call, data: CoreIPCRequest.encode(request), timeout: acceptanceTimeout) { [weak self] response in
            guard let self, self.ipcGeneration == generation else {
                reply(.failure(.vpnNotConnected))
                return
            }
            let acceptanceError: CoreIPCFailure?
            switch response {
            case .success(let bytes):
                guard let envelope = CoreIPCRequest.decode(bytes) else {
                    reply(.failure(.ipcInvalidReply))
                    return
                }
                if envelope["reloadAccepted"] == nil && envelope["error"] is [String: Any] {
                    reply(.success(bytes))
                    return
                }
                guard envelope["reloadAccepted"] as? String == operation else {
                    reply(.failure(.ipcInvalidReply))
                    return
                }
                acceptanceError = nil
            case .failure(let failure):
                guard failure == .ipcTimeout || failure == .ipcEmptyReply else {
                    reply(.failure(failure))
                    return
                }
                acceptanceError = failure
            }
            self.pollReload(call, operation: operation, generation: generation, expires: expires,
                            acceptanceError: acceptanceError, reply: reply)
        }
    }

    private func pollReload(
        _ call: CoreIPCRequest, operation: String, generation: Int, expires: TimeInterval,
        acceptanceError: CoreIPCFailure?, interval: TimeInterval = 0.5,
        reply: @escaping (Result<Data, CoreIPCFailure>) -> Void
    ) {
        DispatchQueue.main.asyncAfter(deadline: .now() + interval) { [weak self] in
            guard let self, self.ipcGeneration == generation else {
                reply(.failure(.vpnNotConnected))
                return
            }
            let timeLeft = expires - ProcessInfo.processInfo.systemUptime
            guard timeLeft > 0 else {
                call.trace("runner_reload_deadline", lifecycle: self.runnerLifecycle, failure: .reloadPending)
                reply(.failure(.reloadPending))
                return
            }
            let poll = CoreIPCRequest(method: "config.setup.status", id: call.id)
            let data = CoreIPCRequest.encode(["method": poll.method, "id": poll.id ?? "-", "reloadOperation": operation])
            self.sendIPC(poll, data: data, timeout: min(5, timeLeft)) { response in
                var stillRunning = false
                switch response {
                case .success(let bytes):
                    guard let object = CoreIPCRequest.decode(bytes) else {
                        reply(.failure(.ipcInvalidReply))
                        return
                    }
                    switch object["reloadState"] as? String {
                    case "running": stillRunning = true
                    case "missing":
                        reply(.failure(acceptanceError ?? .reloadUnknown))
                        return
                    case nil where object["id"] as? String == call.id && object["result"] != nil:
                        call.trace("runner_reload_result", lifecycle: self.runnerLifecycle, persist: true)
                        reply(.success(bytes))
                        return
                    default:
                        reply(.failure(.ipcInvalidReply))
                        return
                    }
                case .failure(let error):
                    guard error == .ipcTimeout || error == .ipcEmptyReply || error == .ipcSendFailed else {
                        reply(.failure(error))
                        return
                    }
                }
                self.pollReload(call, operation: operation, generation: generation, expires: expires,
                                acceptanceError: stillRunning ? nil : acceptanceError,
                                interval: min(2, interval * 2), reply: reply)
            }
        }
    }

    private func start(result: @escaping FlutterResult) {
        guard manager != nil,
              let defaults = UserDefaults(suiteName: AppGroup.identifier)
        else {
            result(false)
            return
        }
        runIntentRevision += 1
        let revision = runIntentRevision
        let previousIntent = defaults.bool(forKey: AppGroup.vpnRunRequestedKey)
        let status = session?.status
        if defaults.string(forKey: AppGroup.vpnRunIDKey) == nil ||
            status == .disconnected || status == .invalid
        {
            defaults.set(UUID().uuidString, forKey: AppGroup.vpnRunIDKey)
        }
        let lifecycle = runnerLifecycle
        lifecycle.record("start_requested revision=\(revision)")
        defaults.set(true, forKey: AppGroup.vpnRunRequestedKey)
        enableManagerRequested = true
        applyOnDemandRules { [weak self] saved in
            guard let self, self.runIntentRevision == revision else {
                result(false)
                return
            }
            guard saved else {
                lifecycle.record("start_failed phase=on_demand")
                self.finishFailedStart(
                    previousIntent: previousIntent, defaults: defaults, result: result)
                return
            }
            self.startConfiguredTunnel(revision: revision, lifecycle: lifecycle) { started in
                guard self.runIntentRevision == revision else {
                    result(false)
                    return
                }
                if started {
                    result(true)
                    if self.session?.status == .connected {
                        self.handleStatusChange()
                    }
                } else {
                    lifecycle.record("start_failed phase=session")
                    self.finishFailedStart(
                        previousIntent: previousIntent, defaults: defaults,
                        result: result)
                }
            }
        }
    }

    private func finishFailedStart(
        previousIntent: Bool, defaults: UserDefaults,
        result: @escaping FlutterResult
    ) {
        defaults.set(previousIntent, forKey: AppGroup.vpnRunRequestedKey)
        applyOnDemandRules { _ in result(false) }
    }

    private func startConfiguredTunnel(
        revision: Int, lifecycle: TunnelLifecycle, completion: @escaping (Bool) -> Void
    ) {
        guard let manager else {
            completion(false)
            return
        }
        // A session that is already connected OR still connecting (relaunch,
        // on-demand, NE auto-restart, or the first start still in flight)
        // must NOT receive another startVPNTunnel — re-invoking it on a live
        // or pending session tears it down (connecting → disconnecting →
        // disconnected). Only start when the tunnel is fully idle.
        if let status = session?.status, status != .disconnected, status != .invalid {
            lifecycle.record("start_coalesced status=\(status.rawValue)")
            completion(true)
            return
        }
        manager.loadFromPreferences { [weak self] error in
            DispatchQueue.main.async {
                guard let self else {
                    completion(false)
                    return
                }
                guard self.runIntentRevision == revision else {
                    completion(false)
                    return
                }
                if let error {
                    self.reportCrash("loadFromPreferences: \(error.localizedDescription)")
                    completion(false)
                    return
                }
                guard let session = self.session else {
                    completion(false)
                    return
                }
                if session.status != .disconnected && session.status != .invalid {
                    lifecycle.record("start_coalesced status=\(session.status.rawValue)")
                    completion(true)
                    return
                }
                do {
                    UserDefaults(suiteName: AppGroup.identifier)?.set(
                        ProcessInfo.processInfo.environment["CONCORD_IOS_EXPERIMENT"] == "1",
                        forKey: AppGroup.concordIosExperimentKey)
                    let options = lifecycle.request.map { [AppGroup.vpnRunIDKey: $0 as NSString] }
                    lifecycle.record("start_dispatched")
                    try session.startVPNTunnel(options: options)
                    completion(true)
                } catch {
                    self.reportCrash("startVPNTunnel: \(error.localizedDescription)")
                    completion(false)
                }
            }
        }
    }

    private func stop(result: @escaping FlutterResult) {
        runIntentRevision += 1
        let revision = runIntentRevision
        let lifecycle = runnerLifecycle
        lifecycle.record("stop_requested revision=\(revision)")
        UserDefaults(suiteName: AppGroup.identifier)?
            .set(false, forKey: AppGroup.vpnRunRequestedKey)
        applyOnDemandRules { [weak self] saved in
            guard let self, self.runIntentRevision == revision else {
                result(false)
                return
            }
            if let session = self.session {
                lifecycle.record("stop_dispatched on_demand_saved=\(saved)")
                session.stopVPNTunnel()
            }
            result(saved)
        }
    }

    private var runnerLifecycle: TunnelLifecycle {
        let request = UserDefaults(suiteName: AppGroup.identifier)?.string(forKey: AppGroup.vpnRunIDKey)
        return TunnelLifecycle(scope: "runner", request: request)
    }

    /// Epoch milliseconds of the tunnel start (android `getRunTime` semantic:
    /// Dart restores it via `DateTime.fromMillisecondsSinceEpoch`); 0 = not running.
    private func runTimeMilliseconds() -> Int {
        guard let session, session.status == .connected,
              let date = session.connectedDate
        else {
            return 0
        }
        return Int(date.timeIntervalSince1970 * 1000)
    }

    // MARK: - On-Demand Rules

    private func applyOnDemandRules(completion: @escaping (Bool) -> Void) {
        onDemandCompletions.append(completion)
        saveOnDemandRulesIfNeeded()
    }

    private func saveOnDemandRulesIfNeeded() {
        guard !onDemandSaveInFlight else { return }
        guard let manager else {
            finishOnDemandUpdates(saved: false)
            return
        }
        let rules = buildOnDemandRules()
        let currentRules = manager.onDemandRules ?? []
        let unchanged = (!enableManagerRequested || manager.isEnabled) &&
            manager.isOnDemandEnabled == !rules.isEmpty &&
            currentRules.count == rules.count &&
            zip(currentRules, rules).allSatisfy { pair in
                ObjectIdentifier(type(of: pair.0)) == ObjectIdentifier(type(of: pair.1)) &&
                    pair.0.ssidMatch == pair.1.ssidMatch
            }
        if unchanged {
            enableManagerRequested = false
            finishOnDemandUpdates(saved: true)
            return
        }
        let enablingManager = enableManagerRequested
        enableManagerRequested = false
        if enablingManager {
            manager.isEnabled = true
        }
        manager.isOnDemandEnabled = !rules.isEmpty
        manager.onDemandRules = rules
        onDemandSaveInFlight = true
        manager.saveToPreferences { [weak self] error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.onDemandSaveInFlight = false
                if let error {
                    self.enableManagerRequested = enablingManager
                    os_log("VPN on-demand update failed: %{public}@", error.localizedDescription)
                    self.finishOnDemandUpdates(saved: false)
                    return
                }
                self.saveOnDemandRulesIfNeeded()
            }
        }
    }

    private func finishOnDemandUpdates(saved: Bool) {
        let completions = onDemandCompletions
        onDemandCompletions.removeAll()
        for completion in completions {
            completion(saved)
        }
    }

    private func buildOnDemandRules() -> [NEOnDemandRule] {
        guard UserDefaults(suiteName: AppGroup.identifier)?
            .bool(forKey: AppGroup.vpnRunRequestedKey) == true
        else {
            return []
        }
        return [NEOnDemandRuleConnect()]
    }

    // MARK: - SharedState persistence

    private func persistSharedState(_ json: String) -> String {
        do {
            let url = AppGroup.sharedStateURL
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true)
            var data = Data(json.utf8)
            if var state = try JSONSerialization.jsonObject(with: data) as? [String: Any],
               state["setupParams"] == nil,
               let previous = try? Data(contentsOf: url),
               let oldState = try? JSONSerialization.jsonObject(with: previous) as? [String: Any],
               let setupParams = oldState["setupParams"] {
                state["setupParams"] = setupParams
                data = try JSONSerialization.data(withJSONObject: state)
            }
            try data.write(to: url, options: .atomic)
            return ""
        } catch {
            return error.localizedDescription
        }
    }

    // MARK: - Event pump

    private func updateEventPump(connected: Bool) {
        if connected {
            guard eventTimer == nil else { return }
            eventSeq = 0
            eventStream = ""
            let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
                self?.pumpEvents()
            }
            RunLoop.main.add(timer, forMode: .common)
            eventTimer = timer
        } else {
            eventTimer?.invalidate()
            eventTimer = nil
            eventPumpGeneration += 1
            pumpInFlight = false
        }
    }

    private func pumpEvents() {
        guard session?.status == .connected, !pumpInFlight else { return }
        let id = UUID().uuidString
        let call = CoreIPCRequest(method: "getEvents", id: id)
        let data = CoreIPCRequest.encode([
            "method": call.method, "id": id, "data": eventSeq, "stream": eventStream,
        ])
        pumpInFlight = true
        let generation = eventPumpGeneration
        sendIPC(call, data: data, timeout: 3) { [weak self] response in
            guard let self, self.eventPumpGeneration == generation else { return }
            self.pumpInFlight = false
            guard let bytes = try? response.get(), let root = CoreIPCRequest.decode(bytes),
                  let seq = root["seq"] as? Int, let events = root["events"] as? [String]
            else { return }
            for event in events {
                self.channel.invokeMethod(
                    "event", arguments: FlutterStandardTypedData(bytes: Data(event.utf8)))
            }
            self.eventSeq = seq
            self.eventStream = root["stream"] as? String ?? ""
        }
    }

    private func reportCrash(_ message: String) {
        channel.invokeMethod("crash", arguments: message)
    }
}

private final class XBoardPhysicalDNS {
    private static let queue = DispatchQueue(label: "xboard.physical-dns")
    private static let answerWindow = DispatchTimeInterval.milliseconds(100)
    private let monitor = NWPathMonitor()
    private var queries: [DNSServiceRef] = []
    private var addresses: [String] = []
    private var completion: (([String]) -> Void)?
    private var started = false

    static func resolve(_ host: String, completion: @escaping ([String]) -> Void) {
        let lookup = XBoardPhysicalDNS()
        lookup.completion = completion
        lookup.monitor.pathUpdateHandler = { path in
            guard !lookup.started, lookup.completion != nil else { return }
            lookup.started = true
            // A scoped query uses the physical interface's DNS, outside the VPN resolver.
            for interface in path.availableInterfaces where
                interface.type == .wifi || interface.type == .cellular
                || interface.type == .wiredEthernet
            {
                lookup.start(host, interface: UInt32(interface.index))
            }
            if lookup.queries.isEmpty { lookup.finish() }
        }
        lookup.monitor.start(queue: queue)
        queue.asyncAfter(deadline: .now() + 3) { lookup.finish() }
    }

    private func start(_ host: String, interface: UInt32) {
        var query: DNSServiceRef?
        let error = DNSServiceGetAddrInfo(
            &query, 0, interface, 0, host,
            { _, flags, _, error, _, address, _, context in
                guard error == kDNSServiceErr_NoError,
                      flags & UInt32(kDNSServiceFlagsAdd) != 0,
                      let address, let context
                else { return }
                var buffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                guard getnameinfo(
                    address, socklen_t(address.pointee.sa_len),
                    &buffer, socklen_t(buffer.count), nil, 0, NI_NUMERICHOST) == 0
                else { return }
                let lookup = Unmanaged<XBoardPhysicalDNS>.fromOpaque(context)
                    .takeUnretainedValue()
                lookup.addAddress(String(cString: buffer))
            },
            Unmanaged.passUnretained(self).toOpaque())
        guard error == kDNSServiceErr_NoError, let query else { return }
        guard DNSServiceSetDispatchQueue(query, Self.queue) == kDNSServiceErr_NoError else {
            DNSServiceRefDeallocate(query)
            return
        }
        queries.append(query)
    }

    private func addAddress(_ address: String) {
        guard completion != nil, !addresses.contains(address) else { return }
        addresses.append(address)
        if addresses.count == 1 {
            Self.queue.asyncAfter(deadline: .now() + Self.answerWindow) { self.finish() }
        }
    }

    private func finish() {
        guard let completion else { return }
        self.completion = nil
        monitor.pathUpdateHandler = nil
        monitor.cancel()
        for query in queries { DNSServiceRefDeallocate(query) }
        queries.removeAll()
        completion(addresses)
    }
}
