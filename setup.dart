import 'dart:io';

import 'package:path/path.dart' as p;

Future<void> main(List<String> arguments) async {
  final root = p.dirname(Platform.script.toFilePath());
  final ios = arguments.isNotEmpty && arguments.first == 'ios';
  final executable = ios ? 'bash' : 'dart';
  final command = ios
      ? [
          p.join(root, 'ios/scripts/build_ios.sh'),
          'archive',
          ...arguments.skip(1),
        ]
      : [p.join(root, 'tool/package.dart'), ...arguments];
  final process = await Process.start(
    executable,
    command,
    mode: ProcessStartMode.inheritStdio,
  );
  exit(await process.exitCode);
}
