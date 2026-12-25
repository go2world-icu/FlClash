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
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:xml/xml.dart';

import 'src/icons/ico.dart';

const toWorldAppSource = 'assets_source/toworld/app.svg';
const toWorldIosIcons = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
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

const _canvasUnits = 240.0;
const _glyphHeightUnits = 120.0;
const _phoneGlyphDp = 45.69;
const _tvGlyphDp = 70.12;
const _adaptiveDp = 108.0;
const _splashDp = 288.0;
const _haloPixels = 160;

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
const _androidArt =
    '<layer-list xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <item android:drawable="@drawable/ic_launcher_halo" />\n'
    '    <item android:drawable="@drawable/ic_launcher_glyph" />\n'
    '</layer-list>\n';

String _androidInset(String drawable, double percent) =>
    '<inset xmlns:android="http://schemas.android.com/apk/res/android"\n'
    '    android:drawable="@drawable/$drawable"\n'
    '    android:inset="${_fixed(percent, 4)}%" />\n';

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

    final manifest = await _buildManifest({
      ...writer.paths,
      for (final file in Directory(
        toWorldIosIcons,
      ).listSync().whereType<File>())
        if (file.path.endsWith('.png') || file.path.endsWith('Contents.json'))
          file.path.replaceAll('\\', '/'),
    });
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
  ToWorldIconSource._(this.appSvg, this._androidGlyphPaths);

  static Future<ToWorldIconSource> load() async {
    final appSvg = await File(toWorldAppSource).readAsString();
    if (!appSvg.contains(_appBackground) ||
        !appSvg.contains(_whiteGlyphFill) ||
        !appSvg.contains(_rocketStart)) {
      throw StateError('$toWorldAppSource no longer matches the expected SVG');
    }
    return ToWorldIconSource._(appSvg, _normalizeAndroidGlyphPaths(appSvg));
  }

  final String appSvg;
  final List<String> _androidGlyphPaths;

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

  String androidGlyphVector({
    required double targetDp,
    required bool innerLight,
  }) {
    final stroke = innerLight
        ? '\n            android:strokeColor="#00000000"'
              '\n            android:strokeWidth="0"'
        : '';
    final pathXml = _androidGlyphPaths
        .map(
          (path) =>
              '        <path\n'
              '            android:pathData="$path"\n'
              '            android:fillColor="#FFFFFFFF"$stroke />\n',
        )
        .join();
    return '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
        '    android:width="${_fixed(targetDp, 2)}dp"\n'
        '    android:height="${_fixed(targetDp, 2)}dp"\n'
        '    android:viewportWidth="240"\n'
        '    android:viewportHeight="240">\n'
        '    <group\n'
        '        android:scaleX="1"\n'
        '        android:scaleY="1"\n'
        '        android:translateX="0"\n'
        '        android:translateY="0">\n'
        '$pathXml'
        '    </group>\n'
        '</vector>\n';
  }

  String androidForegroundInset(double glyphDp) {
    final artDp = glyphDp * _canvasUnits / _glyphHeightUnits;
    final percent = (_adaptiveDp - artDp) / (2 * _adaptiveDp) * 100;
    return _androidInset('ic_launcher_art', percent);
  }

  String androidSplashInset() {
    const glyphDp = _phoneGlyphDp / _adaptiveDp * _splashDp;
    final artDp = glyphDp * _canvasUnits / _glyphHeightUnits;
    final percent = (_splashDp - artDp) / (2 * _splashDp) * 100;
    return _androidInset('ic_splash_glyph', percent);
  }

  String androidMonochrome() {
    const scale =
        (_phoneGlyphDp / _adaptiveDp * _canvasUnits) / _glyphHeightUnits;
    final translate = (_canvasUnits * (1 - scale)) / 2;
    final pathXml = _androidGlyphPaths
        .map(
          (path) =>
              '        <path\n'
              '            android:pathData="$path"\n'
              '            android:fillColor="#FF000000" />\n',
        )
        .join();
    return '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
        '    android:width="108dp"\n'
        '    android:height="108dp"\n'
        '    android:viewportWidth="240"\n'
        '    android:viewportHeight="240">\n'
        '    <group\n'
        '        android:scaleX="${_fixed(scale, 5)}"\n'
        '        android:scaleY="${_fixed(scale, 5)}"\n'
        '        android:translateX="${_fixed(translate, 3)}"\n'
        '        android:translateY="${_fixed(translate, 3)}">\n'
        '$pathXml'
        '    </group>\n'
        '</vector>\n';
  }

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

  String developerTray({required bool monochrome}) {
    final rocket = monochrome
        ? rocketOnly(fill: '#000000')
        : appWithColors(background: '#6336B7');
    final color = monochrome ? '#000000' : '#FFFFFF';
    return rocket.replaceFirst(
      '</svg>',
      '<circle cx="844" cy="844" r="124" fill="$color"/></svg>',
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
    '$_androidRes/drawable/ic_launcher_art.xml',
    _androidArt,
  );
  await writer.writeText(
    '$_androidRes/drawable/ic_launcher_glyph.xml',
    source.androidGlyphVector(
      targetDp: _phoneGlyphDp * _canvasUnits / _glyphHeightUnits,
      innerLight: true,
    ),
  );
  await writer.writeText(
    '$_androidRes/drawable/ic_splash_glyph.xml',
    source.androidGlyphVector(
      targetDp:
          _phoneGlyphDp /
          _adaptiveDp *
          _splashDp *
          _canvasUnits /
          _glyphHeightUnits,
      innerLight: false,
    ),
  );
  await writer.writeText(
    '$_androidRes/drawable/ic_launcher_foreground.xml',
    source.androidForegroundInset(_phoneGlyphDp),
  );
  await writer.writeText(
    '$_androidRes/drawable/ic_launcher_foreground_tv.xml',
    source.androidForegroundInset(_tvGlyphDp),
  );
  await writer.writeText(
    '$_androidRes/drawable/ic_splash.xml',
    source.androidSplashInset(),
  );
  await writer.writeText(
    '$_androidRes/drawable/ic_launcher_monochrome.xml',
    source.androidMonochrome(),
  );
  await writer.writeText(
    '$_androidRes/values/ic_launcher_background.xml',
    _androidBackground,
  );

  const halo =
      '<svg $_svgNamespace width="$_haloPixels" '
      'height="$_haloPixels" viewBox="0 0 $_haloPixels $_haloPixels"></svg>';
  await writer.writeWebp(
    '$_androidRes/drawable-xxxhdpi/ic_launcher_halo.webp',
    halo,
    width: _haloPixels,
    height: _haloPixels,
  );

  final rounded = source.roundedApp();
  for (final entry in _androidDensities.entries) {
    final density = entry.key;
    final scale = entry.value;
    final legacySize = (48 * scale).round();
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
    'status_4': source.developerTray(monochrome: false),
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
    'status_4': source.developerTray(monochrome: true),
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

String _fixed(double value, [int digits = 2]) {
  if (value.abs() < 1e-9) {
    return '0';
  }
  final text = value.toStringAsFixed(digits);
  return text.contains('.')
      ? text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')
      : text;
}

List<String> _normalizeAndroidGlyphPaths(String svg) {
  final root = XmlDocument.parse(svg).rootElement;
  final paths = <List<_FlatSubpath>>[];
  void visit(XmlElement element, _Transform outer) {
    switch (element.name.local) {
      case 'svg':
        for (final child in element.childElements) {
          visit(child, outer);
        }
      case 'g':
        final next = outer.then(
          _Transform.parse(element.getAttribute('transform')),
        );
        for (final child in element.childElements) {
          visit(child, next);
        }
      case 'path':
        final data = element.getAttribute('d');
        if (data != null) {
          paths.add(
            _parseSvgPath(
              data,
              outer.then(_Transform.parse(element.getAttribute('transform'))),
            ),
          );
        }
    }
  }

  visit(root, _Transform.identity);
  if (paths.isEmpty) {
    throw StateError('$toWorldAppSource has no paths to convert');
  }

  var minX = double.infinity;
  var minY = double.infinity;
  var maxX = double.negativeInfinity;
  var maxY = double.negativeInfinity;
  for (final path in paths) {
    for (final subpath in path) {
      for (final point in subpath.points) {
        minX = math.min(minX, point.x);
        minY = math.min(minY, point.y);
        maxX = math.max(maxX, point.x);
        maxY = math.max(maxY, point.y);
      }
    }
  }
  final height = maxY - minY;
  if (!height.isFinite || height <= 0) {
    throw StateError('$toWorldAppSource has no drawable glyph');
  }
  final scale = _glyphHeightUnits / height;
  final centerX = (minX + maxX) / 2;
  final centerY = (minY + maxY) / 2;

  _Point normalize(_Point point) => _Point(
    (point.x - centerX) * scale + _canvasUnits / 2,
    (point.y - centerY) * scale + _canvasUnits / 2,
  );

  return [
    for (final path in paths)
      [
        for (final subpath in path)
          _encodeSubpath(
            subpath.points.map(normalize).toList(),
            subpath.closed,
          ),
      ].join(' '),
  ];
}

String _encodeSubpath(List<_Point> points, bool closed) {
  if (points.isEmpty) {
    return '';
  }
  final buffer = StringBuffer()
    ..write('M${_fixed(points.first.x)},${_fixed(points.first.y)}');
  var previous = points.first;
  for (final point in points.skip(1)) {
    if ((point.x - previous.x).abs() < 0.005 &&
        (point.y - previous.y).abs() < 0.005) {
      continue;
    }
    buffer.write(' L${_fixed(point.x)},${_fixed(point.y)}');
    previous = point;
  }
  if (closed) {
    buffer.write(' Z');
  }
  return buffer.toString();
}

List<_FlatSubpath> _parseSvgPath(String data, _Transform transform) {
  final letters = RegExp(
    r'[A-Za-z]',
  ).allMatches(data).map((m) => m[0]!).toSet();
  if (letters.any((letter) => !'MmLlCcZz'.contains(letter))) {
    throw StateError('$toWorldAppSource uses an unsupported path command');
  }
  final subpaths = <_FlatSubpath>[];
  var currentRaw = _Point.zero;
  var current = transform.apply(currentRaw);
  var subpathStart = _Point.zero;
  List<_Point>? active;
  var activeClosed = false;

  void finishActive() {
    if (active != null && active!.isNotEmpty) {
      subpaths.add(_FlatSubpath(active!, closed: activeClosed));
    }
    active = null;
    activeClosed = false;
  }

  for (final command in RegExp(
    r'([MmLlCcZz])([^MmLlCcZz]*)',
  ).allMatches(data)) {
    final code = command[1]!;
    final numbers = [
      for (final match in RegExp(
        r'-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?',
      ).allMatches(command[2]!))
        double.parse(match[0]!),
    ];
    final relative = code == code.toLowerCase();
    switch (code.toUpperCase()) {
      case 'M':
        if (numbers.length < 2 || numbers.length.isOdd) {
          throw StateError('invalid move in $toWorldAppSource');
        }
        for (var index = 0; index < numbers.length; index += 2) {
          final x = numbers[index];
          final y = numbers[index + 1];
          final raw = relative
              ? _Point(currentRaw.x + x, currentRaw.y + y)
              : _Point(x, y);
          if (index == 0) {
            finishActive();
            subpathStart = raw;
            currentRaw = raw;
            current = transform.apply(raw);
            active = [current];
          } else {
            currentRaw = raw;
            current = transform.apply(raw);
            active!.add(current);
          }
        }
      case 'L':
        if (numbers.length.isOdd) {
          throw StateError('invalid line in $toWorldAppSource');
        }
        for (var index = 0; index < numbers.length; index += 2) {
          final x = numbers[index];
          final y = numbers[index + 1];
          final raw = relative
              ? _Point(currentRaw.x + x, currentRaw.y + y)
              : _Point(x, y);
          currentRaw = raw;
          current = transform.apply(raw);
          if (active == null) {
            subpathStart = raw;
            active = [current];
          } else {
            active!.add(current);
          }
        }
      case 'C':
        if (numbers.isEmpty || numbers.length % 6 != 0) {
          throw StateError('invalid curve in $toWorldAppSource');
        }
        for (var index = 0; index < numbers.length; index += 6) {
          final x1 = numbers[index] + (relative ? currentRaw.x : 0);
          final y1 = numbers[index + 1] + (relative ? currentRaw.y : 0);
          final x2 = numbers[index + 2] + (relative ? currentRaw.x : 0);
          final y2 = numbers[index + 3] + (relative ? currentRaw.y : 0);
          final x = numbers[index + 4] + (relative ? currentRaw.x : 0);
          final y = numbers[index + 5] + (relative ? currentRaw.y : 0);
          final p0 = current;
          final p1 = transform.apply(_Point(x1, y1));
          final p2 = transform.apply(_Point(x2, y2));
          final p3 = transform.apply(_Point(x, y));
          active ??= [p0];
          active!.addAll(_flattenCubic(p0, p1, p2, p3));
          currentRaw = _Point(x, y);
          current = p3;
        }
      case 'Z':
        if (active != null) {
          activeClosed = true;
          finishActive();
        }
        currentRaw = subpathStart;
        current = transform.apply(currentRaw);
    }
  }
  finishActive();
  return subpaths;
}

List<_Point> _flattenCubic(
  _Point p0,
  _Point p1,
  _Point p2,
  _Point p3, [
  int depth = 0,
]) {
  final flat =
      _distanceToLine(p1, p0, p3) <= _flattenTolerance &&
      _distanceToLine(p2, p0, p3) <= _flattenTolerance;
  if (flat || depth >= 10) {
    return [p3];
  }
  final p01 = _midpoint(p0, p1);
  final p12 = _midpoint(p1, p2);
  final p23 = _midpoint(p2, p3);
  final p012 = _midpoint(p01, p12);
  final p123 = _midpoint(p12, p23);
  final mid = _midpoint(p012, p123);
  return [
    ..._flattenCubic(p0, p01, p012, mid, depth + 1),
    ..._flattenCubic(mid, p123, p23, p3, depth + 1),
  ];
}

_Point _midpoint(_Point a, _Point b) =>
    _Point((a.x + b.x) / 2, (a.y + b.y) / 2);

double _distanceToLine(_Point point, _Point a, _Point b) {
  final dx = b.x - a.x;
  final dy = b.y - a.y;
  final length = math.sqrt(dx * dx + dy * dy);
  if (length == 0) {
    return math.sqrt(
      (point.x - a.x) * (point.x - a.x) + (point.y - a.y) * (point.y - a.y),
    );
  }
  return ((point.x - a.x) * dy - (point.y - a.y) * dx).abs() / length;
}

const _flattenTolerance = 1.4;

final class _Point {
  const _Point(this.x, this.y);

  static const zero = _Point(0, 0);

  final double x;
  final double y;
}

final class _FlatSubpath {
  const _FlatSubpath(this.points, {required this.closed});

  final List<_Point> points;
  final bool closed;
}

final class _Transform {
  const _Transform(this.sx, this.sy, this.dx, this.dy);

  static const identity = _Transform(1, 1, 0, 0);

  final double sx;
  final double sy;
  final double dx;
  final double dy;

  _Point apply(_Point point) => _Point(sx * point.x + dx, sy * point.y + dy);

  _Transform then(_Transform inner) => _Transform(
    sx * inner.sx,
    sy * inner.sy,
    sx * inner.dx + dx,
    sy * inner.dy + dy,
  );

  static _Transform parse(String? source) {
    var result = identity;
    if (source == null) {
      return result;
    }
    for (final match in RegExp(r'([A-Za-z]+)\(([^)]*)\)').allMatches(source)) {
      final values = [
        for (final value in RegExp(
          r'-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?',
        ).allMatches(match[2]!))
          double.parse(value[0]!),
      ];
      final transform = switch (match[1]) {
        'translate' when values.isNotEmpty => _Transform(
          1,
          1,
          values[0],
          values.length > 1 ? values[1] : 0,
        ),
        'scale' when values.length == 1 => _Transform(
          values[0],
          values[0],
          0,
          0,
        ),
        'scale' when values.length >= 2 => _Transform(
          values[0],
          values[1],
          0,
          0,
        ),
        _ => throw StateError('unsupported transform in $toWorldAppSource'),
      };
      result = result.then(transform);
    }
    return result;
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
