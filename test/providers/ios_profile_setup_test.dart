import 'dart:convert';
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
import 'package:riverpod/riverpod.dart';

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

  test('iOS startup builds a recipe with overrides and added rules '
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
    final file = await profile.file;
    await file.parent.create(recursive: true);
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
        .prepareIosProfile(profile.id, const PatchClashConfig());

    final apply = (prepared['source'] as Map)['compose'] as Map;
    final recipe = apply['compose'] as Map;
    expect(recipe['source']['path'], file.path);
    expect(
      apply.keys,
      containsAll(['selection', 'options', 'host', 'tailscaleInbound']),
    );
    final patch = jsonEncode(recipe['patch']);
    expect(patch, contains('1.1.1.1'));
    expect(patch, isNot(contains('9.9.9.9')));
    expect(patch, contains('DOMAIN,added.test,Proxy'));
    expect(patch, contains('ios-should-ignore'));
    expect(await file.readAsString(), contains('MATCH,Proxy'));
  });
}
