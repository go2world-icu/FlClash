/// Generates every branded app and tray icon from the fork-owned ToWorld
/// sources under `assets_source/toworld/`.
///
/// Prerequisites: `rsvg-convert` and `cwebp` on `PATH`.
///
/// Usage:
///   dart tool/generate_toworld_icons.dart
///   dart tool/generate_toworld_icons.dart --update-manifest
library;

import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'src/icons/ico.dart';

const toWorldAppSource = 'assets_source/toworld/app.svg';
const toWorldStatus4Source = 'assets_source/toworld/status_4.svg';
const toWorldManifest = 'assets_source/toworld/icon_manifest.json';

const _macIconDir = 'macos/Runner/AppIcon.icon';
const _androidRes = 'android/app/src/main/res';
const _androidPlayStore = 'android/app/src/main/ic_launcher-playstore.png';
const _windowsAppIcon = 'windows/runner/resources/app_icon.ico';
const _sharedIco = 'assets/images/icon.ico';
const _titleBarIcon = 'assets/images/icon.png';
const _unixTrayDir = 'assets/images/tray/unix';
const _windowsTrayDir = 'assets/images/tray/windows';
const _macosTrayDir = 'assets/images/tray/macos';

const _trayBaseSize = 18;
const _trayScales = [1, 2, 3, 4];
const _trayStatuses = ['status_1', 'status_2', 'status_3', 'status_4'];
const _macosTrayStatuses = ['status_1', 'status_4'];
const _androidDensities = <String, double>{
  'mdpi': 1,
  'hdpi': 1.5,
  'xhdpi': 2,
  'xxhdpi': 3,
  'xxxhdpi': 4,
};
const _androidTelevisionSizes = <String, int>{
  'mdpi': 80,
  'hdpi': 120,
  'xhdpi': 160,
  'xxhdpi': 240,
  'xxxhdpi': 320,
};

const _appBackground = '<rect width="1024" height="1024" fill="#007AFF" />';
const _whiteGlyphFill = 'fill="#FFFFFF"';
const _rocketStart =
    '  <g transform="translate(-172.984720, -225.140917) scale(1.390832)">';
const _svgNamespace = 'xmlns="http://www.w3.org/2000/svg"';

const _androidAdaptiveIcon =
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <background android:drawable="@drawable/ic_launcher_plate"/>\n'
    '    <foreground android:drawable="@drawable/ic_launcher_foreground"/>\n'
    '    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />\n'
    '</adaptive-icon>\n';
const _androidTelevisionAdaptiveIcon =
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <background android:drawable="@drawable/ic_launcher_plate" />\n'
    '    <foreground android:drawable="@drawable/ic_launcher_foreground_tv" />\n'
    '</adaptive-icon>\n';
const _androidPlate =
    '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
    '    android:width="108dp"\n'
    '    android:height="108dp"\n'
    '    android:viewportWidth="240"\n'
    '    android:viewportHeight="240">\n'
    '    <path\n'
    '        android:pathData="M0,0h240v240h-240z"\n'
    '        android:fillColor="#FF007AFF" />\n'
    '</vector>\n';
const _androidBackground =
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<resources>\n'
    '    <color name="ic_launcher_background">#007AFF</color>\n'
    '</resources>\n';

String _androidInset(String percent) =>
    '<inset xmlns:android="http://schemas.android.com/apk/res/android"\n'
    '    android:drawable="@drawable/ic_launcher_art"\n'
    '    android:inset="$percent%" />\n';

Future<void> main(List<String> args) async {
  final updateManifest = args.contains('--update-manifest');
  final unknown = args.where((arg) => arg != '--update-manifest').toList();
  if (unknown.isNotEmpty) {
    stderr.writeln('Unknown argument(s): ${unknown.join(', ')}');
    exitCode = 64;
    return;
  }
  if (!File('pubspec.yaml').existsSync() ||
      !Directory('assets_source/toworld').existsSync()) {
    stderr.writeln('Run this command from the repository root.');
    exitCode = 64;
    return;
  }

  final rsvgConvert = await _findExecutable('rsvg-convert');
  final cwebp = await _findExecutable('cwebp');
  if (rsvgConvert == null || cwebp == null) {
    stderr.writeln('rsvg-convert and cwebp are required on PATH.');
    exitCode = 1;
    return;
  }

  final temp = await Directory.systemTemp.createTemp('toworld_icons_');
  try {
    final source = await ToWorldIconSource.load();
    final renderer = _Renderer(rsvgConvert, cwebp, temp);
    final writer = _IconWriter(renderer);

    await _generateMacos(source, writer);
    await _generateAndroid(source, writer);
    await _generateDesktop(source, writer);

    final manifest = await _buildManifest(writer.paths);
    final encoded = _encodeManifest(manifest);
    final manifestFile = File(toWorldManifest);
    if (updateManifest) {
      await _writeText(manifestFile.path, encoded);
      stdout.writeln(
        'Updated $toWorldManifest (${manifest.length} files, '
        '${writer.changedPaths} changed).',
      );
    } else {
      _verifyManifest(manifestFile, manifest);
      stdout.writeln(
        'Generated ToWorld icons: ${manifest.length} files, '
        '${writer.changedPaths} changed; manifest verified.',
      );
    }
  } on Object catch (error) {
    stderr.writeln('ToWorld icon generation failed: $error');
    exitCode = 1;
  } finally {
    if (temp.existsSync()) {
      await temp.delete(recursive: true);
    }
  }
}

final class ToWorldIconSource {
  ToWorldIconSource._(this.appSvg, this.status4Svg);

  factory ToWorldIconSource.parse({
    required String appSvg,
    required String status4Svg,
  }) {
    if (!appSvg.contains(_appBackground) ||
        !appSvg.contains(_whiteGlyphFill) ||
        !appSvg.contains(_rocketStart)) {
      throw StateError('$toWorldAppSource no longer matches the expected SVG');
    }
    if (!status4Svg.contains('<svg')) {
      throw StateError('$toWorldStatus4Source is not an SVG');
    }
    return ToWorldIconSource._(appSvg, status4Svg);
  }

  static Future<ToWorldIconSource> load() async {
    return ToWorldIconSource.parse(
      appSvg: await File(toWorldAppSource).readAsString(),
      status4Svg: await File(toWorldStatus4Source).readAsString(),
    );
  }

  final String appSvg;
  final String status4Svg;

  String _rocketGroup() {
    final start = appSvg.indexOf(_rocketStart);
    final end = appSvg.lastIndexOf('</svg>');
    if (start < 0 || end <= start) {
      throw StateError('$toWorldAppSource has no rocket group');
    }
    return appSvg.substring(start, end).trimRight();
  }

  String appWithColors({
    String background = '#007AFF',
    String glyph = '#FFFFFF',
  }) {
    var svg = appSvg.replaceFirst(
      _appBackground,
      '<rect width="1024" height="1024" fill="$background" />',
    );
    if (glyph != '#FFFFFF') {
      svg = svg.replaceFirst(_whiteGlyphFill, 'fill="$glyph"');
    }
    return svg;
  }

  String rocketOnly({
    String fill = '#FFFFFF',
    int size = 1024,
    double? scale,
    double? translateX,
    double? translateY,
  }) {
    var group = _rocketGroup();
    if (fill != '#FFFFFF') {
      group = group.replaceFirst(_whiteGlyphFill, 'fill="$fill"');
    }
    final transformed = scale != null;
    final open = transformed
        ? '<g transform="translate(${translateX ?? 0} ${translateY ?? 0}) '
              'scale($scale)">'
        : '';
    final close = transformed ? '</g>' : '';
    return '<svg $_svgNamespace width="$size" height="$size" '
        'viewBox="0 0 $size $size">\n'
        '${transformed ? '$open\n' : ''}'
        '$group\n'
        '${transformed ? '$close\n' : ''}'
        '</svg>\n';
  }

  String androidAdaptiveArt() => rocketOnly(
    size: 720,
    scale: 0.62074,
    translateX: 42.18,
    translateY: 41.87,
  );

  String androidLegacyForeground() =>
      rocketOnly(scale: 0.6667, translateX: 170.667, translateY: 170.667);

  String roundedApp() {
    var rounded = appWithColors().replaceFirstMapped(
      RegExp(r'<svg\b[^>]*>'),
      (match) =>
          '${match[0]}\n'
          '  <defs><clipPath id="round">'
          '<rect width="1024" height="1024" rx="225" ry="225" />'
          '</clipPath></defs>\n'
          '  <g clip-path="url(#round)">',
    );
    rounded = rounded.replaceFirst('</svg>', '</g>\n</svg>');
    return rounded.endsWith('\n') ? rounded : '$rounded\n';
  }

  String banner() {
    return '<svg $_svgNamespace width="320" height="180" '
        'viewBox="0 0 320 180">\n'
        '  <rect width="320" height="180" fill="#007AFF" />\n'
        '  <g transform="translate(77.48 7.399) scale(0.161172)">\n'
        '${_rocketGroup()}\n'
        '  </g>\n'
        '</svg>\n';
  }

  String solidPlate({int size = 1024}) {
    return '<svg $_svgNamespace width="$size" height="$size" '
        'viewBox="0 0 $size $size">\n'
        '  <rect width="$size" height="$size" fill="#007AFF" />\n'
        '</svg>\n';
  }

  String monochromeStatus4() {
    return status4Svg.replaceAllMapped(
      RegExp(r'\b(fill|stroke)="(?!none")[^"]*"'),
      (match) => '${match[1]}="#000000"',
    );
  }
}

Future<void> _generateMacos(
  ToWorldIconSource source,
  _IconWriter writer,
) async {
  final art = await writer.renderer.renderSvg(source.rocketOnly(), 1024, 1024);
  final plate = await writer.renderer.renderSvg(
    source.solidPlate(),
    1024,
    1024,
  );
  await writer.writeBytes('$_macIconDir/Assets/art.png', art);
  await writer.writeBytes('$_macIconDir/Assets/art_dark.png', art);
  await writer.writeBytes('$_macIconDir/Assets/plate.png', plate);
  await writer.writeBytes('$_macIconDir/Assets/plate_dark.png', plate);
  await writer.writeText('$_macIconDir/icon.json', _macIconJson);
}

final String _macIconJson = () {
  return '${const JsonEncoder.withIndent('  ').convert({
    'groups': [
      {
        'layers': [
          {
            'glass': false,
            'image-name-specializations': [
              {'value': 'art.png'},
              {'appearance': 'dark', 'value': 'art_dark.png'},
            ],
            'name': 'art',
          },
        ],
        'shadow': {'kind': 'none', 'opacity': 0},
        'specular': false,
        'translucency': {'enabled': false, 'value': 0.5},
      },
      {
        'layers': [
          {
            'glass': false,
            'image-name-specializations': [
              {'value': 'plate.png'},
              {'appearance': 'dark', 'value': 'plate_dark.png'},
            ],
            'name': 'plate',
          },
        ],
        'shadow': {'kind': 'none', 'opacity': 0},
        'specular': false,
        'translucency': {'enabled': false, 'value': 0.5},
      },
    ],
    'supported-platforms': {
      'squares': ['macOS'],
    },
  })}\n';
}();

Future<void> _generateAndroid(
  ToWorldIconSource source,
  _IconWriter writer,
) async {
  await writer.writeText(
    '$_androidRes/mipmap-anydpi-v26/ic_launcher.xml',
    _androidAdaptiveIcon,
  );
  await writer.writeText(
    '$_androidRes/mipmap-anydpi-v26/ic_launcher_round.xml',
    _androidAdaptiveIcon,
  );
  await writer.writeText(
    '$_androidRes/mipmap-television-anydpi-v26/ic_launcher.xml',
    _androidTelevisionAdaptiveIcon,
  );
  await writer.writeText(
    '$_androidRes/drawable/ic_launcher_plate.xml',
    _androidPlate,
  );
  await writer.writeText(
    '$_androidRes/drawable/ic_launcher_foreground.xml',
    _androidInset('20.0147'),
  );
  await writer.writeText(
    '$_androidRes/drawable/ic_launcher_foreground_tv.xml',
    _androidInset('3.9819'),
  );
  await writer.writeText(
    '$_androidRes/drawable/ic_launcher_monochrome.xml',
    _androidInset('20.0147'),
  );
  await writer.writeText(
    '$_androidRes/values/ic_launcher_background.xml',
    _androidBackground,
  );

  await writer.writeWebp(
    '$_androidRes/drawable-xxxhdpi/ic_launcher_art.webp',
    source.androidAdaptiveArt(),
    width: 720,
    height: 720,
  );

  final rounded = source.roundedApp();
  final foreground = source.androidLegacyForeground();
  for (final entry in _androidDensities.entries) {
    final density = entry.key;
    final scale = entry.value;
    final legacySize = (48 * scale).round();
    final foregroundSize = (108 * scale).round();
    await writer.writeWebp(
      '$_androidRes/mipmap-$density/ic_launcher.webp',
      rounded,
      width: legacySize,
      height: legacySize,
    );
    await writer.writeWebp(
      '$_androidRes/mipmap-$density/ic_launcher_round.webp',
      rounded,
      width: legacySize,
      height: legacySize,
    );
    await writer.writeWebp(
      '$_androidRes/mipmap-$density/ic_launcher_foreground.webp',
      foreground,
      width: foregroundSize,
      height: foregroundSize,
    );
    final televisionSize = _androidTelevisionSizes[density]!;
    await writer.writeWebp(
      '$_androidRes/mipmap-television-$density/ic_launcher.webp',
      rounded,
      width: televisionSize,
      height: televisionSize,
    );
  }

  await writer.writePng(_androidPlayStore, rounded, width: 512, height: 512);
  await writer.writePng(
    '$_androidRes/mipmap-xhdpi/ic_banner.png',
    source.banner(),
    width: 320,
    height: 180,
  );
}

Future<void> _generateDesktop(
  ToWorldIconSource source,
  _IconWriter writer,
) async {
  final rounded = source.roundedApp();
  await writer.writeIco(_windowsAppIcon, rounded, sizes: icoSizes);
  await writer.writeIco(_sharedIco, rounded, sizes: icoSizes);
  await writer.writePng(_titleBarIcon, rounded, width: 68, height: 68);

  final traySources = <String, String>{
    'status_1': source.appWithColors(glyph: '#4F4F4F'),
    'status_2': source.appWithColors(),
    'status_3': source.appWithColors(background: '#008B8C'),
    'status_4': source.status4Svg,
  };
  for (final name in _trayStatuses) {
    final svg = traySources[name]!;
    for (final scale in _trayScales) {
      final directory = scale == 1 ? _unixTrayDir : '$_unixTrayDir/$scale.0x';
      await writer.writePng(
        '$directory/$name.png',
        svg,
        width: _trayBaseSize * scale,
        height: _trayBaseSize * scale,
      );
    }
    await writer.writeIco(
      '$_windowsTrayDir/$name.ico',
      svg,
      sizes: trayIcoSizes,
    );
  }

  final macTraySources = <String, String>{
    'status_1': source.rocketOnly(fill: '#000000'),
    'status_4': source.monochromeStatus4(),
  };
  for (final name in _macosTrayStatuses) {
    final svg = macTraySources[name]!;
    for (final scale in _trayScales) {
      final directory = scale == 1 ? _macosTrayDir : '$_macosTrayDir/$scale.0x';
      await writer.writePng(
        '$directory/$name.png',
        svg,
        width: _trayBaseSize * scale,
        height: _trayBaseSize * scale,
      );
    }
  }
}

Future<void> _writeText(String path, String text) async {
  await _writeBytes(path, utf8.encode(text));
}

Future<void> _writeBytes(String path, List<int> bytes) async {
  final file = File(path);
  if (file.existsSync()) {
    final existing = await file.readAsBytes();
    if (_sameBytes(existing, bytes)) {
      return;
    }
  }
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bytes, flush: true);
}

bool _sameBytes(List<int> a, List<int> b) {
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}

Future<Map<String, String>> _buildManifest(Set<String> paths) async {
  final sorted = SplayTreeMap<String, String>();
  for (final path in paths) {
    final file = File(path);
    if (!file.existsSync()) {
      throw StateError('Generated icon is missing: $path');
    }
    sorted[path] = sha256.convert(await file.readAsBytes()).toString();
  }
  return sorted;
}

String _encodeManifest(Map<String, String> files) {
  return '${const JsonEncoder.withIndent('  ').convert({'files': files})}\n';
}

void _verifyManifest(File manifestFile, Map<String, String> expected) {
  if (!manifestFile.existsSync()) {
    throw StateError(
      '$toWorldManifest is missing; run with --update-manifest.',
    );
  }
  final decoded = jsonDecode(manifestFile.readAsStringSync());
  final rawFiles = decoded is Map ? decoded['files'] : null;
  if (rawFiles is! Map) {
    throw StateError('$toWorldManifest has no files map.');
  }
  final actual = <String, String>{
    for (final entry in rawFiles.entries) '${entry.key}': '${entry.value}',
  };
  final differences = <String>[];
  for (final entry in expected.entries) {
    if (actual[entry.key] != entry.value) {
      differences.add('${entry.key}: regenerated');
    }
  }
  for (final path in actual.keys) {
    if (!expected.containsKey(path)) {
      differences.add('$path: stale');
    }
  }
  if (differences.isNotEmpty) {
    throw StateError(
      '$toWorldManifest is out of date (${differences.join(', ')}); '
      'run with --update-manifest after an intentional icon change.',
    );
  }
}

Future<String?> _findExecutable(String name) async {
  final result = await Process.run(Platform.isWindows ? 'where' : 'which', [
    name,
  ], runInShell: Platform.isWindows);
  if (result.exitCode != 0) {
    return null;
  }
  return (result.stdout as String).trim();
}

final class _IconWriter {
  _IconWriter(this.renderer);

  final _Renderer renderer;
  final Set<String> _paths = {};
  int _changedPaths = 0;

  Set<String> get paths => _paths;
  int get changedPaths => _changedPaths;

  Future<void> writeText(String path, String text) async {
    await writeBytes(path, utf8.encode(text));
  }

  Future<void> writeBytes(String path, List<int> bytes) async {
    final file = File(path);
    final unchanged =
        file.existsSync() && _sameBytes(await file.readAsBytes(), bytes);
    if (!unchanged) {
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes, flush: true);
      _changedPaths++;
    }
    _paths.add(path);
  }

  Future<void> writePng(
    String path,
    String svg, {
    required int width,
    required int height,
  }) async {
    await writeBytes(path, await renderer.renderSvg(svg, width, height));
  }

  Future<void> writeWebp(
    String path,
    String svg, {
    required int width,
    required int height,
  }) async {
    final png = await renderer.renderSvg(svg, width, height);
    await writeBytes(path, await renderer.toWebp(png));
  }

  Future<void> writeIco(
    String path,
    String svg, {
    required List<int> sizes,
  }) async {
    final entries = <IcoEntry>[];
    for (final size in sizes) {
      entries.add(
        IcoEntry(size: size, png: await renderer.renderSvg(svg, size, size)),
      );
    }
    await writeBytes(path, buildIco(entries));
  }
}

final class _Renderer {
  _Renderer(this.rsvgConvert, this.cwebp, this.tempDir);

  final String rsvgConvert;
  final String cwebp;
  final Directory tempDir;
  int _sequence = 0;

  Future<Uint8List> renderSvg(String svg, int width, int height) async {
    final input = File('${tempDir.path}/${_sequence++}.svg');
    final output = File('${input.path}.png');
    await input.writeAsString(svg, flush: true);
    final result = await Process.run(rsvgConvert, [
      '-w',
      '$width',
      '-h',
      '$height',
      '-o',
      output.path,
      input.path,
    ]);
    if (result.exitCode != 0) {
      throw StateError('rsvg-convert failed: ${result.stderr}');
    }
    return output.readAsBytes();
  }

  Future<Uint8List> toWebp(Uint8List png) async {
    final input = File('${tempDir.path}/${_sequence++}.png');
    final output = File('${input.path}.webp');
    await input.writeAsBytes(png, flush: true);
    final result = await Process.run(cwebp, [
      '-quiet',
      '-lossless',
      '-exact',
      '-z',
      '9',
      input.path,
      '-o',
      output.path,
    ]);
    if (result.exitCode != 0) {
      throw StateError('cwebp failed: ${result.stderr}');
    }
    return output.readAsBytes();
  }
}
