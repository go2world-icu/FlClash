import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/ios_lifecycle.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/widgets/config_item.dart' show validateCidr;
import 'package:fl_clash/xboard/l10n/xboard_strings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'ios_member_setting_controls.dart';

class IosMemberVpnSettings extends ConsumerWidget {
  const IosMemberVpnSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final strings = xboardStringsForLocale(
      Localizations.localeOf(context).toString(),
    );
    final vpn = ref.watch(vpnSettingProvider);
    final domains = ref.watch(
      networkSettingProvider.select((state) => state.bypassDomain),
    );
    return generateSection(
      title: 'VPN',
      items: [
        IosMemberToggleRow(
          title: l.systemProxy,
          value: vpn.systemProxy,
          onChanged: (value) => ref
              .read(vpnSettingProvider.notifier)
              .update((state) => state.copyWith(systemProxy: value)),
        ),
        IosMemberSettingRow(
          title: strings.proxyMatchDomains,
          value: '${vpn.proxyMatchDomains.length}',
          onPressed: () async {
            final value = await editIosMemberList(
              context,
              title: strings.proxyMatchDomains,
              values: vpn.proxyMatchDomains,
              itemLimit: TextInputLimits.domain,
            );
            if (!context.mounted || value == null) return;
            ref
                .read(vpnSettingProvider.notifier)
                .update((state) => state.copyWith(proxyMatchDomains: value));
          },
        ),
        IosMemberSettingRow(
          title: l.bypassDomain,
          value: '${domains.length}',
          onPressed: () async {
            final value = await editIosMemberList(
              context,
              title: l.bypassDomain,
              values: domains,
              itemLimit: TextInputLimits.domain,
            );
            if (!context.mounted || value == null) return;
            ref
                .read(networkSettingProvider.notifier)
                .update((state) => state.copyWith(bypassDomain: value));
          },
        ),
        IosMemberToggleRow(
          title: 'IPv6',
          value: vpn.ipv6,
          onChanged: (value) => ref
              .read(vpnSettingProvider.notifier)
              .update((state) => state.copyWith(ipv6: value)),
        ),
      ],
      footer: strings.proxyMatchDomainsDesc,
    );
  }
}

class IosMemberNetworkSettings extends ConsumerWidget {
  const IosMemberNetworkSettings({super.key});

  static String _stackLabel(TunStack stack) =>
      stack == TunStack.mips ? 'MIPS' : 'gVisor';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final strings = xboardStringsForLocale(
      Localizations.localeOf(context).toString(),
    );
    final stack = ref.watch(
      vpnSettingProvider.select((state) => state.effectiveIosTunStack),
    );
    final activeStack = ref.watch(
      iosCoreBootProvider.select((state) => state.asData?.value?.tunStack),
    );
    final tun = ref.watch(
      patchClashConfigProvider.select((state) => state.tun),
    );
    final bypassPrivate = ref.watch(
      networkSettingProvider.select((state) => state.bypassPrivateRoute),
    );

    void updateTun(Tun Function(Tun) update) {
      ref
          .read(patchClashConfigProvider.notifier)
          .update((state) => state.copyWith(tun: update(state.tun)));
    }

    Widget routeRow({
      required String title,
      required List<String> values,
      required Tun Function(Tun, List<String>) update,
    }) => IosMemberSettingRow(
      title: title,
      value: '${values.length}',
      onPressed: () async {
        final result = await editIosMemberList(
          context,
          title: title,
          values: values,
          itemLimit: TextInputLimits.cidr,
          validateItem: (item) => validateCidr(item, l),
        );
        if (!context.mounted || result == null) return;
        updateTun((tun) => update(tun, result));
      },
    );

    return IosMemberSettingsPage(
      title: l.network,
      sections: [
        const IosMemberVpnSettings(),
        generateSection(
          title: l.options,
          items: [
            IosMemberSettingRow(
              key: const ValueKey('ios-member-tun-stack'),
              title: l.stackMode,
              value: _stackLabel(stack),
              onPressed: () async {
                final result = await pickIosMemberSetting(
                  context,
                  title: l.stackMode,
                  options: const [TunStack.gvisor, TunStack.mips],
                  label: _stackLabel,
                );
                if (!context.mounted || result == null) return;
                ref
                    .read(vpnSettingProvider.notifier)
                    .update((state) => state.copyWith(iosTunStack: result));
              },
            ),
            if (activeStack == 'gvisor' || activeStack == 'mips')
              ListRow(
                title: Text(strings.activeTunStack),
                trailing: Text(activeStack == 'mips' ? 'MIPS' : 'gVisor'),
              ),
          ],
        ),
        generateSection(
          title: l.tun,
          items: [
            IosMemberSettingRow(
              title: 'MTU',
              value: '${tun.mtu}',
              onPressed: () async {
                final result = await showFloatingDialog<String>(
                  context: context,
                  child: InputDialog(
                    title: 'MTU',
                    value: '${tun.mtu}',
                    resetValue: '$defaultTunMtu',
                    maxLength: TextInputLimits.number,
                    keyboardType: TextInputType.number,
                    validator: (input) {
                      final mtu = int.tryParse(input?.trim() ?? '');
                      return mtu != null && mtu >= minTunMtu && mtu <= maxTunMtu
                          ? null
                          : l.numberRangeTip('MTU', '$minTunMtu', '$maxTunMtu');
                    },
                  ),
                );
                if (!context.mounted || result == null) return;
                updateTun((tun) => tun.copyWith(mtu: int.parse(result.trim())));
              },
            ),
            if (stack == TunStack.mips)
              IosMemberSettingRow(
                title: l.congestionController,
                value: tun.congestionController,
                onPressed: () async {
                  final result = await pickIosMemberSetting(
                    context,
                    title: l.congestionController,
                    options: congestionControllers,
                    label: (value) => value,
                  );
                  if (!context.mounted || result == null) return;
                  updateTun(
                    (tun) => tun.copyWith(congestionController: result),
                  );
                },
              ),
            IosMemberToggleRow(
              title: l.bypassPrivateRoute,
              value: bypassPrivate,
              onChanged: (value) => ref
                  .read(networkSettingProvider.notifier)
                  .update((state) => state.copyWith(bypassPrivateRoute: value)),
            ),
            routeRow(
              title: l.routeAddress,
              values: tun.routeAddress,
              update: (tun, value) => tun.copyWith(routeAddress: value),
            ),
            routeRow(
              title: l.routeExcludeAddress,
              values: tun.routeExcludeAddress,
              update: (tun, value) => tun.copyWith(routeExcludeAddress: value),
            ),
          ],
        ),
      ],
    );
  }
}
