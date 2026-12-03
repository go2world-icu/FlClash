import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/xboard/adapter/flclash_gateway.dart';
import 'package:fl_clash/xboard/l10n/xboard_strings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'ios_member_setting_controls.dart';

class IosMemberRouteMode extends ConsumerWidget {
  const IosMemberRouteMode({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = xboardStringsForLocale(
      Localizations.localeOf(context).toString(),
    );
    final mode = ref.watch(
      patchClashConfigProvider.select((state) => state.mode),
    );
    return IosMemberSettingsPage(
      title: strings.routeMode,
      sections: [
        generateSection(
          items: [
            for (final choice in [Mode.rule, Mode.global])
              DecorationListItem(
                title: Text(
                  choice == Mode.rule ? strings.ruleMode : strings.globalMode,
                ),
                trailing: choice == mode ? const SelectionCheck() : null,
                onPressed: () {
                  if (choice == mode) return;
                  ref.read(flClashGatewayProvider).changeMode(choice);
                },
              ),
          ],
        ),
      ],
    );
  }
}
