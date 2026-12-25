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

part 'member_network_cases.dart';
part 'member_account_cases.dart';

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

  _networkCases();
  _accountCases();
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
