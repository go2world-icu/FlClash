import 'dart:async';

import 'package:fl_clash/xboard/adapter/initialization/sdk_provider.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/xboard_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ProviderContainer container;
  late Completer<bool> token;
  late int reads;

  setUp(() {
    token = Completer<bool>();
    reads = 0;
    container = ProviderContainer(
      overrides: [
        ...xboardBaseOverrides(),
        xboardSdkProvider.overrideWith(
          (_) async => throw StateError('offline'),
        ),
        xboardUserProvider.overrideWith(
          () => XBoardUserAuthNotifier(
            hasStoredToken: () {
              reads++;
              return token.future;
            },
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
  });

  test('slow keychain restores the session during SDK startup', () async {
    final auth = container.read(xboardUserProvider.notifier);
    await auth.restoreLocalSession();
    expect(container.read(xboardUserProvider).isInitialized, isFalse);
    final validation = auth.autoAuth();
    token.complete(true);
    expect(await validation, isTrue);
    expect(container.read(xboardUserProvider).isAuthenticated, isTrue);
    expect(reads, 1);
  });

  test(
    'login becomes available without discarding a delayed credential',
    () async {
      final auth = container.read(xboardUserProvider.notifier);
      await auth.restoreLocalSession();
      expect(await auth.autoAuth(), isFalse);
      expect(container.read(xboardUserProvider).isInitialized, isTrue);
      expect(container.read(xboardUserProvider).isAuthenticated, isFalse);
      token.complete(true);
      await pumpEventQueue();
      expect(container.read(xboardUserProvider).isAuthenticated, isTrue);
    },
  );

  test('a pending startup read cannot revive an earlier account', () async {
    final auth = container.read(xboardUserProvider.notifier);
    final local = auth.restoreLocalSession();
    expect(await auth.login('new@example.test', 'test'), isFalse);
    token.complete(true);
    await local;
    expect(container.read(xboardUserProvider).isAuthenticated, isFalse);
    expect(await auth.autoAuth(), isFalse);
  });

  test('no credential finishes startup without signing in', () async {
    final auth = container.read(xboardUserProvider.notifier);
    token.complete(false);
    await auth.restoreLocalSession();
    expect(await auth.autoAuth(), isFalse);
    expect(container.read(xboardUserProvider).isInitialized, isTrue);
    expect(container.read(xboardUserProvider).isAuthenticated, isFalse);
  });
}
