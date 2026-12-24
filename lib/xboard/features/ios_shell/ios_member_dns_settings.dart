import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/ui/null_status_illustration.dart';
import 'package:fl_clash/views/config/dns.dart';
import 'package:fl_clash/views/config/override.dart';
import 'package:fl_clash/xboard/ios_member_direct_dns.dart';
import 'package:fl_clash/xboard/l10n/xboard_strings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'ios_member_setting_controls.dart';

String _description(AppLocalizations l) => l.dnsOverrideDesc;

class _MemberDnsSpec extends OverrideSpec<DnsOverrideKey, Dns> {
  const _MemberDnsSpec();

  static final _upstream = const DnsView().spec;

  @override
  OverrideTarget<DnsOverrideKey, Dns> get target => const PatchOverrideTarget(
    get: iosMemberCustomDns,
    set: setIosMemberCustomDns,
    description: _description,
  );

  @override
  String title(AppLocalizations l) => _upstream.title(l);

  @override
  List<DnsOverrideKey> get values => _upstream.values;

  @override
  NullStatusIllustration get illustration => _upstream.illustration;

  @override
  Dns get defaults => _upstream.defaults;

  @override
  String sectionOf(DnsOverrideKey key, AppLocalizations l) =>
      _upstream.sectionOf(key, l);

  @override
  String label(DnsOverrideKey key, AppLocalizations l) =>
      _upstream.label(key, l);

  @override
  String Function(AppLocalizations)? description(DnsOverrideKey key) =>
      _upstream.description(key);

  @override
  OverrideField<Dns> fieldOf(DnsOverrideKey key) => _upstream.fieldOf(key);

  @override
  List<String> notesOf(
    WidgetRef ref,
    Iterable<DnsOverrideKey> keys,
    AppLocalizations l,
  ) => _upstream.notesOf(ref, keys, l);
}

class IosMemberDnsSettings extends ConsumerWidget {
  const IosMemberDnsSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final strings = xboardStringsForLocale(
      Localizations.localeOf(context).toString(),
    );
    const spec = _MemberDnsSpec();
    final keys = ref.watch(spec.target.select((state) => state.keys));
    final active = spec.values.where(keys.contains);
    return IosMemberSettingsPage(
      title: spec.title(l),
      sections: [
        generateSection(
          items: [
            IosMemberToggleRow(
              title: strings.directUseSystemDns,
              value: ref.watch(
                patchClashConfigProvider.select(usesSystemDirectDns),
              ),
              onChanged: (enabled) => ref
                  .read(patchClashConfigProvider.notifier)
                  .update((state) => setSystemDirectDns(state, enabled)),
            ),
          ],
        ),
        for (final (title, entries) in spec.sectionsOf(l, active))
          generateSection(
            title: title,
            items: [
              for (final key in entries)
                OverrideEntry(key: ValueKey(key), spec: spec, overrideKey: key),
            ],
            footer: [
              ?spec.footerOf(entries, l),
              ...spec.notesOf(ref, entries, l),
            ].join('\n').value,
          ),
        if (active.length < spec.values.length)
          generateSection(
            items: [
              IosMemberSettingRow(
                title: l.addOverrideEntry,
                onPressed: () => showOverrideAddSheet(context, ref, spec),
              ),
            ],
          ),
        ListFooter(text: l.dnsOverrideDesc, last: true),
      ],
    );
  }
}
