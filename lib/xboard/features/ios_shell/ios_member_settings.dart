import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/xboard/l10n/xboard_strings.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import 'ios_member_adblock_settings.dart';
import 'ios_member_dns_settings.dart';
import 'ios_member_setting_controls.dart';
import 'ios_member_network_settings.dart';

class IosMemberAdvancedSettings extends StatelessWidget {
  const IosMemberAdvancedSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    return IosMemberSettingsPage(
      title: l.advancedConfig,
      sections: [
        generateSection(
          items: [
            IosMemberSettingRow(
              leading: const GlyphIcon(AppGlyphs.key),
              title: l.network,
              onPressed: () => openIosMemberSettings(
                context,
                const IosMemberNetworkSettings(),
              ),
            ),
            IosMemberSettingRow(
              leading: const GlyphIcon(AppGlyphs.dns),
              title: 'DNS',
              onPressed: () =>
                  openIosMemberSettings(context, const IosMemberDnsSettings()),
            ),
            IosMemberSettingRow(
              leading: const GlyphIcon(AppGlyphs.rulePresets),
              title: xboardStringsForLocale(
                Localizations.localeOf(context).toString(),
              ).ruleManager,
              onPressed: () => openIosMemberSettings(
                context,
                const IosMemberAdblockSettings(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
