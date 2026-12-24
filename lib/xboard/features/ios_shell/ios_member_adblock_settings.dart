import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/database/database.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/form/rule.dart' show RuleForm;
import 'package:fl_clash/features/form/rule_preset.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/xboard/adapter/flclash_gateway.dart';
import 'package:fl_clash/xboard/l10n/xboard_strings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'home_dns_adblock.dart';
import 'ios_member_rule_forms.dart';
import 'ios_member_setting_controls.dart';
import 'member_rule_sources.dart';

enum _SourceAction { update, toggle, moveUp, moveDown, delete }

enum _ManualAction { edit, moveUp, moveDown, delete }

class IosMemberAdblockSettings extends ConsumerStatefulWidget {
  const IosMemberAdblockSettings({super.key});

  @override
  ConsumerState<IosMemberAdblockSettings> createState() =>
      _IosMemberAdblockSettingsState();
}

class _IosMemberAdblockSettingsState
    extends ConsumerState<IosMemberAdblockSettings> {
  final _adblock = const HomeDnsAdblock();
  final _remote = const MemberRuleSources();
  List<MemberRuleSource>? _sources;
  List<Rule> _manual = const [];
  bool _adblockEnabled = false;
  bool _busy = false;

  Set<String> get _targets => {
    ...RuleTarget.ruleTargets,
    for (final group in ref.read(groupsProvider)) group.name,
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final sources = await _remote.list();
      final adblockIds = await _adblock.managedIds();
      final managed = {
        for (final source in sources) ...source.ids,
        ...adblockIds,
      };
      final rules = await database.rulesDao.queryGlobalRules().get();
      final enabled = await _adblock.isEnabled();
      if (!mounted) return;
      setState(() {
        _sources = sources;
        _manual = rules.where((rule) => !managed.contains(rule.id)).toList();
        _adblockEnabled = enabled;
      });
    } catch (error) {
      if (mounted) _showError(error);
    }
  }

  void _showError(Object error) => dialogs.showBanner(
    '${xboardStringsForLocale(Localizations.localeOf(context).toString()).ruleActionFailed}: ${compactError(error)}',
    level: BannerLevel.error,
  );

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      await orderMemberRules(
        sources: await _remote.list(),
        presetIds: await _adblock.managedIds(),
      );
      ref.read(flClashGatewayProvider).applyGlobalRulesIfUsed();
      await _load();
    } catch (error) {
      if (mounted) {
        await _load();
        if (mounted) _showError(error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importSource() async {
    final input = await showFormSheet<({String name, String url})>(
      context: context,
      builder: (_) => const IosMemberRuleSourceForm(),
    );
    if (input == null || !mounted) return;
    await _run(() async {
      await _remote.import(input.url, name: input.name, targets: _targets);
    });
  }

  Future<void> _sourceAction(MemberRuleSource source) async {
    final strings = xboardStringsForLocale(
      Localizations.localeOf(context).toString(),
    );
    final l = context.appLocalizations;
    final index = _sources?.indexWhere((item) => item.url == source.url) ?? -1;
    final action = await pickIosMemberSetting<_SourceAction>(
      context,
      title: source.name,
      options: [
        _SourceAction.update,
        _SourceAction.toggle,
        if (index > 0) _SourceAction.moveUp,
        if (index >= 0 && index < (_sources?.length ?? 0) - 1)
          _SourceAction.moveDown,
        _SourceAction.delete,
      ],
      label: (value) => switch (value) {
        _SourceAction.update => strings.updateAdblockRules,
        _SourceAction.toggle => source.enabled ? l.disabled : l.enabled,
        _SourceAction.moveUp => strings.moveRuleUp,
        _SourceAction.moveDown => strings.moveRuleDown,
        _SourceAction.delete => l.delete,
      },
    );
    if (action == null || !mounted) return;
    if (action == _SourceAction.delete && !await _confirmDelete()) return;
    await _run(() async {
      switch (action) {
        case _SourceAction.update:
          await _remote.import(
            source.url,
            name: source.name,
            targets: _targets,
          );
        case _SourceAction.toggle:
          await _remote.setEnabled(source, !source.enabled, targets: _targets);
        case _SourceAction.moveUp:
          await _remote.move(source, -1);
        case _SourceAction.moveDown:
          await _remote.move(source, 1);
        case _SourceAction.delete:
          await _remote.remove(source);
      }
    });
  }

  void _addPresets() {
    showNestedSheet<void>(
      context,
      builder: (_) => RulePresetSheet(
        onAdd: (rules) {
          if (!mounted || rules.isEmpty) return;
          _run(
            () => database.transaction(() async {
              final saved = await database.rulesDao.queryGlobalRules().get();
              final orders = indexing.generateNKeysBetween(
                null,
                saved.firstOrNull?.order,
                rules.length,
              );
              for (final (index, rule) in rules.indexed) {
                await database.rulesDao.putRule(
                  rule.copyWith(order: orders[index]),
                );
              }
            }),
          );
        },
      ),
    );
  }

  Future<void> _editManual([Rule? previous]) async {
    final result = await showFormSheet<Rule>(
      context: context,
      builder: (_) => previous == null
          ? IosMemberManualRuleForm(targets: _targets)
          : RuleForm(
              rule: previous,
              exits: customExitsOf(_manual),
              meshOutbounds: ref.read(meshOutboundsProvider),
            ),
    );
    if (result == null || !mounted) return;
    await _run(() async {
      final saved = await database.rulesDao.queryGlobalRules().get();
      await database.rulesDao.putRule(
        previous == null
            ? result.copyWith(
                order: indexing.generateKeyBetween(
                  null,
                  saved.firstOrNull?.order,
                ),
              )
            : result.copyWith(order: previous.order),
      );
    });
  }

  Future<void> _manualAction(Rule rule, int index) async {
    final strings = xboardStringsForLocale(
      Localizations.localeOf(context).toString(),
    );
    final l = context.appLocalizations;
    final action = await pickIosMemberSetting<_ManualAction>(
      context,
      title: rule.rawValue,
      options: [
        _ManualAction.edit,
        if (index > 0) _ManualAction.moveUp,
        if (index < _manual.length - 1) _ManualAction.moveDown,
        _ManualAction.delete,
      ],
      label: (value) => switch (value) {
        _ManualAction.edit => l.edit,
        _ManualAction.moveUp => strings.moveRuleUp,
        _ManualAction.moveDown => strings.moveRuleDown,
        _ManualAction.delete => l.delete,
      },
    );
    if (action == null || !mounted) return;
    if (action == _ManualAction.edit) {
      await _editManual(rule);
      return;
    }
    if (action == _ManualAction.delete && !await _confirmDelete()) return;
    await _run(() async {
      if (action == _ManualAction.delete) {
        await database.rulesDao.delRules([rule.id]);
        return;
      }
      await orderMemberRules(
        sources: await _remote.list(),
        presetIds: await _adblock.managedIds(),
      );
      final rules = await database.rulesDao.queryGlobalRules().get();
      final byId = {for (final item in rules) item.id: item};
      final current = byId[rule.id]!;
      final otherId =
          _manual[index + (action == _ManualAction.moveUp ? -1 : 1)].id;
      final other = byId[otherId]!;
      await database.transaction(() async {
        await database.rulesDao.order(ruleId: rule.id, order: other.order!);
        await database.rulesDao.order(ruleId: other.id, order: current.order!);
      });
    });
  }

  Future<bool> _confirmDelete() async =>
      await dialogs.showMessage(
        title: context.appLocalizations.tip,
        message: TextSpan(
          text: xboardStringsForLocale(
            Localizations.localeOf(context).toString(),
          ).deleteRuleConfirm,
        ),
        destructive: true,
        confirmText: context.appLocalizations.delete,
      ) ==
      true;

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final strings = xboardStringsForLocale(
      Localizations.localeOf(context).toString(),
    );
    final sources = _sources;
    return IosMemberSettingsPage(
      title: strings.ruleManager,
      sections: [
        generateSection(
          title: strings.manualRules,
          items: [
            IosMemberSettingRow(
              leading: const GlyphIcon(AppGlyphs.addCircle),
              title: l.add,
              onPressed: _busy ? () {} : () => _editManual(),
            ),
            IosMemberSettingRow(
              leading: const GlyphIcon(AppGlyphs.rulePresets),
              title: l.quickActions,
              onPressed: _busy ? () {} : _addPresets,
            ),
            for (final (index, rule) in _manual.indexed)
              IosMemberSettingRow(
                title: '${rule.ruleAction.value}  ${rule.content}',
                value: rule.ruleTarget,
                onPressed: _busy ? () {} : () => _manualAction(rule, index),
              ),
          ],
        ),
        generateSection(
          title: strings.remoteRuleSources,
          items: [
            IosMemberSettingRow(
              leading: const GlyphIcon(AppGlyphs.addCircle),
              title: strings.importRuleSource,
              onPressed: _busy ? () {} : _importSource,
            ),
            if (sources == null)
              IosMemberSettingRow(title: l.loading, onPressed: () {}),
            for (final source in sources ?? const <MemberRuleSource>[])
              IosMemberSettingRow(
                title: source.name,
                value:
                    '${source.rules.length} · ${source.enabled ? l.enabled : l.disabled}',
                onPressed: _busy ? () {} : () => _sourceAction(source),
              ),
          ],
        ),
        generateSection(
          title: strings.adblockRules,
          items: [
            IosMemberToggleRow(
              title: strings.adblockRules,
              value: _adblockEnabled,
              onChanged: _busy || sources == null
                  ? (_) {}
                  : (enabled) => _run(() async {
                      if (enabled) {
                        await _adblock.enable();
                      } else {
                        await _adblock.disable();
                      }
                    }),
            ),
            if (_adblockEnabled)
              IosMemberSettingRow(
                title: strings.updateAdblockRules,
                onPressed: _busy
                    ? () {}
                    : () => _run(() async => _adblock.enable()),
              ),
            IosMemberSettingRow(
              leading: const GlyphIcon(AppGlyphs.link),
              title: strings.adblockRuleSource,
              value: 'GitHub',
              onPressed: () async {
                if (!await launchUrl(
                  Uri.parse(homeDnsAdblockUrl),
                  mode: LaunchMode.externalApplication,
                )) {
                  _showError(const FormatException('Unable to open source'));
                }
              },
            ),
          ],
          footer: strings.adblockRulesDesc,
        ),
        generateSection(footer: strings.ruleManagerDesc, items: const []),
      ],
    );
  }
}
