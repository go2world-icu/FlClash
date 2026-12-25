part of 'ios_member_panel_test.dart';

void _networkCases() {
  test(
    'other platforms keep network settings when starting through shared setup',
    () async {
      const profile = Profile(id: 42, autoUpdateDuration: Duration.zero);
      final gateway = _Gateway();
      when(() => gateway.setRunning(true)).thenAnswer((_) async => true);
      when(() => gateway.setRunning(false)).thenAnswer((_) async => true);
      final container = ProviderContainer(
        overrides: [
          memberUsesIosTunnelProvider.overrideWithValue(false),
          flClashGatewayProvider.overrideWithValue(gateway),
          xboardUserProvider.overrideWith(() => FakeUserAuthNotifier(_member)),
          subscriptionInfoProvider.overrideWithBuild((_, _) => _plan),
          iosManagedProfileProvider.overrideWith((_) => profile),
          currentProfileProvider.overrideWithValue(profile),
          initProvider.overrideWithBuild((_, _) => false),
        ],
      );
      addTearDown(container.dispose);

      container
          .read(networkSettingProvider.notifier)
          .update((state) => state.copyWith(systemProxy: false));
      container
          .read(patchClashConfigProvider.notifier)
          .update(
            (state) => state.copyWith(
              mode: Mode.global,
              allowLan: true,
              externalController: ExternalControllerStatus.open,
              tun: state.tun.copyWith(enable: false),
            ),
          );
      final before = container.read(patchClashConfigProvider);
      final vpnBefore = container.read(vpnSettingProvider);
      final connection = container.read(iosManagedConnectionProvider);
      expect(await connection.setRunning(true), isTrue);
      expect(container.read(patchClashConfigProvider), before);
      expect(container.read(vpnSettingProvider), vpnBefore);
      expect(container.read(networkSettingProvider).systemProxy, isFalse);
      expect(await connection.setRunning(false), isTrue);
      container
          .read(networkSettingProvider.notifier)
          .update((state) => state.copyWith(systemProxy: true));
      expect(await connection.setRunning(true), isTrue);
      expect(container.read(networkSettingProvider).systemProxy, isTrue);
      verify(() => gateway.setRunning(true)).called(2);
      verify(() => gateway.setRunning(false)).called(1);
    },
  );

  test(
    'other platforms check the shared Core without an iOS channel',
    () async {
      final core = _Core();
      when(
        () => core.api.engineStatus(),
      ).thenAnswer((_) async => const EngineStatus(state: EngineState.running));
      final container = ProviderContainer(
        overrides: [
          memberUsesIosTunnelProvider.overrideWithValue(false),
          isStartProvider.overrideWithValue(true),
          coreStatusProvider.overrideWithBuild((_, _) => CoreStatus.connected),
          coreHandlerProvider.overrideWithValue(CoreController.scoped(core)),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(memberConnectionStatusProvider), 'connected');
      final health = await container.read(memberCoreHealthProvider.future);
      expect(health.channelReady, isTrue);
      expect(health.coreReady, isTrue);
      verify(() => core.api.engineStatus()).called(1);
    },
  );

  testWidgets('rule manager adds a manual rule and shows remote sources', (
    tester,
  ) async {
    final previousDatabase = db.database;
    final testDatabase = db.Database(NativeDatabase.memory());
    db.database = testDatabase;
    SharedPreferences.setMockInitialValues({});
    addTearDown(() async {
      db.database = previousDatabase;
      await testDatabase.close();
    });

    await pumpXboard(tester, const IosMemberAdblockSettings());
    await tester.pumpAndSettle();

    expect(find.text('Rule management'), findsOneWidget);
    expect(find.text('Excluded domains'), findsNothing);
    expect(find.text(currentAppLocalizations.quickActions), findsOneWidget);
    expect(find.text('Manual rules'), findsOneWidget);
    expect(find.text('Remote rule sources'), findsOneWidget);
    expect(find.text('Import from URL'), findsOneWidget);
    expect(find.text('Home DNS Adblock'), findsWidgets);
    expect(find.text('Rule source'), findsOneWidget);
    expect(find.text('Update rules'), findsNothing);
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Match type'), findsOneWidget);
    await tester.enterText(find.byType(prism.TextFormField), 'example.com');
    expect(
      tester
          .widget<EditableText>(find.byType(EditableText).last)
          .controller
          .text,
      'example.com',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Add rule'), findsNothing);
    expect(find.text('Check the match value and action'), findsNothing);
    expect(
      (await testDatabase.rulesDao.queryGlobalRules().get()).single.rawValue,
      'DOMAIN-SUFFIX,example.com,DIRECT',
    );
    final l = currentAppLocalizations;
    await tester.tap(find.text(l.quickActions));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.rulePresetBlockQuic));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(l.confirm));
    await tester.pumpAndSettle();
    final rules = await testDatabase.rulesDao.queryGlobalRules().get();
    expect(rules, hasLength(2));
    expect(rules.first.rawValue, contains('DST-PORT,443'));
    expect(rules.last.rawValue, 'DOMAIN-SUFFIX,example.com,DIRECT');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('other platforms show the member shell from shared Core state', (
    tester,
  ) async {
    await pumpXboard(
      tester,
      const XBoardIosShell(),
      size: const Size(390, 844),
      overrides: [
        ...xboardBaseOverrides(iosTunnel: false),
        xboardUserProvider.overrideWith(() => FakeUserAuthNotifier(_member)),
        subscriptionInfoProvider.overrideWithBuild((_, _) => _plan),
        iosManagedProfileProvider.overrideWith((_) => null),
        currentProfileProvider.overrideWithValue(null),
        initProvider.overrideWithBuild((_, _) => true),
        isStartProvider.overrideWithValue(true),
      ],
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(XBoardIosShell)),
    );
    container.read(coreStatusProvider.notifier).value = CoreStatus.connected;
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(IosHomeTab)).width, 390);
    tester.view.physicalSize = const Size(1280, 880);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(IosHomeTab)).width, 1280);
    expect(find.text('ToWorld'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName == 'assets/images/icon.png',
      ),
      findsOneWidget,
    );
    expect(find.text('VPN connected'), findsNothing);
    expect(find.text('Connected'), findsOneWidget);
    await tester.tap(find.text('Connection health'));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(IosHealthTab)).width, 1280);
    final checklist = find.text('Connection checklist');
    final exit = find.text('Exit verification');
    expect(tester.getTopLeft(exit).dx, greaterThan(640));
    expect(tester.getTopLeft(checklist).dx, lessThan(640));
    container.read(serviceFaultsProvider.notifier).value = const [
      ServiceFault(
        service: FaultService.mixed,
        address: '127.0.0.1:7890',
        reason: FaultReason.addressInUse,
        message: 'Address already in use',
      ),
    ];
    await tester.pumpAndSettle();
    expect(find.textContaining('127.0.0.1:7890'), findsOneWidget);
    container.read(serviceFaultsProvider.notifier).value = const [];
    await tester.pumpAndSettle();
    expect(find.textContaining('127.0.0.1:7890'), findsNothing);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(exit).dy,
      greaterThan(tester.getTopLeft(checklist).dy),
    );
    expect(find.text('VPN tunnel'), findsNothing);
    expect(find.text('Connection'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop home exposes independent proxy and TUN switches', (
    tester,
  ) async {
    await pumpXboard(
      tester,
      const IosHomeTab(),
      overrides: [
        ...xboardBaseOverrides(iosTunnel: false),
        iosManagedProfileProvider.overrideWith((_) => null),
      ],
    );
    final context = tester.element(find.byType(IosHomeTab));
    final container = ProviderScope.containerOf(context);
    final app = AppLocalizations.of(context);
    container
        .read(networkSettingProvider.notifier)
        .update((state) => state.copyWith(systemProxy: false));
    container
        .read(patchClashConfigProvider.notifier)
        .update((state) => state.copyWith.tun(enable: false));
    await tester.pumpAndSettle();
    expect(find.text(app.systemProxy), findsOneWidget);
    expect(find.text(app.tun), findsOneWidget);
    await tester.tap(find.text(app.systemProxy));
    await tester.pumpAndSettle();
    expect(container.read(networkSettingProvider).systemProxy, isTrue);
    expect(container.read(patchClashConfigProvider).tun.enable, isFalse);
    await tester.tap(find.text(app.tun));
    await tester.pumpAndSettle();
    expect(container.read(patchClashConfigProvider).tun.enable, isTrue);
    final proxyRow = find.ancestor(
      of: find.text(app.systemProxy),
      matching: find.byType(prism.DecorationListItem),
    );
    await tester.tap(
      find.descendant(of: proxyRow, matching: find.byType(prism.Switch)),
    );
    await tester.pumpAndSettle();
    expect(container.read(networkSettingProvider).systemProxy, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('iOS network settings omit the VPN and system proxy rows', (
    tester,
  ) async {
    await pumpXboard(
      tester,
      const IosMemberNetworkSettings(),
      overrides: xboardBaseOverrides(),
    );
    expect(find.text('VPN'), findsNothing);
    expect(find.text('System proxy'), findsNothing);
    expect(find.text('Bypass domain'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home opens route mode and switches between rule and global', (
    tester,
  ) async {
    await pumpXboard(
      tester,
      const IosHomeTab(),
      overrides: [
        ...xboardBaseOverrides(iosTunnel: false),
        iosManagedProfileProvider.overrideWith((_) => null),
      ],
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(IosHomeTab)),
    );
    await tester.tap(find.text('Route mode'));
    await tester.pumpAndSettle();
    expect(find.byType(IosMemberRouteMode), findsOneWidget);
    await tester.tap(find.text('Global mode'));
    await tester.pumpAndSettle();
    expect(container.read(patchClashConfigProvider).mode, Mode.global);
    await tester.tap(find.text('Rule mode'));
    await tester.pumpAndSettle();
    expect(container.read(patchClashConfigProvider).mode, Mode.rule);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });

  test('global mode prefers an automatic group offered by GLOBAL', () {
    const node = Proxy(name: 'Node', type: 'Shadowsocks');
    const auto = Proxy(name: 'Fastest', type: 'URLTest');
    const fallback = Proxy(name: 'Backup', type: 'Fallback');
    const groups = [
      Group(
        name: 'GLOBAL',
        type: GroupType.Selector,
        all: [node, fallback, auto],
      ),
      Group(name: 'Backup', type: GroupType.Fallback, all: [node]),
      Group(name: 'Fastest', type: GroupType.URLTest, all: [node]),
    ];
    expect(memberAutomaticGlobalProxy(groups), 'Fastest');
    expect(memberAutomaticGlobalProxy(groups.skip(1).toList()), isNull);
  });

  testWidgets('global mode picks automatic after groups finish loading', (
    tester,
  ) async {
    final gateway = _Gateway();
    when(
      () => gateway.selectProxy(groupName: 'GLOBAL', proxyName: 'Fastest'),
    ).thenAnswer((_) async {});
    await pumpXboard(
      tester,
      const IosHomeTab(),
      overrides: [
        ...xboardBaseOverrides(iosTunnel: true),
        flClashGatewayProvider.overrideWithValue(gateway),
        iosManagedProfileProvider.overrideWith((_) => null),
      ],
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(IosHomeTab)),
    );
    container
        .read(patchClashConfigProvider.notifier)
        .update((state) => state.copyWith(mode: Mode.global));
    container.read(iosTunnelStatusProvider.notifier).update('connected');
    await tester.pump();
    container.read(groupsProvider.notifier).value = const [
      Group(
        name: 'GLOBAL',
        type: GroupType.Selector,
        all: [Proxy(name: 'Fastest', type: 'URLTest')],
      ),
      Group(name: 'Fastest', type: GroupType.URLTest),
    ];
    await tester.pump();
    verify(
      () => gateway.selectProxy(groupName: 'GLOBAL', proxyName: 'Fastest'),
    ).called(1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('desktop MTU writes an active TUN override', (tester) async {
    await pumpXboard(
      tester,
      const IosMemberNetworkSettings(),
      overrides: xboardBaseOverrides(iosTunnel: false),
    );
    final context = tester.element(find.byType(IosMemberNetworkSettings));
    final container = ProviderScope.containerOf(context);
    final l = AppLocalizations.of(context);
    expect(find.text(l.systemProxy), findsOneWidget);
    expect(find.text(l.pacMode), findsOneWidget);
    await tester.tap(find.text(l.addOverrideEntry));
    await tester.pumpAndSettle();
    await tester.tap(find.text('MTU'));
    await tester.pumpAndSettle();
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();
    await tester.tap(find.text('MTU'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(prism.TextField), '1400');
    await tester.tap(find.text(AppLocalizations.of(context).submit));
    await tester.pumpAndSettle();
    final patch = container.read(patchClashConfigProvider);
    expect(patch.tunOverride.mtu, 1400);
    expect(patch.tunOverrideKeys, contains(TunOverrideKey.mtu));
    expect(tester.takeException(), isNull);
  });

  for (final mode in [prism.ThemeMode.light, prism.ThemeMode.dark]) {
    testWidgets('member navigation stays readable in ${mode.name} mode', (
      tester,
    ) async {
      globalState.packageInfo = PackageInfo(
        appName: 'ToWorld',
        packageName: 'com.toworld',
        version: '0.9.4',
        buildNumber: '2026111904',
      );
      var selectedLine = 'Hong Kong 01';
      await tester.pumpWidget(
        TestApp(
          themeMode: mode,
          overrides: [
            ...xboardBaseOverrides(),
            xboardUserProvider.overrideWith(
              () => FakeUserAuthNotifier(_member),
            ),
            subscriptionInfoProvider.overrideWithBuild((_, _) => _plan),
            iosManagedProfileProvider.overrideWith((_) => null),
            iosSelectedLineProvider.overrideWith((_) => selectedLine),
            inviteProvider.overrideWith(_MemberInviteNotifier.new),
          ],
          child: const XBoardMaterialTheme(child: XBoardIosShell()),
        ),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(XBoardIosShell)),
      );
      Finder flag(String value) => find.byWidgetPredicate(
        (widget) => widget is prism.EmojiText && widget.text == value,
      );
      expect(flag('🇭🇰'), findsOneWidget);
      selectedLine = 'Singapore 01';
      container.invalidate(iosSelectedLineProvider);
      await tester.pumpAndSettle();
      expect(flag('🇭🇰'), findsNothing);
      expect(flag('🇸🇬'), findsOneWidget);

      void expectReadableBar(String title) {
        final titleContext = tester.element(find.text(title));
        final colors = prism.Theme.of(titleContext).colorScheme;
        final titleColor = DefaultTextStyle.of(titleContext).style.color!;
        final back = find.descendant(
          of: find.byTooltip('Back'),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is GlyphIcon && widget.glyph == AppGlyphs.arrowBack,
          ),
        );
        expect(titleColor, colors.onSurface);
        expect(IconTheme.of(tester.element(back)).color, colors.onSurface);
        final foreground = titleColor.computeLuminance();
        final background = prism.SurfaceLevel.page
            .colorOf(colors)
            .computeLuminance();
        final contrast = foreground > background
            ? (foreground + 0.05) / (background + 0.05)
            : (background + 0.05) / (foreground + 0.05);
        expect(contrast, greaterThanOrEqualTo(4.5));
      }

      await tester.tap(find.text('Singapore 01'));
      await tester.pumpAndSettle();
      expectReadableBar('Managed lines');
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('My'));
      await tester.pumpAndSettle();
      final app = AppLocalizations.of(
        tester.element(find.byType(XBoardIosShell)),
      );
      for (final (choice, expected) in [
        (app.dark, prism.ThemeMode.dark),
        (app.light, prism.ThemeMode.light),
        (app.auto, prism.ThemeMode.system),
      ]) {
        await tester.ensureVisible(find.text(app.themeMode));
        await tester.tap(find.text(app.themeMode));
        await tester.pumpAndSettle();
        await tester.tap(find.text(choice).last);
        await tester.pumpAndSettle();
        expect(container.read(themeSettingProvider).themeMode, expected);
      }
      final invite = find.text('Invite and earn');
      await tester.scrollUntilVisible(invite, -100);
      await Scrollable.ensureVisible(tester.element(invite), alignment: 0.4);
      await tester.pumpAndSettle();
      await tester.tap(invite);
      await tester.pumpAndSettle();
      expectReadableBar('Invite and earn');
      await tester.tap(find.text('Commission details'));
      await tester.pumpAndSettle();
      expectReadableBar('Commission details');
      expect(tester.takeException(), isNull);
    });
  }
}
