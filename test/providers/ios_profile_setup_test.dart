import 'dart:io';

import 'package:fl_clash/core/controller.dart';
import 'package:fl_clash/core/interface.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/action.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/providers/core.dart';
import 'package:fl_clash/providers/database.dart';
import 'package:fl_clash/providers/state.dart';
import 'package:fl_clash/state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart';
import 'package:riverpod/riverpod.dart';
import 'package:yaml/yaml.dart';

import '../helpers/app_paths.dart';
import '../helpers/test_profiles.dart';

class _MockCoreHandlerInterface extends Mock implements CoreHandlerInterface {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const nullProfileSetupState = SetupState(
    profileId: null,
    profileLastUpdateDate: null,
    profileType: ProfileType.file,
    extendType: ExtendType.standard,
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
    await AppLocalizations.load(const Locale('en'));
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
    final core = _MockCoreHandlerInterface();
    final scoped = ProviderContainer(
      overrides: [
        profilesProvider.overrideWith(() => TestProfiles([profile])),
        currentProfileIdProvider.overrideWithBuild((_, _) => profile.id),
        setupStateProvider.overrideWith(
          (_, id) => nullProfileSetupState.copyWith(
            profileId: id,
            addedRules: [Rule.parse('DOMAIN,added.test,MATCH')],
            overrides: const ProfileOverrides(
              dns: Dns(nameserver: ['1.1.1.1']),
              dnsOverrideKeys: {DnsOverrideKey.nameserver},
            ),
          ),
        ),
        coreHandlerProvider.overrideWithValue(CoreController.scoped(core)),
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
    expect(prepared.params.base, isNull);
    verifyZeroInteractions(core);
  });
}
