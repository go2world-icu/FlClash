bool isIosCoreUnavailableCode(String code) =>
    code == 'vpn_not_connected' || code == 'ipc_send_failed';

bool isIosUnansweredCoreCode(String code) =>
    isIosCoreUnavailableCode(code) ||
    const {
      'ipc_timeout',
      'ipc_empty_reply',
      'ipc_invalid_reply',
      'core_timeout',
      'core_empty_reply',
    }.contains(code);
