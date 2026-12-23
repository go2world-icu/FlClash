# Merging upstream

This fork adds a panel module (`lib/xboard/`) and iOS support; upstream has neither. Both are wired into
upstream-owned files, so a merge resolved by "take theirs" silently drops the wiring. That has happened twice: the
desktop guard on `RustLib.init()` in `lib/main.dart`, and the explicit iOS Core build in the CI.

Measured on the 2026-10 merge: the fork touched 448 files, upstream touched 1196, and **77 were touched by both** —
that intersection is where every conflict comes from. `test/lint/fork_invariants_test.dart` guards the code
invariants, and `test/lint/toworld_icons_test.dart` guards the ToWorld icon outputs.

## Procedure

```bash
git merge sync/main            # or whatever the upstream branch is called here
bash tool/merge_postprocess.sh  # conflicts, deps, generation, ToWorld icons, guards, invariants
```

`tool/merge_postprocess.sh` runs after all conflicts have been resolved and staged. It rejects an unmerged index before
submodule or generation work. Resolve generated files and icon binaries by taking either side, then let the script
regenerate them. ARB resolution takes upstream keys and deletions plus the fork branding; never union old keys back
into the table.

Afterwards: `flutter analyze`, `flutter test`, and once the tree is green, the two manual passes in
"Branding" and "CI delta".

## Sync records

- [2026-10-31: v0.9.1 → v0.9.2](upstream-sync-20261031.md): actual conflicts, fork compatibility changes and validation.

## Conflicts by kind

Resolve them by kind, not file by file — most of the 77 fall into the first three buckets and need no judgement.

| Kind | Files | What to do |
|---|---|---|
| **Generated** | `lib/l10n/**`, `lib/providers/generated/**`, `lib/models/generated/**`, `lib/database/generated/**` | Never hand-merge. Take either side and regenerate; the script does it. |
| **lock / binary / submodule** | `pubspec.lock`, `core/go.sum`, `macos/Podfile.lock`, `core/Clash.Meta`, `assets/images/**`, platform icon resources | Take one side and stage it; `tool/merge_postprocess.sh` regenerates ToWorld icons from `assets_source/toworld/`. Never accept upstream icon art as the final result. |
| **Docs, CI, config** | `CHANGELOG.md`, `README*`, `Makefile`, `.gitattributes`, `analysis_options.yaml`, `pubspec.yaml`, `.github/workflows/**` | Union: upstream's structure, plus the fork's entries. |
| **Upstream rewrote, the fork only added hooks** | `lib/main.dart`, `lib/application.dart`, `lib/providers/state.dart`, `lib/core/controller.dart`, `lib/common/{constant,path,tray,app_localizations}.dart`, `lib/enum/enum.dart`, `lib/views/**`, `core/*.go` | **Take theirs wholesale, then re-apply the fork's hook** — each is a handful of lines, usually an import plus a call. |

The last row is the important one. Do not try to preserve upstream's structure and the fork's edit hunk by hunk; take
upstream, then re-add the fork's lines. That is the direction the refactors in the next section push towards.

### The arb files are upstream's; the panel has its own table

Upstream did a localization rework and renamed most of its keys, and the union in `merge_postprocess.sh` kept the fork's
copies of the old names beside upstream's new ones. The 2026-10 merge therefore left **554** keys upstream does not have,
314 of them upstream's own pre-rewrite names, and `lib/l10n/l10n.dart` grew a getter for each — which made it the largest
conflict in the repository (12,200 diff lines across those nine files).

That is fixed at the source now: 355 keys nothing referenced were deleted, and the 199 in use moved to
`lib/xboard/l10n/xboard_strings.dart`, which the panel's call sites reach as `xboardL10n.<key>`. The nine files carry
only branded values, so **ARB keys and deletions follow upstream**; re-apply the existing branded values after taking theirs.

Keep it that way. A panel string belongs in the table, not in `arb/`; `test/lint/fork_invariants_test.dart` fails if an
`xboard*` key reappears there. If a future merge does leave fork keys in the arb, the check is:

```bash
# keys the fork has and upstream does not
comm -13 <(git show <upstream>:arb/intl_en.arb | jq -r 'keys[]' | sort) \
         <(jq -r 'keys[]' arb/intl_en.arb | sort) > /tmp/extra.txt
# of those, the ones nothing references — safe to delete, and analyze will
# catch a key that was still in use
while read -r k; do grep -rqF ".$k" lib/ --include=*.dart || echo "$k"; done < /tmp/extra.txt
```

`jq -r` on Windows emits CRLF — strip it (`tr -d '\r'`) or every key looks unreferenced.

## Where the fork attaches (the anchors)

The fork's code lives in fork-owned files; upstream files only name it. One line that calls into a fork file survives a
merge far better than twenty lines of branch, and when it does conflict the resolution is obvious. Keep it that way: when
an upstream file needs fork behaviour, put the behaviour in the owner column and leave the anchor behind.

| Upstream file | Anchor | Owner |
|---|---|---|
| `lib/main.dart` | `await xboardStartup();` | `lib/xboard/startup.dart` |
| `lib/bootstrap.dart` | `captureXBoardStartupDefaults()`, `prepareXBoardStartupConfig(config)` | `lib/xboard/ios_member_defaults.dart` |
| `lib/application.dart` | `mobileManagerStack(state)`, `preloadXBoard(ref)`, `buildXBoardHome()` | `lib/manager/ios_manager.dart`, `lib/xboard/bridge.dart` |
| `lib/manager/connectivity_manager.dart` | `iosNetworkChanges()` before the Rust watcher | `lib/xboard/ios_connectivity.dart` |
| `lib/common/path.dart` | `forkDataDir(supportDirectory)`, `forkTempDir(temporaryDirectory)` | `lib/common/data_dir.dart` |
| `lib/common/request.dart` | `downloadXBoardProfile` before the ordinary file download | `lib/xboard/adapter/profile_download.dart` |
| `lib/providers/actions/setup.dart` | `shouldDeferApply(ref, isBoot: …)` | `lib/core/ios_lifecycle.dart` |
| `core/config.go` | `loadConfigForPlatform(path)`, `loadConfigForPlatformLimits(cfg)` | `core/config_{ios,default}.go` |
| `core/lifecycle.go` | `recreateTunOnReload` | `core/config_{ios,default}.go` |
| `core/tun/tun.go` | `applyPlatformTunOptions(&options)` | `core/tun/options_{ios,android}.go` |
| `core/hub.go` | — | zero diff; `handleSuspend` lives in `core/handle_suspend.go` |

`setup.dart` is fork-owned and kept for old commands even though upstream removed its own copy:
`dart setup.dart ios ...` delegates to `ios/scripts/build_ios.sh archive ...`; every other argument delegates to
`tool/package.dart`. Keep it as a thin forwarder; do not grow release orchestration back into it.

Files that are back to upstream byte-for-byte and must stay there: `lib/common/app_ports.dart`, `lib/views/navigation.dart`,
`lib/providers/state.dart`, `lib/ui/icons/app_glyphs.dart`, `test/icons/glyph_painter_test.dart`,
`lib/views/dashboard/dashboard.dart`, `lib/views/dashboard/edit.dart`,
`lib/views/dashboard/widgets/widgets.dart`, `lib/views/proxies/{list,tab}.dart`,
`lib/views/config/general.dart`, `lib/providers/state/navigation.dart`,
`lib/pages/home.dart`, and
`lib/ui/navigation_dock.dart`. The member shell is now the entry on every platform:
`buildXBoardHome()` returns `XBoardIosShell` directly. Upstream's HomePage,
DashboardView, Navigation, and ProxiesView remain available in the repository
without fork navigation, dashboard, or node-list slots. The member shell uses
its own `IosLinePage` for node selection.

The panel still uses Flutter Material for existing forms and dialogs. Keep that dependency in
`lib/xboard/` and its tests, use the Prism palette through XBoardMaterialTheme, and use Prism components
when adding or replacing shared UI.

Accepted residuals — small, additive, self-contained, and not worth a seam: `lib/core/lib.dart` (`markConnected()` and
`isMobile`), `lib/common/tray.dart`, `lib/plugins/app.dart`,
`lib/views/tools.dart`.

### Concord submodule

`concord/` is the upstream Concord repository. Put fork behavior in new files or packages and leave only small
anchors in upstream files. `.agents/concord-upstream-edits.json` lists every existing Concord file the fork modifies,
with a reason and a line budget; added files need no entry. `dart --packages=.dart_tool/package_config.json tool/check_concord_upstream_edits.dart` and
`test/lint/concord_upstream_edits_test.dart` reject unlisted upstream edits, stale entries, deletions and budget
growth. After syncing the Concord submodule, update the `upstream` commit in that JSON and re-audit the entries.

## Long-term fork boundaries

- Panel commands go through `lib/xboard/adapter/flclash_gateway.dart`. It uses the existing providers and owns no run
  state; `SetupAction` and native lifecycle owners keep their arbitration. Adapt upstream command API changes here,
  rather than adding old panel method names back to upstream notifiers. Read-only view state can still use providers.
- Registration, verification and password-reset calls use `adapter/board_auth_gateway.dart`, which awaits the current
  `xboardSdkProvider` for each call. SDK invalidation must affect the next call; do not cache its `AuthApi` in a page.
  Local session restoration remains independent of SDK/network initialization.
- `lib/plugins/ios_service.dart` owns iOS listener methods, status decoding, diagnostics and App Group state methods.
  `service.dart` keeps one inbound MethodChannel handler and delegates unknown calls through `dispatchIosServiceCall`.
  Do not install a second handler on that channel. Core response bytes and the shared event envelope remain unchanged.
- iOS framework construction lives in `plugins/setup/setup_hooks/lib/src/ios_framework.dart`, a part/extension of the
  existing Go builder. It reuses the existing cache and fingerprints; the shared builder keeps only dispatch and target
  selection. Keep the explicit framework build before Xcode linking.
- After a merge, check the member shell on every platform, its node selector,
  settings, and startup defaults. Keep upstream HomePage and DashboardView free
  of fork-specific slots.

Keep upstream synchronization on a temporary branch from the product branch. Record the selected upstream commit and
keep compatibility changes separate from feature work. The goal is both a small shared-file patch and a small number of
copied implementations that need manual review; reducing one by silently growing the other does not reduce maintenance.

## iOS: the port that has to be redone every merge

Upstream has no iOS at all — no `ios/`, no iOS target, and no iOS in its build tooling. The whole layer is the
fork's, and it is wired into upstream files. Checklist, outermost to innermost:

1. **Concord iOS build.** `ios/scripts/build_ios.sh` runs `bash concord/tools/ios/build.sh` before `flutter build ios`
   or `flutter build ipa`. `concord/` is a submodule; keep its iOS build script and the
   `libclash/ios/ConcordIOS.xcframework` output it publishes, with arm64 device and arm64/x86_64 Simulator
   slices. Both `Runner` and `PacketTunnel` link that xcframework, so it has to exist before Xcode reaches the
   link step. `ios/scripts/add_packet_tunnel_target.rb` is the
   reproducible target definition and follows the same paths.
2. **PacketTunnel bridge.** `ios/PacketTunnel/PacketTunnel-Bridging-Header.h` imports
   `concord/bins/ios/include/concord_ios.h`; `ConcordBridge.swift` starts and drives the Concord session, and
   `PacketTunnelProvider.swift` handles VpnOptions, Tailscale, long-poll `getEvents`, sleep/wake, memory pressure,
   DNS and interface updates through that bridge. The Tailscale Go node is built as a `c-archive` and statically
   linked into `ConcordIOS` for iOS; keep `CONCORD_TSNET_REQUIRED=1` in the iOS build script.
3. **Dart Core channel.** `lib/core/api/channels/ios_channel.dart` owns the `com.follow.clash/core` method channel,
   sends JSON-RPC frames and long-polls `getEvents` with `waitMs`; `ios/Runner/Channels/ServiceChannel.swift`
   registers the same channel. `test/core/api/ios_channel_test.dart` covers the RPC and event round trip.
4. **`rust_api` skips iOS.** It builds for every target Flutter builds, but `rquickjs-sys` publishes no iOS bindings.
   The hook returns early on `OS.IOS`, which is only safe because `main.dart` keeps `RustLib.init()` behind
   `system.isDesktop`.
5. **Native channels and permissions.** `ios/Runner/Channels/AppChannel.swift` answers `extractAsset`,
   `requestLocalNetworkPermission`, `watchNetwork` and `clearDownloads`; keep those handlers aligned with
   `lib/plugins/app.dart` and `lib/xboard/ios_connectivity.dart`. If upstream adds or renames a channel, update the
   channel list in `test/lint/fork_invariants_test.dart` as well.

## Branding

`appName = 'ToWorld'` and `repository` live in `lib/common/constant.dart`, but the rename is spread across platform
files that upstream also edits:

| File | What |
|---|---|
| `windows/CMakeLists.txt` | `project()`, `BINARY_NAME` |
| `windows/runner/main.cpp` | window title |
| `windows/runner/Runner.rc` | `OriginalFilename`, `ProductName` |
| `windows/packaging/exe/make_config.yaml` | `app_name`, `display_name`, `executable_name`, `output_base_file_name` |
| `windows/packaging/exe/inno_setup.iss` | process list — **keep `FlClash.exe`** so upgrades still kill the old process |
| `linux/CMakeLists.txt` | `BINARY_NAME` |
| `linux/runner/my_application.cc` | GTK titles |
| `linux/packaging/{deb,rpm,appimage}/make_config.yaml` | `display_name`, `package_name` |
| `macos/Runner/Configs/AppInfo.xcconfig` | `PRODUCT_NAME` |
| `macos/Runner.xcodeproj/project.pbxproj` | Runner target `PRODUCT_NAME` (**not** RunnerTests), the `.app` product reference, `CFBundleDisplayName` |
| `macos/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme` | `BuildableName` |
| `macos/Runner/Info.plist` | location permission string |
| `ios/Runner/Channels/ServiceChannel.swift` | the name Settings → VPN shows; read from `Bundle.main`'s `CFBundleDisplayName`, not written twice, and `renameIfNeeded` rewrites a configuration saved before a rename — iOS persists it with the profile, so it would otherwise keep the old name for the life of the install |
| `lib/common/protocol.dart` | Linux desktop-entry `Name=` |
| `assets_source/toworld/**`, `tool/generate_toworld_icons.dart` | fork-owned ToWorld source SVGs and generator; never edit generated icon outputs by hand |
| `assets_source/toworld/icon_manifest.json` | pinned SHA-256 digests checked by `test/lint/toworld_icons_test.dart` |
| macOS `Runner/AppIcon.icon/**`; Android launcher/TV/banner resources; `windows/runner/resources/app_icon.ico`; `assets/images/icon.{png,ico}`; `assets/images/tray/**` | generated ToWorld outputs, rewritten after every merge by `tool/merge_postprocess.sh` |
| upstream `tool/generate_app_icons.dart`, `tool/generate_status_icons.dart` | upstream generators only; do not run them for ToWorld branding |
| `.github/homebrew_cask_template.rb` | **leave pointing at upstream's repo** — it downloads real FlClash, not this fork |

**Do not rename**: `FlClashCore(.exe)` / `FlClashHelperService(.exe)` (the Go/Rust artifacts, and the helper
self-checks its SHA256), the bundle id `com.follow.clash`, the URL scheme `flclash`, or `FlClash.lock`.

## CI delta

`.github/workflows/build.yaml` is upstream's file with a fixed set of fork edits:

- six checkouts carry `submodules: recursive` **and** `token: ${{ secrets.BOARD_SDK_PAT || secrets.GITHUB_TOKEN }}`
  (`dart`, `desktop`, `go`, `android`, `build`, `upload`). Missing the token → `Repository not found` on the private
  `board_sdk` submodule; missing `submodules` → `flutter pub get` cannot find the path dependency.
- `strategy.fail-fast: false` on `build` preserves independent platform artifacts.
- iOS is absent from this matrix. Its pre/manual verification and stable signing/publication live entirely in
  `build-ios-fastlane.yaml`; keep its Core-before-Xcode order in `ios/scripts/build_ios.sh`.
- `Push to telegram`, the telegram-bot-api service, and the Homebrew/fdroid steps stay commented out — the script
  posts to `@FlClash`, upstream's channel, and the service is disabled here.

Upstream has none of the fork's other workflows — `build-ios-fastlane.yaml` (signed IPA + TestFlight),
`publish-cos.yaml`, `regen-ios-profiles.yaml`, `pages.yaml`, `sync-gitee-gitcode.yaml` — so a merge never touches them.
The iOS workflow reads Flutter/Go/CA pins from `build.yaml`; retain those keys. **Check other workflow pins against
`build.yaml` after every merge**: v0.9.0 moved to
Flutter 3.47.6 / Go 1.27.1, and `build-ios-fastlane.yaml` had been left on 3.44.4 / 1.26.4. Go is the sharp one —
`core/go.mod`'s `go` line makes an older toolchain download a newer one mid-build rather than fail cleanly.

## Upstream tests that assert upstream's values

Upstream's new tests hardcode upstream's choices, which this fork deliberately changed. Fix the **test** (the fork's
choice is the product), and prefer referencing a constant over the literal so the next merge has nothing to resolve:

| Test | Upstream asserts | The fork |
|---|---|---|
| `test/views/theme_test.dart` | default `ThemeMode.dark` | `ThemeMode.system` |
| `test/state_run_globals_test.dart` | UA contains `'FlClash/v…'` | `'$appName/v…'` |
| `test/providers/backup_action_test.dart`, `test/views/resources_view_test.dart` | homeDir is the support dir | `<supportDir>/<appName>` (commit `838f15a`) |
| `test/common/tray_menu_test.dart` | monochrome macOS default | colour default (`isTemplate: false`); explicit monochrome keeps `isTemplate: true` |
| `test/lint/*` | `p.relative()` compared against `'/'` paths | normalize with `p.posix.joinAll(p.split(...))`; otherwise they vacuously pass on Windows (and their `_allowed` allowlists silently stop matching, so they *fail* on files they mean to skip) |
| `test/lint/length_unit_test.dart` | nothing may contain `Npx` | allowlist `lib/xboard/features/shared/styles/html_styles.dart` — it builds CSS declarations for the HTML renderer, where `px` is the unit |
| `test/lint/{reorder_proxy_decorator,sheet_scroll_controller,scaffold_bottom_inset}_test.dart` | *(new in v0.9.0)* | the path fix above; `commission_history_dialog.dart` also had to move to `sheetScrollController(context)` |

Not a value conflict, just a Windows-only failure — leave it, CI's `go test` is ubuntu-only:
`core/hub_test.go`'s `TestHandleValidateProxiesLeavesARunningProxysResolverInPlace` asserts the resolved path contains
`"/outside"`, which is `C:\outside` here. Editing an upstream test for a local-only failure adds a file to the
conflict set for no gain.

## Deliberate divergences (do not "fix" these)

- `appName = 'ToWorld'`, `repository = 'go2world-icu/FlClash-Publish'`.
- Default theme mode is `system`, not `dark`.
- The home directory is `<supportDirectory>/<appName>` on every platform.
- `FunctionTag.updateStatus` exists in a shared enum; the member shell does not
  add a `PageLabel` or decorate `NavigationPort`.
- `lib/sdk/board_sdk` is a private submodule; `assets/config/xboard.config.yaml` is tracked and holds placeholders
  only.
