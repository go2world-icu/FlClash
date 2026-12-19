import CryptoKit
import Network
import NetworkExtension
import os.log

private final class CoreReloads {
    enum Admission { case start, known, busy, closed }

    private let lock = NSLock()
    private var active: UUID?
    private var completed: [(id: UUID, data: Data)] = []
    private var accepting = false

    func setAccepting(_ value: Bool) {
        lock.lock()
        defer { lock.unlock() }
        accepting = value
        active = nil
        completed.removeAll()
    }

    func accept(_ id: UUID) -> Admission {
        lock.lock()
        defer { lock.unlock() }
        guard accepting else { return .closed }
        if active == id || completed.contains(where: { $0.id == id }) { return .known }
        guard active == nil else { return .busy }
        active = id
        return .start
    }

    func finish(_ id: UUID, data: Data) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard active == id else { return false }
        active = nil
        completed.append((id, data))
        if completed.count > 8 { completed.removeFirst() }
        return true
    }

    func isActive(_ id: UUID) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return active == id
    }

    func reply(_ id: UUID) -> Data {
        lock.lock()
        defer { lock.unlock() }
        if let answer = completed.first(where: { $0.id == id }) { return answer.data }
        return CoreIPCRequest.encode(["reloadState": active == id ? "running" : "missing"])
    }
}

private actor TunnelSettingsWriter {
    private enum SettingsError: Error { case tooManyDirectAddresses }

    private struct Settings {
        let base: NEPacketTunnelNetworkSettings
        let addresses: [String]
    }

    private var generation: UInt64 = 0
    private var active: Settings?
    private var pending: Task<Void, Never>?

    func begin() -> UInt64 {
        generation += 1
        active = nil
        return generation
    }

    func isCurrent(_ token: UInt64) -> Bool { generation == token }

    func end(generation token: UInt64? = nil) -> Bool {
        if let token, !isCurrent(token) { return false }
        _ = begin()
        return true
    }

    @discardableResult
    func apply(
        base: NEPacketTunnelNetworkSettings? = nil,
        addresses: [String],
        generation token: UInt64? = nil,
        using install: @escaping (NEPacketTunnelNetworkSettings) async throws -> Void
    ) async throws -> Bool {
        let token = token ?? generation
        let previous = pending
        let operation = Task {
            await previous?.value
            guard isCurrent(token), let source = base ?? active?.base else {
                throw CancellationError()
            }
            let known = base == nil ? active?.addresses ?? [] : []
            let addresses = Array(Set(known + addresses)).sorted()
            guard addresses.count <= AppGroup.maxXboardDirectAddresses else {
                throw SettingsError.tooManyDirectAddresses
            }
            if base == nil && active?.addresses == addresses { return false }

            let settings = source.copy() as! NEPacketTunnelNetworkSettings
            if let ipv4 = source.ipv4Settings?.copy() as? NEIPv4Settings {
                let hosts = addresses.filter { !$0.contains(":") }.map { "\($0)/32" }
                ipv4.excludedRoutes = (ipv4.excludedRoutes ?? []) + PacketTunnelProvider.ipv4Routes(hosts)
                settings.ipv4Settings = ipv4
            }
            if let ipv6 = source.ipv6Settings?.copy() as? NEIPv6Settings {
                let hosts = addresses.filter { $0.contains(":") }.map { "\($0)/128" }
                ipv6.excludedRoutes = (ipv6.excludedRoutes ?? []) + PacketTunnelProvider.ipv6Routes(hosts)
                settings.ipv6Settings = ipv6
            }
            try await install(settings)
            guard isCurrent(token) else { throw CancellationError() }
            active = Settings(base: source, addresses: addresses)
            return true
        }
        pending = Task { _ = await operation.result }
        return try await operation.value
    }
}

let tunnelLog = Logger(
    subsystem: Bundle.main.bundleIdentifier ?? "flclash.packet-tunnel",
    category: "tunnel")

class PacketTunnelProvider: NEPacketTunnelProvider {
    // Network constants — keep in sync with the android VpnService
    // (android/service/src/main/java/com/follow/clash/service/VpnService.kt).
    private static let address = "172.19.0.1"
    private static let addressPrefix = "172.19.0.1/30"
    private static let address6 = "fdfe:dcba:9876::1"
    private static let address6Prefix = "fdfe:dcba:9876::1/126"
    private static let dns = "172.19.0.2"
    private static let dns6 = "fdfe:dcba:9876::2"
    private static let netAny = "0.0.0.0"

    /// What this extension knows about the core by itself, so it can be told
    /// without calling into it. A call into the core that never comes back
    /// looks exactly like a core that never booted, and the app cannot tell
    /// those apart by asking the core.
    private static var coreBooted = false
    private static var coreBootError = ""
    private static var tunStarted = false

    private var memoryPressureSource: DispatchSourceMemoryPressure?
    private let settingsWriter = TunnelSettingsWriter()
    private let coreReplies = CoreIPCPending<Data>()
    private let reloads = CoreReloads()
    private var lifecycle: TunnelLifecycle?
    private var pathMonitor: NWPathMonitor?
    private let physicalInterfaceLock = NSLock()
    private var physicalInterfaceName: String?
    private var appliedSystemDNS = ""
    private var activeStack: String?
    private var startupConfig: (digest: String, setupParams: [String: Any])?
    private var concordBridge: ConcordBridge?

    override func startTunnel(options: [String: NSObject]?) async throws {
        startupConfig = nil
        activeStack = nil
        Self.coreBooted = false
        Self.coreBootError = ""
        Self.tunStarted = false
        storePhysicalInterface(nil)
        let generation = await settingsWriter.begin()
        coreReplies.open()
        let request = options?[AppGroup.vpnRunIDKey] as? String ??
            UserDefaults(suiteName: AppGroup.identifier)?.string(forKey: AppGroup.vpnRunIDKey)
        let lifecycle = TunnelLifecycle(scope: "tunnel", request: request, session: UUID().uuidString)
        self.lifecycle = lifecycle
        lifecycle.record("start source=\(options?[AppGroup.vpnRunIDKey] == nil ? "system" : "runner")")
        do {
            try await startTunnelInner(generation: generation, lifecycle: lifecycle)
        } catch {
            let usedConcord = concordBridge != nil
            pathMonitor?.cancel()
            pathMonitor = nil
            storePhysicalInterface(nil)
            if let bridge = concordBridge {
                concordBridge = nil
                bridge.close()
                let shutdown = await Task.detached(priority: .utility) {
                    concord_ios_shutdown()
                }.value
                logConcord("start cleanup shutdown=\(shutdown == 0 ? "ok" : "failed")")
            }
            lifecycle.record("start_failed code=\((error as NSError).code)")
            guard await settingsWriter.end(generation: generation) else { throw error }
            Self.coreBooted = false
            Self.tunStarted = false
            if let failure = error as? CoreIPCFailure { Self.coreBootError = failure.rawValue }
            if usedConcord { Self.coreBootError = String(describing: error) }
            reloads.setAccepting(false)
            coreReplies.close()
            if !usedConcord { ClashCore.stopMemoryDiagnostics("tunnel_start_failed") }
            tunnelLog.error("startTunnel FAILED: \(String(describing: error))")
            // Surface into the shared log the app can read on next launch.
            if let container = FileManager.default.containerURL(
                forSecurityApplicationGroupIdentifier: AppGroup.identifier) {
                let directory = container.appendingPathComponent(AppGroup.homeDirectoryName)
                try? FileManager.default.createDirectory(
                    at: directory, withIntermediateDirectories: true)
                if let handle = fopen(directory.appendingPathComponent("ne_stderr.log").path, "a") {
                    fputs("[Swift startTunnel failed] \(String(describing: error))\n", handle)
                    fclose(handle)
                }
            }
            throw error
        }
    }

    private func startTunnelInner(generation: UInt64, lifecycle: TunnelLifecycle) async throws {
        if UserDefaults(suiteName: AppGroup.identifier)?.bool(forKey: AppGroup.concordIosExperimentKey) == true {
            try await startConcordTunnel(generation: generation, lifecycle: lifecycle)
            return
        }
        // Go panics and mihomo logs go to stderr, which is invisible in a NE
        // process — redirect both into the App Group so the app can read them.
        redirectStandardStreams()
        tunnelLog.notice("startTunnel, available memory: \(Self.availableMemoryMB()) MB")
        guard FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: AppGroup.identifier) != nil
        else {
            tunnelLog.error("App Group container unavailable — check entitlements")
            throw NSError(
                domain: (Bundle.main.bundleIdentifier ?? "flclash.packet-tunnel"), code: 3,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "App Group \(AppGroup.identifier) unavailable"
                ])
        }
        let state = SharedStateStore.load()
        let vpn = state.vpnOptions

        try FileManager.default.createDirectory(
            at: AppGroup.homeDirectory, withIntermediateDirectories: true)
        ClashCore.startMemoryDiagnostics(homeDirectory: AppGroup.homeDirectory)
        let configPath = AppGroup.homeDirectory
            .appendingPathComponent("config.yaml").path
        tunnelLog.notice(
            "homeDir: \(AppGroup.homeDirectory.path, privacy: .public), config.yaml exists: \(FileManager.default.fileExists(atPath: configPath))"
        )

        // 1. Boot the core headlessly (mirrors android State.setupAndStart).
        ClashCore.setEventListener { data in
            EventBuffer.shared.append(data)
        }
        let initParams: [String: Any] = [
            "home-dir": AppGroup.homeDirectory.path,
            "version": ProcessInfo.processInfo.operatingSystemVersion.majorVersion,
        ]
        let initJSON = String(
            data: try JSONSerialization.data(withJSONObject: initParams),
            encoding: .utf8)!
        let setupParams = (try? JSONSerialization.jsonObject(
            with: Data(state.setupParamsJSON.utf8))) as? [String: Any]
        let configDigest = setupParams?["base"] == nil && setupParams?["options"] != nil
            ? Self.configDigest(at: configPath) : nil
        lifecycle.record("waiting_for_network config=\(configDigest?.prefix(12) ?? "-")")
        try await waitForPhysicalNetwork(lifecycle: lifecycle)
        guard await settingsWriter.isCurrent(generation) else { throw CancellationError() }
        lifecycle.record("physical_network_ready")
        let startup = CoreIPCRequest(method: "quickSetup", id: lifecycle.session)
        let response = try await waitForCore(startup, lifecycle: lifecycle, timeout: 60, allowEmpty: true) { callback in
            ClashCore.quickSetup(initParams: initJSON, setupParams: state.setupParamsJSON, completion: callback)
        }.get()
        let message = String(decoding: response, as: UTF8.self)
        guard await settingsWriter.isCurrent(generation) else { throw CancellationError() }
        tunnelLog.notice("quickSetup done, available memory: \(Self.availableMemoryMB()) MB")
        guard message.isEmpty else {
            tunnelLog.error("quickSetup failed: \(message, privacy: .public)")
            Self.coreBootError = message
            throw NSError(
                domain: (Bundle.main.bundleIdentifier ?? "flclash.packet-tunnel"), code: 1,
                userInfo: [NSLocalizedDescriptionKey: message])
        }
        Self.coreBooted = true
        ClashCore.recordMemoryEvent("quick_setup_completed")

        // 2. Network settings (mirrors the android VpnService.Builder).
        tunnelLog.notice("setting up network settings…")
        let settings = NEPacketTunnelNetworkSettings(
            tunnelRemoteAddress: "127.0.0.1")
        settings.mtu = NSNumber(value: vpn.effectiveMTU)
        let routes = try ClashCore.tunnelRoutes(
            included: vpn.routeAddress, excluded: vpn.routeExcludeAddress,
            local4: Self.addressPrefix, local6: Self.address6Prefix)

        let v4 = NEIPv4Settings(
            addresses: [Self.address], subnetMasks: ["255.255.255.252"])
        let included4 = Self.ipv4Routes(routes.included ?? [])
        v4.includedRoutes = included4.isEmpty ? [.default()] : included4
        let xboardDirectAddresses = UserDefaults(suiteName: AppGroup.identifier)?
            .stringArray(forKey: AppGroup.xboardDirectAddressesKey)?
            .filter(AppGroup.validIPAddress) ?? []
        v4.excludedRoutes = Self.ipv4Routes(routes.excluded ?? [])
        settings.ipv4Settings = v4

        if vpn.ipv6 {
            let v6 = NEIPv6Settings(
                addresses: [Self.address6], networkPrefixLengths: [126])
            let included6 = Self.ipv6Routes(routes.included ?? [])
            v6.includedRoutes = included6.isEmpty ? [.default()] : included6
            v6.excludedRoutes = Self.ipv6Routes(routes.excluded ?? [])
            settings.ipv6Settings = v6
        }

        let dnsSettings = NEDNSSettings(
            servers: vpn.ipv6 ? [Self.dns, Self.dns6] : [Self.dns])
        // Route every DNS query into the tunnel.
        dnsSettings.matchDomains = [""]
        dnsSettings.matchDomainsNoSearch = true
        settings.dnsSettings = dnsSettings

        if vpn.systemProxy {
            let proxy = NEProxySettings()
            proxy.httpEnabled = true
            proxy.httpsEnabled = true
            let server = NEProxyServer(address: "127.0.0.1", port: vpn.port)
            proxy.httpServer = server
            proxy.httpsServer = server
            proxy.exceptionList = vpn.bypassDomain.isEmpty
                ? nil : vpn.bypassDomain
            proxy.matchDomains = vpn.proxyMatchDomains.isEmpty
                ? nil : vpn.proxyMatchDomains
            settings.proxySettings = proxy
        }

        try await settingsWriter.apply(
            base: settings, addresses: xboardDirectAddresses, generation: generation,
            using: setTunnelNetworkSettings)
        tunnelLog.notice("network settings applied")
        lifecycle.record("settings_applied ipv6=\(vpn.ipv6) proxy=\(vpn.systemProxy)")

        // 3. Hand the utun fd to the core.
        guard let fd = tunnelFileDescriptor else {
            throw NSError(
                domain: (Bundle.main.bundleIdentifier ?? "flclash.packet-tunnel"), code: 2,
                userInfo: [
                    NSLocalizedDescriptionKey: "Unable to locate utun fd"
                ])
        }
        let address = vpn.ipv6
            ? "\(Self.addressPrefix),\(Self.address6Prefix)"
            : Self.addressPrefix
        let dns = vpn.dnsHijacking
            ? Self.netAny
            : (vpn.ipv6 ? "\(Self.dns),\(Self.dns6)" : Self.dns)
        // A Core that refuses the descriptor leaves the tunnel up with nothing
        // reading it: the switch stays on, no node list ever arrives, and the
        // only symptom is a screen that looks connected. Fail the start instead,
        // which is what Android's VpnService does with the same call.
        guard
            ClashCore.startTun(
                fd: fd, stack: vpn.stack, address: address, dns: dns,
                options: vpn.tunOptions)
        else {
            throw NSError(
                domain: (Bundle.main.bundleIdentifier ?? "flclash.packet-tunnel"),
                code: 3,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "The Core rejected the tun file descriptor"
                ])
        }
        Self.tunStarted = true
        activeStack = vpn.stack
        reloads.setAccepting(true)
        if let configDigest, let setupParams,
           configDigest == Self.configDigest(at: configPath) {
            startupConfig = (configDigest, setupParams)
        }
        ClashCore.recordMemoryEvent("tun_ready")
        ClashCore.forceGC()
        observeMemoryPressure()
        lifecycle.record("ready stack=\(vpn.stack)")
        tunnelLog.notice(
            "tunnel started (fd \(fd)), available memory: \(Self.availableMemoryMB()) MB")
    }

    private static func availableMemoryMB() -> Int {
        Int(os_proc_available_memory() / 1024 / 1024)
    }

    private func startConcordTunnel(generation: UInt64, lifecycle: TunnelLifecycle) async throws {
        guard FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: AppGroup.identifier) != nil
        else { throw ConcordBridgeError.response("App Group container unavailable") }
        redirectStandardStreams()
        try FileManager.default.createDirectory(
            at: AppGroup.homeDirectory, withIntermediateDirectories: true)
        try await waitForPhysicalNetwork(lifecycle: lifecycle)
        let state = SharedStateStore.load()
        let setupParams = (try? JSONSerialization.jsonObject(
            with: Data(state.setupParamsJSON.utf8))) as? [String: Any]
        let configPath = AppGroup.homeDirectory.appendingPathComponent("config.yaml").path
        let configDigest = setupParams?["base"] == nil && setupParams?["options"] != nil
            ? Self.configDigest(at: configPath) : nil
        let bridge = ConcordBridge()
        concordBridge = bridge
        try bridge.open()
        logConcord("session opened")
        guard let interface = storedPhysicalInterface() else {
            throw ConcordBridgeError.response("No physical interface available")
        }
        let interfaceResult = interface.withCString { concord_ios_set_interface($0) }
        guard interfaceResult == 0 else {
            throw ConcordBridgeError.response("Core rejected physical interface \(interface)")
        }
        logConcord("physical interface=\(interface)")
        if !refreshSystemDNS(log: true) {
            logConcord("system DNS unavailable")
        }
        let hello = try await bridge.request("core.hello", params: [
            "protocol": ["min": 1, "max": 1],
            "client": ["name": "FlClash iOS", "version": "0"],
        ])
        let server = hello["server"] as? [String: Any]
        logConcord(
            "hello protocol=\(hello["protocol"] ?? "?") implementation=\(server?["implementation"] ?? "?")"
        )
        _ = try await bridge.request("core.init", params: [
            "home": AppGroup.homeDirectory.path,
        ])
        logConcord("core initialized")
        let applied = try await bridge.request("config.apply", timeout: 30)
        let warnings = applied["warnings"] as? [Any]
        logConcord("config applied warnings=\(warnings?.count ?? 0)")
        _ = try await bridge.request("engine.start")
        Self.coreBooted = true
        logConcord("engine started")

        let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: "127.0.0.1")
        settings.mtu = NSNumber(value: 1500)
        let ipv4 = NEIPv4Settings(addresses: [Self.address], subnetMasks: ["255.255.255.252"])
        ipv4.includedRoutes = [.default()]
        settings.ipv4Settings = ipv4
        let dns = NEDNSSettings(servers: [Self.dns])
        dns.matchDomains = [""]
        dns.matchDomainsNoSearch = true
        settings.dnsSettings = dns
        try await settingsWriter.apply(base: settings, addresses: [], generation: generation,
                                       using: setTunnelNetworkSettings)
        logConcord("network settings applied")
        guard let descriptor = tunnelFileDescriptor else {
            throw ConcordBridgeError.response("Unable to locate utun fd")
        }
        let owned = dup(descriptor)
        guard owned >= 0 else { throw ConcordBridgeError.response("Unable to duplicate utun fd") }
        let handle = bridge.adopt(owned)
        guard handle != 0 else { throw ConcordBridgeError.response("Core rejected utun fd") }
        _ = try await bridge.request("tun.start", params: [
            "source": ["kind": "inherited", "handle": handle],
            "mtu": 1500,
            "address": [Self.addressPrefix],
            "dns": [Self.dns],
        ])
        Self.tunStarted = true
        activeStack = "concord"
        if let configDigest, let setupParams,
           configDigest == Self.configDigest(at: configPath) {
            startupConfig = (configDigest, setupParams)
        }
        lifecycle.record("ready stack=concord")
        logConcord("tunnel ready descriptor=\(descriptor) handle=\(handle)")
    }

    private static func configDigest(at path: String) -> String? {
        try? digestFile(at: path)
    }

    private static func digestFile(at path: String) throws -> String {
        let handle = try FileHandle(forReadingFrom: URL(fileURLWithPath: path))
        defer { try? handle.close() }
        var hash = SHA256()
        while let chunk = try handle.read(upToCount: 64 * 1024), !chunk.isEmpty {
            hash.update(data: chunk)
        }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private func redirectStandardStreams() {
        guard FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: AppGroup.identifier) != nil
        else { return }
        try? FileManager.default.createDirectory(
            at: AppGroup.homeDirectory, withIntermediateDirectories: true)
        let path = AppGroup.homeDirectory
            .appendingPathComponent("ne_stderr.log").path
        rename(path, path + ".previous")
        freopen(path, "w", stdout)
        freopen(path, "a", stderr)
        setvbuf(stdout, nil, _IONBF, 0)
        setvbuf(stderr, nil, _IONBF, 0)
    }

    private func logConcord(_ message: String) {
        tunnelLog.notice("[Concord] \(message, privacy: .public)")
        fputs("[Concord] \(message)\n", stderr)
    }

    override func stopTunnel(with reason: NEProviderStopReason) async {
        let usedConcord = concordBridge != nil
        pathMonitor?.cancel()
        pathMonitor = nil
        storePhysicalInterface(nil)
        if let bridge = concordBridge {
            concordBridge = nil
            bridge.close()
            logConcord("bridge closed")
            let shutdown = await Task.detached(priority: .utility) {
                concord_ios_shutdown()
            }.value
            logConcord("shutdown=\(shutdown == 0 ? "ok" : "failed")")
        }
        let lifecycle = self.lifecycle
        self.lifecycle = nil
        reloads.setAccepting(false)
        coreReplies.close()
        _ = await settingsWriter.end()
        startupConfig = nil
        activeStack = nil
        Self.coreBooted = false
        Self.tunStarted = false
        lifecycle?.record("stop reason=\(reason.rawValue)")
        tunnelLog.notice("stopTunnel: \(String(describing: reason))")
        fputs("[Swift stopTunnel] \(String(describing: reason))\n", stderr)
        if !usedConcord { ClashCore.stopMemoryDiagnostics("tunnel_stop_\(reason.rawValue)") }
        memoryPressureSource?.cancel()
        memoryPressureSource = nil
        if !usedConcord {
            ClashCore.stopTun()
            ClashCore.setEventListener(nil)
        }
        EventBuffer.shared.clear()
    }

    override func handleAppMessage(_ messageData: Data) async -> Data? {
        guard let request = CoreIPCRequest.decode(messageData),
            let method = request["method"] as? String
        else {
            return nil
        }
        let lifecycle = self.lifecycle
        let call = CoreIPCRequest(method: method, id: request["id"] as? String)
        call.trace("provider_received", lifecycle: lifecycle, persist: method == "config.setup")

        // Extension-local methods never reach the Go core.
        switch method {
        case "getEvents":
            let buffer = EventBuffer.shared
            let stream = request["stream"] as? String
            let after = stream == nil || stream == buffer.streamID
                ? request["data"] as? Int ?? 0 : 0
            let (events, seq) = buffer.drain(after: after)
            let response: [String: Any] = [
                "events": events, "seq": seq, "stream": buffer.streamID,
            ]
            return try? JSONSerialization.data(withJSONObject: response)
        case "ping":
            return Data("{}".utf8)
        case "getCoreState":
            // Deliberately local: see coreBooted above.
            var state: [String: Any] = [
                "coreBooted": Self.coreBooted,
                "tunStarted": Self.tunStarted,
                "error": Self.coreBootError,
            ]
            if let startupConfig {
                state["startupConfigDigest"] = startupConfig.digest
                state["startupSetupParams"] = startupConfig.setupParams
            }
            state["tunStack"] = activeStack
            if concordBridge != nil {
                state["backend"] = "concord"
            }
            return try? JSONSerialization.data(withJSONObject: state)
        case "config.setup.status":
            guard let token = (request["reloadOperation"] as? String).flatMap(UUID.init(uuidString:))
            else { return call.error(.invalidRequest) }
            return reloads.reply(token)
        case "setXboardDirectAddresses":
            guard let addresses = request["data"] as? [String],
                  !addresses.isEmpty,
                  addresses.count <= AppGroup.maxXboardDirectAddresses,
                  addresses.allSatisfy(AppGroup.validIPAddress)
            else {
                return Data("{\"ok\":false}".utf8)
            }
            do {
                let changed = try await settingsWriter.apply(addresses: addresses, using: setTunnelNetworkSettings)
                if changed {
                    lifecycle?.record("routes_applied dynamic_count=\(Set(addresses).count)")
                }
                return Data("{\"ok\":true}".utf8)
            } catch {
                tunnelLog.error(
                    "XBoard direct route update failed: \(String(describing: error))")
                return Data("{\"ok\":false}".utf8)
            }
        default:
            break
        }

        if concordBridge != nil { return call.error(.coreUnavailable) }

        guard Self.coreBooted else {
            call.trace("provider_rejected", lifecycle: lifecycle, failure: .coreUnavailable)
            return call.error(.coreUnavailable)
        }
        if method == "config.setup" {
            guard let operation = request["reloadOperation"] as? String,
                  let token = UUID(uuidString: operation),
                  let acceptBefore = request["reloadAcceptBefore"] as? TimeInterval
            else { return call.error(.invalidRequest) }
            guard ProcessInfo.processInfo.systemUptime < acceptBefore else {
                return call.error(.reloadUnknown)
            }
            return submitReload(call, request: request, id: token, operation: operation, lifecycle: lifecycle)
        }
        let timeout = call.coreDeadline(arguments: request["arguments"])
        let response = await waitForCore(call, lifecycle: lifecycle, timeout: timeout) { callback in
            ClashCore.invoke(action: String(decoding: messageData, as: UTF8.self), completion: callback)
        }
        switch response {
        case .success(let data): return data
        case .failure(let error): return call.error(error)
        }
    }

    private func waitForCore(
        _ call: CoreIPCRequest, lifecycle: TunnelLifecycle?, timeout: TimeInterval, allowEmpty: Bool = false,
        start: (@escaping (Data?) -> Void) -> Void
    ) async -> Result<Data, CoreIPCFailure> {
        let started = ProcessInfo.processInfo.systemUptime
        return await withCheckedContinuation { continuation in
            guard let ticket = coreReplies.begin(timeout: timeout, failure: .coreTimeout, reply: { result in
                let failure: CoreIPCFailure?
                if case .failure(let error) = result { failure = error } else { failure = nil }
                call.trace(failure == nil ? "core_callback" : "core_call_failed", lifecycle: lifecycle,
                           started: started, failure: failure,
                           persist: call.method == "quickSetup")
                continuation.resume(returning: result)
            }) else { return }
            start { [coreReplies] data in
                if allowEmpty || (data?.isEmpty == false) {
                    let bytes = data ?? Data()
                    if !coreReplies.finish(ticket, .success(bytes)) {
                        CoreIPCRequest.discardSpill(bytes)
                    }
                } else {
                    coreReplies.finish(ticket, .failure(.coreEmptyReply))
                }
            }
        }
    }

    private func submitReload(
        _ call: CoreIPCRequest, request: [String: Any], id: UUID, operation: String, lifecycle: TunnelLifecycle?
    ) -> Data {
        switch reloads.accept(id) {
        case .busy: return call.error(.reloadBusy)
        case .closed: return call.error(.vpnNotConnected)
        case .known: break
        case .start:
            let files = FileManager.default
            let snapshot = AppGroup.homeDirectory.appendingPathComponent(".core-config-\(id.uuidString).yaml")
            let json: String
            do {
                json = try Self.snapshotReload(request, at: snapshot)
            } catch {
                try? files.removeItem(at: snapshot)
                call.trace("provider_snapshot_failed", lifecycle: lifecycle, failure: .reloadInput, nativeError: error as NSError)
                let response = call.error(.reloadInput)
                _ = reloads.finish(id, data: response)
                return response
            }
            guard reloads.isActive(id) else {
                try? files.removeItem(at: snapshot)
                return call.error(.vpnNotConnected)
            }
            startupConfig = nil
            let started = ProcessInfo.processInfo.systemUptime
            call.trace("core_dispatch", lifecycle: lifecycle, persist: true)
            ClashCore.recordMemoryEvent("config_setup_begin")
            ClashCore.invoke(action: json) { [reloads] data in
                try? files.removeItem(at: snapshot)
                let bytes = data.flatMap { $0.isEmpty ? nil : $0 }
                if reloads.finish(id, data: bytes ?? call.error(.coreEmptyReply)) {
                    ClashCore.recordMemoryEvent("config_setup_answered")
                    call.trace("core_callback", lifecycle: lifecycle, started: started,
                               failure: bytes == nil ? .coreEmptyReply : nil, persist: true)
                }
            }
        }
        return CoreIPCRequest.encode(["reloadAccepted": operation])
    }

    private static func snapshotReload(_ request: [String: Any], at snapshot: URL) throws -> String {
        guard var arguments = request["arguments"] as? [String: Any] else { throw CoreIPCFailure.invalidRequest }
        let source: URL
        if var base = arguments["base"] as? [String: Any], let path = base["path"] as? String {
            source = URL(fileURLWithPath: path)
            base["path"] = snapshot.path
            arguments["base"] = base
        } else {
            source = AppGroup.homeDirectory.appendingPathComponent("config.yaml.pending")
            arguments["ios-config-snapshot"] = snapshot.path
        }
        try FileManager.default.copyItem(at: source, to: snapshot)
        arguments["ios-live-reload"] = true
        var prepared = request
        prepared["arguments"] = arguments
        return String(decoding: try JSONSerialization.data(withJSONObject: prepared), as: UTF8.self)
    }

    private func observeMemoryPressure() {
        let lifecycle = self.lifecycle
        let source = DispatchSource.makeMemoryPressureSource(
            eventMask: [.warning, .critical], queue: .global())
        source.setEventHandler {
            let buffer = EventBuffer.shared.usage
            tunnelLog.warning("memory pressure, event buffer: bytes=\(buffer.bytes) batches=\(buffer.batches) dropped=\(buffer.dropped)")
            lifecycle?.record("memory_pressure headroom_bytes=\(os_proc_available_memory())")
            ClashCore.recordMemoryEvent("memory_pressure")
        }
        source.activate()
        memoryPressureSource = source
    }

    fileprivate static func ipv4Routes(_ cidrs: [String]) -> [NEIPv4Route] {
        routes(cidrs, ipv6: false).map {
            NEIPv4Route(destinationAddress: $0.address, subnetMask: subnetMask(prefix: $0.prefix))
        }
    }

    fileprivate static func ipv6Routes(_ cidrs: [String]) -> [NEIPv6Route] {
        routes(cidrs, ipv6: true).map {
            NEIPv6Route(destinationAddress: $0.address, networkPrefixLength: NSNumber(value: $0.prefix))
        }
    }

    private static func routes(_ cidrs: [String], ipv6: Bool) -> [(address: String, prefix: Int)] {
        cidrs.compactMap { cidr in
            let parts = cidr.split(separator: "/", omittingEmptySubsequences: false)
            guard parts.count == 2, parts[0].contains(":") == ipv6,
                  let prefix = Int(parts[1]), (0...(ipv6 ? 128 : 32)).contains(prefix)
            else { return nil }
            let address = String(parts[0])
            return AppGroup.validIPAddress(address) ? (address, prefix) : nil
        }
    }

    private func waitForPhysicalNetwork(lifecycle: TunnelLifecycle) async throws {
        let monitor = NWPathMonitor()
        pathMonitor?.cancel()
        pathMonitor = monitor
        let paths = AsyncStream<Bool> { continuation in
            monitor.pathUpdateHandler = { [weak self] path in
                let physical: String
                if path.usesInterfaceType(.wifi) {
                    physical = "wifi"
                } else if path.usesInterfaceType(.cellular) {
                    physical = "cellular"
                } else if path.usesInterfaceType(.wiredEthernet) {
                    physical = "wired"
                } else {
                    physical = "none"
                }
                lifecycle.record("path satisfied=\(path.status == .satisfied) interface=\(physical)")
                if path.status == .satisfied, let interface = Self.preferredPhysicalInterface(path) {
                    self?.updatePhysicalInterface(interface, lifecycle: lifecycle)
                }
                if path.status == .satisfied && physical != "none" {
                    continuation.yield(true)
                    continuation.finish()
                }
            }
        }
        monitor.start(queue: DispatchQueue(label: "toworld.tunnel.start-path"))
        let ready = try await withThrowingTaskGroup(of: Bool.self) { tasks in
            tasks.addTask {
                for await ready in paths { return ready }
                return false
            }
            tasks.addTask {
                try await Task.sleep(nanoseconds: 5_000_000_000)
                return false
            }
            defer { tasks.cancelAll() }
            return try await tasks.next() ?? false
        }
        try Task.checkCancellation()
        guard ready else {
            throw NSError(domain: NSURLErrorDomain, code: NSURLErrorNotConnectedToInternet)
        }
    }

    private static func preferredPhysicalInterface(_ path: Network.NWPath) -> String? {
        let interfaces = path.availableInterfaces.filter { !$0.name.hasPrefix("utun") }
        let types: [Network.NWInterface.InterfaceType] = [.wifi, .cellular, .wiredEthernet]
        for type in types where path.usesInterfaceType(type) {
            if let interface = interfaces.first(where: { $0.type == type }) {
                return interface.name
            }
        }
        return interfaces.first(where: { types.contains($0.type) })?.name
    }

    private func storePhysicalInterface(_ name: String?) {
        physicalInterfaceLock.lock()
        physicalInterfaceName = name
        if name == nil {
            appliedSystemDNS = ""
        }
        physicalInterfaceLock.unlock()
    }

    private func storedPhysicalInterface() -> String? {
        physicalInterfaceLock.lock()
        defer { physicalInterfaceLock.unlock() }
        return physicalInterfaceName
    }

    private func updatePhysicalInterface(_ name: String, lifecycle: TunnelLifecycle?) {
        physicalInterfaceLock.lock()
        let changed = physicalInterfaceName != name
        physicalInterfaceName = name
        physicalInterfaceLock.unlock()
        if changed {
            lifecycle?.record("physical_interface name=\(name)")
        }
        guard concord_ios_ready() else { return }
        let result = name.withCString { concord_ios_set_interface($0) }
        if result != 0 {
            logConcord("physical interface rejected name=\(name)")
        } else if changed {
            logConcord("physical interface=\(name)")
        }
        if result == 0 {
            _ = refreshSystemDNS(log: changed)
        }
    }

    private static func physicalSystemDNS() -> String? {
        var buffer = [CChar](repeating: 0, count: 512)
        guard concord_system_dns(&buffer, buffer.count) > 0 else { return nil }
        let servers = String(cString: buffer)
            .split(separator: ",")
            .map(String.init)
            .filter { $0 != Self.dns && $0 != Self.dns6 }
        return servers.isEmpty ? nil : servers.joined(separator: ",")
    }

    @discardableResult
    private func refreshSystemDNS(log: Bool) -> Bool {
        guard let servers = Self.physicalSystemDNS() else { return false }
        physicalInterfaceLock.lock()
        let unchanged = appliedSystemDNS == servers
        if !unchanged {
            appliedSystemDNS = servers
        }
        physicalInterfaceLock.unlock()
        if unchanged { return true }
        let result = servers.withCString { concord_ios_set_dns_servers($0) }
        guard result == 0 else {
            physicalInterfaceLock.lock()
            if appliedSystemDNS == servers {
                appliedSystemDNS = ""
            }
            physicalInterfaceLock.unlock()
            logConcord("system DNS rejected")
            return false
        }
        if log {
            logConcord("system DNS servers=\(servers.split(separator: ",").count)")
        }
        return true
    }

    private static func subnetMask(prefix: Int) -> String {
        let mask: UInt32 = prefix == 0 ? 0 : ~UInt32(0) << (32 - prefix)
        return [24, 16, 8, 0].map { String((mask >> $0) & 0xff) }
            .joined(separator: ".")
    }

    /// The utun fd behind packetFlow. Primary path reads the private
    /// `socket.fileDescriptor` key; fallback scans fds for a utun socket.
    private var tunnelFileDescriptor: Int32? {
        if let fd = packetFlow.value(forKeyPath: "socket.fileDescriptor")
            as? Int32
        {
            return fd
        }
        var buf = [CChar](repeating: 0, count: Int(IFNAMSIZ))
        for fd: Int32 in 0...1024 {
            var len = socklen_t(buf.count)
            if getsockopt(fd, 2 /* SYSPROTO_CONTROL */, 2 /* UTUN_OPT_IFNAME */, &buf, &len) == 0,
               String(cString: buf).hasPrefix("utun")
            {
                return fd
            }
        }
        return nil
    }
}
