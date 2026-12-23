import 'dart:async';

import 'package:fl_clash/core/api/errors.dart';
import 'package:fl_clash/core/ios_tunnel_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('treats a disconnected runner IPC as an expected tunnel transition', () {
    for (final code in const ['vpn_not_connected', 'ipc_send_failed']) {
      expect(
        isIosTunnelTransitionFailure(
          CoreMethodException(code: code, message: code),
          tunnelActive: true,
        ),
        isTrue,
        reason: code,
      );
    }
  });

  test('silences unanswered calls only while the tunnel is transitioning', () {
    for (final error in <Object>[
      TimeoutException('core.hello'),
      const CoreMethodException(code: 'ipc_timeout', message: 'timeout'),
      const CoreMethodException(code: 'core_unavailable', message: 'stopped'),
    ]) {
      expect(
        isIosTunnelTransitionFailure(error, tunnelActive: false),
        isTrue,
        reason: '$error',
      );
      expect(
        isIosTunnelTransitionFailure(error, tunnelActive: true),
        isFalse,
        reason: '$error',
      );
    }
  });

  test('keeps real Core failures reportable', () {
    expect(
      isIosTunnelTransitionFailure(
        const CoreMethodException(code: 'rejected', message: 'bad config'),
        tunnelActive: false,
      ),
      isFalse,
    );
    expect(
      isIosTunnelTransitionFailure(StateError('failed'), tunnelActive: false),
      isFalse,
    );
  });
}
