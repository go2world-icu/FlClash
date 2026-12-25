import 'dart:io';

import 'package:fl_clash/common/constant.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/toworld_brand.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  test('all upstream and member locales use the fork name', () {
    expect(brand, 'ToWorld');
    expect(appName, brand);
    final files = catalogs.toList();
    for (final root in ['arb/', 'lib/xboard/l10n/arb/']) {
      expect(
        files.any((f) => f.path.replaceAll('\\', '/').startsWith(root)),
        isTrue,
        reason: root,
      );
    }
    expect(
      files.expand(unbrandedMessages),
      isEmpty,
      reason: 'Run dart tool/toworld_brand.dart and flutter gen-l10n',
    );
  });

  test('display names change without rewriting system identifiers or URLs', () {
    const identifiers =
        'FlClashCore FlClashCore.exe FlClashHelperService '
        'FlClashHelperService.exe FlClash.lock FlClash MITM CA '
        'https://example.org/FlClash';
    expect(brandMessage('启动FlClash。 $identifiers'), '启动ToWorld。 $identifiers');
    expect(brandMessage('Open ToWorld'), 'Open ToWorld');
  });

  test('desktop app names and launchers use the fork name', () {
    expect(
      _read('lib/common/constant.dart'),
      contains("const appName = '$brand';"),
    );
    expect(_read('lib/common/protocol.dart'), contains('Name=\$appName'));

    final appInfo = _read('macos/Runner/Configs/AppInfo.xcconfig');
    expect(appInfo, contains('PRODUCT_NAME = $brand\n'));
    final project = _read('macos/Runner.xcodeproj/project.pbxproj');
    expect('PRODUCT_NAME = $brand;'.allMatches(project).length, 3);
    expect(project, contains('path = $brand.app;'));
    expect(
      'INFOPLIST_KEY_CFBundleDisplayName = $brand;'.allMatches(project).length,
      3,
    );
    expect(
      _read('macos/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme'),
      contains('BuildableName = "$brand.app"'),
    );

    final windowsCmake = _read('windows/CMakeLists.txt');
    expect(windowsCmake, contains('project($brand '));
    expect(windowsCmake, contains('set(BINARY_NAME "$brand")'));
    final runner = _read('windows/runner/Runner.rc');
    expect(runner, contains('"FileDescription", "$brand"'));
    expect(runner, contains('"ProductName", "$brand"'));
    expect(runner, contains('"OriginalFilename", "$brand.exe"'));
    expect(
      _read('windows/runner/main.cpp'),
      contains('window.Create(L"$brand"'),
    );
    final windowsPackaging = _read('windows/packaging/exe/make_config.yaml');
    expect(windowsPackaging, contains('app_name: $brand'));
    expect(windowsPackaging, contains('display_name: $brand'));
    expect(windowsPackaging, contains('executable_name: $brand.exe'));
    expect(windowsPackaging, contains('output_base_file_name: $brand.exe'));

    expect(
      _read('linux/CMakeLists.txt'),
      contains('set(BINARY_NAME "$brand")'),
    );
    expect(
      '"$brand"'.allMatches(_read('linux/runner/my_application.cc')).length,
      2,
    );
    for (final format in ['deb', 'rpm', 'appimage']) {
      final config = _read('linux/packaging/$format/make_config.yaml');
      expect(config, contains('display_name: $brand'), reason: format);
      expect(config, contains('generic_name: $brand'), reason: format);
    }
  });

  test('iOS bundle and VPN display the fork name', () {
    final plist = _read('ios/Runner/Info.plist');
    for (final key in ['CFBundleDisplayName', 'CFBundleName']) {
      expect(
        plist,
        matches(RegExp('<key>$key</key>\\s*<string>$brand</string>')),
        reason: key,
      );
    }
    final channel = _read('ios/Runner/Channels/ServiceChannel.swift');
    expect(channel, contains('forInfoDictionaryKey: "CFBundleDisplayName"'));
    expect(channel, contains('?? "$brand"'));
    expect(
      channel,
      contains('manager.localizedDescription = Self.displayName'),
    );
  });

  test('Android launchers and locale overrides share the fork name', () {
    final manifest = _read('android/app/src/main/AndroidManifest.xml');
    expect(manifest, contains('android:label="@string/app_name"'));
    expect(manifest, isNot(contains('android:label="FlClash"')));
    expect(
      _read('android/common/src/main/res/values/strings.xml'),
      contains('<string name="app_name">$brand</string>'),
    );
    for (final module in ['app', 'common']) {
      for (final file in Directory(
        'android/$module/src',
      ).listSync(recursive: true).whereType<File>()) {
        if (!file.path.endsWith('.xml')) continue;
        final source = file.readAsStringSync();
        for (final match in RegExp(
          r'<string\b[^>]*name="app_name"[^>]*>([^<]*)</string>',
        ).allMatches(source)) {
          expect(match[1], brand, reason: file.path);
        }
      }
    }
  });
}
