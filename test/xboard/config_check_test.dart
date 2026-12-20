import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundles the iOS member panel config', () async {
    final config = await rootBundle.loadString(
      'assets/config/xboard.config.yaml',
    );

    expect(config, contains('xboard:'));
  });
}
