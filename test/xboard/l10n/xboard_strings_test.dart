import 'package:fl_clash/xboard/l10n/xboard_strings.dart';
import 'package:intl/intl.dart';
import 'package:test/test.dart';

void main() {
  test('unsupported locales use English', () {
    final fallback = xboardStringsForLocale('de');
    expect(fallback.logout, xboardStringsForLocale('en').logout);
    expect(fallback.xboardLogin, 'Login');
  });

  test('known locales resolve their translations', () {
    expect(xboardStringsForLocale('en').xboardLogin, 'Login');
    expect(xboardStringsForLocale('zh_CN').xboardLogin, '登录');
    expect(xboardStringsForLocale('ja').xboardLogin, isNotEmpty);
    expect(xboardStringsForLocale('ru').xboardLogin, isNotEmpty);
  });

  test('partially translated locales use English for missing keys', () {
    final english = xboardStringsForLocale('en');
    for (final locale in ['es', 'fr', 'ko']) {
      expect(xboardStringsForLocale(locale).xboardLogin, english.xboardLogin);
    }
  });

  test('placeholders are substituted', () {
    final strings = xboardStringsForLocale('en');
    expect(strings.pageNumber(3), contains('3'));
    expect(strings.pageNumber(3), isNot(contains('{page}')));
    expect(strings.subscriptionExpiringInDaysDetail(7), contains('7'));
    expect(
      strings.subscriptionExpiringInDaysDetail(7),
      isNot(contains('{days}')),
    );
  });

  test('lookup is cached per locale', () {
    expect(
      identical(
        xboardStringsForLocale('zh_CN'),
        xboardStringsForLocale('zh_CN'),
      ),
      isTrue,
    );
  });

  test('xboardL10n follows the current Intl locale', () {
    final previous = Intl.getCurrentLocale();
    try {
      Intl.defaultLocale = 'zh_CN';
      expect(xboardL10n.xboardLogin, '登录');
    } finally {
      Intl.defaultLocale = previous;
    }
  });
}
