import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';

VpnOptions buildIosVpnOptions(
  VpnOptions options, {
  required VpnProps settings,
  required Tun tun,
  required bool bypassPrivateRoute,
}) {
  final stack = settings.effectiveIosTunStack;
  return options.copyWith(
    stack: stack.name,
    proxyMatchDomains: settings.proxyMatchDomains,
    routeExcludeAddress: tun.excludedRoutes(
      bypassPrivateRoute: bypassPrivateRoute,
    ),
    congestionController: stack == TunStack.mips
        ? options.congestionController
        : '',
  );
}
