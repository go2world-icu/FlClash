import 'dart:convert';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/widgets/config_item.dart' show validateListenAddress;
import 'package:fl_clash/xboard/ios_member_direct_dns.dart';
import 'package:fl_clash/xboard/l10n/xboard_strings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'ios_member_setting_controls.dart';

class IosMemberDnsSettings extends ConsumerWidget {
  const IosMemberDnsSettings({super.key});

  static String _label(DnsOverrideKey key, AppLocalizations l) => switch (key) {
    DnsOverrideKey.listen => l.listen,
    DnsOverrideKey.ipv6 => 'IPv6',
    DnsOverrideKey.preferH3 => 'Prefer H3',
    DnsOverrideKey.enhancedMode => l.dnsMode,
    DnsOverrideKey.fakeIpFilter => l.fakeipFilter,
    DnsOverrideKey.fakeIpFilterMode => l.fakeipFilterMode,
    DnsOverrideKey.defaultNameserver => 'Default Nameserver',
    DnsOverrideKey.nameserver => 'Nameserver',
    DnsOverrideKey.fallback => 'Fallback',
    DnsOverrideKey.proxyServerNameserver => 'Proxy Server Nameserver',
    DnsOverrideKey.directNameserver => 'Direct Nameserver',
    _ => key.path,
  };

  static Future<Object?> _edit(
    BuildContext context,
    DnsOverrideKey key,
    Object? value,
  ) {
    final l = context.appLocalizations;
    final label = _label(key, l);
    return switch (key) {
      DnsOverrideKey.listen => showFloatingDialog<String>(
        context: context,
        child: InputDialog(
          title: label,
          value: value as String? ?? '',
          maxLength: TextInputLimits.dnsListen,
          validator: (value) => validateListenAddress(value, l),
        ),
      ),
      DnsOverrideKey.ipv6 ||
      DnsOverrideKey.preferH3 => pickIosMemberSetting<bool>(
        context,
        title: label,
        options: const [true, false],
        label: (value) => value ? l.enabled : l.disabled,
      ),
      DnsOverrideKey.enhancedMode ||
      DnsOverrideKey.fakeIpFilterMode => pickIosMemberSetting<String>(
        context,
        title: label,
        options: key == DnsOverrideKey.enhancedMode
            ? const ['normal', 'fake-ip', 'redir-host']
            : const ['blacklist', 'whitelist'],
        label: (value) => value,
      ),
      _ => editIosMemberList(
        context,
        title: label,
        values: (value as List?)?.cast<String>() ?? const [],
        itemLimit: key == DnsOverrideKey.fakeIpFilter
            ? TextInputLimits.domain
            : TextInputLimits.dnsServer,
      ),
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final strings = xboardStringsForLocale(
      Localizations.localeOf(context).toString(),
    );
    final systemDns = ref.watch(
      patchClashConfigProvider.select(usesSystemDirectDns),
    );
    final customDns = ref.watch(
      patchClashConfigProvider.select(iosMemberCustomDns),
    );
    const normalKeys = DnsOverrideKey.normalProfileKeys;
    final active = customDns.keys.intersection(normalKeys);
    final values = customDns.model.overrideJson(normalKeys, keepEmpty: true);
    final notifier = ref.read(patchClashConfigProvider.notifier);

    Future<void> edit(DnsOverrideKey key, {required bool exists}) async {
      if (exists) {
        final choice = await pickIosMemberSetting(
          context,
          title: _label(key, l),
          options: const [true, false],
          label: (value) => value ? l.edit : l.followProfile,
        );
        if (!context.mounted || choice == null) return;
        if (!choice) {
          notifier.update((state) {
            final custom = iosMemberCustomDns(state);
            return setIosMemberCustomDns(state, (
              model: custom.model,
              keys: custom.keys.difference({key}),
            ));
          });
          return;
        }
      }
      final value = await _edit(context, key, values[key.path]);
      if (!context.mounted || value == null) return;
      notifier.update((state) {
        final custom = iosMemberCustomDns(state);
        final result = custom.model.applyOverrideYaml(
          jsonEncode({key.path: value}),
        );
        return setIosMemberCustomDns(state, (
          model: result.dns,
          keys: {...custom.keys, key},
        ));
      });
    }

    return IosMemberSettingsPage(
      title: 'DNS',
      sections: [
        generateSection(
          items: [
            IosMemberToggleRow(
              title: strings.directUseSystemDns,
              value: systemDns,
              onChanged: (enabled) => notifier.update(
                (state) => setSystemDirectDns(state, enabled),
              ),
            ),
          ],
        ),
        generateSection(
          items: [
            for (final key in normalKeys.where(active.contains))
              IosMemberSettingRow(
                title: _label(key, l),
                value: switch (values[key.path]) {
                  final List<Object?> values => '${values.length}',
                  true => l.enabled,
                  false => l.disabled,
                  final String value when value.isNotEmpty => value,
                  _ => null,
                },
                onPressed: () => edit(key, exists: true),
              ),
            if (active.length < normalKeys.length)
              IosMemberSettingRow(
                title: l.addOverrideEntry,
                onPressed: () async {
                  final key = await pickIosMemberSetting(
                    context,
                    title: l.addOverrideEntry,
                    options: normalKeys.difference(active),
                    label: (key) => _label(key, l),
                  );
                  if (!context.mounted || key == null) return;
                  await edit(key, exists: false);
                },
              ),
          ],
          footer: l.dnsOverrideDesc,
        ),
      ],
    );
  }
}
