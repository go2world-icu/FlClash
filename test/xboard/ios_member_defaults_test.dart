import 'dart:convert';

import 'package:fl_clash/common/preferences.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/xboard/config_check.dart';
import 'package:fl_clash/xboard/ios_member_defaults.dart';
import 'package:fl_clash/xboard/ios_member_direct_dns.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/preferences.dart';

Future<Config?> _savedConfig() async {
  final json = await preferences.getConfigMap();
  return json == null ? null : Config.fromJson(json);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const direct = DnsOverrideKey.directNameserver;

  setUp(mockPreferences);

  test(
    'new installs use the color tray with the upstream model default',
    () async {
      await captureXBoardStartupDefaults();
      const initial = Config(themeProps: defaultThemeProps);
      final configured = await prepareXBoardStartupConfig(initial);

      expect(initial.appSettingProps.monochromeTrayIcon, isTrue);
      expect(configured.appSettingProps.monochromeTrayIcon, isFalse);
      expect(
        (await _savedConfig())?.appSettingProps.monochromeTrayIcon,
        isFalse,
      );
    },
  );

  test('an existing tray preference survives startup', () async {
    const saved = Config(
      themeProps: defaultThemeProps,
      appSettingProps: AppSettingProps(monochromeTrayIcon: true),
    );
    await preferences.saveConfig(saved);
    await captureXBoardStartupDefaults();

    final configured = await prepareXBoardStartupConfig(saved);
    expect(configured.appSettingProps.monochromeTrayIcon, isTrue);
  });

  test('defaults to system DNS once and keeps a later opt-out', () async {
    const original = Config(themeProps: defaultThemeProps);
    final defaults = await initializeIosMemberDirectDns(original);

    expect(defaults.patchClashConfig.dns.directNameserver, ['system://']);
    expect(defaults.patchClashConfig.dnsOverrideKeys, contains(direct));

    final off = setSystemDirectDns(defaults.patchClashConfig, false);
    expect(off.dns.directNameserver, isEmpty);
    expect(off.dnsOverrideKeys, isNot(contains(direct)));
    final turnedOff = defaults.copyWith(patchClashConfig: off);
    expect(await initializeIosMemberDirectDns(turnedOff), turnedOff);
  });

  test('keeps an existing direct DNS choice', () async {
    const configured = Config(
      themeProps: defaultThemeProps,
      patchClashConfig: PatchClashConfig(
        dns: Dns(directNameserver: ['192.0.2.53']),
        dnsOverrideKeys: {direct},
      ),
    );
    expect(await initializeIosMemberDirectDns(configured), configured);
  });

  test('editing custom DNS while the switch is on keeps both choices', () {
    const custom = PatchClashConfig(
      dns: Dns(directNameserver: ['192.0.2.53']),
      dnsOverrideKeys: {direct},
    );
    final enabled = setSystemDirectDns(custom, true);
    expect(usesSystemDirectDns(enabled), isTrue);
    expect(enabled.dns.directNameserver, ['system://', '192.0.2.53']);
    final editable = iosMemberCustomDns(enabled);
    expect(editable.model.directNameserver, ['192.0.2.53']);

    final edited = setIosMemberCustomDns(enabled, (
      model: editable.model.copyWith(directNameserver: ['192.0.2.54']),
      keys: editable.keys,
    ));
    expect(edited.dns.directNameserver, ['system://', '192.0.2.54']);
    final disabled = setSystemDirectDns(edited, false);
    expect(disabled.dns.directNameserver, ['192.0.2.54']);
    expect(disabled.dnsOverrideKeys, contains(direct));
  });

  test(
    'member startup enables system DIRECT DNS and keeps proxy setting',
    () async {
      const path = 'assets/config/xboard.config.yaml';
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      rootBundle.evict(path);
      messenger.setMockMessageHandler('flutter/assets', (message) async {
        if (utf8.decode(message!.buffer.asUint8List()) != path) return null;
        return ByteData.sublistView(
          Uint8List.fromList(utf8.encode('panel: {}')),
        );
      });
      addTearDown(() {
        messenger.setMockMessageHandler('flutter/assets', null);
        rootBundle.evict(path);
      });
      await resolveXboardConfig();
      expect(hasXboardConfig, isTrue);
      await captureXBoardStartupDefaults();
      const initial = Config(themeProps: defaultThemeProps);

      final configured = await prepareXBoardStartupConfig(initial);

      expect(usesSystemDirectDns(configured.patchClashConfig), isTrue);
      expect(configured.networkProps.systemProxy, isTrue);
      expect(
        usesSystemDirectDns((await _savedConfig())!.patchClashConfig),
        isTrue,
      );
      expect((await _savedConfig())!.networkProps.systemProxy, isTrue);

      final manuallyDisabled = configured.copyWith(
        networkProps: configured.networkProps.copyWith(systemProxy: false),
      );
      expect(
        (await prepareXBoardStartupConfig(
          manuallyDisabled,
        )).networkProps.systemProxy,
        isFalse,
      );
    },
  );
}
