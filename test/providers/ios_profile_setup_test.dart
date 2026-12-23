import 'dart:io';

import 'package:fl_clash/common/app_localizations.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/action.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/providers/database.dart';
import 'package:fl_clash/providers/state.dart';
import 'package:fl_clash/state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart';
import 'package:riverpod/riverpod.dart';
import 'package:yaml/yaml.dart';

import '../helpers/app_paths.dart';
import '../helpers/test_profiles.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const nullProfileSetupState = SetupState(
    profileId: null,
    profileLastUpdateDate: null,
    profileType: ProfileType.file,
    rules: [],
    proxyGroups: [],
    addedRules: [],
    script: null,
    overrides: ProfileOverrides(),
  );

  test('iOS startup builds the full profile with overrides and added rules '
      'before the Core is reachable', () async {
    final tempDir = await Directory.systemTemp.createTemp(
      'ios_profile_setup_test',
    );
    addTearDown(() => tempDir.delete(recursive: true));
    await useAppPaths(tempDir);
    loadAppLocalizations(const Locale('en'));
    globalState.packageInfo = PackageInfo(
      appName: 'FlClash',
      packageName: 'com.follow.clash',
      version: '0.0.0',
      buildNumber: '0',
    );
    final profile = Profile.normal(label: 'p');
    final file = File(join(tempDir.path, 'ios-startup.yaml'));
    await file.writeAsString('''
dns:
  enable: true
  nameserver: [9.9.9.9]
proxy-groups:
  - {name: Proxy, type: select, proxies: [DIRECT]}
rules:
  - MATCH,Proxy
''');
    final scoped = ProviderContainer(
      overrides: [
        profilesProvider.overrideWith(() => TestProfiles([profile])),
        currentProfileIdProvider.overrideWithBuild((_, _) => profile.id),
        tailscaleSettingProvider.overrideWithBuild(
          (_, _) =>
              const Tailscale(enable: true, hostname: 'ios-should-ignore'),
        ),
        setupStateProvider.overrideWith(
          (_, id) => nullProfileSetupState.copyWith(
            profileId: id,
            addedRules: [Rule.parse('DOMAIN,added.test,Proxy')],
            overrides: const ProfileOverrides(
              dns: Dns(nameserver: ['1.1.1.1']),
              dnsOverrideKeys: {DnsOverrideKey.nameserver},
            ),
          ),
        ),
      ],
    );
    addTearDown(scoped.dispose);

    final prepared = await scoped
        .read(setupActionProvider.notifier)
        .prepareIosProfile(profile.id, const PatchClashConfig(), file.path);

    final config = loadYaml(prepared.yaml) as YamlMap;
    expect(config['dns']['nameserver'], contains('1.1.1.1'));
    expect(config['dns']['nameserver'], isNot(contains('9.9.9.9')));
    expect(config['proxy-groups'].single['name'], 'Proxy');
    expect(config['rules'], ['DOMAIN,added.test,Proxy', 'MATCH,Proxy']);
    final mesh = config['mesh'] as YamlMap;
    expect(mesh['tailscale']['enable'], isTrue);
    expect(mesh['tailscale']['hostname'], 'ios-should-ignore');
    expect(prepared.params.base, isNull);
  });
}
