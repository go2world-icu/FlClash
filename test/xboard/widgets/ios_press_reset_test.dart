import 'dart:async';

import 'package:fl_clash/common/app_localizations.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/xboard/domain/domain.dart';
import 'package:fl_clash/xboard/features/auth/models/auth_state.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_managed_connection.dart';
import 'package:fl_clash/xboard/features/ios_shell/ios_shell_page.dart';
import 'package:fl_clash/xboard/features/notice/notice.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/common_button.dart';

import '../support/xboard_provider_fakes.dart';
import '../support/xboard_support.dart';

const _member = UserAuthState(
  isAuthenticated: true,
  isInitialized: true,
  email: 'member@example.test',
);
const _plan = DomainSubscription(
  subscribeUrl: 'https://toworld.example.test/subscribe',
  email: 'member@example.test',
  uuid: 'test',
  planId: 1,
  planName: 'Member Plan',
  transferLimit: 10 * 1024 * 1024 * 1024,
  uploadedBytes: 0,
  downloadedBytes: 2 * 1024 * 1024 * 1024,
);

class _SlowRefreshUserAuthNotifier extends FakeUserAuthNotifier {
  _SlowRefreshUserAuthNotifier() : super(_member);

  final _result = Completer<bool>();
  int calls = 0;

  @override
  Future<bool> refreshSubscriptionInfo() {
    calls += 1;
    state = state.copyWith(isLoading: true);
    return _result.future;
  }

  void finish() {
    state = state.copyWith(isLoading: false);
    _result.complete(true);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => loadAppLocalizations(const Locale('en')));

  testWidgets('held refresh stays clean while it switches to syncing', (
    tester,
  ) async {
    final user = _SlowRefreshUserAuthNotifier();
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
      ],
    );

    final refresh = find.widgetWithText(
      TextButton,
      'Refresh membership and configuration',
    );
    final gesture = await tester.startGesture(tester.getCenter(refresh));
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.up();
    await tester.pump();

    expect(
      find.widgetWithText(TextButton, 'Syncing your service configuration…'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    user.finish();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(user.calls, 1);
  });
}
