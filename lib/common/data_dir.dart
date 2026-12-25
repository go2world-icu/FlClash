import 'dart:io';

import 'package:fl_clash/common/constant.dart';
import 'package:fl_clash/common/print.dart';
import 'package:fl_clash/common/system.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart';

Future<String?> _containerPath() => const MethodChannel(
  '$packageName/app',
).invokeMethod<String>('getContainerPath');

/// Resolves the app's home directory.
///
/// On iOS the core runs inside the PacketTunnel extension, which shares no
/// sandbox with the app, so config.yaml, geodata and profiles have to live in
/// the App Group container — the one place both processes can read.
///
/// Everything else is the fork's own choice to keep a per-app subdirectory
/// (see the merge runbook's deliberate divergences). `lib/common/path.dart` —
/// an upstream file — keeps one call instead of all of this.
Future<Directory> forkDataDir(
  Future<Directory> Function() supportDirectory, {
  bool? isIOS,
  Future<String?> Function()? containerPath,
}) async {
  if (isIOS ?? system.isIOS) {
    final container = await (containerPath ?? _containerPath)();
    if (container == null) {
      // App Group entitlement missing/not signed — the NE extension will
      // NOT be able to see profiles written here.
      commonPrint.log(
        'App Group container unavailable, falling back to sandbox',
        logLevel: LogLevel.error,
      );
      return _appSubdirectory(await supportDirectory());
    }
    final dir = Directory(join(container, appName));
    await dir.create(recursive: true);
    await _ensureWritableDirectory(
      Directory(join(dir.path, profilesDirectoryName)),
    );
    await _ensureWritableDirectory(Directory(join(dir.path, 'xboard')));
    commonPrint.log('homeDir: ${dir.path}');
    return dir;
  }
  return _appSubdirectory(await supportDirectory());
}

Future<void> _ensureWritableDirectory(Directory directory) async {
  if (!await directory.exists()) {
    if (FileSystemEntity.typeSync(directory.path) ==
        FileSystemEntityType.file) {
      await File(directory.path).delete();
    }
    await directory.create(recursive: true);
    return;
  }
  final probe = File(join(directory.path, '.write-probe-$pid'));
  try {
    await probe.writeAsString('', flush: true);
    await probe.delete();
    return;
  } on FileSystemException {
    await probe.delete().then((_) {}, onError: (_) {});
  }
  if (!await directory.list(followLinks: false).isEmpty) {
    commonPrint.log(
      'Unwritable directory is not empty: ${directory.path}',
      logLevel: LogLevel.warning,
    );
    return;
  }
  await directory.delete();
  await directory.create(recursive: true);
}

Future<Directory> forkTempDir(
  Future<Directory> Function() temporaryDirectory, {
  bool? isIOS,
  Future<String?> Function()? containerPath,
}) async {
  if (!(isIOS ?? system.isIOS)) return temporaryDirectory();
  final sharedPath = await (containerPath ?? _containerPath)();
  if (sharedPath == null) return temporaryDirectory();
  final directory = Directory(join(sharedPath, 'Library', 'Caches', appName));
  return directory.create(recursive: true);
}

Future<Directory> _appSubdirectory(Directory supportDirectory) async {
  final dir = Directory(join(supportDirectory.path, appName));
  await dir.create(recursive: true);
  return dir;
}
