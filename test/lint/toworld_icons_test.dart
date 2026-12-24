import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:test/test.dart';

import '../../tool/generate_toworld_icons.dart';

Map<String, String> _manifest() {
  final file = File(toWorldManifest);
  if (!file.existsSync()) {
    fail('$toWorldManifest is missing');
  }
  final decoded = jsonDecode(file.readAsStringSync());
  final files = decoded is Map ? decoded['files'] : null;
  if (files is! Map) {
    fail('$toWorldManifest has no files map');
  }
  return {for (final entry in files.entries) '${entry.key}': '${entry.value}'};
}

void main() {
  test('the ToWorld icon manifest covers every platform', () {
    final files = _manifest();
    expect(
      files.keys,
      containsAll(const [
        'macos/Runner/AppIcon.icon/Assets/art.png',
        'macos/Runner/AppIcon.icon/Assets/plate.png',
        'macos/Runner/AppIcon.icon/icon.json',
        'android/app/src/main/res/drawable-xxxhdpi/ic_launcher_halo.webp',
        'android/app/src/main/res/drawable/ic_launcher_art.xml',
        'android/app/src/main/res/drawable/ic_launcher_glyph.xml',
        'android/app/src/main/res/drawable/ic_launcher_monochrome.xml',
        'android/app/src/main/res/drawable/ic_splash.xml',
        'android/app/src/main/res/drawable/ic_splash_glyph.xml',
        'android/app/src/main/ic_launcher-playstore.png',
        'windows/runner/resources/app_icon.ico',
        'assets/images/icon.png',
        'assets/images/icon.ico',
        'assets/images/tray/unix/status_1.png',
        'assets/images/tray/windows/status_1.ico',
        'assets/images/tray/macos/status_1.png',
      ]),
    );
  });

  test('every generated ToWorld icon matches its pinned digest', () {
    final files = _manifest();
    final mismatches = <String>[];
    for (final entry in files.entries) {
      final file = File(entry.key);
      if (!file.existsSync()) {
        mismatches.add('${entry.key}: missing');
        continue;
      }
      final digest = sha256.convert(file.readAsBytesSync()).toString();
      if (digest != entry.value) {
        mismatches.add('${entry.key}: expected ${entry.value}, got $digest');
      }
    }
    expect(
      mismatches,
      isEmpty,
      reason:
          'An upstream merge or an icon generator overwrote the ToWorld '
          'branding. Run tool/generate_toworld_icons.dart.',
    );
  });
}
