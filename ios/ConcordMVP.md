# Concord iOS

The PacketTunnel starts Concord with the app's active profile in the shared App Group. The same
build produces device and Simulator slices.

## Enable

1. Prepare a profile in the app so `config.yaml` is present in the shared App Group home directory
   `ToWorld/`. The app keeps `tun.enable: false` on iOS; PacketTunnel owns the utun interface.
2. Start the VPN from the Runner build. The extension reads the selected profile's `selection`,
   `options`, `host`, and `vpnOptions` from `shared.json` and passes them to Concord.

iOS uses the same Tailscale settings and runtime profile path as Android and desktop. The Tailscale
node library (`libconcord_tsnet.a`) is built for every iOS slice and linked into `ConcordIOS`, so the
PacketTunnel does not depend on `dlopen` or a separately staged dynamic library.

## Runtime

PacketTunnel starts the Concord host with `core.hello` → `core.init` → `config.apply` →
`engine.start`, selects the physical interface reported by `NWPathMonitor`, reads the current
physical resolvers with `res_getservers`, and applies `NEPacketTunnelNetworkSettings` derived from
`VpnOptions`:

- `mtu` is used on both the network settings and `tun.start`, clamped to `1280...65535`; an unset
  value falls back to `9000`.
- `routes` becomes IPv4 and, when `ipv6` is enabled, IPv6 included routes. An explicitly empty list
  installs only the tunnel's own /30 (and /126 with IPv6) resolver route; a missing or malformed
  list falls back to the family's default route, matching the Android VPN service. The internal
  route is always kept, so bypassing private ranges cannot make the tunnel DNS unreachable. MITM
  module routes and private-route exclusions are merged in Dart before the options are written to
  `shared.json`.
- `ipv6` adds the IPv6 interface address, route family, DNS address, and `tun.start` address.
- `dnsHijacking` enables the Concord DNS hijack matcher for every destination; otherwise only the
  tunnel's DNS addresses are used. The tunnel DNS settings always point at Concord's local resolver.
- `congestionController` is passed to `tun.start` when non-empty.
- `allowBypass` is persisted as the inverse of `NETunnelProviderProtocol.includeAllNetworks` before
  the tunnel starts or its preferences are saved.

The extension applies the settings, hands a duplicate of the utun descriptor to
`concord_ios_adopt_fd`, and starts `tun.start` with `source.kind = inherited`. NetworkExtension has
no public utun descriptor API, so `tunnelFileDescriptor` reads the private
`packetFlow.socket.fileDescriptor` first and falls back to scanning `getdtablesize()` (capped at
4096) for a descriptor that passes `getsockopt(SYSPROTO_CONTROL, UTUN_OPT_IFNAME)` and reports a
`utun` name.

When Tailscale is enabled, the node runs behind the same Concord engine and reports its state,
login, peers, routes, and exit-node controls through the existing `mesh.*` RPCs. The
`NWPathMonitor` physical interface is forwarded to the Go node with
`concord_ios_set_interface` / `cts_set_default_interface`, and the Go network monitor uses the
portable polling implementation on iOS instead of opening an `AF_ROUTE` raw socket.

`sleep` cancels the path monitor and clears the physical interface through
`concord_ios_set_interface("")`, which tells Concord that the network changed. `wake` restarts the
monitor and restores the physical interface and system DNS. A `DispatchSourceMemoryPressure` maps
normal to pressure level 0, warning to level 2, and critical to level 3; warning and critical also
call `core.releaseMemory`, mirroring Android's trim-memory handling.

Stopping closes the FFI session and calls `concord_ios_shutdown`, which runs `Control::shutdown` so
the inherited TUN, DNS listener, listeners, connections, and background tasks are released.

## Events

`getEvents` is a long poll. Runner sends `waitMs: 10000` on the `com.follow.clash/core` channel;
PacketTunnel waits up to the requested interval (capped at 15 seconds) and wakes immediately when a
Core event arrives in `EventBuffer`. A batch is acknowledged by the next request's sequence number,
so a lost reply can be read again. `CoreIPC` allows a 20 second deadline for the call, and the Dart
channel no longer polls on a 150 ms timer.

## Diagnostics

The extension redirects stdout/stderr to `ToWorld/ne_stderr.log`. It logs stage markers with the
`[Concord]` prefix and emits Concord INFO logs to the same file. A healthy start includes:

```text
[Concord] session opened
[Concord] physical interface=en0
[Concord] hello protocol=1 implementation=concord
[Concord] core initialized
[Concord] config applied warnings=0
[Concord] engine started
[Concord] network settings applied
[Concord] tunnel ready descriptor=... handle=...
```

A stop should log `[Concord] bridge closed` followed by `[Concord] shutdown=ok`. TCP and UDP
decisions appear as `[TCP]` and `[UDP]` lines with `using DIRECT` (or the selected proxy outbound).
With `CONCORD_IOS_SELFTEST=1`, Runner also writes `[ConcordSelfTest] BEGIN`, `UDP_DNS_OK`, and
`HTTP_OK` after the tunnel reports connected.

## Checks

The `concord-ios-host` host test builds a synthetic utun pair and drives the same FFI, Engine, and TUN
path:

```sh
cargo +1.100.0 test -p concord-ios-host --locked
```

It covers TCP and UDP round trips over the inherited device, DNS hijacking and answer delivery,
physical interface selection for outbound sockets, rejection of a cleared interface, DNS port and
utun descriptor cleanup on shutdown, and re-initialization after shutdown.

The XCFramework contains the arm64 device slice plus arm64 and x86_64 Simulator slices:

```sh
bash concord/tools/ios/build.sh
plutil -p libclash/ios/ConcordIOS.xcframework/Info.plist
xcodebuild -project ios/Runner.xcodeproj -target PacketTunnel -configuration Debug \
  -sdk iphoneos SYMROOT=/private/tmp/flclash-derived/Build/Products \
  OBJROOT=/private/tmp/flclash-derived/Build/Intermediates \
  CODE_SIGNING_ALLOWED=NO ONLY_ACTIVE_ARCH=YES ARCHS=arm64 build
```

`ios/RunnerTests/RunnerTests.swift` decodes the `VpnOptions` wire format and exercises the event
buffer's long-poll wake-up, timeout, cancellation, and acknowledgement behavior on a Simulator
destination:

```sh
xcodebuild test -workspace ios/Runner.xcworkspace -scheme Runner \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

For an on-device pass, start the tunnel with the Runner scheme, open a fresh HTTPS endpoint, resolve
a non-cached domain, and stop the tunnel in a Profile build
(`flutter build ios --profile --no-codesign`). Confirm the stage markers and TCP/UDP decisions in
`ne_stderr.log`, then confirm the same port is no longer reachable after `[Concord] shutdown=ok`.

For an unattended test pass, `CONCORD_IOS_START=1` makes the Runner start the tunnel and
`CONCORD_IOS_STOP_AFTER=<seconds>` stops the same session after a delay.
`CONCORD_IOS_STOP=1` stops a tunnel from its service manager callback. These are test hooks only.
The member-panel startup path intentionally forces `autoRun` off on iOS.

## Limits

- The extension keeps its local `ping`, `getCoreState`, `getEvents`, and
  `setXboardDirectAddresses` methods. JSON-RPC calls and event batches use the Concord session
  through the iOS service bridge.
- `config.apply` loads the shared `config.yaml` when no base profile is selected. A base profile is
  passed as `profile` with its `overlay`, as in the host's Concord API.
- Tailscale is statically linked into `ConcordIOS` on iOS. Its Go runtime and tailnet node start
  with the PacketTunnel and are stopped by `concord_ios_shutdown`; no manual Go heap cleanup is
  required from Swift.
- iOS does not implement Android's per-app access control or system HTTP proxy; `allowBypass` only
  maps to `includeAllNetworks`, which cannot exclude selected apps.
- The utun descriptor lookup still depends on NetworkExtension's private socket key or a validated
  descriptor scan; a future public API should replace it.
