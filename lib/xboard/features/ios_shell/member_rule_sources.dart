import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/database/database.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const _sourcesKey = 'xboardMemberRuleSources';
const _maxSourceBytes = 128 * 1024;
const _supportedActions = {
  RuleAction.DOMAIN,
  RuleAction.DOMAIN_SUFFIX,
  RuleAction.DOMAIN_KEYWORD,
  RuleAction.IP_CIDR,
  RuleAction.IP_CIDR6,
};
final _domainPattern = RegExp(
  r'^[a-z0-9](?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]*[a-z0-9])?)+$',
);

final class MemberRuleSource {
  const MemberRuleSource({
    required this.url,
    required this.name,
    required this.rules,
    required this.ids,
    required this.enabled,
    required this.updatedAt,
  });

  final String url;
  final String name;
  final List<String> rules;
  final List<int> ids;
  final bool enabled;
  final DateTime updatedAt;

  MemberRuleSource copyWith({
    String? name,
    List<String>? rules,
    List<int>? ids,
    bool? enabled,
    DateTime? updatedAt,
  }) => MemberRuleSource(
    url: url,
    name: name ?? this.name,
    rules: rules ?? this.rules,
    ids: ids ?? this.ids,
    enabled: enabled ?? this.enabled,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, Object?> toJson() => {
    'url': url,
    'name': name,
    'rules': rules,
    'ids': ids,
    'enabled': enabled,
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory MemberRuleSource.fromJson(Map<String, dynamic> json) =>
      MemberRuleSource(
        url: json['url'] as String,
        name: json['name'] as String,
        rules: (json['rules'] as List).cast<String>(),
        ids: (json['ids'] as List).cast<int>(),
        enabled: json['enabled'] as bool,
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );
}

Rule parseMemberRule({
  required RuleAction action,
  required String content,
  required String target,
  required Set<String> targets,
  int? id,
}) {
  final value = content.trim().toLowerCase();
  if (!_supportedActions.contains(action) || !targets.contains(target)) {
    throw const FormatException('Unsupported rule type or target');
  }
  switch (action) {
    case RuleAction.DOMAIN:
    case RuleAction.DOMAIN_SUFFIX:
      if (!_domainPattern.hasMatch(value)) {
        throw const FormatException('Invalid rule domain');
      }
    case RuleAction.DOMAIN_KEYWORD:
      if (value.isEmpty || value.contains(',') || value.contains(' ')) {
        throw const FormatException('Invalid rule keyword');
      }
    case RuleAction.IP_CIDR:
    case RuleAction.IP_CIDR6:
      final parts = value.split('/');
      if (parts.length > 2) throw const FormatException('Invalid IP range');
      final address = InternetAddress.tryParse(parts[0]);
      final ipv6 = action == RuleAction.IP_CIDR6;
      final bits = ipv6 ? 128 : 32;
      final prefix = parts.length == 2 ? int.tryParse(parts[1]) : bits;
      if (address == null ||
          address.type !=
              (ipv6 ? InternetAddressType.IPv6 : InternetAddressType.IPv4) ||
          prefix == null ||
          prefix < 0 ||
          prefix > bits) {
        throw const FormatException('Invalid IP range');
      }
      return Rule.parse(
        '${action.value},${address.address}/$prefix,$target',
        id: id,
      );
    default:
      throw const FormatException('Unsupported rule type');
  }
  return Rule.parse('${action.value},$value,$target', id: id);
}

List<Rule> parseMemberRuleList(String source, Set<String> targets) {
  final rules = <Rule>[];
  final seen = <String>{};
  for (final raw in const LineSplitter().convert(source)) {
    var line = raw.trim();
    if (line.isEmpty || line.startsWith('#') || line == 'rules:') continue;
    if (line.startsWith('- ')) line = line.substring(2).trim();
    if ((line.startsWith("'") && line.endsWith("'")) ||
        (line.startsWith('"') && line.endsWith('"'))) {
      line = line.substring(1, line.length - 1);
    }
    final fields = line.split(',').map((field) => field.trim()).toList();
    if (fields.length < 3 || fields.length > 4) {
      throw const FormatException('Unsupported remote rule');
    }
    final action = RuleAction.values.where((item) => item.value == fields[0]);
    if (action.isEmpty ||
        (fields.length == 4 &&
            (fields[3] != 'no-resolve' || !action.first.hasParams))) {
      throw const FormatException('Unsupported remote rule');
    }
    final rule = parseMemberRule(
      action: action.first,
      content: fields[1],
      target: fields[2],
      targets: targets,
    ).copyWith(noResolve: fields.length == 4);
    if (seen.add(rule.rawValue)) rules.add(rule);
    if (rules.length > 1000) {
      throw const FormatException('Too many remote rules');
    }
  }
  if (rules.isEmpty) throw const FormatException('Empty remote rule list');
  return rules;
}

class MemberRuleSources {
  const MemberRuleSources();

  Future<String> _download(http.Client client, Uri initialUri) async {
    var uri = initialUri;
    for (var redirects = 0; redirects <= 3; redirects++) {
      final request = http.Request('GET', uri)..followRedirects = false;
      final response = await client
          .send(request)
          .timeout(const Duration(seconds: 20));
      if (response.isRedirect) {
        final location = response.headers['location'];
        if (location == null || redirects == 3) {
          throw const FormatException('Remote rule redirect failed');
        }
        final next = uri.resolve(location);
        if (next.scheme != 'https' || next.host.isEmpty) {
          throw const FormatException('HTTPS rule URL required');
        }
        await response.stream.drain<void>();
        uri = next;
        continue;
      }
      if (response.statusCode != 200 ||
          (response.contentLength ?? 0) > _maxSourceBytes) {
        throw const FormatException('Remote rule download failed');
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.stream.timeout(
        const Duration(seconds: 20),
      )) {
        if (bytes.length + chunk.length > _maxSourceBytes) {
          throw const FormatException('Remote rule download failed');
        }
        bytes.add(chunk);
      }
      return utf8.decode(bytes.takeBytes());
    }
    throw const FormatException('Remote rule redirect failed');
  }

  Future<List<MemberRuleSource>> list() async {
    final store = await SharedPreferences.getInstance();
    final raw = store.getString(_sourcesKey);
    if (raw == null) return [];
    return [
      for (final item in jsonDecode(raw) as List)
        MemberRuleSource.fromJson((item as Map).cast<String, dynamic>()),
    ];
  }

  Future<Set<int>> managedIds() async => {
    for (final source in await list()) ...source.ids,
  };

  Future<MemberRuleSource> import(
    String url, {
    String? name,
    required Set<String> targets,
    http.Client? client,
  }) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const FormatException('HTTPS rule URL required');
    }
    final current = await list();
    final index = current.indexWhere((source) => source.url == uri.toString());
    final ownedClient = client ?? http.Client();
    try {
      final parsed = parseMemberRuleList(
        await _download(ownedClient, uri),
        targets,
      );
      final previous = index < 0 ? null : current[index];
      final enabled = previous?.enabled ?? true;
      final placed = enabled ? parsed : <Rule>[];
      final result = MemberRuleSource(
        url: uri.toString(),
        name: name?.trim().isNotEmpty == true
            ? name!.trim()
            : previous?.name ?? uri.host,
        rules: parsed.map((rule) => rule.rawValue).toList(),
        ids: placed.map((rule) => rule.id).toList(),
        enabled: enabled,
        updatedAt: DateTime.now(),
      );
      final next = [...current];
      if (index < 0) {
        next.add(result);
      } else {
        next[index] = result;
      }
      await _commit(next, newRules: placed);
      return result;
    } finally {
      if (client == null) ownedClient.close();
    }
  }

  Future<void> setEnabled(
    MemberRuleSource source,
    bool enabled, {
    required Set<String> targets,
  }) async {
    final current = await list();
    final index = current.indexWhere((item) => item.url == source.url);
    if (index < 0) throw const FormatException('Rule source not found');
    if (current[index].enabled == enabled) return;
    final newRules = <Rule>[];
    if (enabled) {
      newRules.addAll(
        parseMemberRuleList(current[index].rules.join('\n'), targets),
      );
    }
    final next = [...current];
    next[index] = current[index].copyWith(
      enabled: enabled,
      ids: newRules.map((rule) => rule.id).toList(),
    );
    await _commit(next, newRules: newRules);
  }

  Future<void> remove(MemberRuleSource source) async {
    final current = await list();
    await _commit(current.where((item) => item.url != source.url).toList());
  }

  Future<void> move(MemberRuleSource source, int offset) async {
    final current = await list();
    final index = current.indexWhere((item) => item.url == source.url);
    final nextIndex = index + offset;
    if (index < 0 || nextIndex < 0 || nextIndex >= current.length) return;
    final next = [...current];
    final item = next.removeAt(index);
    next.insert(nextIndex, item);
    await _commit(next);
  }

  Future<void> _commit(
    List<MemberRuleSource> next, {
    List<Rule> newRules = const [],
  }) async {
    final current = await list();
    final saved = await database.rulesDao.queryGlobalRules().get();
    final oldIds = {for (final source in current) ...source.ids};
    final oldRules = saved.where((rule) => oldIds.contains(rule.id)).toList();
    final byId = {
      for (final rule in oldRules) rule.id: rule,
      for (final rule in newRules) rule.id: rule,
    };
    final activeIds = [for (final source in next) ...source.ids];
    final remaining = saved.where((rule) => !oldIds.contains(rule.id));
    final orders = indexing.generateNKeysBetween(
      remaining.lastOrNull?.order,
      null,
      activeIds.length,
    );
    final placed = <Rule>[];
    for (final (index, id) in activeIds.indexed) {
      final rule = byId[id];
      if (rule == null) throw const FormatException('Managed rule not found');
      placed.add(rule.copyWith(order: orders[index]));
    }
    final store = await SharedPreferences.getInstance();
    await database.transaction(() async {
      await database.rulesDao.delRules(oldIds);
      for (final rule in placed) {
        await database.rulesDao.putRule(rule);
      }
    });
    try {
      if (!await store.setString(
        _sourcesKey,
        jsonEncode(next.map((source) => source.toJson()).toList()),
      )) {
        throw const FormatException('Rule source settings not saved');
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
  }
}

Future<void> orderMemberRules({
  required List<MemberRuleSource> sources,
  required Set<int> presetIds,
}) async {
  final saved = await database.rulesDao.queryGlobalRules().get();
  final remoteIds = {for (final source in sources) ...source.ids};
  final byId = {for (final rule in saved) rule.id: rule};
  final ordered = <Rule>[
    ...saved.where(
      (rule) => !remoteIds.contains(rule.id) && !presetIds.contains(rule.id),
    ),
    for (final source in sources)
      for (final id in source.ids) ?byId[id],
    ...saved.where((rule) => presetIds.contains(rule.id)),
  ];
  final orders = indexing.generateNKeys(ordered.length);
  await database.transaction(() async {
    for (final (index, rule) in ordered.indexed) {
      if (rule.order != orders[index]) {
        await database.rulesDao.order(ruleId: rule.id, order: orders[index]!);
      }
    }
  });
}
