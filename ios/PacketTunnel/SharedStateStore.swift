import Foundation

/// Typed view of the VpnOptions subset the tunnel needs. Field names mirror
/// the Dart `VpnOptions` freezed model (`lib/models/core.dart`).
struct VpnOptions: Decodable {
    private static let defaultStack = "gvisor"
    var enable: Bool = true
    var port: Int = 7890
    var ipv6: Bool = false
    var dnsHijacking: Bool = true
    var allowBypass: Bool = true
    var systemProxy: Bool = true
    var bypassDomain: [String] = []
    var proxyMatchDomains: [String] = []
    var stack: String = defaultStack
    var routeAddress: [String] = []
    var routeExcludeAddress: [String] = []
    var mtu: Int = 9000
    var congestionController: String?

    var effectiveMTU: Int { min(max(mtu > 0 ? mtu : 8000, 1280), 8000) }

    /// The Core's TUN options, spelled the way `core/tun` unmarshals them; the
    /// Core rejects a descriptor whose options it cannot read. Mirrors
    /// `VpnOptions.tunOptions` on Android, clamping included.
    var tunOptions: String {
        var options: [String: Any] = [
            "mtu": effectiveMTU
        ]
        if stack == "mips", let congestionController {
            options["congestion-controller"] = congestionController
        }
        let data =
            (try? JSONSerialization.data(withJSONObject: options)) ?? Data()
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    enum CodingKeys: String, CodingKey {
        case enable, port, ipv6, dnsHijacking, allowBypass, systemProxy,
             bypassDomain, proxyMatchDomains, stack, routeAddress,
             routeExcludeAddress, mtu, congestionController
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enable = try c.decodeIfPresent(Bool.self, forKey: .enable) ?? true
        port = try c.decodeIfPresent(Int.self, forKey: .port) ?? 7890
        ipv6 = try c.decodeIfPresent(Bool.self, forKey: .ipv6) ?? false
        dnsHijacking =
            try c.decodeIfPresent(Bool.self, forKey: .dnsHijacking) ?? true
        allowBypass =
            try c.decodeIfPresent(Bool.self, forKey: .allowBypass) ?? true
        systemProxy =
            try c.decodeIfPresent(Bool.self, forKey: .systemProxy) ?? true
        bypassDomain =
            try c.decodeIfPresent([String].self, forKey: .bypassDomain) ?? []
        proxyMatchDomains =
            try c.decodeIfPresent([String].self, forKey: .proxyMatchDomains) ?? []
        if let stack = try? c.decode(String.self, forKey: .stack), stack.lowercased() == "mips" {
            self.stack = "mips"
        }
        routeAddress =
            try c.decodeIfPresent([String].self, forKey: .routeAddress) ?? []
        routeExcludeAddress =
            try c.decodeIfPresent([String].self, forKey: .routeExcludeAddress) ?? []
        mtu = try c.decodeIfPresent(Int.self, forKey: .mtu) ?? 9000
        congestionController = try c.decodeIfPresent(
            String.self, forKey: .congestionController)
    }
}

/// Loads the SharedState JSON persisted by the app (`syncState`/`saveState`).
///
/// `setupParams` is kept as a raw JSON string so the exact wire format the
/// Dart side produced (`selected-map`, `test-url` keys) reaches the Go core
/// unchanged via `quickSetup`.
struct SharedStateStore {
    let vpnOptions: VpnOptions
    let setupParamsJSON: String

    static func load() -> SharedStateStore {
        var options = VpnOptions()
        var setupParams = "{}"
        guard
            let data = try? Data(contentsOf: AppGroup.sharedStateURL),
            let root = try? JSONSerialization.jsonObject(with: data)
                as? [String: Any]
        else {
            return SharedStateStore(
                vpnOptions: options, setupParamsJSON: setupParams)
        }
        if let vpnDict = root["vpnOptions"] as? [String: Any],
           let vpnData = try? JSONSerialization.data(withJSONObject: vpnDict),
           let decoded = try? JSONDecoder().decode(
               VpnOptions.self, from: vpnData)
        {
            options = decoded
        }
        if let setupDict = root["setupParams"] as? [String: Any],
           let setupData = try? JSONSerialization.data(
               withJSONObject: setupDict),
           let json = String(data: setupData, encoding: .utf8)
        {
            setupParams = json
        }
        return SharedStateStore(
            vpnOptions: options, setupParamsJSON: setupParams)
    }
}
