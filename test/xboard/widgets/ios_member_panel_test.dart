import 'dart:async';
import 'dart:io';

import 'package:fl_clash/common/app_localizations.dart';
import 'package:fl_clash/common/app_ports.dart';
import 'package:fl_clash/common/constant.dart';
import 'package:drift/native.dart';
import 'package:fl_clash/core/core.dart';
import 'package:fl_clash/core/ios_lifecycle.dart';
import 'package:fl_clash/database/database.dart' as db;
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/plugins/ios_service.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/qr_code.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/navigation.dart';
import 'package:fl_clash/xboard/xboard_material_theme.dart';
import 'package:fl_clash/xboard/adapter/flclash_gateway.dart';
import 'package:fl_clash/xboard/domain/domain.dart';
import 'package:fl_clash/xboard/features/auth/models/auth_state.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/features/invite/providers/invite_provider.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_home_tab.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_health_tab.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_line_page.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_member_dns_settings.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_member_adblock_settings.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_member_route_mode.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_member_settings.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_member_network_settings.dart';
import 'package:fl_clash/xboard/features/ios_shell/member_route_mode.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_managed_connection.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_shell_page.dart';
import 'package:fl_clash/xboard/features/ios_shell/member_connection.dart';
import 'package:fl_clash/xboard/l10n/xboard_strings.dart';
import 'package:fl_clash/xboard/features/notice/notice.dart';
import 'package:fl_clash/xboard/features/profile/models/import_models.dart';
import 'package:fl_clash/xboard/features/profile/providers/profile_import_provider.dart';
import 'package:fl_clash/xboard/services/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/material.dart' as material;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/common_button.dart';
import 'package:prism_ui/prism_ui.dart' as prism;
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:riverpod/misc.dart' show ProviderListenable;
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_paths.dart';
import '../../helpers/test_app.dart';
import '../support/xboard_provider_fakes.dart';
import '../support/xboard_support.dart';

const _email = 'member@example.test';
const _member = UserAuthState(
  isAuthenticated: true,
  isInitialized: true,
  email: _email,
);
const _plan = DomainSubscription(
  subscribeUrl: 'https://toworld.example.test/subscribe',
  email: _email,
  uuid: 'test',
  planId: 1,
  planName: 'Member Plan',
  transferLimit: 10 * 1024 * 1024 * 1024,
  uploadedBytes: 0,
  downloadedBytes: 2 * 1024 * 1024 * 1024,
);

class _CoreApi extends Mock implements CoreApi {}

class _Core extends Mock implements CoreBackend {
  @override
  final CoreApi api = _CoreApi();
}

class _Gateway extends Mock implements FlClashGateway {}

class _PendingGateway extends FlClashGateway {
  _PendingGateway(this.result) : super(_unexpectedProviderRead);

  final Future<void> result;
  final calls = <({List<Proxy> proxies, String? testUrl})>[];

  @override
  Future<void> testProxies(List<Proxy> proxies, [String? testUrl]) {
    calls.add((proxies: proxies, testUrl: testUrl));
    return result;
  }
}

T _unexpectedProviderRead<T>(ProviderListenable<T> provider) =>
    throw StateError('Unexpected provider read: $provider');

class _ImportNotifier extends ProfileImportNotifier {
  void fail() => state = const ImportState(status: ImportStatus.failed);
}

class _RefreshUserAuthNotifier extends FakeUserAuthNotifier {
  _RefreshUserAuthNotifier({this.result = true, this.error}) : super(_member);

  final bool result;
  final Error? error;
  int calls = 0;

  @override
  Future<bool> refreshSubscriptionInfo() async {
    calls += 1;
    if (error case final error?) throw error;
    return result;
  }
}

class _MemberInviteNotifier extends FakeInviteNotifier {
  _MemberInviteNotifier()
    : super(
        InviteState(
          inviteData: const DomainInvite(
            codes: [DomainInviteCode(code: 'TO+WORLD')],
            stats: InviteStats(availableCommission: 48),
          ),
          commissionHistory: [
            DomainCommission(
              id: 1,
              tradeNo: 'TW01',
              amount: 24,
              createdAt: DateTime(2026),
            ),
          ],
          hasMoreHistory: false,
        ),
      );

  @override
  Future<void> loadInviteData() async {}

  @override
  Future<void> refreshCommissionHistory() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => loadAppLocalizations(const Locale('en')));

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

  testWidgets('health checks the trace endpoint and clears stale results', (
    tester,
  ) async {
    final core = _Core();
    var reachesExtension = false;
    when(
      () => core.api.outboundIp('Hong Kong 01', const [
        iosManagedProbeUrl,
      ], timeout: outboundIpTimeoutDuration.inMilliseconds),
    ).thenAnswer(
      (_) async => const OutboundIp(
        url: 'https://www.cloudflare.com/cdn-cgi/trace',
        body: 'ip=203.0.113.24\nloc=HK\n',
        delay: 42,
        chains: [],
        stamp: RouteStampDto(epoch: 0, version: 0),
      ),
    );
    const node = Proxy(name: 'Hong Kong 01', type: 'Shadowsocks');
    const singapore = Proxy(name: 'Singapore 01', type: 'Shadowsocks');
    const group = Group(
      name: 'ToWorld',
      type: GroupType.Selector,
      all: [node, singapore],
      now: 'Hong Kong 01',
    );
    const profile = Profile(id: 42, autoUpdateDuration: Duration.zero);
    await pumpXboard(
      tester,
      const XBoardIosShell(),
      overrides: [
        ...xboardBaseOverrides(),
        xboardUserProvider.overrideWith(() => FakeUserAuthNotifier(_member)),
        subscriptionInfoProvider.overrideWithBuild((_, _) => _plan),
        iosManagedProfileProvider.overrideWith((_) => profile),
        currentProfileProvider.overrideWithValue(profile),
        selectedMapProvider.overrideWithValue(const {}),
        iosManagedLinesProvider.overrideWith(
          (_) => (group: group, options: [node, singapore]),
        ),
        iosCoreChannelProvider.overrideWith((_) async => reachesExtension),
        iosCoreBootProvider.overrideWith(
          (_) async =>
              const IosCoreState(booted: true, tunStarted: true, error: ''),
        ),
        coreHandlerProvider.overrideWithValue(CoreController.scoped(core)),
      ],
    );
    tester.view.physicalSize = const Size(390, 844);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(XBoardIosShell)),
    );
    container.read(iosTunnelStatusProvider.notifier).update('connected');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hong Kong 01'));
    await tester.pumpAndSettle();
    expect(find.byType(IosLinePage), findsOneWidget);
    expect(find.text('Test line response times'), findsOneWidget);
    expect(
      tester
          .getRect(find.widgetWithText(TextButton, 'Test line response times'))
          .right,
      closeTo(tester.getRect(find.byType(IosLinePage)).right - 16, 1),
    );
    expect(find.text('Singapore 01'), findsOneWidget);
    expect(find.byType(prism.DecorationListItem), findsNWidgets(2));
    final search = tester.widget<prism.SearchField>(
      find.byType(prism.SearchField),
    );
    final pageColors = prism.Theme.of(
      tester.element(find.byType(IosLinePage)),
    ).colorScheme;
    expect(search.fill, isNotNull);
    expect(search.fill, isNot(prism.SurfaceLevel.page.colorOf(pageColors)));
    expect(
      find.byWidgetPredicate(
        (widget) => widget is prism.EmojiText && widget.text == '🇭🇰',
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) => widget is prism.EmojiText && widget.text == '🇸🇬',
      ),
      findsOneWidget,
    );
    await tester.enterText(find.byType(EditableText), 'hong');
    await tester.pumpAndSettle();
    expect(find.text('Hong Kong 01'), findsOneWidget);
    expect(find.text('Singapore 01'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is prism.EmojiText && widget.text == '🇸🇬',
      ),
      findsNothing,
    );
    Navigator.of(tester.element(find.byType(IosLinePage))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Connection health'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Check connection'), 250);
    await tester.drag(find.byType(IosHealthTab), const Offset(0, -180));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check connection'));
    await tester.pumpAndSettle();
    expect(find.text('VPN extension did not respond'), findsWidgets);
    verifyNever(
      () => core.api.outboundIp('Hong Kong 01', const [
        iosManagedProbeUrl,
      ], timeout: outboundIpTimeoutDuration.inMilliseconds),
    );
    reachesExtension = true;
    await tester.scrollUntilVisible(find.text('Check again'), 100);
    await tester.tap(find.text('Check again'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Connection healthy'), -150);
    expect(find.text('Connection healthy'), findsOneWidget);
    expect(find.text('203.0.113.24'), findsOneWidget);
    expect(find.text('42 ms'), findsOneWidget);
    verify(
      () => core.api.outboundIp('Hong Kong 01', const [
        iosManagedProbeUrl,
      ], timeout: outboundIpTimeoutDuration.inMilliseconds),
    ).called(1);
    container.read(iosTunnelStatusProvider.notifier).update('disconnected');
    await tester.pumpAndSettle();
    expect(find.text('203.0.113.24'), findsNothing);
    final activity = find.text('Recent connection activity');
    await tester.scrollUntilVisible(activity, 150);
    await tester.tap(activity);
    await tester.pumpAndSettle();
    expect(find.text('VPN connected'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('managed line test can finish after its page closes', (
    tester,
  ) async {
    final pending = Completer<void>();
    final gateway = _PendingGateway(pending.future);
    const nodes = [
      Proxy(name: 'Hong Kong 01', type: 'Shadowsocks'),
      Proxy(name: 'Singapore 01', type: 'Shadowsocks'),
    ];
    const group = Group(
      name: 'ToWorld',
      type: GroupType.Selector,
      all: nodes,
      now: 'Hong Kong 01',
    );
    const profile = Profile(id: 42, autoUpdateDuration: Duration.zero);
    await pumpXboard(
      tester,
      Builder(
        builder: (context) => Center(
          child: prism.TextButton(
            onPressed: () => Navigator.of(context).push<void>(
              PageRouteBuilder<void>(
                pageBuilder: (_, _, _) => const IosLinePage(),
              ),
            ),
            child: const Text('Open lines'),
          ),
        ),
      ),
      overrides: [
        currentProfileProvider.overrideWithValue(profile),
        groupsProvider.overrideWithValue([group]),
        iosManagedProfileProvider.overrideWith((_) => profile),
        flClashGatewayProvider.overrideWithValue(gateway),
        memberUsesIosTunnelProvider.overrideWithValue(true),
      ],
    );
    tester.view.physicalSize = const Size(390, 844);
    final container = ProviderScope.containerOf(
      tester.element(find.text('Open lines')),
    );
    container.read(iosTunnelStatusProvider.notifier).update('connected');
    await tester.tap(find.text('Open lines'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Test line response times'));
    await tester.pump();
    expect(gateway.calls, hasLength(1));
    expect(gateway.calls.single.proxies, nodes);
    expect(gateway.calls.single.testUrl, iosManagedProbeUrl);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.byType(IosLinePage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chinese member copy matches the approved prototype', (
    tester,
  ) async {
    final previousNavigation = navigationPort;
    navigationPort = navigation;
    addTearDown(() => navigationPort = previousNavigation);
    loadAppLocalizations(const Locale('zh', 'CN'));
    addTearDown(() => loadAppLocalizations(const Locale('en')));
    globalState.packageInfo = PackageInfo(
      appName: 'ToWorld',
      packageName: 'com.toworld',
      version: '0.9.4',
      buildNumber: '2026111902',
    );
    const profile = Profile(id: 42, autoUpdateDuration: Duration.zero);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('zh', 'CN'),
        overrides: [
          ...xboardBaseOverrides(),
          xboardUserProvider.overrideWith(() => FakeUserAuthNotifier(_member)),
          subscriptionInfoProvider.overrideWithBuild((_, _) => _plan),
          iosManagedProfileProvider.overrideWith((_) => profile),
          currentProfileProvider.overrideWithValue(profile),
          initProvider.overrideWithBuild((_, _) => true),
          inviteProvider.overrideWith(_MemberInviteNotifier.new),
          iosMembershipWebsiteProvider.overrideWithValue(
            Uri.parse('https://example.test/'),
          ),
        ],
        child: const XBoardMaterialTheme(child: XBoardIosShell()),
      ),
    );
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(find.text('未连接'), findsOneWidget);
    expect(find.text('配置已同步，可以连接'), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(XBoardIosShell)),
    );
    container.read(iosTunnelStatusProvider.notifier).update('connected');
    await tester.pumpAndSettle();
    expect(find.text('已连接'), findsOneWidget);
    expect(find.text('连接'), findsOneWidget);
    expect(find.text('连接已开启'), findsNothing);
    expect(find.text('ToWorld VPN 正在运行'), findsNothing);
    for (final text in ['断开连接', '上行', '下行', '连接时长']) {
      expect(find.text(text), findsOneWidget);
    }
    container.read(iosTunnelStatusProvider.notifier).update('disconnected');
    await tester.tap(find.text('连接健康'));
    await tester.pumpAndSettle();
    for (final text in [
      '等待连接',
      '账号与套餐',
      '托管配置',
      'VPN 隧道',
      '扩展通信',
      '内核启动',
      '先连接 VPN',
    ]) {
      await tester.scrollUntilVisible(find.text(text), 80);
      expect(find.text(text), findsOneWidget);
    }
    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    for (final text in ['我的账户', '官网续费', '邀请返佣', '连接诊断', '进阶配置', '关于 ToWorld']) {
      expect(find.text(text), findsOneWidget);
    }
    await tester.ensureVisible(find.text('配置资源'));
    await tester.tap(find.text('配置资源'));
    await tester.pumpAndSettle();
    expect(find.text('附加规则'), findsOneWidget);
    expect(find.text('脚本'), findsOneWidget);
    Navigator.of(tester.element(find.byType(MemberProfileResources))).pop();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('进阶配置'));
    await tester.tap(find.text('进阶配置'));
    await tester.pumpAndSettle();
    expect(find.byType(IosMemberAdvancedSettings), findsOneWidget);
    for (final title in [
      '资源',
      '核心',
      '网络',
      'DNS',
      'Tailscale',
      'MITM',
      '证书',
      '设置',
      '其他',
    ]) {
      await tester.scrollUntilVisible(find.text(title), 100);
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('Hosts'), findsNothing);
    await tester.scrollUntilVisible(find.text('DNS'), -100);
    await Scrollable.ensureVisible(
      tester.element(find.text('DNS')),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('DNS'));
    await tester.pumpAndSettle();
    final dns = find.byType(IosMemberDnsSettings);
    expect(dns, findsOneWidget);
    final dnsConfig = container.read(patchClashConfigProvider.notifier);
    dnsConfig.update(
      (config) => config.copyWith(
        dns: config.dns.copyWith(directNameserver: ['system://']),
        dnsOverrideKeys: {DnsOverrideKey.directNameserver},
      ),
    );
    await tester.pumpAndSettle();
    final directDnsToggle = find.text('直连使用系统 DNS');
    expect(directDnsToggle, findsOneWidget);
    expect(find.text('Direct Nameserver'), findsNothing);
    await tester.tap(directDnsToggle);
    await tester.pumpAndSettle();
    expect(
      container.read(patchClashConfigProvider).dnsOverrideKeys,
      isNot(contains(DnsOverrideKey.directNameserver)),
    );
    await tester.tap(directDnsToggle);
    await tester.pumpAndSettle();
    expect(container.read(patchClashConfigProvider).dns.directNameserver, [
      'system://',
    ]);
    final navigator = Navigator.of(tester.element(dns));
    navigator.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('网络'));
    await tester.pumpAndSettle();
    expect(find.text('VPN'), findsNothing);
    expect(find.text('系统代理'), findsNothing);
    expect(find.text('系统代理匹配域名'), findsNothing);
    expect(find.text('排除域名'), findsNothing);
    expect(container.read(vpnSettingProvider).systemProxy, isTrue);
    expect(find.byKey(const ValueKey('ios-member-tun-stack')), findsNothing);
    navigator.pop();
    await tester.pumpAndSettle();
    navigator.pop();
    await tester.pumpAndSettle();
    expect(find.text('我的账户'), findsOneWidget);
    await tester.tap(find.text('邀请返佣'));
    await tester.pumpAndSettle();
    for (final text in [
      '返佣规则',
      '可用佣金',
      '待结算',
      '累计佣金',
      '已邀请',
      '分享邀请',
      '复制链接',
      '佣金明细',
    ]) {
      expect(find.text(text), findsOneWidget);
    }
    await tester.tap(find.text('佣金明细'));
    await tester.pumpAndSettle();
    expect(find.text('邀请佣金'), findsOneWidget);
    expect(find.text('+¥24.00'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
