import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/ios_lifecycle.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/form/list_editor_page.dart';
import 'package:fl_clash/features/form/map_edit_view.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/mitm.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/about.dart';
import 'package:fl_clash/views/backup_and_restore.dart';
import 'package:fl_clash/views/config/filters.dart';
import 'package:fl_clash/views/config/icon_sets.dart';
import 'package:fl_clash/views/config/mitm.dart';
import 'package:fl_clash/views/config/mitm_modules.dart';
import 'package:fl_clash/views/config/providers.dart';
import 'package:fl_clash/views/config/scripts.dart';
import 'package:fl_clash/views/config/tailscale.dart';
import 'package:fl_clash/views/connection/requests.dart';
import 'package:fl_clash/views/developer.dart';
import 'package:fl_clash/views/disclaimer.dart';
import 'package:fl_clash/views/hotkey.dart';
import 'package:fl_clash/views/logs.dart';
import 'package:fl_clash/views/navigation.dart';
import 'package:fl_clash/views/profiles/custom/custom_proxies.dart';
import 'package:fl_clash/views/resources.dart';
import 'package:fl_clash/views/theme.dart';
import 'package:fl_clash/views/usage/usage.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_member_adblock_settings.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_member_dns_settings.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_member_general_settings.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_member_network_settings.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_member_settings.dart';
import 'package:fl_clash/views/config/mitm_certificate.dart';
import 'package:fl_clash/xboard/ios_member_direct_dns.dart';
import 'package:fl_clash/xboard/l10n/xboard_strings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:prism_ui/prism_ui.dart' show ListHeader;

import '../../helpers/app_paths.dart';
import '../../helpers/test_database_providers.dart';
import '../../helpers/test_profiles.dart';
import '../support/xboard_support.dart';

part 'member_settings_cases.dart';

class _TestMitmCa extends MitmCa {
  _TestMitmCa(this.certificate);

  final MitmCertificate? certificate;

  @override
  Future<MitmCertificate?> build() async => certificate;
}

Future<ProviderContainer> _open(
  WidgetTester tester, {
  bool ios = true,
  bool android = false,
  bool resources = false,
  MitmCertificate? certificate,
}) async {
  await pumpXboard(
    tester,
    resources
        ? const MemberProfileResources()
        : IosMemberAdvancedSettings(isAndroid: android),
    overrides: [
      ...xboardBaseOverrides(iosTunnel: ios),
      profilesProvider.overrideWith(TestProfiles.new),
      mitmModulesProvider.overrideWith(TestMitmModules.new),
      scriptsProvider.overrideWith(TestScripts.new),
      iconSetsProvider.overrideWith(TestIconSets.new),
      clashProvidersProvider.overrideWith(TestClashProviders.new),
      mitmCaProvider.overrideWith(() => _TestMitmCa(certificate)),
      mitmTrustStoreProvider.overrideWithValue(null),
      tailnetDefaultHostnameProvider.overrideWith((_) async => 'mac-test'),
    ],
  );
  return ProviderScope.containerOf(
    tester.element(
      find.byType(
        resources ? MemberProfileResources : IosMemberAdvancedSettings,
      ),
    ),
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

void _ordered(WidgetTester tester, List<String> labels) {
  var top = double.negativeInfinity;
  for (final label in labels) {
    final next = tester.getTopLeft(find.text(label)).dy;
    expect(next, greaterThan(top), reason: label);
    top = next;
  }
}

void main() {
  late Directory home;
  setUp(() {
    final previous = navigationPort;
    navigationPort = navigation;
    addTearDown(() => navigationPort = previous);
  });
  setUpAll(() async {
    home = await Directory.systemTemp.createTemp('member-advanced-');
    await useAppPaths(home);
    await appPath.homeDirPath;
    globalState.appEnv = 'stable';
    globalState.packageInfo = PackageInfo(
      appName: appName,
      packageName: 'com.follow.clash',
      version: '0.9.6',
      buildNumber: '1',
    );
  });
  tearDownAll(() => home.delete(recursive: true));

  testWidgets('resources opens the upstream updater directly', (tester) async {
    final container = await _open(tester, ios: false);
    final l = currentAppLocalizations;
    await _tap(tester, l.resources, settle: false);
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
    expect(find.text(l.geoResources), findsOneWidget);
    for (final resource in GeoResource.values) {
      expect(find.text(resource.name), findsOneWidget);
    }
    final autoUpdate = container.read(patchClashConfigProvider).geoAutoUpdate;
    await _tap(tester, l.autoUpdate, settle: false);
    expect(container.read(patchClashConfigProvider).geoAutoUpdate, !autoUpdate);
    await _tap(tester, l.autoUpdate, settle: false);
    expect(container.read(patchClashConfigProvider).geoAutoUpdate, autoUpdate);
    await _back(tester);

    expect(find.text(l.network), findsOneWidget);
  });

  testWidgets('macOS core links expose every core tool and override', (
    tester,
  ) async {
    final container = await _open(tester, ios: false);
    final l = currentAppLocalizations;
    final strings = xboardL10n;
    await _tap(tester, l.general);
    expect(find.byType(IosMemberCoreSettings), findsOneWidget);
    for (final label in [l.core, 'Hosts', l.appendSystemDns]) {
      await tester.ensureVisible(find.text(label));
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text(l.addOverrideEntry), findsOneWidget);

    await _tap(tester, 'Hosts');
    expect(find.byType(MapEditView), findsOneWidget);
    await _back(tester);

    final appendSystemDns = container
        .read(networkSettingProvider)
        .appendSystemDns;
    await _tap(tester, l.appendSystemDns);
    expect(
      container.read(networkSettingProvider).appendSystemDns,
      !appendSystemDns,
    );
    await _tap(tester, l.appendSystemDns);
    expect(
      container.read(networkSettingProvider).appendSystemDns,
      appendSystemDns,
    );

    await _tap(tester, l.addOverrideEntry);
    for (final label in [l.testUrl, l.unifiedDelay, l.tcpConcurrent, 'IPv6']) {
      expect(find.text(label), findsOneWidget);
    }
    await _tap(tester, l.testUrl);
    expect(
      container.read(patchClashConfigProvider).generalOverrideKeys,
      contains(GeneralOverrideKey.testUrl),
    );
    await _back(tester);

    await _back(tester);
    await _tap(tester, l.network);
    expect(find.byType(IosMemberNetworkSettings), findsOneWidget);
    for (final label in [
      l.systemProxy,
      l.pacMode,
      l.bypassDomain,
      l.interfaceNameMode,
      l.bypassPrivateRoute,
      l.addOverrideEntry,
      l.disableKeepAlive,
      l.keepAliveIdle,
      l.keepAliveIntervalDesc,
    ]) {
      await tester.ensureVisible(find.text(label));
      expect(find.text(label), findsOneWidget);
    }
    await _back(tester);

    await _tap(tester, 'DNS');
    expect(find.byType(IosMemberDnsSettings), findsOneWidget);
    await _tap(tester, l.addOverrideEntry);
    for (final label in [
      l.options,
      'Fake-IP',
      'Nameserver',
      l.useHosts,
      l.useSystemHosts,
      l.respectRules,
      l.cacheAlgorithm,
    ]) {
      expect(find.text(label), findsWidgets);
    }
    await _tap(tester, l.useHosts);
    await _back(tester);
    expect(
      container.read(patchClashConfigProvider).dnsOverrideKeys,
      contains(DnsOverrideKey.useHosts),
    );
    final useHosts = container.read(patchClashConfigProvider).dns.useHosts;
    await _tap(tester, l.useHosts);
    expect(container.read(patchClashConfigProvider).dns.useHosts, !useHosts);
    final directDns = container.read(patchClashConfigProvider);
    final directUseSystemDns = usesSystemDirectDns(directDns);
    await _tap(tester, strings.directUseSystemDns);
    expect(
      usesSystemDirectDns(container.read(patchClashConfigProvider)),
      !directUseSystemDns,
    );
    await _back(tester);

    await _tap(tester, l.tailscale);
    expect(find.byType(TailscaleView), findsOneWidget);
    for (final label in [
      l.enableTailscale,
      l.tailnetProxy,
      l.acceptSubnetRoutes,
      l.exitNodeLanAccess,
      l.authKey,
    ]) {
      await tester.ensureVisible(find.text(label));
      expect(find.text(label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile resources keep the basic and advanced tools', (
    tester,
  ) async {
    await _open(tester, ios: false, resources: true);
    final l = currentAppLocalizations;
    final strings = xboardL10n;
    _ordered(tester, [
      l.resourcesBasic,
      l.addedRules,
      l.script,
      l.resourcesAdvanced,
      l.proxies,
      l.ruleProviders,
      l.filters,
      l.iconSets,
    ]);
    await _tap(tester, l.addedRules);
    expect(find.byType(IosMemberAdblockSettings), findsOneWidget);
    for (final label in [
      strings.manualRules,
      strings.remoteRuleSources,
      strings.adblockRules,
    ]) {
      await tester.ensureVisible(find.text(label).first);
      expect(find.text(label), findsWidgets);
    }
    await _back(tester);

    await _tap(tester, l.script);
    expect(find.byType(ScriptsView), findsOneWidget);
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

  testWidgets('iOS certificate actions follow the tunnel state', (
    tester,
  ) async {
    final container = await _open(tester);
    final l = currentAppLocalizations;
    expect(find.text('Connect VPN first'), findsOneWidget);
    expect(find.byType(MitmEnableItem), findsNothing);
    expect(find.byType(MitmCertificateItem), findsNothing);
    expect(find.text(l.options), findsOneWidget);
    container.read(iosTunnelStatusProvider.notifier).update('connected');
    await tester.pumpAndSettle();
    expect(find.byType(MitmCertificateItem), findsNothing);
    expect(find.text(l.options), findsOneWidget);
    container.read(coreStatusProvider.notifier).value = CoreStatus.connected;
    await tester.pumpAndSettle();
    expect(find.byType(MitmEnableItem), findsOneWidget);
    expect(find.byType(MitmCertificateItem), findsOneWidget);
    for (final label in [l.options, l.mitmModules, l.hostname]) {
      expect(find.text(label), findsOneWidget);
    }
    container.read(iosTunnelStatusProvider.notifier).update('disconnected');
    await tester.pumpAndSettle();
    expect(find.byType(MitmCertificateItem), findsNothing);
    expect(find.text(l.options), findsOneWidget);
  });

  testWidgets('existing certificate opens its details and export actions', (
    tester,
  ) async {
    final certificate = MitmCertificate(
      pem: 'test',
      fingerprint: 'AB:CD',
      subject: 'Test CA',
      notBefore: DateTime.utc(2026),
      notAfter: DateTime.utc(2036),
    );
    await _open(tester, ios: false, certificate: certificate);
    final l = currentAppLocalizations;
    await _tap(tester, l.certificate);
    _ordered(tester, [
      l.status,
      certificate.subject,
      l.validUntil(certificate.notAfter.show),
      'SHA-256',
      certificate.fingerprint,
      l.exportCertificate,
      l.regenerateCertificate,
    ]);
    expect(find.text(l.skipServerCertVerify), findsNothing);
    expect(find.text(l.installCertificate), findsNothing);
    expect(find.text(l.removeCertificate), findsNothing);
    await _back(tester);
  });

  testWidgets('macOS MITM page opens modules, hostnames and options', (
    tester,
  ) async {
    final container = await _open(tester, ios: false);
    final l = currentAppLocalizations;
    expect(find.byType(MitmEnableItem), findsOneWidget);
    expect(find.byType(MitmCertificateItem), findsOneWidget);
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
    expect(find.byType(ListEditorPage<String, String>), findsOneWidget);
    await _back(tester);

    await _tap(tester, l.certificate);
    expect(find.text(l.generateCertificate), findsOneWidget);
    await _back(tester);
    await _tap(tester, l.options);
    expect(find.byType(MitmOptionsView), findsOneWidget);
    expect(find.text(l.generateCertificate), findsNothing);
    for (final label in [
      l.skipServerCertVerify,
      l.blockQuic,
      l.http2,
      l.decryptUntrusted,
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    final before = container.read(patchClashConfigProvider).mitm;
    for (final label in [
      l.skipServerCertVerify,
      l.blockQuic,
      l.http2,
      l.decryptUntrusted,
    ]) {
      await _tap(tester, label);
    }
    expect(
      container.read(patchClashConfigProvider).mitm,
      before.copyWith(
        skipServerCertVerify: !before.skipServerCertVerify,
        autoQuicBlock: !before.autoQuicBlock,
        h2: !before.h2,
        decryptUntrusted: !before.decryptUntrusted,
      ),
    );
    expect(tester.takeException(), isNull);
  });

  _settingsCases();
}
