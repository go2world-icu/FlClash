import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/form/form_page.dart';
import 'package:fl_clash/features/form/form_row.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:fl_clash/xboard/l10n/xboard_strings.dart';
import 'package:flutter/widgets.dart';

import 'member_rule_sources.dart';

class IosMemberRuleSourceForm extends StatefulWidget {
  const IosMemberRuleSourceForm({super.key});

  @override
  State<IosMemberRuleSourceForm> createState() =>
      _IosMemberRuleSourceFormState();
}

class _IosMemberRuleSourceFormState extends State<IosMemberRuleSourceForm> {
  final _name = TextEditingController();
  final _url = TextEditingController();
  bool _attempted = false;

  Uri? get _validUri {
    final uri = Uri.tryParse(_url.text.trim());
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
        ? uri
        : null;
  }

  @override
  void dispose() {
    _name.dispose();
    _url.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = xboardStringsForLocale(
      Localizations.localeOf(context).toString(),
    );
    return FormPage(
      title: strings.importRuleSource,
      onSave: () {
        setState(() => _attempted = true);
        final uri = _validUri;
        if (uri == null) return;
        Navigator.of(
          context,
        ).pop((name: _name.text.trim(), url: uri.toString()));
      },
      error: _attempted && _validUri == null
          ? strings.ruleSourceHttpsOnly
          : null,
      children: [
        generateSection(
          items: [
            FormRow(
              title: strings.ruleSourceName,
              trailing: FormRowTextField(controller: _name),
            ),
            FormRow(
              title: strings.ruleSourceUrl,
              trailing: FormRowTextField(
                controller: _url,
                autocorrect: false,
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
          footer: strings.remoteRuleFormat,
        ),
      ],
    );
  }
}

class IosMemberManualRuleForm extends StatefulWidget {
  const IosMemberManualRuleForm({super.key, this.rule, required this.targets});

  final Rule? rule;
  final Set<String> targets;

  @override
  State<IosMemberManualRuleForm> createState() =>
      _IosMemberManualRuleFormState();
}

class _IosMemberManualRuleFormState extends State<IosMemberManualRuleForm> {
  static const _actions = [
    RuleAction.DOMAIN_SUFFIX,
    RuleAction.DOMAIN,
    RuleAction.DOMAIN_KEYWORD,
    RuleAction.IP_CIDR,
    RuleAction.IP_CIDR6,
  ];
  late RuleAction _action;
  late String _target;
  late final TextEditingController _content;
  bool _attempted = false;

  Rule? get _validRule {
    try {
      return parseMemberRule(
        action: _action,
        content: _content.text,
        target: _target,
        targets: widget.targets,
        id: widget.rule?.id,
      );
    } on FormatException {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _action = widget.rule?.ruleAction ?? RuleAction.DOMAIN_SUFFIX;
    _target = widget.rule?.ruleTarget ?? RuleTarget.DIRECT.value;
    _content = TextEditingController(text: widget.rule?.content);
  }

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = xboardStringsForLocale(
      Localizations.localeOf(context).toString(),
    );
    return FormPage(
      title: widget.rule == null
          ? context.appLocalizations.addRule
          : context.appLocalizations.editRule,
      onSave: () {
        setState(() => _attempted = true);
        final rule = _validRule;
        if (rule != null) Navigator.of(context).pop(rule);
      },
      error: _attempted && _validRule == null
          ? strings.invalidMemberRule
          : null,
      children: [
        generateSection(
          items: [
            ListItem<RuleAction>.options(
              title: Text(strings.ruleMatchType),
              options: _actions,
              value: _action,
              textBuilder: (action) => action.value,
              onChanged: (action) => setState(() => _action = action),
            ),
            FormRow(
              title: strings.ruleMatchValue,
              trailing: FormRowTextField(
                controller: _content,
                autocorrect: false,
                onChanged: (_) => setState(() {}),
              ),
            ),
            ListItem<String>.options(
              title: Text(strings.rulePolicy),
              options: widget.targets.toList()..sort(),
              value: _target,
              textBuilder: (target) => target,
              onChanged: (target) => setState(() => _target = target),
            ),
          ],
          footer: strings.proxyGroupTip,
        ),
      ],
    );
  }
}
