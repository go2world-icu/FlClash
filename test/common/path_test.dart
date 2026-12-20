import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:yaml/yaml.dart';

import '../helpers/app_paths.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;

  setUpAll(() async {
    root = Directory.systemTemp.createTempSync('path_test');
    await useAppPaths(root);
  });

  tearDownAll(() {
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  group('iOS shared temporary files', () {
    late Directory container;
    late Directory sandbox;

    setUp(() async {
      container = await Directory(join(root.path, 'app-group')).create();
      sandbox = await Directory(join(root.path, 'runner-cache')).create();
    });

    Future<Directory> sharedTemporaryDirectory() => forkTempDir(
      () async => sandbox,
      isIOS: true,
      containerPath: () async => container.path,
    );

    test(
      'refresh validates a shared file and saves rewritten content',
      () async {
        AppPath.temporaryDirectory = sharedTemporaryDirectory;
        await appPath.rebind();
        addTearDown(() async => useAppPaths(root));
        final profile = Profile.normal(label: 'subscription');
        late String validatedPath;
        final updated = await profile.saveFile(
          Uint8List.fromList(utf8.encode('proxies: []')),
          validate: (path, _) async {
            validatedPath = path;
            expect(isWithin(container.path, path), isTrue);
            expect(isWithin(sandbox.path, path), isFalse);
            expect(await File(path).readAsString(), 'proxies: []');
            await File(path).writeAsString('proxies: [{name: converted}]');
            return null;
          },
        );

        expect(updated.lastUpdateDate, isNotNull);
        expect(
          await (await profile.file).readAsString(),
          'proxies: [{name: converted}]',
        );
        expect(await File(validatedPath).exists(), isFalse);
      },
    );

    test('non-iOS keeps the platform temporary directory', () async {
      final directory = await forkTempDir(
        () async => sandbox,
        isIOS: false,
        containerPath: () => throw StateError('must not access App Group'),
      );
      expect(directory.path, sandbox.path);
    });

    test('missing App Group keeps the sandbox fallback', () async {
      final directory = await forkTempDir(
        () async => sandbox,
        isIOS: true,
        containerPath: () async => null,
      );
      expect(directory.path, sandbox.path);
    });
  });

  group('iOS shared home directory', () {
    test('creates shared directories when missing', () async {
      final container = await Directory(
        join(root.path, 'fresh-home-app-group'),
      ).create();
      final home = Directory(join(container.path, appName));
      await home.create();
      await File(join(home.path, profilesDirectoryName)).writeAsString('');
      final directory = await forkDataDir(
        () async => throw StateError('unused'),
        isIOS: true,
        containerPath: () async => container.path,
      );

      expect(
        await Directory(join(directory.path, profilesDirectoryName)).exists(),
        isTrue,
      );
      expect(await Directory(join(directory.path, 'xboard')).exists(), isTrue);
    });

    test('repairs directories the app cannot write', () async {
      if (Platform.isWindows) return;
      final container = await Directory(
        join(root.path, 'home-app-group'),
      ).create();
      final home = Directory(join(container.path, appName));
      final profiles = Directory(join(home.path, profilesDirectoryName));
      final xboard = Directory(join(home.path, 'xboard'));
      await profiles.create(recursive: true);
      await xboard.create(recursive: true);
      await Process.run('chmod', ['0555', profiles.path]);
      await Process.run('chmod', ['0555', xboard.path]);
      addTearDown(() async {
        if (await home.exists()) await home.delete(recursive: true);
      });

      final directory = await forkDataDir(
        () async => throw StateError('unused'),
        isIOS: true,
        containerPath: () async => container.path,
      );

      expect(directory.path, home.path);
      final profileProbe = File(
        join(directory.path, profilesDirectoryName, '.write-probe'),
      );
      await profileProbe.writeAsString('ok');
      await profileProbe.delete();
      final boardProbe = File(join(directory.path, 'xboard', '.write-probe'));
      await boardProbe.writeAsString('ok');
      await boardProbe.delete();
    });
  });

  test('provider directories match the paths handed to the core', () async {
    const proxiesUrl = 'https://example.com/a.yaml';
    const rulesUrl = 'https://example.com/b.yaml';
    final proxiesDir = await appPath.getProviderDirPath(
      7,
      proxiesProviderDirectoryName,
    );
    final rulesDir = await appPath.getProviderDirPath(
      7,
      rulesProviderDirectoryName,
    );

    final result = await makeRealProfileTask(
      MakeRealProfileState(
        profilesPath: await appPath.profilesPath,
        profileId: 7,
        rawConfig: {
          'proxy-providers': {
            'a': {'type': 'http', 'url': proxiesUrl},
          },
          'rule-providers': {
            'b': {'type': 'http', 'url': rulesUrl},
          },
        },
        realPatchConfig: const PatchClashConfig(),
        appendSystemDns: false,
        proxyGroups: const [],
        rules: const [],
        addedRules: const [],
        defaultUA: 'FlClash',
      ),
    );
    final config = loadYaml(result.yaml) as YamlMap;

    expect(
      config['proxy-providers']['a']['path'],
      join(proxiesDir, 'a@$proxiesUrl'.toMd5()),
    );
    expect(
      config['rule-providers']['b']['path'],
      join(rulesDir, 'b@$rulesUrl'.toMd5()),
    );
  });

  test('confines a provider path the profile tried to choose', () async {
    final proxiesDir = await appPath.getProviderDirPath(
      7,
      proxiesProviderDirectoryName,
    );
    final rulesDir = await appPath.getProviderDirPath(
      7,
      rulesProviderDirectoryName,
    );

    final result = await makeRealProfileTask(
      MakeRealProfileState(
        profilesPath: await appPath.profilesPath,
        profileId: 7,
        rawConfig: {
          'proxy-providers': {
            'escape': {'type': 'file', 'path': '../../../../config.yaml'},
            'urlless': {'type': 'http', 'path': 'cache.db'},
            'literal': {
              'type': 'inline',
              'payload': ['DIRECT'],
            },
          },
          'rule-providers': {
            'sneak': {'type': 'file', 'path': '/etc/hosts'},
          },
        },
        realPatchConfig: const PatchClashConfig(),
        appendSystemDns: false,
        proxyGroups: const [],
        rules: const [],
        addedRules: const [],
        defaultUA: 'FlClash',
      ),
    );
    final config = loadYaml(result.yaml) as YamlMap;

    expect(
      config['proxy-providers']['escape']['path'],
      join(proxiesDir, 'proxy-providers/escape'.toMd5()),
    );
    expect(
      config['proxy-providers']['urlless']['path'],
      join(proxiesDir, 'proxy-providers/urlless'.toMd5()),
    );
    expect(config['proxy-providers']['literal']['path'], isNull);
    expect(
      config['rule-providers']['sneak']['path'],
      join(rulesDir, 'rule-providers/sneak'.toMd5()),
    );
  });

  test('survives a provider section that is not a map', () async {
    final result = await makeRealProfileTask(
      MakeRealProfileState(
        profilesPath: await appPath.profilesPath,
        profileId: 7,
        rawConfig: {
          'proxy-providers': ['not-a-map'],
          'rule-providers': {
            'broken': ['also-not-a-map'],
          },
        },
        realPatchConfig: const PatchClashConfig(),
        appendSystemDns: false,
        proxyGroups: const [],
        rules: const [],
        addedRules: const [],
        defaultUA: 'FlClash',
      ),
    );

    expect(result.yaml, isNotEmpty);
  });

  test('ensureProviderDirs creates both provider directories', () async {
    await appPath.ensureProviderDirs(9);

    for (final type in const [
      proxiesProviderDirectoryName,
      rulesProviderDirectoryName,
    ]) {
      expect(
        Directory(await appPath.getProviderDirPath(9, type)).existsSync(),
        isTrue,
      );
    }

    await expectLater(appPath.ensureProviderDirs(9), completes);
  });
}
