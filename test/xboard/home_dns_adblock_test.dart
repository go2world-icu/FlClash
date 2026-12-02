import 'package:drift/native.dart';
import 'package:fl_clash/common/indexing.dart';
import 'package:fl_clash/database/database.dart' as db;
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/xboard/features/ios_shell/home_dns_adblock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late db.Database testDatabase;
  late db.Database previousDatabase;
  const rules = '''
# Home DNS Adblock
DOMAIN-SUFFIX,ads.example.com,REJECT
DOMAIN-SUFFIX,tracking.example.com,REJECT
DOMAIN-SUFFIX,ads.example.com,REJECT
''';

  setUp(() {
    previousDatabase = db.database;
    testDatabase = db.Database(NativeDatabase.memory());
    db.database = testDatabase;
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() async {
    db.database = previousDatabase;
    await testDatabase.close();
  });

  test('accepts only reject domain suffixes and removes duplicates', () {
    final parsed = parseHomeDnsAdblockRules(rules);
    expect(parsed.map((rule) => rule.rawValue), [
      'DOMAIN-SUFFIX,ads.example.com,REJECT',
      'DOMAIN-SUFFIX,tracking.example.com,REJECT',
    ]);
    expect(
      () => parseHomeDnsAdblockRules('DOMAIN-SUFFIX,doh.pub,DIRECT'),
      throwsFormatException,
    );
    expect(() => parseHomeDnsAdblockRules('# no rules'), throwsFormatException);
  });

  test('enables, updates, and removes only its own rules', () async {
    await testDatabase.profilesDao.putAll([
      const Profile(id: 7, autoUpdateDuration: Duration.zero).toCompanion(),
    ]);
    final existing = Rule.parse(
      'MATCH,DIRECT',
    ).copyWith(id: 1, order: indexing.generateKeyBetween(null, null));
    await testDatabase.rulesDao.putRule(existing);
    const adblock = HomeDnsAdblock();
    final source = MockClient((_) async => http.Response(rules, 200));

    expect(await adblock.isEnabled(), isFalse);
    expect(await adblock.enable(client: source), 2);
    expect(await adblock.isEnabled(), isTrue);
    var saved = await testDatabase.rulesDao.queryGlobalRules().get();
    expect(saved.map((rule) => rule.rawValue), [
      'DOMAIN-SUFFIX,ads.example.com,REJECT',
      'DOMAIN-SUFFIX,tracking.example.com,REJECT',
      'MATCH,DIRECT',
    ]);
    expect(
      (await testDatabase.rulesDao.queryAddedRules(7).get()).map(
        (rule) => rule.rawValue,
      ),
      saved.map((rule) => rule.rawValue),
    );

    final updated = MockClient(
      (_) async => http.Response('DOMAIN-SUFFIX,new.example.com,REJECT', 200),
    );
    expect(await adblock.enable(client: updated), 1);
    saved = await testDatabase.rulesDao.queryGlobalRules().get();
    expect(saved.map((rule) => rule.rawValue), [
      'DOMAIN-SUFFIX,new.example.com,REJECT',
      'MATCH,DIRECT',
    ]);

    await adblock.disable();
    expect(await adblock.isEnabled(), isFalse);
    saved = await testDatabase.rulesDao.queryGlobalRules().get();
    expect(saved.map((rule) => rule.rawValue), ['MATCH,DIRECT']);
  });

  test('invalid refresh leaves existing rules enabled', () async {
    const adblock = HomeDnsAdblock();
    await adblock.enable(
      client: MockClient((_) async => http.Response(rules, 200)),
    );

    await expectLater(
      adblock.enable(
        client: MockClient(
          (_) async => http.Response('DOMAIN-SUFFIX,doh.pub,DIRECT', 200),
        ),
      ),
      throwsFormatException,
    );
    expect(await adblock.isEnabled(), isTrue);
    expect((await testDatabase.rulesDao.queryGlobalRules().get()).length, 2);
  });
}
