import 'dart:async';
import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/ios_lifecycle.dart';
import 'package:fl_clash/core/lib.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/manager/android_manager.dart';
import 'package:fl_clash/plugins/service.dart';
import 'package:fl_clash/plugins/ios_service.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart';

/// The manager stack `lib/application.dart` builds on mobile. iOS has neither a
/// VpnService nor a tile, so it takes the tunnel-backed manager — the upstream
/// file names this one function rather than branching on the platform itself.
Widget mobileManagerStack(Widget child) =>
    system.isIOS ? IosManager(child: child) : AndroidManager(child: child);

class IosManager extends ConsumerStatefulWidget {
  final Widget child;

  const IosManager({super.key, required this.child});

  @override
  ConsumerState<IosManager> createState() => _IosContainerState();
}

class _IosContainerState extends ConsumerState<IosManager>
    with ServiceListener, IosServiceListener {
  @override
  void initState() {
    super.initState();
    ref.listenManual(sharedStateProvider, (prev, next) {
      if (prev != next) service?.syncState(next);
    }, fireImmediately: true);
    service?.addListener(this);
    _dumpTunnelLog();
  }

  /// Print the PacketTunnel extension's captured stderr into the flutter console.
  Future<void> _dumpTunnelLog() async {
    try {
      final homeDir = await appPath.homeDirPath;
      final file = File(join(homeDir, 'ne_stderr.log'));
      if (!await file.exists()) return;
      final lines = await file.readAsLines();
      final tail = lines.length > 60 ? lines.sublist(lines.length - 60) : lines;
      for (final line in tail) {
        commonPrint.log('[NE] $line');
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    service?.removeListener(this);
    super.dispose();
  }

  @override
  void onServiceCrash(String message) {
    commonPrint.log('VPN service crash: $message', logLevel: LogLevel.error);
    super.onServiceCrash(message);
  }

  @override
  void onServiceStatus(String status, int runTime) {
    ref.read(iosTunnelStatusProvider.notifier).update(status);
    ref.read(runClockProvider.notifier).setRunning(status == 'connected');
    if (status == 'connected') {
      unawaited(ref.read(coreActionProvider.notifier).startCore());
    } else if (status == 'disconnected' || status == 'invalid') {
      if (coreLib case final lib?) unawaited(lib.detach());
      ref.read(coreStatusProvider.notifier).value = CoreStatus.disconnected;
    }
    commonPrint.log('vpn status: $status runTime: $runTime');
    // Reconcile UI state with NEVPNStatus — the tunnel can be toggled
    // outside the app (Settings, Shortcuts, on-demand rules, NE crash).
    if (status == 'connected' || status == 'disconnected') {
      _dumpNeStderrLog();
    }
    super.onServiceStatus(status, runTime);
  }

  Future<void> _dumpNeStderrLog() async {
    try {
      final dir = await appPath.homeDirPath;
      final neLog = File(join(dir, 'ne_stderr.log'));
      if (await neLog.exists()) {
        final lines = await neLog.readAsLines();
        final tail = lines.length > 50
            ? lines.sublist(lines.length - 50)
            : lines;
        for (final l in tail) {
          commonPrint.log(l);
        }
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
