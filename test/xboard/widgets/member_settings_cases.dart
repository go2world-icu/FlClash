part of 'member_advanced_settings_test.dart';

void _settingsCases() {
  testWidgets('macOS settings and other groups stay at the tools level', (
    tester,
  ) async {
    final container = await _open(tester, ios: false);
    final l = currentAppLocalizations;
    for (final label in [
      l.settings,
      l.language,
      l.theme,
      l.hotkeyManagement,
      l.backupAndRestore,
      l.general,
      l.other,
      l.disclaimer,
      l.about,
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text(l.accessControl), findsNothing);
    expect(find.text(l.developerMode), findsNothing);
    expect(
      tester
          .widgetList<ListHeader>(find.byType(ListHeader))
          .map((h) => h.title),
      [l.coreGroup, l.mitm, l.settings, l.other],
    );
    for (final label in [
      l.script,
      l.addedRules,
      l.profileResources,
      'Hosts',
      l.appendSystemDns,
    ]) {
      expect(find.text(label), findsNothing);
    }
    _ordered(tester, [
      l.resources,
      l.coreGroup,
      l.network,
      'DNS',
      l.tailscale,
      l.mitm,
      l.httpsDecryption,
      l.certificate,
      l.mitmModules,
      l.hostname,
      l.options,
      l.settings,
      l.language,
      l.theme,
      l.hotkeyManagement,
      l.backupAndRestore,
      l.general,
      l.other,
      l.disclaimer,
      l.about,
    ]);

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

    await _tap(tester, l.disclaimer);
    expect(find.byType(DisclaimerView), findsOneWidget);
    await _back(tester);

    await _tap(tester, l.about);
    expect(find.byType(AboutView), findsOneWidget);
    await _back(tester);

    container
        .read(appSettingProvider.notifier)
        .update((state) => state.copyWith(developerMode: true));
    await tester.pumpAndSettle();
    _ordered(tester, [l.other, l.disclaimer, l.developerMode, l.about]);
    await _tap(tester, l.developerMode);
    expect(find.byType(DeveloperView), findsOneWidget);
    await _back(tester);

    await _tap(tester, l.general);
    expect(find.byType(IosMemberGeneralSettings), findsOneWidget);
    _ordered(tester, [
      l.startupAndBackground,
      l.requests,
      l.inbound,
      l.connection,
      l.core,
      l.logsAndDiagnostics,
    ]);
    expect(find.text(l.requests), findsOneWidget);
    expect(find.text(l.inbound), findsOneWidget);
    expect(find.text(l.connection), findsOneWidget);
    expect(find.text(l.logsAndDiagnostics), findsOneWidget);
    expect(find.text(l.appendSystemDns), findsOneWidget);
    expect(find.text('Hosts'), findsOneWidget);
    for (final label in [
      l.autoLaunch,
      l.silentLaunch,
      l.autoRun,
      l.onDemand,
      l.minimizeOnExit,
      l.userAgent,
      l.checkCertificate,
      l.port,
      l.allowLan,
      l.externalController,
      l.authentication,
      l.delayTestTimeout,
      l.trafficUsage,
      l.alwaysFindProcess,
      l.autoCloseConnections,
      l.onlyStatisticsProxy,
      l.logcat,
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text(l.externalControllerSecret), findsNothing);
    expect(find.text(l.externalControllerCors), findsNothing);
    expect(find.text(l.account), findsNothing);
    expect(find.text(l.password), findsNothing);

    await _tap(tester, l.externalController);
    expect(find.text(l.externalControllerSecret), findsOneWidget);
    expect(find.text(l.externalControllerCors), findsOneWidget);
    await _tap(tester, l.externalController);
    expect(find.text(l.externalControllerSecret), findsNothing);

    await _tap(tester, l.authentication);
    expect(find.text(l.account), findsOneWidget);
    expect(find.text(l.password), findsOneWidget);
    await _tap(tester, l.authentication);
    expect(find.text(l.account), findsNothing);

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

  testWidgets('mobile tools follow capture, log and window changes', (
    tester,
  ) async {
    final container = await _open(tester);
    final l = currentAppLocalizations;
    container.read(viewSizeProvider.notifier).value = const Size(390, 844);
    container
        .read(appSettingProvider.notifier)
        .update((s) => s.copyWith(openLogs: true, trafficStatistics: true));
    await tester.pumpAndSettle();
    _ordered(tester, [
      l.requests,
      l.resources,
      l.logs,
      l.trafficUsage,
      l.coreGroup,
    ]);
    for (final (label, page) in [
      (l.requests, RequestsView),
      (l.logs, LogsView),
      (l.trafficUsage, UsageView),
    ]) {
      await _tap(tester, label, settle: false);
      expect(find.byType(page), findsOneWidget);
      await _back(tester);
    }
    container
        .read(patchClashConfigProvider.notifier)
        .update((s) => s.copyWith.mitm(enable: true, capture: true));
    container
        .read(appSettingProvider.notifier)
        .update((s) => s.copyWith(openLogs: false));
    await tester.pumpAndSettle();
    expect(find.text(l.requests), findsNothing);
    expect(find.text(l.logs), findsNothing);
    container.read(viewSizeProvider.notifier).value = const Size(1200, 800);
    await tester.pumpAndSettle();
    expect(find.text(l.trafficUsage), findsNothing);
    expect(find.text(l.resources), findsOneWidget);
  });

  testWidgets('Android access and VPN rows stay in their upstream groups', (
    tester,
  ) async {
    await _open(tester, ios: false, android: true);
    final l = currentAppLocalizations;
    _ordered(tester, [
      l.coreGroup,
      l.network,
      'DNS',
      l.accessControl,
      l.tailscale,
      l.mitm,
    ]);
    expect(find.text(l.hotkeyManagement), findsNothing);
    await _tap(tester, l.network);
    _ordered(tester, [
      l.systemProxy,
      l.bypassDomain,
      l.allowBypass,
      l.vpnAddress('IPv4'),
      'IPv6',
      l.vpnAddress('IPv6'),
      l.dnsHijacking,
      l.tun,
      'MTU',
      l.congestionController,
    ]);
  });

  testWidgets('iOS settings groups hide unsupported platform rows', (
    tester,
  ) async {
    await _open(tester, ios: true);
    final l = currentAppLocalizations;
    expect(find.text(l.settings), findsOneWidget);
    expect(find.text(l.language), findsOneWidget);
    expect(find.text(l.theme), findsOneWidget);
    expect(find.text(l.backupAndRestore), findsOneWidget);
    expect(find.text(l.general), findsOneWidget);
    expect(find.text(l.hotkeyManagement), findsNothing);
    expect(find.text(l.accessControl), findsNothing);
    expect(find.text(l.disclaimer), findsOneWidget);
    expect(find.text(l.about), findsOneWidget);
    expect(find.text(l.developerMode), findsNothing);
    await _tap(tester, l.general);
    expect(find.byType(IosMemberGeneralSettings), findsOneWidget);
    expect(find.text(l.startupAndBackground), findsNothing);
    expect(find.text(l.alwaysFindProcess), findsNothing);
    expect(find.text(l.autoLaunch), findsNothing);
    for (final label in [l.userAgent, l.allowLan, l.trafficUsage, l.logcat]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text(l.appendSystemDns), findsOneWidget);
    expect(find.text('Hosts'), findsOneWidget);
  });

  testWidgets('iOS Tailscale keeps tunnel-dependent controls available', (
    tester,
  ) async {
    await _open(tester, ios: true);
    final l = currentAppLocalizations;
    await _tap(tester, l.tailscale);
    expect(find.byType(TailscaleView), findsOneWidget);
    expect(find.text(l.enableTailscale), findsOneWidget);
    _ordered(tester, [
      l.tailnetRouting,
      l.acceptSubnetRoutes,
      l.exitNodeLanAccess,
      l.tailnetInboundPorts,
      l.signIn,
    ]);
    expect(find.text(l.meshTunOffNote), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
