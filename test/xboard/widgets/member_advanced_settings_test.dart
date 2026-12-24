import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/ios_lifecycle.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/mitm.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/backup_and_restore.dart';
import 'package:fl_clash/views/config/filters.dart';
import 'package:fl_clash/views/config/icon_sets.dart';
import 'package:fl_clash/views/config/mitm.dart';
import 'package:fl_clash/views/config/mitm_modules.dart';
import 'package:fl_clash/views/config/providers.dart';
import 'package:fl_clash/views/config/scripts.dart';
import 'package:fl_clash/views/config/tailscale.dart';
import 'package:fl_clash/views/hotkey.dart';
import 'package:fl_clash/views/profiles/custom/custom_proxies.dart';
import 'package:fl_clash/views/resources.dart';
import 'package:fl_clash/views/theme.dart';
import 'package:fl_clash/xboard/ios_member_direct_dns.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_member_adblock_settings.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_member_dns_settings.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_member_general_settings.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_member_network_settings.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_member_settings.dart';
import 'package:fl_clash/xboard/l10n/xboard_strings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/app_paths.dart';
import '../../helpers/test_database_providers.dart';
import '../support/xboard_support.dart';

class _EmptyMitmCa extends MitmCa {
  @override
  Future<MitmCertificate?> build() async => null;

  @override
  Future<void> generate() async {}
}

Future<ProviderContainer> _open(WidgetTester tester, {bool ios = true}) async {
  await pumpXboard(
    tester,
    const IosMemberAdvancedSettings(),
    overrides: [
      ...xboardBaseOverrides(iosTunnel: ios),
      mitmModulesProvider.overrideWith(TestMitmModules.new),
      scriptsProvider.overrideWith(TestScripts.new),
      iconSetsProvider.overrideWith(TestIconSets.new),
      clashProvidersProvider.overrideWith(TestClashProviders.new),
      mitmCaProvider.overrideWith(_EmptyMitmCa.new),
      tailnetDefaultHostnameProvider.overrideWith((_) async => 'mac-test'),
    ],
  );
  return ProviderScope.containerOf(
    tester.element(find.byType(IosMemberAdvancedSettings)),
  );
}

Future<void> _tap(
  WidgetTester tester,
  String label, {
  bool settle = true,
}) async {
  await tester.ensureVisible(find.text(label));
  await tester.tap(find.text(label));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }
}

Future<void> _back(WidgetTester tester) async {
  globalState.navigatorKey.currentState!.pop();
  await tester.pumpAndSettle();
}

void main() {
  late Directory home;
  setUpAll(() async {
    home = await Directory.systemTemp.createTemp('member-advanced-');
    await useAppPaths(home);
    await appPath.homeDirPath;
  });
  tearDownAll(() => home.delete(recursive: true));

  testWidgets('macOS resource links open every upstream resource page', (
    tester,
  ) async {
    expect(system.isMacOS, isTrue);
    await _open(tester, ios: false);
    final l = currentAppLocalizations;
    await _tap(tester, l.resources);
    for (final label in [
      l.update,
      l.proxies,
      l.ruleProviders,
      l.filters,
      l.iconSets,
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.ensureVisible(find.text(l.update));
    await tester.tap(find.text(l.update));
    await tester.pump();
    for (
      var i = 0;
      i < 100 && find.text(l.autoUpdate).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(ResourcesView), findsOneWidget);
    expect(find.text(l.autoUpdate), findsOneWidget);
    await _back(tester);

    for (final (label, page) in [
      (l.proxies, CustomProxiesView),
      (l.ruleProviders, ClashProvidersView),
      (l.filters, FiltersView),
      (l.iconSets, IconSetsView),
    ]) {
      await _tap(tester, label, settle: false);
      expect(find.byType(page), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _back(tester);
    }
  });

  testWidgets('macOS core links expose every core tool and override', (
    tester,
  ) async {
    final container = await _open(tester, ios: false);
    final l = currentAppLocalizations;
    final strings = xboardL10n;
    await _tap(tester, l.core);
    expect(find.byType(IosMemberCoreSettings), findsOneWidget);
    expect(find.text(l.addOverrideEntry), findsOneWidget);
    expect(find.text(l.script), findsOneWidget);
    expect(find.text(l.tailscale), findsOneWidget);

    final appendSystemDns = container
        .read(networkSettingProvider)
        .appendSystemDns;
    await _tap(tester, l.appendSystemDns);
    expect(
      container.read(networkSettingProvider).appendSystemDns,
      !appendSystemDns,
    );
    await _tap(tester, l.addOverrideEntry);
    await _tap(tester, l.testUrl);
    expect(
      container.read(patchClashConfigProvider).generalOverrideKeys,
      contains(GeneralOverrideKey.testUrl),
    );
    await _back(tester);

    await _tap(tester, l.network);
    expect(find.byType(IosMemberNetworkSettings), findsOneWidget);
    expect(find.text(l.systemProxy), findsOneWidget);
    await _back(tester);

    await _tap(tester, 'DNS');
    expect(find.byType(IosMemberDnsSettings), findsOneWidget);
    final directDns = container.read(patchClashConfigProvider);
    final directUseSystemDns = usesSystemDirectDns(directDns);
    await _tap(tester, strings.directUseSystemDns);
    expect(
      usesSystemDirectDns(container.read(patchClashConfigProvider)),
      !directUseSystemDns,
    );
    await _back(tester);

    await _tap(tester, strings.ruleManager);
    expect(find.byType(IosMemberAdblockSettings), findsOneWidget);
    await _back(tester);

    await _tap(tester, l.script);
    expect(find.byType(ScriptsView), findsOneWidget);
    await _back(tester);

    await _tap(tester, l.tailscale);
    expect(find.byType(TailscaleView), findsOneWidget);
    expect(find.text(l.enableTailscale), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('iOS certificate actions follow the tunnel state', (
    tester,
  ) async {
    final container = await _open(tester);
    final l = currentAppLocalizations;
    await _tap(tester, l.mitm);
    expect(find.text('Connect VPN first'), findsOneWidget);
    expect(find.byType(MitmEnableItem), findsNothing);
    expect(find.text(l.options), findsNothing);
    container.read(iosTunnelStatusProvider.notifier).update('connected');
    await tester.pumpAndSettle();
    expect(find.text(l.options), findsNothing);
    container.read(coreStatusProvider.notifier).value = CoreStatus.connected;
    await tester.pumpAndSettle();
    expect(find.byType(MitmEnableItem), findsOneWidget);
    for (final label in [l.options, l.mitmModules, l.hostname]) {
      expect(find.text(label), findsOneWidget);
    }
    container.read(iosTunnelStatusProvider.notifier).update('disconnected');
    await tester.pumpAndSettle();
    expect(find.text(l.options), findsNothing);
  });

  testWidgets('macOS MITM page opens modules, hostnames and options', (
    tester,
  ) async {
    final container = await _open(tester, ios: false);
    final l = currentAppLocalizations;
    await _tap(tester, l.mitm);
    expect(find.byType(MitmEnableItem), findsOneWidget);
    expect(find.byType(MitmModulesItem), findsOneWidget);
    expect(find.byType(MitmHostnameItem), findsOneWidget);
    expect(find.text(l.options), findsOneWidget);

    container
        .read(patchClashConfigProvider.notifier)
        .update(
          (state) => state.copyWith(mitm: state.mitm.copyWith(enable: true)),
        );
    await tester.pumpAndSettle();
    await _tap(tester, l.httpsDecryption);
    expect(container.read(patchClashConfigProvider).mitm.enable, isFalse);

    await _tap(tester, l.mitmModules);
    expect(find.byType(MitmModulesView), findsOneWidget);
    await _back(tester);

    await _tap(tester, l.hostname);
    expect(find.text(l.hostname), findsWidgets);
    await _back(tester);

    await _tap(tester, l.options);
    expect(find.byType(MitmOptionsView), findsOneWidget);
    expect(find.text(l.skipServerCertVerify), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('macOS settings open theme, hotkeys, backup and general', (
    tester,
  ) async {
    final container = await _open(tester, ios: false);
    final l = currentAppLocalizations;
    await _tap(tester, l.settings);
    for (final label in [
      l.language,
      l.theme,
      l.hotkeyManagement,
      l.backupAndRestore,
      l.general,
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text(l.accessControl), findsNothing);

    final currentLocale = container.read(appSettingProvider).locale;
    final targetLocale = AppLocalizations.supportedLocales.firstWhere(
      (locale) => locale.toString() != currentLocale,
    );
    final targetLabel = basicLocaleListResolution([
      targetLocale,
    ], AppLocalizations.supportedLocales).label;
    await _tap(tester, l.language);
    await _tap(tester, targetLabel);
    expect(container.read(appSettingProvider).locale, targetLocale.toString());

    await _tap(tester, l.theme);
    expect(find.byType(ThemeView), findsOneWidget);
    await _back(tester);

    await _tap(tester, l.hotkeyManagement);
    expect(find.byType(HotKeyView), findsOneWidget);
    await _back(tester);

    await _tap(tester, l.backupAndRestore);
    expect(find.byType(BackupAndRestore), findsOneWidget);
    await _back(tester);

    await _tap(tester, l.general);
    expect(find.byType(IosMemberGeneralSettings), findsOneWidget);
    expect(find.text(l.startupAndBackground), findsOneWidget);
    expect(find.text(l.requests), findsOneWidget);
    expect(find.text(l.inbound), findsOneWidget);
    expect(find.text(l.connection), findsOneWidget);
    expect(find.text(l.logsAndDiagnostics), findsOneWidget);
    expect(find.text(l.appendSystemDns), findsNothing);
    expect(find.text('Hosts'), findsNothing);

    final allowLan = container.read(patchClashConfigProvider).allowLan;
    await _tap(tester, l.allowLan);
    expect(container.read(patchClashConfigProvider).allowLan, !allowLan);
    final checkCertificate = container
        .read(appSettingProvider)
        .checkCertificate;
    await _tap(tester, l.checkCertificate);
    expect(
      container.read(appSettingProvider).checkCertificate,
      !checkCertificate,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('iOS settings keep unsupported general rows hidden', (
    tester,
  ) async {
    await _open(tester, ios: true);
    final l = currentAppLocalizations;
    await _tap(tester, l.settings);
    expect(find.text(l.hotkeyManagement), findsNothing);
    expect(find.text(l.accessControl), findsNothing);
    await _tap(tester, l.general);
    expect(find.byType(IosMemberGeneralSettings), findsOneWidget);
    expect(find.text(l.startupAndBackground), findsNothing);
    expect(find.text(l.alwaysFindProcess), findsNothing);
    expect(find.text(l.appendSystemDns), findsNothing);
    expect(find.text('Hosts'), findsNothing);
  });

  testWidgets('iOS Tailscale keeps tunnel-dependent controls available', (
    tester,
  ) async {
    await _open(tester, ios: true);
    final l = currentAppLocalizations;
    await _tap(tester, l.core);
    await _tap(tester, l.tailscale);
    expect(find.byType(TailscaleView), findsOneWidget);
    expect(find.text(l.enableTailscale), findsOneWidget);
    expect(find.text(l.meshTunOffNote), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
