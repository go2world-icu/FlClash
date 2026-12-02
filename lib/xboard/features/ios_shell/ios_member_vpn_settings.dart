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
import 'member_connection.dart';

class IosMemberVpnSettings extends ConsumerWidget {
  const IosMemberVpnSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final strings = xboardStringsForLocale(
      Localizations.localeOf(context).toString(),
    );
    final vpn = ref.watch(vpnSettingProvider);
    final isIos = ref.watch(memberUsesIosTunnelProvider);
    final desktop = system.isDesktop && !isIos;
    final systemProxy = desktop
        ? ref.watch(networkSettingProvider.select((state) => state.systemProxy))
        : vpn.systemProxy;
    final domains = ref.watch(
      networkSettingProvider.select((state) => state.bypassDomain),
    );
    return generateSection(
      title: 'VPN',
      items: [
        IosMemberToggleRow(
          title: l.systemProxy,
          value: systemProxy,
          onChanged: (value) {
            if (desktop) {
              ref
                  .read(networkSettingProvider.notifier)
                  .update((state) => state.copyWith(systemProxy: value));
            } else {
              ref
                  .read(vpnSettingProvider.notifier)
                  .update((state) => state.copyWith(systemProxy: value));
            }
          },
        ),
        if (isIos)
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
        if (!desktop)
          IosMemberToggleRow(
            title: 'IPv6',
            value: vpn.ipv6,
            onChanged: (value) => ref
                .read(vpnSettingProvider.notifier)
                .update((state) => state.copyWith(ipv6: value)),
          ),
      ],
      footer: isIos ? strings.proxyMatchDomainsDesc : null,
    );
  }
}

class IosMemberNetworkSettings extends ConsumerWidget {
  const IosMemberNetworkSettings({super.key});

  static String _stackLabel(TunStack stack) => switch (stack) {
    TunStack.mips => 'MIPS',
    TunStack.gvisor => 'gVisor',
    TunStack.system => 'System',
    TunStack.mixed => 'Mixed',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final strings = xboardStringsForLocale(
      Localizations.localeOf(context).toString(),
    );
    final isIos = ref.watch(memberUsesIosTunnelProvider);
    final desktop = system.isDesktop && !isIos;
    final patch = ref.watch(patchClashConfigProvider);
    final tun = ref.watch(
      patchClashConfigProvider.select((state) => state.tun),
    );
    final overrides = patch.tunOverride;
    final overrideKeys = patch.tunOverrideKeys;
    final stack = isIos
        ? ref.watch(
            vpnSettingProvider.select((state) => state.effectiveIosTunStack),
          )
        : tun.stack;
    final activeStack = isIos
        ? ref.watch(
            iosCoreBootProvider.select(
              (state) => state.asData?.value?.tunStack,
            ),
          )
        : null;
    final bypassPrivate = ref.watch(
      networkSettingProvider.select((state) => state.bypassPrivateRoute),
    );

    void updateTun(Tun Function(Tun) update) {
      ref
          .read(patchClashConfigProvider.notifier)
          .update((state) => state.copyWith(tun: update(state.tun)));
    }

    void updateDesktopTun(
      TunOverrideKey key,
      ProfileTun Function(ProfileTun) update,
    ) {
      ref
          .read(patchClashConfigProvider.notifier)
          .update(
            (state) => state.copyWith(
              tunOverride: update(state.tunOverride),
              tunOverrideKeys: {...state.tunOverrideKeys, key},
            ),
          );
    }

    Future<bool> editOverride(TunOverrideKey key, String title) async {
      if (!desktop || !overrideKeys.contains(key)) return true;
      final choice = await pickIosMemberSetting(
        context,
        title: title,
        options: const [true, false],
        label: (value) => value ? l.edit : strings.followProfile,
      );
      if (!context.mounted || choice == null) return false;
      if (!choice) {
        ref
            .read(patchClashConfigProvider.notifier)
            .update(
              (state) => state.copyWith(
                tunOverrideKeys: state.tunOverrideKeys.difference({key}),
              ),
            );
      }
      return choice;
    }

    Widget routeRow({
      required String title,
      required List<String> values,
      required TunOverrideKey key,
      required Tun Function(Tun, List<String>) updateTunValue,
      required ProfileTun Function(ProfileTun, List<String>)
      updateOverrideValue,
    }) => IosMemberSettingRow(
      title: title,
      value: desktop && !overrideKeys.contains(key)
          ? strings.followProfile
          : '${values.length}',
      onPressed: () async {
        if (!await editOverride(key, title)) return;
        if (!context.mounted) return;
        final result = await editIosMemberList(
          context,
          title: title,
          values: values,
          itemLimit: TextInputLimits.cidr,
          validateItem: (item) => validateCidr(item, l),
        );
        if (!context.mounted || result == null) return;
        if (desktop) {
          updateDesktopTun(key, (tun) => updateOverrideValue(tun, result));
        } else {
          updateTun((tun) => updateTunValue(tun, result));
        }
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
                  options: isIos
                      ? const [TunStack.gvisor, TunStack.mips]
                      : TunStack.values,
                  label: _stackLabel,
                );
                if (!context.mounted || result == null) return;
                if (isIos) {
                  ref
                      .read(vpnSettingProvider.notifier)
                      .update((state) => state.copyWith(iosTunStack: result));
                } else {
                  updateTun((tun) => tun.copyWith(stack: result));
                }
              },
            ),
            if (activeStack == 'gvisor' || activeStack == 'mips')
              DecorationListItem(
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
              value: desktop && !overrideKeys.contains(TunOverrideKey.mtu)
                  ? strings.followProfile
                  : '${desktop ? overrides.mtu : tun.mtu}',
              onPressed: () async {
                if (!await editOverride(TunOverrideKey.mtu, 'MTU')) return;
                if (!context.mounted) return;
                final result = await showFloatingDialog<String>(
                  context: context,
                  child: InputDialog(
                    title: 'MTU',
                    value: '${desktop ? overrides.mtu : tun.mtu}',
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
                final mtu = int.parse(result.trim());
                if (desktop) {
                  updateDesktopTun(
                    TunOverrideKey.mtu,
                    (tun) => tun.copyWith(mtu: mtu),
                  );
                } else {
                  updateTun((tun) => tun.copyWith(mtu: mtu));
                }
              },
            ),
            if (stack == TunStack.mips)
              IosMemberSettingRow(
                title: l.congestionController,
                value:
                    desktop &&
                        !overrideKeys.contains(
                          TunOverrideKey.congestionController,
                        )
                    ? strings.followProfile
                    : desktop
                    ? overrides.congestionController
                    : tun.congestionController,
                onPressed: () async {
                  if (!await editOverride(
                    TunOverrideKey.congestionController,
                    l.congestionController,
                  )) {
                    return;
                  }
                  if (!context.mounted) return;
                  final result = await pickIosMemberSetting(
                    context,
                    title: l.congestionController,
                    options: congestionControllers,
                    label: (value) => value,
                  );
                  if (!context.mounted || result == null) return;
                  if (desktop) {
                    updateDesktopTun(
                      TunOverrideKey.congestionController,
                      (tun) => tun.copyWith(congestionController: result),
                    );
                  } else {
                    updateTun(
                      (tun) => tun.copyWith(congestionController: result),
                    );
                  }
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
              values: desktop ? overrides.routeAddress : tun.routeAddress,
              key: TunOverrideKey.routeAddress,
              updateTunValue: (tun, value) => tun.copyWith(routeAddress: value),
              updateOverrideValue: (tun, value) =>
                  tun.copyWith(routeAddress: value),
            ),
            routeRow(
              title: l.routeExcludeAddress,
              values: desktop
                  ? overrides.routeExcludeAddress
                  : tun.routeExcludeAddress,
              key: TunOverrideKey.routeExcludeAddress,
              updateTunValue: (tun, value) =>
                  tun.copyWith(routeExcludeAddress: value),
              updateOverrideValue: (tun, value) =>
                  tun.copyWith(routeExcludeAddress: value),
            ),
          ],
        ),
      ],
    );
  }
}
