import 'dart:convert';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/database/database.dart';
import 'package:fl_clash/models/models.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const homeDnsAdblockUrl =
    'https://raw.githubusercontent.com/abclq/home-dns-adblock/main/dist/clash-surge-rules.txt';
const _managedRuleIdsKey = 'xboardHomeDnsAdblockRuleIds';

final _domainPattern = RegExp(
  r'^[a-z0-9](?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]*[a-z0-9])?)+$',
);

List<Rule> parseHomeDnsAdblockRules(String source) {
  final rules = <Rule>[];
  final domains = <String>{};
  for (final raw in const LineSplitter().convert(source)) {
    final line = raw.trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    final fields = line.split(',').map((value) => value.trim()).toList();
    if (fields.length != 3 ||
        fields[0] != 'DOMAIN-SUFFIX' ||
        fields[2] != 'REJECT' ||
        !_domainPattern.hasMatch(fields[1])) {
      throw const FormatException('Unsupported Home DNS Adblock rule');
    }
    if (domains.add(fields[1])) {
      rules.add(Rule.parse('DOMAIN-SUFFIX,${fields[1]},REJECT'));
    }
    if (rules.length > 1000) {
      throw const FormatException('Too many Home DNS Adblock rules');
    }
  }
  if (rules.isEmpty) {
    throw const FormatException('Empty Home DNS Adblock rule list');
  }
  return rules;
}

class HomeDnsAdblock {
  const HomeDnsAdblock();

  Set<int> _managedIds(SharedPreferences store) =>
      store.getStringList(_managedRuleIdsKey)?.map(int.parse).toSet() ?? {};

  Future<Set<int>> managedIds() async =>
      _managedIds(await SharedPreferences.getInstance());

  Future<bool> isEnabled() async {
    final store = await SharedPreferences.getInstance();
    final ids = _managedIds(store);
    if (ids.isEmpty) return false;
    final saved = await database.rulesDao.queryGlobalRules().get();
    final present = saved.map((rule) => rule.id).toSet();
    return present.containsAll(ids);
  }

  Future<int> enable({http.Client? client}) async {
    final ownedClient = client ?? http.Client();
    try {
      final response = await ownedClient
          .get(Uri.parse(homeDnsAdblockUrl))
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200 ||
          response.bodyBytes.length > 128 * 1024) {
        throw const FormatException('Home DNS Adblock download failed');
      }
      final rules = parseHomeDnsAdblockRules(utf8.decode(response.bodyBytes));
      final store = await SharedPreferences.getInstance();
      final oldIds = _managedIds(store);
      final saved = await database.rulesDao.queryGlobalRules().get();
      final oldRules = saved.where((rule) => oldIds.contains(rule.id)).toList();
      final remaining = saved.where((rule) => !oldIds.contains(rule.id));
      final orders = indexing.generateNKeysBetween(
        null,
        remaining.firstOrNull?.order,
        rules.length,
      );
      final placed = [
        for (final (index, rule) in rules.indexed)
          rule.copyWith(order: orders[index]),
      ];
      await database.transaction(() async {
        await database.rulesDao.delRules(oldIds);
        for (final rule in placed) {
          await database.rulesDao.putRule(rule);
        }
      });
      try {
        if (!await store.setStringList(_managedRuleIdsKey, [
          for (final rule in placed) rule.id.toString(),
        ])) {
          throw const FormatException('Home DNS Adblock settings not saved');
        }
      } catch (_) {
        await database.transaction(() async {
          await database.rulesDao.delRules(placed.map((rule) => rule.id));
          for (final rule in oldRules) {
            await database.rulesDao.putRule(rule);
          }
        });
        rethrow;
      }
      return placed.length;
    } finally {
      if (client == null) ownedClient.close();
    }
  }

  Future<void> disable() async {
    final store = await SharedPreferences.getInstance();
    final ids = _managedIds(store);
    final saved = await database.rulesDao.queryGlobalRules().get();
    final oldRules = saved.where((rule) => ids.contains(rule.id)).toList();
    await database.rulesDao.delRules(ids);
    try {
      if (!await store.remove(_managedRuleIdsKey)) {
        throw const FormatException('Home DNS Adblock settings not saved');
      }
    } catch (_) {
      await database.transaction(() async {
        for (final rule in oldRules) {
          await database.rulesDao.putRule(rule);
        }
      });
      rethrow;
    }
  }
}
