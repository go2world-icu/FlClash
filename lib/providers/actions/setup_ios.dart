part of '../action.dart';

typedef PreparedIosProfile = Map<String, Object?>;

extension IosProfileSetup on SetupAction {
  Future<bool> startSelectedIosProfile() async {
    final profile = _iosRef.read(currentProfileProvider);
    if (profile == null) return false;
    final built = await prepareIosProfile(
      profile.id,
      _iosRef.read(patchClashConfigProvider),
    );
    await appPath.ensureProviderDirs(profile.id);
    await _iosRef.read(vpnOptionsProvider.future);
    final problem = await service?.saveState(
      _iosRef.read(sharedStateProvider),
      built,
    );
    if (problem == null || problem.isNotEmpty) return false;
    return startIosTunnel();
  }

  Future<PreparedIosProfile> prepareIosProfile(
    int profileId,
    PatchClashConfig patch,
  ) async {
    final setupState = await _iosRef.read(setupStateProvider(profileId).future);
    final inputs = _iosRef
        .read(configInputsProvider)
        .copyWith(patchConfig: patch);
    final recipe = await _profileBuilder.recipeOf(
      setupState: setupState,
      inputs: inputs,
    );
    final (kind, fields) = ComposeProfile(recipe).source;
    final developer = _iosRef.read(isDeveloperBuildProvider);
    return {
      'source': {
        kind: {
          ...fields,
          'selection': _iosRef.read(selectedMapProvider),
          'options': coreOptionsArgOf(
            _iosRef.read(coreOptionsProvider),
          ).toJson(),
          'host': hostSettingsOf(
            patch,
            credential: _iosRef.read(hostCredentialProvider),
            developerBuild: developer,
          ).toJson(),
          'tailscaleInbound': inputs.tailscale
              .openInbound(developerBuild: developer)
              .toJson(),
        },
      },
    };
  }

  Future<bool> startIosTunnel() async {
    await CoreController.initGeo();
    final problem = await service?.init() ?? '';
    if (problem.isNotEmpty) return false;
    return await service?.startTunnel() ?? false;
  }

  Future<bool> stopIosTunnel() async => await service?.stopTunnel() ?? false;
}
