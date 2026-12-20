import 'dart:io';

import 'package:board_sdk/flutter_xboard_sdk.dart';
import 'package:fl_clash/xboard/adapter/flclash_gateway.dart';
import 'package:fl_clash/xboard/features/auth/models/auth_state.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_paths.dart';
import '../support/xboard_support.dart';

const _email = 'member@example.test';

class _LogoutGateway extends Mock implements FlClashGateway {}

class _AuthenticatedLogoutNotifier extends XBoardUserAuthNotifier {
  @override
  UserAuthState build() {
    super.build();
    return const UserAuthState(
      isAuthenticated: true,
      isInitialized: true,
      email: _email,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'logout still clears local state when the SDK is not initialized',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'flclash-user-logout-test',
      );
      addTearDown(() => root.delete(recursive: true));
      await useAppPaths(root);
      SharedPreferences.setMockInitialValues({});
      final storage = FakeStorage();
      storage.cache['xboard_remember_password'] = 'true';
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = MethodChannel(
        'plugins.it_nomads.com/flutter_secure_storage',
      );
      String? storedToken = 'Bearer old-token';
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'delete') storedToken = null;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      XBoardSDK.instance.dispose();
      final gateway = _LogoutGateway();
      when(() => gateway.setRunning(false)).thenAnswer((_) async => true);
      final container = ProviderContainer(
        overrides: [
          ...xboardBaseOverrides(storage: storage),
          xboardUserProvider.overrideWith(_AuthenticatedLogoutNotifier.new),
          flClashGatewayProvider.overrideWithValue(gateway),
        ],
      );
      addTearDown(container.dispose);

      await container.read(xboardUserProvider.notifier).logout();

      expect(container.read(xboardUserProvider).isAuthenticated, isFalse);
      expect(container.read(xboardUserProvider).isInitialized, isTrue);
      expect(container.read(userInfoProvider), isNull);
      expect(container.read(subscriptionInfoProvider), isNull);
      expect(storedToken, isNull);
      verify(() => gateway.setRunning(false)).called(1);
    },
  );
}
