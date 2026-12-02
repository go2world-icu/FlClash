import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_clash/xboard/config_check.dart';
import 'package:fl_clash/xboard/features/initialization/initialization.dart';
import 'package:fl_clash/xboard/xboard.dart';

import 'features/ios_shell/ios_shell.dart';
import 'xboard_material_theme.dart';

/// 面板独立的 gen-l10n 本地化入口。
export 'l10n/xboard_strings.dart';

Widget buildXBoardHome() => const XBoardMaterialTheme(child: XBoardIosShell());

/// Warms the panel's storage and runs its initialization — the panel's screens
/// assume both have happened, and neither is part of the core's own startup.
void preloadXBoard(WidgetRef ref) {
  XBoardLogger.flushPending();
  if (!hasXboardConfig) return;
  warmUpXBoardStorage().then((_) {
    ref.read(initializationProvider.notifier).initialize().catchError((_) {});
  });
}
