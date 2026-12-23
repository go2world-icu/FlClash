import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

const concordUpstreamPolicyPath = '.agents/concord-upstream-edits.json';
const _concordDirectory = 'concord';

class ConcordUpstreamEdit {
  const ConcordUpstreamEdit({
    required this.reason,
    required this.maxChangedLines,
    this.allowDelete = false,
  });

  final String reason;
  final int? maxChangedLines;
  final bool allowDelete;

  factory ConcordUpstreamEdit.fromJson(String path, Object? value) {
    if (value is! Map<String, Object?>) {
      throw FormatException('$path must be a JSON object');
    }
    final reason = value['reason'];
    if (reason is! String || reason.trim().isEmpty) {
      throw FormatException('$path.reason must be a non-empty string');
    }
    final rawMax = value['maxChangedLines'];
    if (rawMax != null && (rawMax is! int || rawMax < 0)) {
      throw FormatException(
        '$path.maxChangedLines must be a non-negative integer or null',
      );
    }
    final rawAllowDelete = value['allowDelete'];
    if (rawAllowDelete != null && rawAllowDelete is! bool) {
      throw FormatException('$path.allowDelete must be a boolean');
    }
    return ConcordUpstreamEdit(
      reason: reason.trim(),
      maxChangedLines: rawMax as int?,
      allowDelete: rawAllowDelete as bool? ?? false,
    );
  }
}

class ConcordUpstreamPolicy {
  const ConcordUpstreamPolicy({required this.upstream, required this.modified});

  final String upstream;
  final Map<String, ConcordUpstreamEdit> modified;

  factory ConcordUpstreamPolicy.fromJson(
    String path,
    Map<String, Object?> value,
  ) {
    final upstream = value['upstream'];
    if (upstream is! String || !RegExp(r'^[0-9a-f]{40}$').hasMatch(upstream)) {
      throw FormatException(
        '$path.upstream must be a 40-character commit hash',
      );
    }
    final rawModified = value['modified'];
    if (rawModified is! Map<String, Object?>) {
      throw FormatException('$path.modified must be a JSON object');
    }
    final modified = <String, ConcordUpstreamEdit>{};
    for (final entry in rawModified.entries) {
      modified[entry.key] = ConcordUpstreamEdit.fromJson(
        '$path.modified.${entry.key}',
        entry.value,
      );
    }
    return ConcordUpstreamPolicy(upstream: upstream, modified: modified);
  }

  static ConcordUpstreamPolicy load(String path) {
    final file = File(path);
    if (!file.existsSync()) {
      throw FormatException('Missing Concord upstream policy: $path');
    }
    final decoded = jsonDecode(file.readAsStringSync());
    if (decoded is! Map<String, Object?>) {
      throw FormatException('$path must hold a JSON object');
    }
    return ConcordUpstreamPolicy.fromJson(path, decoded);
  }
}

class ConcordDiffEntry {
  const ConcordDiffEntry({
    required this.path,
    required this.status,
    required this.added,
    required this.deleted,
    required this.binary,
  });

  final String path;
  final String status;
  final int added;
  final int deleted;
  final bool binary;

  int get changedLines => added + deleted;
  bool get isNew => status == 'A';
}

class ConcordUpstreamCheck {
  const ConcordUpstreamCheck({required this.entries, required this.violations});

  final List<ConcordDiffEntry> entries;
  final List<String> violations;
}

List<String> evaluateConcordUpstreamEdits(
  ConcordUpstreamPolicy policy,
  List<ConcordDiffEntry> entries,
) {
  final violations = <String>[];
  final modifiedEntries = [
    for (final entry in entries)
      if (!entry.isNew) entry,
  ];
  final changedPaths = {for (final entry in modifiedEntries) entry.path};

  for (final entry in modifiedEntries) {
    final allowed = policy.modified[entry.path];
    if (allowed == null) {
      violations.add(
        '${entry.path}: modifies an upstream file without a reviewed entry '
        'in $concordUpstreamPolicyPath. Prefer a new package or file, or add '
        'an explicit reason and line budget.',
      );
      continue;
    }
    if (entry.status == 'D' && !allowed.allowDelete) {
      violations.add(
        '${entry.path}: deletes an upstream file; prefer a new file and a '
        'minimal anchor',
      );
      continue;
    }
    final limit = allowed.maxChangedLines;
    if (limit == null) continue;
    if (entry.binary) {
      violations.add(
        '${entry.path}: binary upstream file changes require '
        'maxChangedLines: null and a reviewed reason',
      );
    } else if (entry.changedLines > limit) {
      violations.add(
        '${entry.path}: changed ${entry.changedLines} lines '
        '(limit $limit). Move implementation into a new package/file.',
      );
    }
  }

  for (final path in policy.modified.keys) {
    if (!changedPaths.contains(path)) {
      violations.add(
        '$path: listed in $concordUpstreamPolicyPath but is no longer '
        'modified; remove the stale entry.',
      );
    }
  }
  return violations;
}

ConcordUpstreamCheck checkConcordUpstreamEdits({
  String root = '.',
  String policyPath = concordUpstreamPolicyPath,
}) {
  final policy = ConcordUpstreamPolicy.load(p.join(root, policyPath));
  final concord = p.join(root, _concordDirectory);
  if (!Directory(concord).existsSync()) {
    return ConcordUpstreamCheck(
      entries: const [],
      violations: [
        '$concord: Concord submodule is not initialized; run git submodule update --init --recursive',
      ],
    );
  }

  final nameStatus = _git(root, concord, [
    'diff',
    '--name-status',
    '--no-renames',
    policy.upstream,
    '--',
  ]);
  final numstat = _git(root, concord, [
    'diff',
    '--numstat',
    '--no-renames',
    policy.upstream,
    '--',
  ]);
  final gitErrors = <String>[];
  if (nameStatus.exitCode != 0) {
    gitErrors.add(
      'git diff --name-status failed: ${nameStatus.stderr.toString().trim()}',
    );
  }
  if (numstat.exitCode != 0) {
    gitErrors.add(
      'git diff --numstat failed: ${numstat.stderr.toString().trim()}',
    );
  }
  if (gitErrors.isNotEmpty) {
    gitErrors.add(
      'Ensure the Concord submodule has the upstream commit ${policy.upstream} '
      'in its history and update $concordUpstreamPolicyPath after a sync.',
    );
    return ConcordUpstreamCheck(entries: const [], violations: gitErrors);
  }

  final entries = parseGitDiff(
    nameStatusOutput: nameStatus.stdout.toString(),
    numstatOutput: numstat.stdout.toString(),
  );
  return ConcordUpstreamCheck(
    entries: entries,
    violations: evaluateConcordUpstreamEdits(policy, entries),
  );
}

ProcessResult _git(String root, String concord, List<String> arguments) {
  return Process.runSync(
    'git',
    ['-C', concord, ...arguments],
    workingDirectory: root,
    stdoutEncoding: utf8,
    stderrEncoding: utf8,
  );
}

List<ConcordDiffEntry> parseGitDiff({
  required String nameStatusOutput,
  required String numstatOutput,
}) {
  final counts = <String, ({int added, int deleted, bool binary})>{};
  for (final line in const LineSplitter().convert(numstatOutput)) {
    if (line.trim().isEmpty) continue;
    final parts = line.split('\t');
    if (parts.length < 3) {
      throw FormatException('Invalid numstat line: $line');
    }
    final path = parts.sublist(2).join('\t');
    if (parts[0] == '-' && parts[1] == '-') {
      counts[path] = (added: 0, deleted: 0, binary: true);
    } else {
      counts[path] = (
        added: int.parse(parts[0]),
        deleted: int.parse(parts[1]),
        binary: false,
      );
    }
  }

  final entries = <ConcordDiffEntry>[];
  for (final line in const LineSplitter().convert(nameStatusOutput)) {
    if (line.trim().isEmpty) continue;
    final parts = line.split('\t');
    if (parts.length < 2) {
      throw FormatException('Invalid name-status line: $line');
    }
    final status = parts[0];
    final path = parts.sublist(1).join('\t');
    final count = counts[path];
    if (count == null) {
      throw FormatException('No numstat entry for $path');
    }
    entries.add(
      ConcordDiffEntry(
        path: path,
        status: status,
        added: count.added,
        deleted: count.deleted,
        binary: count.binary,
      ),
    );
  }
  return entries;
}

void main() {
  final result = checkConcordUpstreamEdits();
  if (result.violations.isNotEmpty) {
    for (final violation in result.violations) {
      stderr.writeln(violation);
    }
    exitCode = 1;
    return;
  }
  final modified = result.entries.where((entry) => !entry.isNew).length;
  final added = result.entries.where((entry) => entry.isNew).length;
  stdout.writeln(
    'concord upstream edits: OK ($modified modified, $added new files)',
  );
}
