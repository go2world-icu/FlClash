import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';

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
        AppPath.supportDirectory = () async => container;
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

  // The Core keeps a profile's provider files under `proxies` and `rules` of
  // the directory the recipe names, where ensureProviderDirs makes them.
  test('a recipe names the directory its provider files go under', () async {
    final recipe = await sourceRecipeOf(
      profileId: 7,
      type: ProfileType.url,
      trustInbounds: false,
      scriptId: null,
    );

    expect(recipe.source, await appPath.getProfilePath('7'));
    for (final type in const [
      proxiesProviderDirectoryName,
      rulesProviderDirectoryName,
    ]) {
      expect(
        join(recipe.providers!, type),
        await appPath.getProviderDirPath(7, type),
      );
    }
  });

  group('a source recipe', () {
    Future<Recipe> recipeOf(
      ProfileType type, {
      bool trustInbounds = false,
      int? scriptId,
    }) => sourceRecipeOf(
      profileId: 7,
      type: type,
      trustInbounds: trustInbounds,
      scriptId: scriptId,
    );

    test('holds a subscription to what an untrusted source may set', () async {
      final untrusted = await recipeOf(ProfileType.url);
      expect([untrusted.inbounds, untrusted.system], [false, false]);
      expect(untrusted.toJson()['source'], {
        'path': untrusted.source,
        'inbounds': false,
        'system': false,
      });

      final trusted = await recipeOf(ProfileType.url, trustInbounds: true);
      expect([trusted.inbounds, trusted.system], [true, false]);
    });

    test('trusts a file the user brought', () async {
      final file = await recipeOf(ProfileType.file);

      expect([file.inbounds, file.system], [true, true]);
      expect(file.toJson()['source'], {'path': file.source});
    });

    test('runs a bound script, and sends one whose file is gone', () async {
      final scripts = Directory(await appPath.scriptsDirPath)
        ..createSync(recursive: true);
      File(join(scripts.path, '3.js')).writeAsStringSync('const main = c => c');
      File(join(scripts.path, '4.js')).writeAsStringSync('');

      expect(
        (await recipeOf(ProfileType.url, scriptId: 3)).script,
        await appPath.getScriptPath('3'),
      );
      expect(
        (await recipeOf(ProfileType.url, scriptId: 5)).script,
        await appPath.getScriptPath('5'),
      );
      expect((await recipeOf(ProfileType.url, scriptId: 4)).script, isNull);
      expect((await recipeOf(ProfileType.url)).script, isNull);
    });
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
