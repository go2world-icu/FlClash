import 'package:drift/native.dart';
import 'package:fl_clash/common/indexing.dart';
import 'package:fl_clash/database/database.dart' as db;
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/xboard/features/ios_shell/member_rule_sources.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const targets = {'DIRECT', 'REJECT', 'GLOBAL', 'Node Select'};
  late db.Database testDatabase;
  late db.Database previousDatabase;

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

  test('validates domains, IP addresses and proxy group targets', () {
    expect(
      parseMemberRule(
        action: RuleAction.IP_CIDR,
        content: '192.0.2.1',
        target: 'Node Select',
        targets: targets,
      ).rawValue,
      'IP-CIDR,192.0.2.1/32,Node Select',
    );
    expect(
      parseMemberRuleList('''
rules:
  - DOMAIN-SUFFIX,example.com,REJECT
  - IP-CIDR,192.0.2.0/24,Node Select,no-resolve
''', targets).map((rule) => rule.rawValue),
      [
        'DOMAIN-SUFFIX,example.com,REJECT',
        'IP-CIDR,192.0.2.0/24,Node Select,no-resolve',
      ],
    );
    expect(
      () => parseMemberRuleList('DOMAIN-SUFFIX,example.com,PROXY', targets),
      throwsFormatException,
    );
    expect(
      () => parseMemberRuleList('MATCH,DIRECT', targets),
      throwsFormatException,
    );
  });

  test('imports, moves, disables and removes remote rules', () async {
    final manual = Rule.parse(
      'DOMAIN,manual.example.com,DIRECT',
    ).copyWith(id: 1, order: indexing.generateKeyBetween(null, null));
    await testDatabase.rulesDao.putRule(manual);
    const service = MemberRuleSources();
    final first = await service.import(
      'https://example.com/a.txt',
      name: 'First',
      targets: targets,
      client: MockClient(
        (_) async => http.Response('DOMAIN-SUFFIX,a.example.com,REJECT', 200),
      ),
    );
    final second = await service.import(
      'https://example.com/b.txt',
      name: 'Second',
      targets: targets,
      client: MockClient(
        (_) async => http.Response('DOMAIN-SUFFIX,b.example.com,DIRECT', 200),
      ),
    );
    expect((await service.list()).map((item) => item.name), [
      'First',
      'Second',
    ]);
    expect(
      (await testDatabase.rulesDao.queryGlobalRules().get()).map(
        (rule) => rule.rawValue,
      ),
      [
        manual.rawValue,
        'DOMAIN-SUFFIX,a.example.com,REJECT',
        'DOMAIN-SUFFIX,b.example.com,DIRECT',
      ],
    );

    await service.move(second, -1);
    expect(
      (await testDatabase.rulesDao.queryGlobalRules().get()).map(
        (rule) => rule.rawValue,
      ),
      [
        manual.rawValue,
        'DOMAIN-SUFFIX,b.example.com,DIRECT',
        'DOMAIN-SUFFIX,a.example.com,REJECT',
      ],
    );

    await service.setEnabled(first, false, targets: targets);
    expect((await service.list()).last.enabled, isFalse);
    expect((await testDatabase.rulesDao.queryGlobalRules().get()).length, 2);
    await service.setEnabled(first, true, targets: targets);
    expect((await testDatabase.rulesDao.queryGlobalRules().get()).length, 3);
    await service.remove(second);
    expect((await service.list()).map((item) => item.name), ['First']);
    expect((await testDatabase.rulesDao.queryGlobalRules().get()).length, 2);
  });

  test('failed refresh leaves cached and active rules intact', () async {
    const service = MemberRuleSources();
    final source = await service.import(
      'https://example.com/rules.txt',
      targets: targets,
      client: MockClient(
        (_) async => http.Response('DOMAIN,example.com,REJECT', 200),
      ),
    );
    await expectLater(
      service.import(
        source.url,
        targets: targets,
        client: MockClient((_) async => http.Response('MATCH,DIRECT', 200)),
      ),
      throwsFormatException,
    );
    expect((await service.list()).single.rules, ['DOMAIN,example.com,REJECT']);
    expect(
      (await testDatabase.rulesDao.queryGlobalRules().get()).single.id,
      source.ids.single,
    );
  });

  test('rejects HTTP redirects and oversized remote sources', () async {
    const service = MemberRuleSources();
    await expectLater(
      service.import(
        'https://example.com/rules.txt',
        targets: targets,
        client: MockClient(
          (_) async => http.Response(
            '',
            302,
            headers: {'location': 'http://example.com/rules.txt'},
          ),
        ),
      ),
      throwsFormatException,
    );
    await expectLater(
      service.import(
        'https://example.com/rules.txt',
        targets: targets,
        client: MockClient(
          (_) async => http.Response('x' * (128 * 1024 + 1), 200),
        ),
      ),
      throwsFormatException,
    );
    expect(await service.list(), isEmpty);
  });

  test('manual rules precede sources and the adblock preset', () async {
    const service = MemberRuleSources();
    final source = await service.import(
      'https://example.com/rules.txt',
      targets: targets,
      client: MockClient(
        (_) async => http.Response('DOMAIN,source.example.com,REJECT', 200),
      ),
    );
    final preset = Rule.parse(
      'DOMAIN,preset.example.com,REJECT',
    ).copyWith(id: 10, order: indexing.generateKeyBetween(null, null));
    final manual = Rule.parse(
      'DOMAIN,manual.example.com,DIRECT',
    ).copyWith(id: 11, order: indexing.generateKeyBetween(preset.order, null));
    await testDatabase.rulesDao.putRule(preset);
    await testDatabase.rulesDao.putRule(manual);

    await orderMemberRules(sources: [source], presetIds: {preset.id});

    expect(
      (await testDatabase.rulesDao.queryGlobalRules().get()).map(
        (rule) => rule.rawValue,
      ),
      [manual.rawValue, 'DOMAIN,source.example.com,REJECT', preset.rawValue],
    );
  });
}
