import CryptoKit
import Network
import NetworkExtension
import os.log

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

    private let settingsWriter = TunnelSettingsWriter()
    private var lifecycle: TunnelLifecycle?
    private var pathMonitor: NWPathMonitor?
    private let physicalInterfaceLock = NSLock()
    private var physicalInterfaceName: String?
    private var appliedSystemDNS = ""
    private var activeStack: String?
    private var startupConfig: (digest: String, setupParams: [String: Any])?
    private var concordBridge: ConcordBridge?
    private var memoryPressureSource: DispatchSourceMemoryPressure?

    override func startTunnel(options: [String: NSObject]?) async throws {
        startupConfig = nil
        activeStack = nil
        Self.coreBooted = false
        Self.coreBootError = ""
        Self.tunStarted = false
        storePhysicalInterface(nil)
        let generation = await settingsWriter.begin()
        let request = options?[AppGroup.vpnRunIDKey] as? String ??
            UserDefaults(suiteName: AppGroup.identifier)?.string(forKey: AppGroup.vpnRunIDKey)
        let lifecycle = TunnelLifecycle(scope: "tunnel", request: request, session: UUID().uuidString)
        self.lifecycle = lifecycle
        lifecycle.record("start source=\(options?[AppGroup.vpnRunIDKey] == nil ? "system" : "runner")")
        do {
            try await startTunnelInner(generation: generation, lifecycle: lifecycle)
        } catch {
            pathMonitor?.cancel()
            pathMonitor = nil
            stopMemoryPressureMonitor()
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
            Self.coreBootError = String(describing: error)
            tunnelLog.error("startTunnel FAILED: \(String(describing: error), privacy: .public)")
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
        try await startConcordTunnel(generation: generation, lifecycle: lifecycle)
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
        let options = state.vpnOptions
        let setupParams = (try? JSONSerialization.jsonObject(
            with: Data(state.setupParamsJSON.utf8))) as? [String: Any]
        let configPath = AppGroup.homeDirectory.appendingPathComponent("config.yaml").path
        let configDigest = setupParams?["base"] == nil && setupParams?["options"] != nil
            ? Self.configDigest(at: configPath) : nil
        let bridge = ConcordBridge()
        concordBridge = bridge
        try bridge.open()
        startMemoryPressureMonitor()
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
        logConcord(
            "config path=\(configPath) exists=\(FileManager.default.fileExists(atPath: configPath))"
        )
        var apply: [String: Any] = [
            "selection": setupParams?["selection"] as? [String: String] ?? [:],
            "options": setupParams?["options"] as? [String: Any] ?? [:],
        ]
        if let host = setupParams?["host"] as? [String: Any] { apply["host"] = host }
        if let base = setupParams?["base"] as? [String: Any],
           let path = base["path"] as? String {
            apply["profile"] = ["path": path]
            apply["overlay"] = base["overlay"] as? [String: Any] ?? [:]
        }
        let applied = try await bridge.request("config.apply", params: apply, timeout: 30)
        let warnings = applied["warnings"] as? [Any]
        logConcord("config applied warnings=\(warnings?.count ?? 0)")
        _ = try await bridge.request("engine.start")
        Self.coreBooted = true
        logConcord("engine started")

        let settings = Self.networkSettings(for: options)
        let directAddresses =
            (UserDefaults(suiteName: AppGroup.identifier)?.stringArray(
                forKey: AppGroup.xboardDirectAddressesKey) ?? [])
            .filter(AppGroup.validIPAddress)
        try await settingsWriter.apply(base: settings, addresses: directAddresses,
                                       generation: generation,
                                       using: setTunnelNetworkSettings)
        logConcord("network settings applied")
        guard let descriptor = tunnelFileDescriptor else {
            throw ConcordBridgeError.response("Unable to locate utun fd")
        }
        let owned = dup(descriptor)
        guard owned >= 0 else { throw ConcordBridgeError.response("Unable to duplicate utun fd") }
        let handle = bridge.adopt(owned)
        guard handle != 0 else { throw ConcordBridgeError.response("Core rejected utun fd") }
        var tunParams: [String: Any] = [
            "source": ["kind": "inherited", "handle": handle],
            "mtu": options.effectiveMTU,
            "address": options.ipv6
                ? [Self.addressPrefix, Self.address6Prefix]
                : [Self.addressPrefix],
            "dns": options.dnsHijacking
                ? [Self.netAny]
                : (options.ipv6 ? [Self.dns, Self.dns6] : [Self.dns]),
        ]
        if let congestion = options.congestionController, !congestion.isEmpty {
            tunParams["congestionController"] = congestion
        }
        _ = try await bridge.request("tun.start", params: tunParams)
        Self.tunStarted = true
        activeStack = "concord"
        if let configDigest, let setupParams,
           configDigest == Self.configDigest(at: configPath) {
            startupConfig = (configDigest, setupParams)
        }
        lifecycle.record("ready stack=concord")
        logConcord("tunnel ready descriptor=\(descriptor) handle=\(handle)")
    }

    private static func networkSettings(for options: VpnOptions) -> NEPacketTunnelNetworkSettings {
        let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: "127.0.0.1")
        settings.mtu = NSNumber(value: options.effectiveMTU)

        let ipv4 = NEIPv4Settings(addresses: [address], subnetMasks: ["255.255.255.252"])
        ipv4.includedRoutes = ipv4Routes(
            options.resolvedRouteStrings(ipv6: false))
        settings.ipv4Settings = ipv4

        if options.ipv6 {
            let ipv6 = NEIPv6Settings(
                addresses: [address6],
                networkPrefixLengths: [NSNumber(value: 126)])
            ipv6.includedRoutes = ipv6Routes(
                options.resolvedRouteStrings(ipv6: true))
            settings.ipv6Settings = ipv6
        }

        let dns = NEDNSSettings(servers: options.ipv6 ? [Self.dns, Self.dns6] : [Self.dns])
        dns.matchDomains = [""]
        dns.matchDomainsNoSearch = true
        settings.dnsSettings = dns
        return settings
    }

    private func startMemoryPressureMonitor() {
        stopMemoryPressureMonitor()
        let source = DispatchSource.makeMemoryPressureSource(
            eventMask: [.normal, .warning, .critical],
            queue: DispatchQueue(label: "toworld.tunnel.memory-pressure"))
        source.setEventHandler { [weak self, weak source] in
            guard let self, let bridge = self.concordBridge, let source else { return }
            let event = source.data
            let level: Int
            if event.contains(.critical) {
                level = 3
            } else if event.contains(.warning) {
                level = 2
            } else {
                level = 0
            }
            self.lifecycle?.record("memory_pressure level=\(level)")
            Task {
                _ = try? await bridge.request("core.setPressure", params: ["level": level])
                if level > 0 {
                    _ = try? await bridge.request("core.releaseMemory")
                }
            }
        }
        memoryPressureSource = source
        source.resume()
    }

    private func stopMemoryPressureMonitor() {
        memoryPressureSource?.cancel()
        memoryPressureSource = nil
    }

    override func sleep(completionHandler: @escaping () -> Void) {
        lifecycle?.record("sleep")
        pathMonitor?.cancel()
        pathMonitor = nil
        if concordBridge != nil {
            let result = "".withCString { concord_ios_set_interface($0) }
            lifecycle?.record("sleep_interface_cleared=\(result == 0)")
        }
        completionHandler()
    }

    override func wake() {
        lifecycle?.record("wake")
        let monitor = NWPathMonitor()
        pathMonitor?.cancel()
        pathMonitor = monitor
        monitor.pathUpdateHandler = { [weak self] path in
            guard path.status == .satisfied,
                  let interface = Self.preferredPhysicalInterface(path) else { return }
            self?.updatePhysicalInterface(interface, lifecycle: self?.lifecycle)
        }
        monitor.start(queue: DispatchQueue(label: "toworld.tunnel.wake-path"))
        if let interface = storedPhysicalInterface() {
            updatePhysicalInterface(interface, lifecycle: lifecycle)
        }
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
        pathMonitor?.cancel()
        pathMonitor = nil
        stopMemoryPressureMonitor()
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
        _ = await settingsWriter.end()
        startupConfig = nil
        activeStack = nil
        Self.coreBooted = false
        Self.tunStarted = false
        lifecycle?.record("stop reason=\(reason.rawValue)")
        tunnelLog.notice("stopTunnel: \(String(describing: reason))")
        fputs("[Swift stopTunnel] \(String(describing: reason))\n", stderr)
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

        // Extension-local methods never reach the Concord session.
        switch method {
        case "getEvents":
            let buffer = EventBuffer.shared
            let stream = request["stream"] as? String
            let after = stream == nil || stream == buffer.streamID
                ? request["data"] as? Int ?? 0 : 0
            let waitMs = min(max(request["waitMs"] as? Int ?? 0, 0), 15_000)
            let (events, seq) = waitMs > 0
                ? await buffer.waitForEvents(
                    after: after, timeout: Double(waitMs) / 1_000)
                : buffer.drain(after: after)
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

        if let bridge = concordBridge {
            do {
                return try await bridge.forward(messageData)
            } catch {
                return CoreIPCRequest.encode(["jsonrpc": "2.0", "id": request["id"] ?? NSNull(),
                    "error": ["code": -32603, "message": String(describing: error)]])
            }
        }

        return call.error(.coreUnavailable)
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
        cidrs.compactMap { VpnRoute($0) }
            .filter { $0.ipv6 == ipv6 }
            .map { ($0.address, $0.prefix) }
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
    /// `socket.fileDescriptor` key; fallback scans open fds for a validated
    /// utun socket because NetworkExtension has no public descriptor API.
    private var tunnelFileDescriptor: Int32? {
        if let value = packetFlow.value(forKeyPath: "socket.fileDescriptor") {
            let candidate: Int32?
            if let number = value as? NSNumber {
                candidate = number.int32Value
            } else if let fd = value as? Int32 {
                candidate = fd
            } else {
                candidate = nil
            }
            if let candidate, Self.isUtunDescriptor(candidate) {
                return candidate
            }
        }
        let limit = min(max(Int(getdtablesize()), 3), 4096)
        for descriptor in 3..<limit {
            let fd = Int32(descriptor)
            if Self.isUtunDescriptor(fd) {
                return fd
            }
        }
        return nil
    }

    private static func isUtunDescriptor(_ fd: Int32) -> Bool {
        guard fd >= 0 else { return false }
        var name = [CChar](repeating: 0, count: Int(IFNAMSIZ))
        var length = socklen_t(name.count)
        return getsockopt(
            fd,
            2 /* SYSPROTO_CONTROL */,
            2 /* UTUN_OPT_IFNAME */,
            &name,
            &length) == 0 && String(cString: name).hasPrefix("utun")
    }
}
