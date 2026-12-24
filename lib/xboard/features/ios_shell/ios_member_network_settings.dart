import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/views/config/network.dart';
import 'package:fl_clash/xboard/l10n/xboard_strings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'ios_member_setting_controls.dart';
import 'member_connection.dart';

class IosMemberNetworkSettings extends ConsumerWidget {
  const IosMemberNetworkSettings({super.key, this.isAndroid});

  final bool? isAndroid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final ios = ref.watch(memberUsesIosTunnelProvider);
    final android = !ios && (isAndroid ?? system.isAndroid);
    final desktop = !ios && !android && system.isDesktop;
    final strings = xboardStringsForLocale(
      Localizations.localeOf(context).toString(),
    );
    Widget address(String family) => DecorationListItem(
      title: Text(strings.vpnAddress(family)),
      subtitle: Text(strings.unsupportedVersion),
    );
    return IosMemberSettingsPage(
      title: l.network,
      sections: [
        if (android) ...[
          generateSection(items: const [VPNItem()]),
          generateSection(
            title: 'VPN',
            items: [
              const VpnSystemProxyItem(),
              const BypassDomainItem(),
              const AllowBypassItem(),
              address('IPv4'),
              const Ipv6Item(),
              address('IPv6'),
              const DNSHijackingItem(),
            ],
            footer: [
              if (ref.watch(
                networkSettingProvider.select((s) => s.authentication.enable),
              ))
                l.authenticationSystemProxyDesc,
              l.bypassDomainDesc,
            ].join('\n'),
          ),
        ],
        if (desktop) ...[
          const SystemProxySection(),
          const NetworkOptionsSection(),
        ],
        TunSection(
          isDesktop: desktop,
          isLinux: desktop && system.isLinux,
          isWindows: desktop && system.isWindows,
        ),
        if (desktop)
          generateSection(
            title: l.outbound,
            items: outboundItems(isDesktop: true, isLinux: system.isLinux),
          ),
      ],
    );
  }
}
