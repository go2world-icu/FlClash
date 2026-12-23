import 'dart:io';

import 'package:test/test.dart';

import '../../tool/check_concord_upstream_edits.dart';

ConcordUpstreamPolicy _policy(Map<String, ConcordUpstreamEdit> modified) {
  return ConcordUpstreamPolicy(upstream: '0' * 40, modified: modified);
}

ConcordUpstreamEdit _edit(int? limit, {bool allowDelete = false}) {
  return ConcordUpstreamEdit(
    reason: 'test entry',
    maxChangedLines: limit,
    allowDelete: allowDelete,
  );
}

ConcordDiffEntry _entry(
  String path,
  String status, {
  int added = 0,
  int deleted = 0,
  bool binary = false,
}) {
  return ConcordDiffEntry(
    path: path,
    status: status,
    added: added,
    deleted: deleted,
    binary: binary,
  );
}

void main() {
  group('Concord upstream edit policy', () {
    test('new files are the preferred extension point', () {
      final violations = evaluateConcordUpstreamEdits(_policy(const {}), [
        _entry('crates/ios/src/lib.rs', 'A', added: 200),
      ]);
      expect(violations, isEmpty);
    });

    test('an unlisted upstream file modification fails', () {
      final violations = evaluateConcordUpstreamEdits(_policy(const {}), [
        _entry('crates/tsnet/src/lib.rs', 'M', added: 1),
      ]);
      expect(violations, hasLength(1));
      expect(violations.single, contains('without a reviewed entry'));
    });

    test('a listed modification inside its line budget passes', () {
      final violations = evaluateConcordUpstreamEdits(
        _policy({'crates/tsnet/src/lib.rs': _edit(10)}),
        [_entry('crates/tsnet/src/lib.rs', 'M', added: 3, deleted: 2)],
      );
      expect(violations, isEmpty);
    });

    test('a modification over its line budget fails', () {
      final violations = evaluateConcordUpstreamEdits(
        _policy({'crates/tsnet/src/lib.rs': _edit(4)}),
        [_entry('crates/tsnet/src/lib.rs', 'M', added: 4, deleted: 1)],
      );
      expect(violations, hasLength(1));
      expect(violations.single, contains('changed 5 lines (limit 4)'));
    });

    test('deleting an upstream file needs explicit approval', () {
      final denied = evaluateConcordUpstreamEdits(
        _policy({'crates/tun/src/lib.rs': _edit(100)}),
        [_entry('crates/tun/src/lib.rs', 'D', deleted: 10)],
      );
      expect(denied.single, contains('deletes an upstream file'));
      final allowed = evaluateConcordUpstreamEdits(
        _policy({'crates/tun/src/lib.rs': _edit(100, allowDelete: true)}),
        [_entry('crates/tun/src/lib.rs', 'D', deleted: 10)],
      );
      expect(allowed, isEmpty);
    });

    test('a stale allowlist entry fails', () {
      final violations = evaluateConcordUpstreamEdits(
        _policy({'crates/tsnet/build.rs': _edit(40)}),
        const [],
      );
      expect(violations.single, contains('no longer modified'));
    });

    test('the live Concord fork stays inside the policy', () {
      final result = checkConcordUpstreamEdits(root: Directory.current.path);
      expect(result.violations, isEmpty, reason: result.violations.join('\n'));
    });
  });
}
