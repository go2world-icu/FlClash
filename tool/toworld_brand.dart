import 'dart:convert';
import 'dart:io';

const brand = 'ToWorld';

final _names = RegExp(
  r'https?://[^\s"]+|FlClash(?:Core(?:\.exe)?|HelperService(?:\.exe)?| MITM CA|\.lock)\b|FlClash',
);

String brandMessage(String message) => message.replaceAllMapped(
  _names,
  (match) => match[0] == 'FlClash' ? brand : match[0]!,
);

Iterable<File> get catalogs sync* {
  for (final directory in ['arb', 'lib/xboard/l10n/arb']) {
    yield* Directory(
      directory,
    ).listSync().whereType<File>().where((file) => file.path.endsWith('.arb'));
  }
}

Iterable<String> unbrandedMessages(File file) sync* {
  final data = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  for (final MapEntry(:key, :value) in data.entries) {
    if (!key.startsWith('@') &&
        value is String &&
        brandMessage(value) != value) {
      yield '${file.path} → $key';
    }
  }
}

void main() {
  final entry = RegExp(
    r'^(\s*"[^@"][^"]*"\s*:\s*)("(?:[^"\\]|\\.)*")',
    multiLine: true,
  );
  for (final file in catalogs) {
    final before = file.readAsStringSync();
    final after = before.replaceAllMapped(entry, (match) {
      final value = jsonDecode(match[2]!) as String;
      final branded = brandMessage(value);
      return branded == value ? match[0]! : '${match[1]}${jsonEncode(branded)}';
    });
    if (after != before) file.writeAsStringSync(after);
    for (final issue in unbrandedMessages(file)) {
      stderr.writeln(issue);
      exitCode = 1;
    }
  }
}
