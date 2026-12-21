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

  test('Android adaptive art keeps the 720px safe composition', () {
    final svg = source.androidAdaptiveArt();
    expect(svg, contains('viewBox="0 0 720 720"'));
    expect(svg, contains('scale(0.62074)'));
    expect(svg, isNot(contains('#007AFF')));
  });

  test('Android legacy foreground keeps the scaled rocket', () {
    final svg = source.androidLegacyForeground();
    expect(svg, contains('translate(170.667 170.667) scale(0.6667)'));
    expect(svg, isNot(contains('<rect')));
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

  test('macOS status four is rendered as a monochrome template', () {
    final svg = source.monochromeStatus4();
    expect(svg, contains('fill="#000000"'));
    expect(svg, isNot(contains('fill="url(#bug-grad)"')));
  });
}
