import 'package:fl_clash/common/common.dart';
import 'package:flutter/material.dart' as material;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

void openIosMemberSettings(BuildContext context, Widget page) {
  Navigator.of(context).push<void>(HomeRoute(builder: (_) => page));
}

class IosMemberSettingsPage extends StatelessWidget {
  const IosMemberSettingsPage({
    super.key,
    required this.title,
    required this.sections,
  });

  final String title;
  final List<Widget> sections;

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceLevel.page.colorOf(context.colorScheme);
    return material.Scaffold(
      backgroundColor: surface,
      appBar: material.AppBar(
        backgroundColor: surface,
        foregroundColor: context.colorScheme.onSurface,
        leading: IconButton(
          tooltip: material.MaterialLocalizations.of(context).backButtonTooltip,
          icon: const GlyphIcon(Glyphs.chevronBack),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(title),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.paddingOf(context).bottom,
        ),
        children: sections,
      ),
    );
  }
}

class IosMemberSettingRow extends StatelessWidget {
  const IosMemberSettingRow({
    super.key,
    required this.title,
    required this.onPressed,
    this.leading,
    this.value,
  });

  final String title;
  final VoidCallback onPressed;
  final Widget? leading;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    return PressSurface(
      fill: const Color(0x00000000),
      shape: AppShape.md,
      onPressed: onPressed,
      child: ListRow(
        leading: leading,
        title: Text(title),
        trailing: value == null
            ? const GlyphIcon(Glyphs.chevronForward)
            : Text(value, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

class IosMemberToggleRow extends StatelessWidget {
  const IosMemberToggleRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return PressSurface(
      fill: const Color(0x00000000),
      shape: AppShape.md,
      onPressed: () => onChanged(!value),
      child: ListRow(
        title: Text(title),
        trailing: Switch(value: value, onChanged: onChanged),
      ),
    );
  }
}

Future<T?> pickIosMemberSetting<T>(
  BuildContext context, {
  required String title,
  required Iterable<T> options,
  required String Function(T) label,
}) {
  return Navigator.of(context).push<T>(
    HomeRoute(
      builder: (context) => IosMemberSettingsPage(
        title: title,
        sections: [
          generateSection(
            items: [
              for (final option in options)
                IosMemberSettingRow(
                  title: label(option),
                  onPressed: () => Navigator.of(context).pop(option),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

Future<List<String>?> editIosMemberList(
  BuildContext context, {
  required String title,
  required List<String> values,
  required int itemLimit,
  String? Function(String)? validateItem,
}) async {
  final form = GlobalKey<FormState>();
  var text = values.join('\n');
  Iterable<String> items(String input) => input
      .split('\n')
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty);

  return showFloatingDialog<List<String>>(
    context: context,
    child: Builder(
      builder: (context) {
        final l = context.appLocalizations;
        return AlertDialog(
          title: title,
          hasFields: true,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l.cancel),
            ),
            TextButton(
              onPressed: () {
                if (form.currentState?.validate() == true) {
                  Navigator.of(context).pop(items(text).toList());
                }
              },
              child: Text(l.save),
            ),
          ],
          child: Form(
            key: form,
            child: TextFormField(
              initialValue: text,
              decoration: InputDecoration(hintText: l.batchLineInputTip),
              minLines: 2,
              maxLines: null,
              onChanged: (value) => text = value,
              validator: (value) {
                for (final item in items(value ?? '')) {
                  if (item.length > itemLimit) {
                    return l.maxLengthTip(title, itemLimit);
                  }
                  final error = validateItem?.call(item);
                  if (error != null) return error;
                }
                return null;
              },
            ),
          ),
        );
      },
    ),
  );
}
