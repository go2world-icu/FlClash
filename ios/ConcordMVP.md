# Concord iOS MVP

This branch adds a device-only Concord experiment beside the existing Go core. The default PacketTunnel
path remains unchanged.

## Enable

1. Prepare a profile in the app so `config.yaml` is present in the shared App Group home directory
   `ToWorld/`. The app keeps `tun.enable: false` on iOS; PacketTunnel owns the utun interface.
2. In Xcode, add `CONCORD_IOS_EXPERIMENT=1` to the environment of the Runner scheme.
3. Start the VPN from the Runner build. When the tunnel starts, `ServiceChannel` copies that environment
   value into the App Group. Start again without `CONCORD_IOS_EXPERIMENT=1` to return to the Go core.

PacketTunnel starts the Concord host with `core.hello` → `core.init` → `config.apply` → `engine.start`,
selects the physical interface reported by `NWPathMonitor`, reads the current physical resolvers with
`res_getservers` before applying the TUN's own DNS address, applies `NEPacketTunnelNetworkSettings`
(`172.19.0.1/30`, MTU 1500, DNS `172.19.0.2`), hands a duplicate of the utun descriptor to
`concord_adopt_fd`, and starts `tun.start` with `source.kind = inherited`.

Stopping closes the FFI session and calls `concord_ios_shutdown`, which runs `Control::shutdown` so
the inherited TUN, DNS listener, listeners, connections, and background tasks are released.

## Diagnostics

The extension redirects stdout/stderr to `ToWorld/ne_stderr.log`. The experiment logs stage markers with
the `[Concord]` prefix and emits Concord INFO logs to the same file. A healthy start includes:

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

A stop should log `[Concord] bridge closed` followed by `[Concord] shutdown=ok`. TCP and UDP decisions
appear as `[TCP]` and `[UDP]` lines with `using DIRECT` (or the selected proxy outbound).
With `CONCORD_IOS_SELFTEST=1`, Runner also writes `[ConcordSelfTest] BEGIN`, `UDP_DNS_OK`, and
`HTTP_OK` after the tunnel reports connected.

## Checks

The `concord-ios` host test builds a synthetic utun pair and drives the same FFI, Engine, and TUN path:

```sh
cargo +1.100.0 test -p concord-ios --locked
```

It covers TCP and UDP round trips over the inherited device, DNS hijacking and answer delivery, physical
interface selection for outbound sockets, rejection of a cleared interface, DNS port and utun descriptor
cleanup on shutdown, and re-initialization after shutdown.

The device library and PacketTunnel can be checked without signing:

```sh
bash concord/tools/ios/build.sh
xcodebuild -project ios/Runner.xcodeproj -target PacketTunnel -configuration Debug \
  -sdk iphoneos SYMROOT=/private/tmp/flclash-derived/Build/Products \
  OBJROOT=/private/tmp/flclash-derived/Build/Intermediates \
  CODE_SIGNING_ALLOWED=NO ONLY_ACTIVE_ARCH=YES ARCHS=arm64 build
```

For an on-device pass, start the tunnel with the Runner scheme, open a fresh HTTPS endpoint, resolve a
non-cached domain, and stop the tunnel in a Profile build (`flutter build ios --profile --no-codesign`).
Confirm the stage markers and TCP/UDP decisions in `ne_stderr.log`, then confirm the same port is no
longer reachable after `[Concord] shutdown=ok`.

For an unattended test pass, `CONCORD_IOS_START=1` makes the Runner start the tunnel and
`CONCORD_IOS_STOP_AFTER=<seconds>` stops the same session after a delay.
`CONCORD_IOS_STOP=1` stops a tunnel from its service manager callback. These are test hooks only.
The member-panel startup path intentionally forces `autoRun` off on iOS.

## Limits

- The extension keeps its local `ping`, `getCoreState`, `getEvents`, and `setXboardDirectAddresses`
  methods. Other legacy core RPCs answer `coreUnavailable` while the experiment is active, so the
  dashboard's node/event/reload interface is not wired to Concord yet.
- `config.apply` loads the shared `config.yaml`; setup `selected-map`, `options`, and `base` overlays are
  not translated yet. A profile written as a standalone `config.yaml` is required.
- The XCFramework currently has the arm64 device slice only. Simulator builds are outside this MVP.
- Tailscale is omitted on iOS; platform process lookup and network interface updates are intentionally
  minimal. Suspend/wake and the memory watchdog are not wired yet.
