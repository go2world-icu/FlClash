part of 'core_manager_test.dart';

const _nullProfileSetupState = SetupState(
  profileId: null,
  profileLastUpdateDate: null,
  profileType: ProfileType.file,
  rules: [],
  proxyGroups: [],
  addedRules: [],
  script: null,
  overrides: ProfileOverrides(),
);

class _ThrowingProxyGroupsDto extends ProxyGroupsDto {
  const _ThrowingProxyGroupsDto();

  @override
  List<GroupInfo> get groups => throw const FormatException('bad groups dto');
}

ProxyGroupsDto _proxyListing(String name) => ProxyGroupsDto(
  order: [name],
  groups: [
    GroupInfo(
      name: name,
      type: 'Selector',
      now: 'node',
      all: const ['node'],
      testUrl: '',
      hidden: false,
      icon: '',
      emptyFallback: '',
    ),
  ],
  nodes: const [NodeInfo(name: 'node', type: 'ss')],
);

class _ApplyRecordingSetupAction extends SetupAction {
  int updates = 0;
  int applies = 0;
  int globalRulesApplies = 0;

  @override
  void applyIfGlobalRulesUsed() => globalRulesApplies++;

  @override
  Future<void> updateConfigDebounce() async {
    updates++;
  }

  @override
  void applyProfileDebounce({bool silence = false, bool force = false}) {
    applies++;
  }
}

class _ProfileChangeSetupAction extends SetupAction {
  int fullSetups = 0;

  @override
  Future<bool> fullSetup() async {
    fullSetups++;
    return true;
  }
}

class _RecordingProxiesAction extends ProxiesAction {
  final delays = <Delay>[];
  int groupUpdates = 0;

  @override
  void setDelays(Iterable<Delay> values) => delays.addAll(values);

  @override
  Future<void> updateGroups() async => groupUpdates++;
}

class _LostRecordingSetupAction extends SetupAction {
  int lostCount = 0;

  @override
  void onCoreLost() => lostCount++;
}

class _Feeds {
  final crashes = StreamController<String>.broadcast();
  final dns =
      StreamController<({List<DnsEntry> entries, int dropped})>.broadcast();
  final events = StreamController<List<CoreEventDto>>.broadcast();
  final connections = StreamController<ConnectionUpdate>.broadcast();
  final proxies = StreamController<ProxyUpdate>.broadcast();
  final logs = StreamController<List<LogEntry>>.broadcast();
  final engine = StreamController<EngineStatus>.broadcast();

  Future<void> close() => Future.wait([
    crashes.close(),
    dns.close(),
    events.close(),
    connections.close(),
    proxies.close(),
    logs.close(),
    engine.close(),
  ]);
}
