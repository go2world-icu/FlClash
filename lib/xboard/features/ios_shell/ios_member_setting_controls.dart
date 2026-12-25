import 'package:flutter/material.dart' as material;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'member_layout.dart';

void openIosMemberSettings(BuildContext context, Widget page) {
  Navigator.of(context).push<void>(HomeRoute(builder: (_) => page));
}

class IosMemberSettingsPage extends StatelessWidget {
  const IosMemberSettingsPage({
    super.key,
    required this.title,
    required this.sections,
    this.isLoading = false,
  });

  final String title;
  final List<Widget> sections;
  final bool isLoading;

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
        bottom: isLoading
            ? const PreferredSize(
                preferredSize: Size.fromHeight(LoadingBar.extent),
                child: LoadingBar(active: true),
              )
            : null,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: memberPageConstraints,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              16 + MediaQuery.paddingOf(context).bottom,
            ),
            children: sections,
          ),
        ),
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
    return DecorationListItem(
      leading: leading,
      title: Text(title),
      trailing: value == null
          ? const GlyphIcon(Glyphs.chevronForward)
          : Text(value, overflow: TextOverflow.ellipsis),
      onPressed: onPressed,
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
    return DecorationListItem(
      title: Text(title),
      trailing: Switch(value: value, onChanged: onChanged),
      onPressed: () => onChanged(!value),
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
