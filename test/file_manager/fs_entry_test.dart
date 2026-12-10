import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/file_manager/fs_entry.dart';

FsEntry dir(String name) => FsEntry(
    name: name,
    path: '/x/$name',
    isDir: true,
    sizeBytes: 0,
    modified: DateTime(2026, 1, 1));

FsEntry file(String name, {int size = 0, DateTime? modified}) => FsEntry(
      name: name,
      path: '/x/$name',
      isDir: false,
      sizeBytes: size,
      modified: modified ?? DateTime(2026, 1, 1),
    );

void main() {
  group('sortEntries', () {
    test('directories come first, then case-insensitive names', () {
      final sorted = sortEntries(
        [file('zebra.txt'), dir('beta'), file('Alpha.txt'), dir('alpha')],
        FsSortField.name,
        false,
      );
      expect(sorted.map((e) => e.name),
          ['alpha', 'beta', 'Alpha.txt', 'zebra.txt']);
    });

    test('modified descending puts newest first within each group', () {
      final sorted = sortEntries(
        [
          file('old.txt', modified: DateTime(2020)),
          file('new.txt', modified: DateTime(2026)),
        ],
        FsSortField.modified,
        true,
      );
      expect(sorted.first.name, 'new.txt');
    });

    test('size sort works', () {
      final sorted = sortEntries(
        [file('big', size: 900), file('small', size: 10)],
        FsSortField.size,
        false,
      );
      expect(sorted.first.name, 'small');
    });
  });

  group('uniqueNameFor', () {
    test('keeps a free name unchanged', () {
      expect(uniqueNameFor('a.txt', {'b.txt'}), 'a.txt');
    });

    test('adds a counter before the extension', () {
      expect(uniqueNameFor('a.txt', {'a.txt'}), 'a (1).txt');
      expect(uniqueNameFor('a.txt', {'a.txt', 'a (1).txt'}), 'a (2).txt');
    });

    test('is case-insensitive and handles extensionless names', () {
      expect(uniqueNameFor('README', {'readme'}), 'README (1)');
    });
  });

  group('safeArchiveName', () {
    test('strips traversal and absolute prefixes', () {
      expect(safeArchiveName('../../etc/passwd'), 'etc/passwd');
      expect(safeArchiveName('/root/a.txt'), 'root/a.txt');
      expect(safeArchiveName(r'..\win\a.txt'), 'win/a.txt');
    });
  });

  group('formatBytes / kinds', () {
    test('formatBytes picks sensible units', () {
      expect(formatBytes(512), '512B');
      expect(formatBytes(2048), '2.0KB');
      expect(formatBytes(5 * 1024 * 1024), '5.0MB');
    });

    test('kind detection covers the category cards', () {
      expect(file('a.png').kind, FsKind.image);
      expect(file('a.mp4').kind, FsKind.video);
      expect(file('a.mp3').kind, FsKind.audio);
      expect(file('a.pdf').kind, FsKind.document);
      expect(file('a.zip').kind, FsKind.archive);
      expect(file('a.apk').kind, FsKind.apk);
      expect(file('a.dart').kind, FsKind.code);
      expect(file('a.bin').kind, FsKind.other);
      expect(dir('src').kind, FsKind.folder);
    });
  });
}
