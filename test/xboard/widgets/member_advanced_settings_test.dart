import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/ios_lifecycle.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/config/general.dart';
import 'package:fl_clash/views/config/mitm.dart';
import 'package:fl_clash/views/resources.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_member_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/app_paths.dart';
import '../../helpers/test_database_providers.dart';
import '../support/xboard_support.dart';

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
    ],
  );
  return ProviderScope.containerOf(
    tester.element(find.byType(IosMemberAdvancedSettings)),
  );
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.tap(find.text(label));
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

  testWidgets('resource management links to the upstream updater', (
    tester,
  ) async {
    await _open(tester);
    final l = currentAppLocalizations;
    await _tap(tester, l.resources);
    for (final label in [l.proxies, l.ruleProviders, l.filters, l.iconSets]) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(find.text(l.update));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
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
  });

  testWidgets('core owns the overrides and writes network preferences', (
    tester,
  ) async {
    final container = await _open(tester);
    final l = currentAppLocalizations;
    await _tap(tester, l.core);
    expect(find.text(l.addOverrideEntry), findsOneWidget);
    expect(find.text(l.script), findsOneWidget);
    expect(find.text(l.tailscale), findsOneWidget);
    final before = container.read(networkSettingProvider).appendSystemDns;
    await _tap(tester, l.appendSystemDns);
    expect(container.read(networkSettingProvider).appendSystemDns, !before);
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

  for (final ios in [true, false]) {
    testWidgets(
      'settings respect the platform and omit duplicate core rows (ios=$ios)',
      (tester) async {
        await _open(tester, ios: ios);
        final l = currentAppLocalizations;
        await _tap(tester, l.settings);
        for (final label in [l.theme, l.language, l.backupAndRestore]) {
          expect(find.text(label), findsOneWidget);
        }
        expect(
          find.text(l.hotkeyManagement),
          !ios && system.isDesktop ? findsOneWidget : findsNothing,
        );
        expect(
          find.text(l.accessControl),
          !ios && system.isAndroid ? findsOneWidget : findsNothing,
        );
        await _tap(tester, l.general);
        expect(find.byType(GeneralView), findsOneWidget);
        expect(find.text(l.appendSystemDns), findsNothing);
        expect(find.text('Hosts'), findsNothing);
      },
    );
  }
}
