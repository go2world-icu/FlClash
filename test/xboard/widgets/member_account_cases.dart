part of 'ios_member_panel_test.dart';

void _accountCases() {
  test('only an owned or matching stored subscription can start', () async {
    final home = await Directory.systemTemp.createTemp('toworld-ios-panel');
    addTearDown(() => home.delete(recursive: true));
    await useAppPaths(home);
    const manual = Profile(
      id: 11,
      autoUpdateDuration: Duration.zero,
      url: 'https://unrelated.example.test/profile',
    );
    final file = await manual.file;
    await file.parent.create(recursive: true);
    await file.writeAsString('proxies: []');
    final storage = XBoardStorageService(FakeStorage());

    Future<Profile?> verifiedProfile() async {
      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          xboardUserProvider.overrideWith(() => FakeUserAuthNotifier(_member)),
          subscriptionInfoProvider.overrideWithBuild((_, _) => _plan),
          currentProfileProvider.overrideWithValue(manual),
        ],
      );
      final listener = container.listen(iosManagedProfileProvider, (_, _) {});
      try {
        return await container.read(iosManagedProfileProvider.future);
      } finally {
        listener.close();
        container.dispose();
      }
    }

    expect(await verifiedProfile(), isNull);
    await storage.setOwnedProfileIds('someone-else@example.test', [manual.id]);
    expect(await verifiedProfile(), isNull);
    await storage.setOwnedProfileIds(_email, [manual.id]);
    expect(await verifiedProfile(), manual);
    await file.writeAsString('');
    expect(await verifiedProfile(), isNull);
    await file.delete();
    expect(await verifiedProfile(), isNull);
    expect(await file.exists(), isFalse);
  });

  test(
    'automatic lines and nodes are offered without direct or policy groups',
    () {
      const node = Proxy(name: 'Hong Kong', type: 'Shadowsocks');
      const automatic = Proxy(name: 'Fastest', type: 'URLTest');
      const direct = Proxy(name: 'DIRECT', type: 'Direct');
      const global = Group(
        name: 'GLOBAL',
        type: GroupType.Selector,
        all: [node],
      );
      const group = Group(
        name: 'ToWorld',
        type: GroupType.Selector,
        all: [automatic, node, direct],
      );
      const autoGroup = Group(
        name: 'Fastest',
        type: GroupType.URLTest,
        all: [node],
      );

      final lines = iosManagedLines([global, group, autoGroup]);
      expect(lines?.group, group);
      expect(lines?.options, [automatic, node]);
      expect(hasActiveIosPlan(_plan, null), isTrue);
      expect(
        hasActiveIosPlan(
          _plan.copyWith(downloadedBytes: _plan.transferLimit),
          null,
        ),
        isFalse,
      );
    },
  );

  testWidgets('shows the member home and keeps a manual profile disconnected', (
    tester,
  ) async {
    await pumpXboard(
      tester,
      const XBoardIosShell(),
      size: const Size(390, 844),
      overrides: [
        ...xboardBaseOverrides(),
        xboardUserProvider.overrideWith(() => FakeUserAuthNotifier(_member)),
        subscriptionInfoProvider.overrideWithBuild((_, _) => _plan),
        noticeProvider.overrideWith(
          () => FakeNoticeNotifier(const NoticeState()),
        ),
        iosManagedProfileProvider.overrideWith((_) => null),
        currentProfileProvider.overrideWithValue(null),
        selectedMapProvider.overrideWithValue(const {}),
        initProvider.overrideWithBuild((_, _) => true),
      ],
    );
    await tester.pumpAndSettle();
    expect(find.text('Member Plan'), findsOneWidget);
    expect(find.text('8.00 GB'), findsOneWidget);
    final connect = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Connect'),
    );
    expect(connect.onPressed, isNull);

    await tester.tap(find.text('Connection health'));
    await tester.pumpAndSettle();
    expect(find.text('Waiting for the VPN'), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(XBoardIosShell)),
    );
    container.read(iosTunnelStatusProvider.notifier).update('connected');
    await tester.pumpAndSettle();
    expect(find.text('Select a managed line to check'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('shows notices and keeps refresh available after a sync', (
    tester,
  ) async {
    const profile = Profile(id: 12, autoUpdateDuration: Duration.zero);
    await pumpXboard(
      tester,
      const XBoardIosShell(),
      overrides: [
        ...xboardBaseOverrides(),
        xboardUserProvider.overrideWith(() => FakeUserAuthNotifier(_member)),
        subscriptionInfoProvider.overrideWithBuild((_, _) => _plan),
        iosManagedProfileProvider.overrideWith((_) => profile),
        currentProfileProvider.overrideWithValue(profile),
        initProvider.overrideWithBuild((_, _) => true),
        noticeProvider.overrideWith(
          () => FakeNoticeNotifier(
            NoticeState(
              notices: [
                DomainNotice(
                  id: 1,
                  title: 'Service notice',
                  content: 'Maintenance is scheduled.',
                  createdAt: DateTime(2026),
                  updatedAt: DateTime(2026),
                ),
              ],
            ),
          ),
        ),
        profileImportProvider.overrideWith(_ImportNotifier.new),
      ],
    );
    final refresh = find.widgetWithText(
      TextButton,
      'Refresh membership and configuration',
    );
    expect(find.text('Service notice', findRichText: true), findsOneWidget);
    expect(tester.widget<TextButton>(refresh).onPressed, isNotNull);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(XBoardIosShell)),
    );
    (container.read(profileImportProvider.notifier) as _ImportNotifier).fail();
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Could not sync the membership configuration. Try refreshing again.',
      ),
      findsOneWidget,
    );
    expect(tester.widget<TextButton>(refresh).onPressed, isNotNull);
  });

  testWidgets('member refresh reports success after syncing', (tester) async {
    final user = _RefreshUserAuthNotifier();
    const profile = Profile(id: 12, autoUpdateDuration: Duration.zero);
    await pumpXboard(
      tester,
      const XBoardIosShell(),
      overrides: [
        ...xboardBaseOverrides(),
        xboardUserProvider.overrideWith(() => user),
        subscriptionInfoProvider.overrideWithBuild((_, _) => _plan),
        iosManagedProfileProvider.overrideWith((_) => profile),
        currentProfileProvider.overrideWithValue(profile),
        initProvider.overrideWithBuild((_, _) => true),
        noticeProvider.overrideWith(
          () => FakeNoticeNotifier(const NoticeState()),
        ),
        profileImportProvider.overrideWith(_ImportNotifier.new),
      ],
    );

    await tester.tap(
      find.widgetWithText(TextButton, 'Refresh membership and configuration'),
    );
    await tester.pumpAndSettle();

    expect(user.calls, 1);
    expect(
      find.text('Membership and configuration refreshed.'),
      findsOneWidget,
    );
  });

  testWidgets('member refresh reports a failed sync', (tester) async {
    final user = _RefreshUserAuthNotifier(result: false);
    const profile = Profile(id: 12, autoUpdateDuration: Duration.zero);
    await pumpXboard(
      tester,
      const XBoardIosShell(),
      overrides: [
        ...xboardBaseOverrides(),
        xboardUserProvider.overrideWith(() => user),
        subscriptionInfoProvider.overrideWithBuild((_, _) => _plan),
        iosManagedProfileProvider.overrideWith((_) => profile),
        currentProfileProvider.overrideWithValue(profile),
        initProvider.overrideWithBuild((_, _) => true),
        noticeProvider.overrideWith(
          () => FakeNoticeNotifier(const NoticeState()),
        ),
        profileImportProvider.overrideWith(_ImportNotifier.new),
      ],
    );

    await tester.tap(
      find.widgetWithText(TextButton, 'Refresh membership and configuration'),
    );
    await tester.pumpAndSettle();

    expect(user.calls, 1);
    expect(
      find.text(
        'Could not sync the membership configuration. Try refreshing again.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('member refresh reports an unexpected failure', (tester) async {
    final user = _RefreshUserAuthNotifier(
      error: StateError('membership unavailable'),
    );
    const profile = Profile(id: 12, autoUpdateDuration: Duration.zero);
    await pumpXboard(
      tester,
      const XBoardIosShell(),
      overrides: [
        ...xboardBaseOverrides(),
        xboardUserProvider.overrideWith(() => user),
        subscriptionInfoProvider.overrideWithBuild((_, _) => _plan),
        iosManagedProfileProvider.overrideWith((_) => profile),
        currentProfileProvider.overrideWithValue(profile),
        initProvider.overrideWithBuild((_, _) => true),
        noticeProvider.overrideWith(
          () => FakeNoticeNotifier(const NoticeState()),
        ),
        profileImportProvider.overrideWith(_ImportNotifier.new),
      ],
    );

    await tester.tap(
      find.widgetWithText(TextButton, 'Refresh membership and configuration'),
    );
    await tester.pumpAndSettle();

    expect(user.calls, 1);
    expect(
      find.text(
        'Could not sync the membership configuration. Try refreshing again.',
      ),
      findsWidgets,
    );
  });

  testWidgets(
    'managed sign-in asks the member to read the privacy information',
    (tester) async {
      await pumpXboard(
        tester,
        const XBoardIosShell(),
        overrides: [
          ...xboardBaseOverrides(),
          xboardUserProvider.overrideWith(
            () =>
                FakeUserAuthNotifier(const UserAuthState(isInitialized: true)),
          ),
        ],
      );
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      final signIn = find.widgetWithText(
        material.FilledButton,
        'Sign in and sync',
      );
      expect(tester.widget<material.FilledButton>(signIn).onPressed, isNull);
      await tester.tap(find.byType(material.Checkbox));
      await tester.pumpAndSettle();
      expect(tester.widget<material.FilledButton>(signIn).onPressed, isNotNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );

  testWidgets('opens the member website and shows read-only commissions', (
    tester,
  ) async {
    globalState.packageInfo = PackageInfo(
      appName: 'ToWorld',
      packageName: 'com.toworld',
      version: '0.9.4',
      buildNumber: '2026111901',
    );
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final website = Uri.parse('https://example.test/');

    await pumpXboard(
      tester,
      const XBoardIosShell(),
      overrides: [
        ...xboardBaseOverrides(),
        xboardUserProvider.overrideWith(() => FakeUserAuthNotifier(_member)),
        subscriptionInfoProvider.overrideWithBuild(
          (_, _) => _plan.copyWith(
            expiredAt: DateTime.now().add(const Duration(days: 8)),
          ),
        ),
        iosMembershipWebsiteProvider.overrideWithValue(website),
        iosManagedProfileProvider.overrideWith((_) => null),
        inviteProvider.overrideWith(_MemberInviteNotifier.new),
      ],
    );
    final connectionBackground = tester
        .widgetList<DecoratedBox>(
          find.ancestor(
            of: find.text('Not connected'),
            matching: find.byType(DecoratedBox),
          ),
        )
        .map((box) => box.decoration)
        .whereType<ShapeDecoration>()
        .firstWhere((decoration) => decoration.gradient != null)
        .gradient;
    final renewButton = find.text('Renew on website');
    await tester.ensureVisible(renewButton);
    await tester.tap(renewButton);
    await tester.pumpAndSettle();
    expect(calls.single.method, 'launch');
    expect(calls.single.arguments['url'], website.toString());
    expect(calls.single.arguments['useWebView'], false);
    expect(find.text('Member Plan'), findsOneWidget);

    await tester.tap(find.text('My'));
    await tester.pumpAndSettle();
    expect(find.text('Renew on website'), findsOneWidget);
    await tester.tap(find.text('Invite and earn'));
    await tester.pumpAndSettle();
    expect(find.text('¥48.00'), findsOneWidget);
    expect(find.text('TO+WORLD'), findsOneWidget);
    final commissionBackground = tester
        .widgetList<DecoratedBox>(
          find.ancestor(
            of: find.text('¥48.00'),
            matching: find.byType(DecoratedBox),
          ),
        )
        .map((box) => box.decoration)
        .whereType<ShapeDecoration>()
        .firstWhere((decoration) => decoration.gradient != null)
        .gradient;
    expect(commissionBackground, connectionBackground);
    expect(find.byType(material.BackButtonIcon), findsNothing);
    expect(find.text(xboardL10n.transferToWallet), findsNothing);
    expect(find.text(xboardL10n.withdrawCommission), findsNothing);
    await tester.tap(find.text('Share invitation'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<QrCodeView>(find.byType(QrCodeView)).data,
      'https://example.test/login#/register?code=TO%2BWORLD',
    );
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Commission details'));
    await tester.pumpAndSettle();
    expect(find.textContaining(xboardL10n.orderNumber('TW01')), findsOneWidget);
    expect(find.text('+¥24.00'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('TO+WORLD'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('About ToWorld'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
