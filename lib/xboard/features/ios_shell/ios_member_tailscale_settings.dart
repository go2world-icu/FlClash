import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/config/tailscale.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ios_member_setting_controls.dart';
import 'member_connection.dart';

class IosMemberTailscaleEntry extends ConsumerWidget {
  const IosMemberTailscaleEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phase = ref.watch(tailnetPhaseProvider);
    return IosMemberSettingRow(
      leading: const GlyphIcon(AppGlyphs.computer),
      title: context.appLocalizations.tailscale,
      value: phase.label,
      onPressed: () =>
          openIosMemberSettings(context, const _IosMemberTailscaleSettings()),
    );
  }
}

class _IosMemberTailscaleSettings extends ConsumerWidget {
  const _IosMemberTailscaleSettings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(memberUsesIosTunnelProvider)) return const TailscaleView();
    return ProviderScope(
      overrides: [effectiveTunProvider.overrideWithValue(true)],
      child: const TailscaleView(),
    );
  }
}
