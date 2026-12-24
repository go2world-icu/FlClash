import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/views/config/network.dart';
import 'package:fl_clash/widgets/config_item.dart' show validateCidr;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'ios_member_setting_controls.dart';
import 'member_connection.dart';

class IosMemberNetworkSettings extends ConsumerWidget {
  const IosMemberNetworkSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    if (!ref.watch(memberUsesIosTunnelProvider)) {
      return IosMemberSettingsPage(
        title: l.network,
        sections: [
          if (system.isAndroid) const VpnSections(),
          if (system.isDesktop) ...[
            const SystemProxySection(),
            const NetworkOptionsSection(),
          ],
          TunSection(
            isDesktop: system.isDesktop,
            isLinux: system.isLinux,
            isWindows: system.isWindows,
          ),
          if (system.isDesktop)
            generateSection(
              title: l.outbound,
              items: outboundItems(isDesktop: true, isLinux: system.isLinux),
            ),
        ],
      );
    }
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
      required Tun Function(Tun, List<String>) updateTunValue,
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
        updateTun((tun) => updateTunValue(tun, result));
      },
    );

    return IosMemberSettingsPage(
      title: l.network,
      sections: [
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
                final mtu = int.parse(result.trim());
                updateTun((tun) => tun.copyWith(mtu: mtu));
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
              updateTunValue: (tun, value) => tun.copyWith(routeAddress: value),
            ),
            routeRow(
              title: l.routeExcludeAddress,
              values: tun.routeExcludeAddress,
              updateTunValue: (tun, value) =>
                  tun.copyWith(routeExcludeAddress: value),
            ),
          ],
        ),
      ],
    );
  }
}
