import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/access.dart';
import 'package:fl_clash/views/backup_and_restore.dart';
import 'package:fl_clash/views/config/filters.dart';
import 'package:fl_clash/views/config/icon_sets.dart';
import 'package:fl_clash/views/config/mitm.dart';
import 'package:fl_clash/views/config/mitm_modules.dart';
import 'package:fl_clash/views/config/providers.dart';
import 'package:fl_clash/views/config/scripts.dart';
import 'package:fl_clash/views/hotkey.dart';
import 'package:fl_clash/views/profiles/custom/custom_proxies.dart';
import 'package:fl_clash/views/resources.dart';
import 'package:fl_clash/views/theme.dart';
import 'package:fl_clash/xboard/l10n/xboard_strings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'ios_member_adblock_settings.dart';
import 'ios_member_dns_settings.dart';
import 'ios_member_general_settings.dart';
import 'ios_member_network_settings.dart';
import 'ios_member_setting_controls.dart';
import 'ios_member_strings.dart';
import 'ios_member_tailscale_settings.dart';
import 'member_connection.dart';

Widget _link(BuildContext context, Glyph glyph, String title, Widget page) =>
    IosMemberSettingRow(
      leading: GlyphIcon(glyph),
      title: title,
      onPressed: () => openIosMemberSettings(context, page),
    );

class IosMemberAdvancedSettings extends StatelessWidget {
  const IosMemberAdvancedSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final strings = xboardStringsForLocale(
      Localizations.localeOf(context).toString(),
    );
    return IosMemberSettingsPage(
      title: l.advancedConfig,
      sections: [
        generateSection(
          items: [
            _link(
              context,
              AppGlyphs.resources,
              l.resources,
              const _Resources(),
            ),
            _link(context, AppGlyphs.cpu, strings.iosCore, const _Core()),
            _link(context, AppGlyphs.certificate, l.mitm, const _Mitm()),
          ],
        ),
        generateSection(
          items: [
            _link(context, AppGlyphs.settings, l.settings, const _Settings()),
          ],
        ),
      ],
    );
  }
}

String? _tunnelNotice(BuildContext context, WidgetRef ref) {
  if (!ref.watch(memberUsesIosTunnelProvider)) return null;
  if (ref.watch(memberConnectionStatusProvider) != 'connected') {
    return context.iosMemberStrings.connectFirst;
  }
  return ref.watch(coreStatusProvider) == CoreStatus.connected
      ? null
      : context.iosMemberStrings.coreUnavailable;
}

class _Resources extends ConsumerWidget {
  const _Resources();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final notice = _tunnelNotice(context, ref);
    return IosMemberSettingsPage(
      title: l.resources,
      sections: [
        generateSection(
          footer: notice,
          items: [
            _link(context, AppGlyphs.refresh, l.update, const ResourcesView()),
          ],
        ),
        generateSection(
          title: l.customResources,
          items: [
            _link(
              context,
              AppGlyphs.proxies,
              l.proxies,
              const CustomProxiesView(),
            ),
            _link(
              context,
              AppGlyphs.resources,
              l.ruleProviders,
              const ClashProvidersView(),
            ),
            _link(context, AppGlyphs.filter, l.filters, const FiltersView()),
            _link(context, AppGlyphs.photos, l.iconSets, const IconSetsView()),
          ],
        ),
      ],
    );
  }
}

class _Core extends StatelessWidget {
  const _Core();

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final strings = xboardStringsForLocale(
      Localizations.localeOf(context).toString(),
    );
    return IosMemberSettingsPage(
      title: strings.iosCore,
      sections: [
        generateSection(
          items: [
            _link(
              context,
              AppGlyphs.key,
              l.network,
              const IosMemberNetworkSettings(),
            ),
            _link(context, AppGlyphs.dns, 'DNS', const IosMemberDnsSettings()),
            _link(
              context,
              AppGlyphs.rulePresets,
              strings.ruleManager,
              const IosMemberAdblockSettings(),
            ),
            _link(context, AppGlyphs.code, l.script, const ScriptsView()),
          ],
        ),
        generateSection(
          title: l.meshNetworks,
          items: const [IosMemberTailscaleEntry()],
        ),
        const IosMemberCoreSettings(),
      ],
    );
  }
}

class _Mitm extends ConsumerWidget {
  const _Mitm();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final ios = ref.watch(memberUsesIosTunnelProvider);
    final android = !ios && system.isAndroid;
    final notice = _tunnelNotice(context, ref);
    final offline = notice != null;
    final enabled = ref.watch(
      patchClashConfigProvider.select((s) => s.mitm.enable),
    );
    return IosMemberSettingsPage(
      title: l.mitm,
      sections: [
        generateSection(
          footer: notice ?? (android ? l.mitmAndroidRootDesc : null),
          items: [
            if (offline && !enabled)
              DecorationListItem(
                leading: const GlyphIcon(AppGlyphs.lockOpen),
                title: Text(l.httpsDecryption),
                trailing: const Switch(value: false, onChanged: null),
              )
            else
              const MitmEnableItem(),
            if (!offline) ...[
              const MitmModulesItem(),
              const MitmHostnameItem(),
              _link(
                context,
                AppGlyphs.sliders,
                l.options,
                MitmOptionsView(isAndroid: android),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _Settings extends ConsumerWidget {
  const _Settings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final ios = ref.watch(memberUsesIosTunnelProvider);
    return IosMemberSettingsPage(
      title: l.settings,
      sections: [
        generateSection(
          items: [
            const MemberLanguageRow(),
            _link(context, AppGlyphs.paintbrush, l.theme, const ThemeView()),
            if (!ios && system.isDesktop)
              _link(
                context,
                AppGlyphs.keyboard,
                l.hotkeyManagement,
                const HotKeyView(),
              ),
            if (!ios && system.isAndroid)
              _link(
                context,
                AppGlyphs.appsList,
                l.accessControl,
                const AccessView(),
              ),
          ],
        ),
        generateSection(
          items: [
            _link(
              context,
              AppGlyphs.backupRestore,
              l.backupAndRestore,
              const BackupAndRestore(),
            ),
            _link(
              context,
              AppGlyphs.settings,
              l.general,
              const IosMemberGeneralSettings(),
            ),
          ],
        ),
      ],
    );
  }
}

class MemberLanguageRow extends ConsumerWidget {
  const MemberLanguageRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final locale = ref.watch(appSettingProvider.select((s) => s.locale));
    String label(String value) {
      if (value.isEmpty) return l.defaultText;
      final current = getLocaleForString(value);
      if (current == null) return l.defaultText;
      return basicLocaleListResolution([
        current,
      ], AppLocalizations.supportedLocales).label;
    }

    return IosMemberSettingRow(
      leading: const GlyphIcon(AppGlyphs.language),
      title: l.language,
      value: label(locale ?? ''),
      onPressed: () async {
        final option = await pickIosMemberSetting(
          context,
          title: l.language,
          options: [
            '',
            for (final locale in AppLocalizations.supportedLocales)
              locale.toString(),
          ],
          label: label,
        );
        if (!context.mounted || option == null) return;
        ref
            .read(appSettingProvider.notifier)
            .update(
              (state) => state.copyWith(locale: option.isEmpty ? null : option),
            );
      },
    );
  }
}
