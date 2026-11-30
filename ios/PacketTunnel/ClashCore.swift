import Foundation

/// Swift facade over the Core, which `gomobile bind` turns into the
/// `Mobile.xcframework` both targets link.
///
/// It used to call a hand-built c-archive through C function pointers set at
/// startup; gomobile replaces those with the `MobileResultHandlerProtocol` interface and
/// a generated function per export, so there is no initialize step any more.
enum ClashCore {
    struct TunnelRoutes: Decodable {
        let included: [String]?
        let excluded: [String]?
    }

    static func tunnelRoutes(
        included: [String], excluded: [String], local4: String, local6: String
    ) throws -> TunnelRoutes {
        let request = try JSONEncoder().encode(["included": included, "excluded": excluded])
        let result = MobileTunnelRoutes(String(decoding: request, as: UTF8.self), local4, local6)
        return try JSONDecoder().decode(TunnelRoutes.self, from: Data(result.utf8))
    }

    /// One handler per outstanding call. gomobile hands the Core's `[]byte`
    /// over as `Data`; throwing is how a handler reports a failure back into Go.
    ///
    /// gobind emits an abstract class *and* a protocol of the same name for a
    /// Go interface, so Swift renames the protocol to `<name>Protocol` and it
    /// is the one to conform to.
    final class ResultHandler: NSObject, MobileResultHandlerProtocol {
        private let completion: (Data?) -> Void

        init(_ completion: @escaping (Data?) -> Void) {
            self.completion = completion
        }

        func onResult(_ data: Data?) throws {
            completion(data)
        }
    }

    static func invoke(action json: String, completion: @escaping (Data?) -> Void) {
        MobileInvokeMethod(json, ResultHandler(completion))
    }

    static func quickSetup(initParams: String, setupParams: String, completion: @escaping (Data?) -> Void) {
        MobileQuickSetup(initParams, setupParams, ResultHandler(completion))
    }

    static func setEventListener(_ sink: ((String) -> Void)?) {
        MobileSetEventListener(sink.map { sink in
            ResultHandler { data in
                if let data, let event = String(data: data, encoding: .utf8) { sink(event) }
            }
        })
    }

    /// `options` carries the Core's TUN settings (`mtu`,
    /// `congestion-controller`); the Core rejects a descriptor it cannot
    /// unmarshal.
    @discardableResult
    static func startTun(
        fd: Int32, stack: String, address: String, dns: String, options: String
    ) -> Bool {
        // No protect/resolve handler: the packet tunnel provider owns the
        // routes, and iOS attributes no per-app traffic to hand back.
        MobileStartTun(fd, nil, stack, address, dns, options)
    }

    static func stopTun() {
        MobileStopTun()
    }

    static func suspend(_ suspended: Bool) {
        MobileSuspend(suspended)
    }

    static func forceGC() {
        MobileForceGC()
    }

    static func startMemoryDiagnostics(homeDirectory: URL) {
        #if TUNNEL_MEMORY_DIAGNOSTICS
        MobileStartTunnelMemoryDiagnostics(homeDirectory.path)
        #else
        MobileStartTunnelMemoryDiagnostics("")
        #endif
    }

    static func recordMemoryEvent(_ event: String) {
        MobileRecordTunnelMemoryEvent(event)
    }

    static func stopMemoryDiagnostics(_ event: String) {
        MobileStopTunnelMemoryDiagnostics(event)
    }
}
