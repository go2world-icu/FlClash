import 'dart:io';

import 'package:test/test.dart';

/// This fork adds a panel module (`lib/xboard/`) and iOS support on top of
/// upstream, which has neither. Both are wired into upstream-owned files, so a
/// merge that takes upstream's side wholesale silently drops the wiring — it
/// has happened twice already: `main.dart` lost the desktop guard on
/// `RustLib.init()`, and the CI lost the explicit iOS core build.
///
/// These are the invariants that must survive every upstream merge. They are a
/// test rather than a checklist so a dropped line fails the build instead of
/// reaching a release.

String _read(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    fail(
      '$path is gone; the fork-specific entry it provides may have been '
      'dropped by a merge.',
    );
  }
  return file.readAsStringSync();
}

void main() {
  group('panel adapters contain upstream command coupling', () {
    test('features send Core and profile commands through the gateway', () {
      final commands = RegExp(
        r'\b(setupActionProvider|profilesActionProvider|'
        r'proxiesActionProvider|commonActionProvider)\b',
      );
      final violations = <String>[];
      for (final file in Directory(
        'lib/xboard/features',
      ).listSync(recursive: true)) {
        if (file is! File || !file.path.endsWith('.dart')) continue;
        if (file.path.contains(
          '${Platform.pathSeparator}generated${Platform.pathSeparator}',
        )) {
          continue;
        }
        if (commands.hasMatch(file.readAsStringSync())) {
          violations.add(file.path);
        }
      }
      expect(violations, isEmpty, reason: 'Use flClashGatewayProvider.');
    });

    test('authentication pages await the SDK through their adapter', () {
      for (final page in ['register_page.dart', 'forgot_password_page.dart']) {
        expect(
          _read('lib/xboard/features/auth/pages/$page'),
          isNot(contains('XBoardSDK.instance')),
          reason: 'SDK initialization belongs to the authentication adapter.',
        );
      }
    });
  });

  group('iOS: the app only reaches the Rust bridge on desktop', () {
    test('main.dart starts the panel and the desktop-only Rust bridge', () {
      expect(
        _read('lib/main.dart'),
        contains('await xboardStartup();'),
        reason:
            'upstream calls RustLib.init() unconditionally because it has no '
            'iOS. A merge that takes their line drops the config probe and the '
            'desktop guard together, and iOS then fails at startup.',
      );

      final startup = _read('lib/xboard/startup.dart');
      expect(startup, contains('resolveXboardConfig()'));
      expect(
        RegExp(
          r'if\s*\(\s*system\.isDesktop\s*\)\s*\{\s*await\s+RustLib\.init\(\)',
          multiLine: true,
        ).hasMatch(startup),
        isTrue,
        reason:
            'native has no iOS build, so the bridge must stay behind the '
            'isDesktop guard',
      );
    });

    test('native skips its build on iOS', () {
      final source = _read('plugins/native/hook/build.dart');
      expect(
        RegExp(r'targetOS\s*==\s*OS\.iOS').hasMatch(source),
        isTrue,
        reason:
            'rquickjs-sys publishes no iOS bindings, so the hook has to '
            'return early for iOS rather than fail the whole build.',
      );
    });

    test('iOS network events do not enter the Rust bridge', () {
      final manager = _read('lib/manager/connectivity_manager.dart');
      expect(
        RegExp(
          r'system\.isIOS\s*\?\s*iosNetworkChanges\(\)\s*:\s*networkChanges\(\)',
        ).hasMatch(manager),
        isTrue,
      );
      expect(
        _read('lib/xboard/ios_connectivity.dart'),
        contains('app!.networkChanges'),
      );
      final channel = _read('ios/Runner/Channels/AppChannel.swift');
      expect(channel, contains('case "watchNetwork"'));
      expect(channel, contains('NWPathMonitor()'));
      expect(_read('pubspec.yaml'), isNot(contains('connectivity_plus:')));
      expect(
        RegExp(
          r'if\s*\(isIOS\)\s*\{\s*return 0;',
        ).hasMatch(_read('lib/common/system.dart')),
        isTrue,
      );
    });
  });

  group('iOS: the Core is built from Concord', () {
    test('the iOS build script builds Concord before Flutter', () {
      final script = _read('ios/scripts/build_ios.sh');
      final buildConcord = script.indexOf('bash concord/tools/ios/build.sh');
      final buildFlutter = script.indexOf('flutter "\${flutter_args[@]}"');
      expect(buildConcord, greaterThanOrEqualTo(0));
      expect(buildFlutter, greaterThan(buildConcord));
    });

    test('Runner links the Concord iOS xcframework', () {
      final project = _read('ios/Runner.xcodeproj/project.pbxproj');
      expect(project, contains('ConcordIOS.xcframework'));
      expect(project, contains('../libclash/ios/ConcordIOS.xcframework'));
      expect(project, contains('concord/tools/ios/build.sh'));
    });

    test('PacketTunnel bridges to Concord', () {
      expect(
        _read('ios/PacketTunnel/PacketTunnel-Bridging-Header.h'),
        contains('concord/bins/ios-host/include/concord_ios.h'),
      );
      final bridge = _read('ios/PacketTunnel/ConcordBridge.swift');
      expect(bridge, contains('concord_ios_start()'));
      expect(bridge, contains('concord_ios_open('));
      expect(bridge, contains('concord_ios_send('));
    });
  });

  group('iOS: the channels the shared Dart code opens', () {
    test('the iOS app channel extracts bundled geodata', () {
      expect(
        _read('lib/plugins/app.dart'),
        contains("invokeMethod<bool>('extractAsset'"),
      );
      final swift = _read('ios/Runner/Channels/AppChannel.swift');
      expect(swift, contains('case "extractAsset":'));
      expect(swift, contains('FlutterDartProject.lookupKey(forAsset:'));
      expect(
        swift,
        contains('contents.write(to: destination, options: .atomic)'),
      );
    });

    test('the local-network permission request has an iOS answer', () {
      expect(
        _read('lib/plugins/app.dart'),
        contains("'requestLocalNetworkPermission'"),
      );
      expect(
        _read('ios/Runner/Channels/AppChannel.swift'),
        contains('case "requestLocalNetworkPermission":'),
      );
    });

    test('iOS answers shared device-name and usage channel methods', () {
      expect(
        _read('ios/Runner/Channels/AppChannel.swift'),
        contains('case "getDeviceNames":'),
      );
      final service = _read('ios/Runner/Channels/ServiceChannel.swift');
      for (final method in const [
        'setUsageRecording',
        'collectUsage',
        'listUsage',
        'readUsage',
        'dropUsage',
        'clearUsage',
      ]) {
        expect(service, contains('"$method"'));
      }
    });

    test('iOS answers download cleanup when there are no system downloads', () {
      expect(
        _read('ios/Runner/Channels/AppChannel.swift'),
        matches(r'case "clearDownloads":\s*result\(true\)'),
      );
    });

    test('iOS long-polls Concord Core events through the core channel', () {
      final channel = _read('lib/core/api/channels/ios_channel.dart');
      expect(channel, contains("'com.follow.clash/core'"));
      expect(channel, contains("'method': 'getEvents'"));
      expect(channel, contains('_pollWaitMs = 10000'));
      expect(channel, contains('Uint8List.fromList(utf8.encode(event))'));
      expect(
        _read('ios/Runner/Channels/ServiceChannel.swift'),
        contains('static let coreName = "com.follow.clash/core"'),
      );
      expect(
        _read('ios/PacketTunnel/PacketTunnelProvider.swift'),
        contains('await buffer.waitForEvents('),
      );
    });

    test('iOS tunnel consumes VpnOptions and handles its lifecycle', () {
      final tunnel = _read('ios/PacketTunnel/PacketTunnelProvider.swift');
      expect(tunnel, contains('let options = state.vpnOptions'));
      expect(tunnel, contains('options.effectiveMTU'));
      expect(tunnel, contains('resolvedRouteStrings'));
      expect(tunnel, contains('options.ipv6'));
      expect(tunnel, contains('options.dnsHijacking'));
      expect(tunnel, contains('options.congestionController'));
      expect(tunnel, contains('override func sleep(completionHandler:'));
      expect(tunnel, contains('override func wake()'));
      expect(tunnel, contains('makeMemoryPressureSource'));
      expect(tunnel, contains('core.setPressure'));
      expect(tunnel, contains('core.releaseMemory'));
      expect(tunnel, contains('getdtablesize()'));
      expect(tunnel, contains('isUtunDescriptor'));
      expect(
        _read('ios/PacketTunnel/SharedStateStore.swift'),
        contains('case routeAddress = "routes"'),
      );
      expect(
        _read('ios/Runner/Channels/ServiceChannel.swift'),
        contains('includeAllNetworks'),
      );
    });

    test('iOS exposes Tailscale and builds its node library statically', () {
      expect(
        _read('lib/providers/tailnet.dart'),
        contains('ref.watch(tailscaleSettingProvider'),
      );
      expect(
        _read('lib/providers/tailnet.dart'),
        isNot(contains('!system.isIOS')),
      );
      expect(
        _read('lib/xboard/features/ios_shell/ios_member_settings.dart'),
        contains('const IosMemberTailscaleEntry()'),
      );
      expect(
        _read(
          'lib/xboard/features/ios_shell/ios_member_tailscale_settings.dart',
        ),
        matches(RegExp(r'TailscaleView\s*\(\s*isAndroid:')),
      );
      expect(
        _read('lib/providers/state/system.dart'),
        contains('tailscale: ref.watch(tailscaleSettingProvider)'),
      );
      expect(
        _read('lib/providers/actions/setup_ios.dart'),
        isNot(contains('tailscale: const Tailscale()')),
      );
      expect(
        _read('concord/tools/ios/build.sh'),
        contains('CONCORD_TSNET_REQUIRED=1'),
      );
      expect(
        _read('concord/crates/tsnet/src/lib.rs'),
        contains('target_os = "ios"'),
      );
      expect(
        _read('concord/crates/tsnet/src/ios.rs'),
        contains('cts_set_default_interface'),
      );
      expect(
        File('lib/core/ios_vpn_options.dart').existsSync(),
        isFalse,
        reason: 'iOS consumes the same VpnOptions as the other platforms.',
      );
    });

    test('Concord iOS builds device and simulator slices', () {
      final build = _read('concord/tools/ios/build.sh');
      expect(build, contains('aarch64-apple-ios-sim'));
      expect(build, contains('x86_64-apple-ios'));
      expect(build, contains('xcodebuild -create-xcframework'));
      final toolchain = _read('concord/rust-toolchain.toml');
      expect(toolchain, contains('"aarch64-apple-ios-sim"'));
      expect(toolchain, contains('"x86_64-apple-ios"'));
    });

    // Upstream split core calls onto their own channel in 2201c199 and named
    // the Android half there. The iOS half lives only in this fork, so a merge
    // that re-copies it — or a new channel upstream adds — is invisible until
    // a phone throws `MissingPluginException` on subscribe.
    const channels = {
      'lib/plugins/service.dart': [r"'$packageName/service'"],
      'lib/core/api/channels/ios_channel.dart': ["'com.follow.clash/core'"],
      'lib/plugins/app.dart': [r"'$packageName/app'"],
    };

    for (final MapEntry(key: path, value: names) in channels.entries) {
      test('$path has a handler for every channel it opens', () {
        final source = _read(path);
        final swift =
            _read('ios/Runner/Channels/ServiceChannel.swift') +
            _read('ios/Runner/Channels/AppChannel.swift');
        for (final name in names) {
          expect(
            source,
            contains(name),
            reason: '$path no longer opens $name; update this list',
          );
          final literal = name
              .replaceAll(r"'$packageName/", 'com.follow.clash/')
              .replaceAll("'", '');
          expect(
            swift,
            contains('"$literal"'),
            reason:
                'nothing on the Swift side answers `$literal`, so every call '
                'on it throws MissingPluginException',
          );
        }
      });
    }
  });

  group('upstream files the fork keeps clean', () {
    test('NavigationPort carries no fork-facing parameter', () {
      expect(
        _read('lib/common/app_ports.dart'),
        isNot(contains('hasXboard')),
        reason: 'the member shell does not use upstream navigation items',
      );
      expect(_read('lib/views/navigation.dart'), isNot(contains('hasXboard')));
      expect(
        _read('lib/bootstrap.dart'),
        contains('navigationPort = navigation;'),
      );
    });

    test('the fork\'s glyphs stay out of AppGlyphs', () {
      expect(
        _read('lib/ui/icons/app_glyphs.dart'),
        isNot(contains('static const email')),
        reason:
            'the panel\'s 26 glyphs live in lib/xboard/icons/xboard_glyphs.dart; '
            'a merge that brings the block back conflicts on every upstream '
            'glyph added around it',
      );
    });

    test('application.dart names the panel seams, not its internals', () {
      final source = _read('lib/application.dart');
      expect(source, contains('buildXBoardHome()'));
      expect(source, contains('preloadXBoard(ref)'));
      expect(source, contains('mobileManagerStack(state)'));
      for (final internal in const [
        'XBoardIosShell',
        'hasXboardConfig',
        'warmUpXBoardStorage',
      ]) {
        expect(
          source,
          isNot(contains(internal)),
          reason:
              'the shell decision belongs to lib/xboard/bridge.dart; inlining '
              'it here is what made this file a 38-line conflict',
        );
      }
    });

    test(
      'the fork bridge owns the member shell decision on every platform',
      () {
        final bridge = _read('lib/xboard/bridge.dart');
        expect(bridge, contains('XBoardIosShell()'));
        expect(bridge, isNot(contains('XBoardShellHome()')));
      },
    );

    test('no arb file carries a panel key', () {
      for (final file in Directory('arb').listSync().whereType<File>()) {
        final name = file.path.replaceAll(r'\', '/');
        if (!name.endsWith('.arb')) continue;
        final source = _read(name);
        expect(
          RegExp(r'^\s+"xboard[A-Z]', multiLine: true).hasMatch(source),
          isFalse,
          reason:
              '$name has a panel key again. They made lib/l10n/l10n.dart the '
              'largest conflict in the repository; they live in '
              'lib/xboard/l10n/xboard_strings.dart now.',
        );
      }
    });

    test('the panel string table is what the call sites use', () {
      expect(File('lib/xboard/l10n/xboard_strings.dart').existsSync(), isTrue);
      expect(_read('lib/xboard/bridge.dart'), contains("export 'l10n/"));
    });
  });

  group('fork identity', () {
    test('the app is branded ToWorld', () {
      final source = _read('lib/common/constant.dart');
      expect(source, contains("const appName = 'ToWorld';"));
      expect(source, contains("'go2world-icu/FlClash-Publish'"));
    });

    test('the fork-specific entry points still exist', () {
      for (final path in const [
        'lib/xboard/bridge.dart',
        'lib/xboard/config_check.dart',
        'lib/manager/ios_manager.dart',
        'ios/scripts/build_ios.sh',
        'setup.dart',
      ]) {
        expect(File(path).existsSync(), isTrue, reason: '$path is missing');
      }
    });

    test('setup.dart keeps forwarding the legacy commands', () {
      final source = _read('setup.dart');
      expect(source, contains("p.join(root, 'ios/scripts/build_ios.sh')"));
      expect(source, contains("p.join(root, 'tool/package.dart')"));
      expect(source, contains("'archive'"));
      expect(source, contains('ProcessStartMode.inheritStdio'));
    });
  });
}
