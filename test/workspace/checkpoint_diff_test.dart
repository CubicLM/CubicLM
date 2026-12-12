import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/agent_workspace.dart';
import 'package:cubiclm/services/workspace/checkpoint_manager.dart';

void main() {
  group('diffSnapshots', () {
    test('detects added, modified, and deleted files', () {
      final before = {'a.txt': 'a', 'b.txt': 'b', 'c.txt': 'c'};
      final after = {'a.txt': 'a', 'b.txt': 'B', 'd.txt': 'd'};
      final diff = diffSnapshots(before, after);
      expect(diff.added, ['d.txt']);
      expect(diff.modified, ['b.txt']);
      expect(diff.deleted, ['c.txt']);
      expect(diff.isEmpty, isFalse);
      expect(diff.allChanged, ['b.txt', 'c.txt', 'd.txt']);
    });

    test('identical snapshots diff empty', () {
      final snap = {'a.txt': 'a'};
      expect(diffSnapshots(snap, Map.of(snap)).isEmpty, isTrue);
    });

    test('null means absent (added vs deleted)', () {
      final diff = diffSnapshots({'x': null}, {'x': 'now'});
      expect(diff.added, ['x']);
      final diff2 = diffSnapshots({'x': 'was'}, {'x': null});
      expect(diff2.deleted, ['x']);
    });

    test('results are sorted', () {
      final diff = diffSnapshots(
        {},
        {'z.txt': 'z', 'a.txt': 'a', 'm.txt': 'm'},
      );
      expect(diff.added, ['a.txt', 'm.txt', 'z.txt']);
    });
  });

  group('checkpoint storage paths (Accept-all convergence)', () {
    test('predicate matches only .checkpoints storage', () {
      expect(isCheckpointStoragePath('.checkpoints/cp1/a.txt'), isTrue);
      expect(isCheckpointStoragePath('.checkpoints'), isTrue);
      expect(isCheckpointStoragePath('src/.checkpoints-notes.txt'), isFalse);
      expect(isCheckpointStoragePath('a.txt'), isFalse);
    });

    test('filtered diff converges after accept', () {
      // Baseline before the run.
      final baseline = {'a.txt': 'h1', 'docs/b.md': 'h2'};
      // Raw on-disk current listing (with checkpoint storage inside
      // the project dir, as stored by saveCheckpoint).
      final rawCurrent = <String, String>{
        'a.txt': 'h1-changed',
        'docs/b.md': 'h2',
        'new.txt': 'h3',
        '.checkpoints/42/a.txt': 'h1',
        '.checkpoints/42/docs/b.md': 'h2',
      };
      Map<String, String> filtered(Map<String, String> m) => Map.of(m)
        ..removeWhere((k, _) => isCheckpointStoragePath(k));

      final current = filtered(rawCurrent);
      final diff = diffHashes(baseline, current);
      expect(diff.modified, ['a.txt']);
      expect(diff.added, ['new.txt']);
      expect(diff.deleted, isEmpty);

      // Accept: baseline follows current (checkpoint storage files
      // written into the baseline are filtered on both sides).
      final acceptedBaseline = filtered({
        ...baseline,
        ...current,
        '.checkpoints/42/a.txt': 'h1-changed',
      });
      final after = diffHashes(acceptedBaseline, current);
      expect(after.isEmpty, isTrue,
          reason: 'Accept-all must converge to an empty diff');
    });
  });
}
