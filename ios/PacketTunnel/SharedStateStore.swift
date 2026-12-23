import Foundation

enum VpnTunnelNetwork {
    static let ipv4Route = "172.19.0.0/30"
    static let ipv6Route = "fdfe:dcba:9876::/126"
}

/// Typed view of the VpnOptions subset the tunnel needs. Field names mirror
/// the Dart `VpnOptions` freezed model (`lib/models/core.dart`).
struct VpnOptions: Decodable {
    var ipv6: Bool = false
    var dnsHijacking: Bool = false
    var allowBypass: Bool = true
    var routeAddress: [String]?
    var mtu: Int = 9000
    var congestionController: String?

    var effectiveMTU: Int { min(max(mtu > 0 ? mtu : 9000, 1280), 65535) }

    enum CodingKeys: String, CodingKey {
        case ipv6, dnsHijacking, allowBypass, mtu, congestionController
        case routeAddress = "routes"
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ipv6 = try c.decodeIfPresent(Bool.self, forKey: .ipv6) ?? false
        dnsHijacking =
            try c.decodeIfPresent(Bool.self, forKey: .dnsHijacking) ?? false
        allowBypass =
            try c.decodeIfPresent(Bool.self, forKey: .allowBypass) ?? true
        routeAddress = try c.decodeIfPresent([String].self, forKey: .routeAddress)
        mtu = try c.decodeIfPresent(Int.self, forKey: .mtu) ?? 9000
        congestionController = try c.decodeIfPresent(
            String.self, forKey: .congestionController)
    }
}

struct VpnRoute: Equatable {
    let address: String
    let prefix: Int
    let ipv6: Bool

    init?(_ cidr: String) {
        let parts = cidr.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        let address = String(parts[0])
        let ipv6 = address.contains(":")
        guard let prefix = Int(parts[1]),
              (0...(ipv6 ? 128 : 32)).contains(prefix),
              AppGroup.validIPAddress(address) else { return nil }
        self.address = address
        self.prefix = prefix
        self.ipv6 = ipv6
    }
}

extension VpnOptions {
    func resolvedRouteStrings(ipv6: Bool) -> [String] {
        let fallback = [ipv6 ? "::/0" : "0.0.0.0/0"]
        let resolved: [String]
        if let routeAddress, routeAddress.allSatisfy({ VpnRoute($0) != nil }) {
            resolved = routeAddress.filter { VpnRoute($0)?.ipv6 == ipv6 }
        } else {
            resolved = fallback
        }
        let tunnelRoute = ipv6 ? VpnTunnelNetwork.ipv6Route : VpnTunnelNetwork.ipv4Route
        return resolved.contains(tunnelRoute) ? resolved : resolved + [tunnelRoute]
    }
}

/// Loads the SharedState JSON persisted by the app (`syncState`/`saveState`).
/// Keeps the raw setup params JSON so Concord receives the Dart wire format unchanged.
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
