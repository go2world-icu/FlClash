import Darwin
import Foundation

/// Constants shared between the Runner app and the PacketTunnel extension.
/// This file is compiled into both targets.
enum AppGroup {
    static let homeDirectoryName = "ToWorld"
    static let xboardDirectAddressesKey = "xboardDirectAddresses"
    static let maxXboardDirectAddresses = 64
    static let vpnRunRequestedKey = "vpnRunRequested"
    static let vpnRunIDKey = "vpnRunID"
    static let concordIosExperimentKey = "concordIosExperiment"

    static func validIPAddress(_ address: String) -> Bool {
        var v4 = in_addr()
        var v6 = in6_addr()
        return address.withCString {
            inet_pton(AF_INET, $0, &v4) == 1 ||
                inet_pton(AF_INET6, $0, &v6) == 1
        }
    }

    /// App Group identifier, derived from the main app's bundle id following
    /// the `group.<bundle id>` convention. This file is compiled into both the
    /// Runner app and the PacketTunnel extension, so the extension's
    /// `.PacketTunnel` suffix is stripped before deriving the group.
    static let identifier: String = {
        let bundleId = Bundle.main.bundleIdentifier ?? ""
        let suffix = ".PacketTunnel"
        let mainBundleId = bundleId.hasSuffix(suffix)
            ? String(bundleId.dropLast(suffix.count))
            : bundleId
        return "group." + mainBundleId
    }()

    static var containerURL: URL {
        FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: identifier
        )!
    }

    /// The core home directory (config.yaml, geodata, profiles) — the iOS
    /// counterpart of `appPath.homeDirPath` on other platforms.
    ///
    /// Must match `appName` in lib/common/constant.dart (the Dart side joins
    /// the container path with `appName`). Keep these in sync when renaming.
    static var homeDirectory: URL {
        containerURL.appendingPathComponent(homeDirectoryName, isDirectory: true)
    }

    /// SharedState JSON persisted by the app's `syncState`/`saveState`
    /// channel calls; read by the NE at `startTunnel` for headless boot.
    ///
    /// Must match `appPath.sharedFilePath` in lib/common/path.dart (the Dart
    /// side deletes this file on logout).
    static var sharedStateURL: URL {
        homeDirectory.appendingPathComponent("shared.json")
    }

    /// Whether apps may bypass the VPN. iOS expresses the inverse as
    /// `includeAllNetworks` on the tunnel protocol.
    static func vpnAllowBypass() -> Bool {
        guard
            let data = try? Data(contentsOf: sharedStateURL),
            let root = try? JSONSerialization.jsonObject(with: data)
                as? [String: Any],
            let vpn = root["vpnOptions"] as? [String: Any],
            let allowBypass = vpn["allowBypass"] as? Bool
        else {
            return true
        }
        return allowBypass
    }
}

struct TunnelLifecycle {
    private static let lock = NSLock()

    let scope: String
    let request: String?
    var session: String? = nil

    func record(_ event: String) {
        guard let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: AppGroup.identifier)
        else { return }
        let request = request.flatMap(UUID.init(uuidString:))?.uuidString ?? "-"
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let line = "\(timestamp) pid=\(getpid()) request=\(request) session=\(session ?? "-") \(event)\n"
        let directory = container.appendingPathComponent(AppGroup.homeDirectoryName)
        let file = directory.appendingPathComponent("\(scope)_lifecycle.log").path
        Self.lock.lock()
        defer { Self.lock.unlock() }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var info = stat()
        if stat(file, &info) == 0 && info.st_size >= 64 * 1024 {
            rename(file, file + ".previous")
        }
        let fd = open(file, O_WRONLY | O_APPEND | O_CREAT, S_IRUSR | S_IWUSR)
        guard fd >= 0 else { return }
        defer { close(fd) }
        line.utf8CString.withUnsafeBufferPointer { buffer in
            _ = write(fd, buffer.baseAddress, buffer.count - 1)
        }
    }
}
