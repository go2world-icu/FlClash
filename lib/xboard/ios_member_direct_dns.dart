import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';

const _key = DnsOverrideKey.directNameserver;
const _systemDns = 'system://';

bool _isSystemDns(String server) => server == _systemDns || server == 'system';

bool usesSystemDirectDns(PatchClashConfig config) =>
    config.dnsOverrideKeys.contains(_key) &&
    config.dns.directNameserver.any(_isSystemDns);

PatchClashConfig setSystemDirectDns(PatchClashConfig config, bool enabled) {
  if (usesSystemDirectDns(config) == enabled) return config;
  final servers = config.dnsOverrideKeys.contains(_key)
      ? config.dns.directNameserver.where((server) => !_isSystemDns(server))
      : const <String>[];
  return config.copyWith(
    dns: config.dns.copyWith(
      directNameserver: [if (enabled) _systemDns, ...servers],
    ),
    dnsOverrideKeys: {
      ...config.dnsOverrideKeys.where((key) => key != _key),
      if (enabled || servers.isNotEmpty) _key,
    },
  );
}

typedef IosMemberDnsOverrides = ({Dns model, Set<DnsOverrideKey> keys});

IosMemberDnsOverrides iosMemberCustomDns(PatchClashConfig config) {
  if (!usesSystemDirectDns(config)) {
    return (model: config.dns, keys: config.dnsOverrideKeys);
  }
  final servers = config.dns.directNameserver
      .where((server) => !_isSystemDns(server))
      .toList();
  return (
    model: config.dns.copyWith(directNameserver: servers),
    keys: servers.isEmpty
        ? config.dnsOverrideKeys.difference({_key})
        : config.dnsOverrideKeys,
  );
}

PatchClashConfig setIosMemberCustomDns(
  PatchClashConfig config,
  IosMemberDnsOverrides state,
) {
  final updated = config.copyWith(
    dns: state.model,
    dnsOverrideKeys: state.keys,
  );
  return usesSystemDirectDns(config)
      ? setSystemDirectDns(updated, true)
      : updated;
}
