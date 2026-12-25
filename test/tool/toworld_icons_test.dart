import 'package:test/test.dart';

import '../../tool/generate_toworld_icons.dart';

void main() {
  late ToWorldIconSource source;

  setUpAll(() async {
    source = await ToWorldIconSource.load();
  });

  test('the fork-owned source carries the ToWorld blue rocket', () {
    expect(source.appSvg, contains('#007AFF'));
    expect(source.appSvg, contains('fill="#FFFFFF"'));
    expect(source.appSvg, isNot(contains('#FDFCFC')));
  });

  test('transparent rocket drops the plate and recolors only the glyph', () {
    final black = source.rocketOnly(fill: '#000000');
    expect(black, isNot(contains('<rect')));
    expect(black, contains('fill="#000000"'));
    expect(black, isNot(contains('fill="#FFFFFF"')));
  });

  test('Android launcher glyph is a centered vector with the fork art', () {
    final vector = source.androidGlyphVector(
      targetDp: 45.69 * 240 / 120,
      innerLight: true,
    );
    expect(vector, startsWith('<vector'));
    expect(vector, contains('android:viewportWidth="240"'));
    expect(vector, contains('android:scaleX="1"'));
    expect(vector, contains('android:fillColor="#FFFFFFFF"'));
    expect(vector, contains('android:strokeColor'));
    expect(source.androidForegroundInset(45.69), contains('ic_launcher_art'));
    expect(source.androidForegroundInset(70.12), contains('ic_launcher_art'));
  });

  test('Android splash and monochrome glyphs stay flat and centered', () {
    final splash = source.androidGlyphVector(
      targetDp: 45.69 / 108 * 288 * 240 / 120,
      innerLight: false,
    );
    expect(splash, contains('android:fillColor="#FFFFFFFF"'));
    expect(splash, isNot(contains('stroke')));
    expect(source.androidSplashInset(), contains('ic_splash_glyph'));
    final monochrome = source.androidMonochrome();
    expect(monochrome, contains('android:fillColor="#FF000000"'));
    expect(monochrome, contains('android:viewportWidth="240"'));
  });

  test('rounded app and TV banner keep the ToWorld branding', () {
    final rounded = source.roundedApp();
    expect(rounded, contains('clip-path="url(#round)"'));
    expect(rounded, contains('#007AFF'));
    expect(rounded, contains('#FFFFFF'));

    final banner = source.banner();
    expect(banner, contains('viewBox="0 0 320 180"'));
    expect(banner, contains('fill="#007AFF"'));
  });

  test('developer trays retain the rocket with a separate badge', () {
    for (final mono in [true, false]) {
      final svg = source.developerTray(monochrome: mono);
      final rocket = mono
          ? source.rocketOnly(fill: '#000000')
          : source.appWithColors(background: '#6336B7');
      expect(svg, contains('<circle '));
      expect(svg.replaceFirst(RegExp(r'<circle [^>]+/>'), ''), rocket);
    }
  });
}
