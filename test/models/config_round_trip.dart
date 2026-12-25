part of 'config_test.dart';

T roundTrip<T>(
  Object? Function() toJson,
  T Function(Map<String, Object?> json) fromJson,
) {
  final encoded = jsonEncode(toJson());
  final decoded = jsonDecode(encoded) as Map<String, Object?>;
  return fromJson(decoded);
}

ConfigPatch _patchOf(
  PatchClashConfig config, [
  CoreOptions options = const CoreOptions(testUrl: ''),
]) => configPatchOf(
  config,
  authentication: const [],
  hostCredential: 'host:secret',
  options: options,
);
