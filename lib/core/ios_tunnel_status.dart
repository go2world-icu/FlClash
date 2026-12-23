import 'dart:async';

import 'package:fl_clash/common/system.dart';
import 'package:fl_clash/core/api/errors.dart';
import 'package:fl_clash/core/ios_core_errors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final iosTunnelStatusProvider = NotifierProvider<IosTunnelStatus, String>(
  IosTunnelStatus.new,
);

bool canReportCoreNetworkChange(Ref ref) {
  if (!system.isIOS) return true;
  final status = ref.read(iosTunnelStatusProvider);
  return status == 'connected' || status == 'reasserting';
}

bool isIosTunnelTransitionFailure(Object error, {required bool tunnelActive}) =>
    switch (error) {
      CoreMethodException(:final code) when isIosCoreUnavailableCode(code) =>
        true,
      TimeoutException() when !tunnelActive => true,
      CoreMethodException(:final code) when !tunnelActive =>
        code == 'core_unavailable' || isIosUnansweredCoreCode(code),
      _ => false,
    };

class IosTunnelStatus extends Notifier<String> {
  @override
  String build() => 'disconnected';

  void update(String status) => state = status;
}
