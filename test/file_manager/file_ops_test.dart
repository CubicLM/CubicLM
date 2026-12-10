import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/file_manager/file_ops.dart';
import 'package:cubiclm/services/file_manager/fs_entry.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('cubic_fm_ops_');
  });

  tearDown(() async {
    if (tmp.existsSync()) await tmp.delete(recursive: true);
  });

  test('copyFileChunked copies content and reports bytes', () async {
    final src = File('${tmp.path}/src.bin');
    await src.writeAsBytes(List.generate(1024 * 1024, (i) => i % 251));
    var reported = 0;
    final ok = await copyFileChunked(
      src.path,
      '${tmp.path}/dst.bin',
      onBytes: (n) => reported += n,
    );
    expect(ok, isTrue);
    expect(reported, await src.length());
    expect(await File('${tmp.path}/dst.bin').length(), await src.length());
  });

  test('copyFileChunked cancellation removes the partial file', () async {
    final src = File('${tmp.path}/src.bin');
    await src.writeAsBytes(List.filled(1024 * 1024, 7));
    final ok = await copyFileChunked(
      src.path,
      '${tmp.path}/dst.bin',
      isCancelled: () => true,
    );
    expect(ok, isFalse);
    expect(File('${tmp.path}/dst.bin').existsSync(), isFalse);
  });

  test('hashFile matches known MD5/SHA-256 of "hello"', () async {
    final f = File('${tmp.path}/h.txt');
    await f.writeAsString('hello');
    expect(await hashFile(f.path), '5d41402abc4b2a76b9719d911017c592');
    expect(await hashFile(f.path, useSha256: true),
        '2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824');
  });

  test('scanForExtensions finds media recursively, newest first', () async {
    final sub = Directory('${tmp.path}/sub')..createSync(recursive: true);
    File('${tmp.path}/old.png').writeAsStringSync('x');
    File('${sub.path}/new.jpg').writeAsStringSync('x');
    File('${tmp.path}/skip.txt').writeAsStringSync('x');
    // Make mtimes deterministic enough for ordering.
    File('${tmp.path}/old.png').setLastModifiedSync(DateTime(2020));
    final found = await scanForExtensions(
      [tmp.path],
      extensionsForKind(FsKind.image),
    );
    expect(found.map((e) => e.name), containsAll(['old.png', 'new.jpg']));
    expect(found.any((e) => e.name == 'skip.txt'), isFalse);
    expect(found.first.name, 'new.jpg');
  });

  test('videoThumbFileName is stable per file version', () {
    final entry = FsEntry(
      name: 'a.mp4',
      path: '/m/a.mp4',
      isDir: false,
      sizeBytes: 42,
      modified: DateTime(2026, 1, 1),
    );
    final same = FsEntry(
      name: 'a.mp4',
      path: '/m/a.mp4',
      isDir: false,
      sizeBytes: 42,
      modified: DateTime(2026, 1, 1),
    );
    final replaced = FsEntry(
      name: 'a.mp4',
      path: '/m/a.mp4',
      isDir: false,
      sizeBytes: 43,
      modified: DateTime(2026, 1, 1),
    );
    expect(videoThumbFileName(entry), videoThumbFileName(same));
    expect(videoThumbFileName(entry), isNot(videoThumbFileName(replaced)));
    expect(videoThumbFileName(entry), endsWith('.jpg'));
  });

  test('analyzeStorage aggregates kinds and largest files', () async {
    File('${tmp.path}/big.mp4').writeAsBytesSync(List.filled(3000, 1));
    File('${tmp.path}/small.txt').writeAsBytesSync(List.filled(10, 2));
    File('${tmp.path}/copy.mp4').writeAsBytesSync(List.filled(3000, 1));
    final analysis = await analyzeStorage(tmp.path);
    expect(analysis.totalBytes, 6010);
    expect(analysis.countByKind['video'], 2);
    expect(analysis.largest.first.sizeBytes, 3000);
    expect(
      analysis.duplicateCandidates.where((e) => e.sizeBytes == 3000).length,
      2,
    );
  });
}
