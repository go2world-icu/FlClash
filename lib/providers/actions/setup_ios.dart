part of '../action.dart';

Map<String, dynamic> _readIosProfile(String path) {
  final decoded = loadPlainYaml(File(path).readAsStringSync());
  if (decoded is! Map<String, dynamic> || decoded.isEmpty) {
    throw const FormatException('Empty or invalid iOS profile');
  }
  return decoded;
}

String _iosProfileDigest(String yaml) =>
    sha256.convert(utf8.encode(yaml)).toString();

class PreparedIosProfile {
  const PreparedIosProfile._(this.yaml, this._receipt);

  final String yaml;
  final _IosProfileReceipt _receipt;
  SetupParams get params => _receipt.params;
}

typedef _IosProfileReceipt = ({
  String digest,
  String md5,
  ConfigCounts counts,
  _SetupInputs inputs,
  SetupParams params,
});

Future<bool> _waitForIosDisconnect(Ref ref) async {
  bool isIdle(String status) => status == 'disconnected' || status == 'invalid';
  if (isIdle(ref.read(iosTunnelStatusProvider))) return true;
  final idle = Completer<bool>();
  final subscription = ref.listen(iosTunnelStatusProvider, (_, status) {
    if (isIdle(status) && !idle.isCompleted) idle.complete(true);
  });
  try {
    return await idle.future.timeout(
      const Duration(seconds: 10),
      onTimeout: () => false,
    );
  } finally {
    subscription.close();
  }
}

extension _IosProfileSetup on SetupAction {
  Future<PreparedIosProfile> _prepareIosProfile(
    Ref ref,
    int profileId,
    PatchClashConfig patch,
    String path,
  ) async {
    final state = await ref.refresh(setupStateProvider(profileId).future);
    final config = _effectivePatchConfig(patch);
    final params = _setupParams;
    final inputs = (
      state,
      config,
      ref.read(networkSettingProvider),
      params.copyWith(selectedMap: const {}),
    );
    final built = await getProfile(
      setupState: state,
      patchConfig: config,
      localConfigPath: path,
    );
    final digest = await compute(_iosProfileDigest, built.yaml);
    return PreparedIosProfile._(built.yaml, (
      digest: digest,
      md5: built.md5,
      counts: built.counts,
      inputs: inputs,
      params: params,
    ));
  }

  Future<void> _reconcileIosStartup(
    Ref ref,
    _RunRequest request,
    _IosProfileReceipt receipt,
  ) async {
    var matches = false;
    try {
      final startup = await service?.coreState().timeout(
        coreConnectionWaitDuration,
      );
      if (!_isCurrent(request) || _iosStartupReceipt != receipt) return;
      if (startup != null &&
          startup.booted &&
          startup.tunStarted &&
          startup.startupConfigDigest == receipt.digest &&
          startup.startupSetupParams == receipt.params) {
        final id = ref.read(currentProfileIdProvider);
        final state = await ref.refresh(setupStateProvider(id).future);
        matches =
            id == ref.read(currentProfileIdProvider) &&
            receipt.params == _setupParams &&
            receipt.inputs == _configInputs(state);
      }
    } catch (error) {
      commonPrint.log(
        'Unable to confirm iOS startup config: ${compactError(error)}',
        logLevel: LogLevel.warning,
      );
    }
    if (!_isCurrent(request) || _iosStartupReceipt != receipt) return;
    _iosStartupReceipt = null;
    if (!matches) {
      applyProfileDebounce(force: true, silence: true);
      return;
    }
    debouncer.cancel(FunctionTag.applyProfile);
    _pendingForceApply = false;
    _appliedInputs = receipt.inputs;
    globalState.lastConfigMd5 = receipt.md5;
    globalState.lastConfigCounts = receipt.counts;
    commonPrint.log('iOS startup config confirmed');
    await globalState.safeRun(_syncProfileGroups);
  }
}
