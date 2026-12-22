part of '../action.dart';

class PreparedIosProfile {
  const PreparedIosProfile(this.yaml, this.params);

  final String yaml;
  final SetupParams params;
}

extension IosProfileSetup on SetupAction {
  Future<bool> startSelectedIosProfile() async {
    final profile = _iosRef.read(currentProfileProvider);
    if (profile == null) return false;
    final file = await profile.file;
    final built = await prepareIosProfile(
      profile.id,
      _iosRef.read(patchClashConfigProvider),
      file.path,
    );
    await appPath.ensureProviderDirs(profile.id);
    await File(
      await appPath.configFilePath,
    ).writeAsStringAtomically(built.yaml);
    final problem = await service?.saveState(
      _iosRef.read(sharedStateProvider).copyWith(setupParams: built.params),
    );
    if (problem == null || problem.isNotEmpty) return false;
    return startPreparedIosProfile(built);
  }

  Future<PreparedIosProfile> prepareIosProfile(
    int profileId,
    PatchClashConfig patch,
    String path,
  ) async {
    final setupState = await _iosRef.read(setupStateProvider(profileId).future);
    final inputs = _iosRef
        .read(configInputsProvider)
        .copyWith(patchConfig: patch, tailscale: const Tailscale());
    final document = loadPlainYaml(await File(path).readAsString());
    if (document is! Map<String, dynamic>) {
      throw const FormatException('iOS profile must be a YAML map');
    }
    final built = await getProfile(
      setupState: setupState,
      inputs: inputs,
      localConfig: document,
    );
    if (built.base != null) {
      throw StateError('iOS profile requires a complete configuration');
    }
    return PreparedIosProfile(built.yaml, _iosRef.read(setupParamsProvider));
  }

  Future<bool> startPreparedIosProfile(PreparedIosProfile profile) =>
      startIosTunnel();

  Future<bool> startIosTunnel() async {
    await CoreController.initGeo();
    final problem = await service?.init() ?? '';
    if (problem.isNotEmpty) return false;
    return await service?.startTunnel() ?? false;
  }

  Future<bool> stopIosTunnel() async => await service?.stopTunnel() ?? false;
}
