import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/file_manager/fs_entry.dart';
import 'package:cubiclm/services/file_manager/media_helpers.dart';

FsEntry file(String name, {int size = 0}) => FsEntry(
      name: name,
      path: '/x/$name',
      isDir: false,
      sizeBytes: size,
      modified: DateTime(2026, 1, 1),
    );

void main() {
  group('fmBasename', () {
    test('handles mixed separators', () {
      expect(fmBasename(r'C:\a\b\c.txt'), 'c.txt');
      expect(fmBasename('C:/a/b/c.txt'), 'c.txt');
      expect(fmBasename(r'C:\a\b/c.txt'), 'c.txt');
      expect(fmBasename('/storage/emulated/0/DCIM/x.jpg'), 'x.jpg');
      expect(fmBasename('note.txt'), 'note.txt');
    });
  });

  group('mime + duration formatting', () {
    test('mimeForExtension maps media and falls back safely', () {
      expect(mimeForExtension('MP4'), 'video/mp4');
      expect(mimeForExtension('flac'), 'audio/flac');
      expect(mimeForExtension('pdf'), 'application/pdf');
      expect(
          mimeForExtension('apk'), 'application/vnd.android.package-archive');
      expect(mimeForExtension('zzzz'), 'application/octet-stream');
    });

    test('formatDuration handles minutes and hours', () {
      expect(formatDuration(Duration.zero), '0:00');
      expect(formatDuration(const Duration(seconds: 65)), '01:05');
      expect(formatDuration(const Duration(hours: 1, minutes: 2, seconds: 3)),
          '1:02:03');
    });
  });

  group('internal viewer routing helpers', () {
    test('supported types route internally, svg/office/archive do not', () {
      expect(internalViewerSupported(file('a.png')), isTrue);
      expect(internalViewerSupported(file('a.svg')), isFalse);
      expect(internalViewerSupported(file('a.mp4')), isTrue);
      expect(internalViewerSupported(file('a.mp3')), isTrue);
      expect(internalViewerSupported(file('a.pdf')), isTrue);
      expect(internalViewerSupported(file('a.docx')), isFalse);
      expect(internalViewerSupported(file('a.zip')), isFalse);
      expect(internalViewerSupported(file('a.dart')), isTrue);
    });

    test('text extension detection', () {
      expect(isTextExtension('dart'), isTrue);
      expect(isTextExtension('json'), isTrue);
      expect(isTextExtension('png'), isFalse);
    });

    test('extractable set covers zip/tar family only', () {
      expect(isExtractable('zip'), isTrue);
      expect(isExtractable('tgz'), isTrue);
      expect(isExtractable('rar'), isFalse);
      expect(isExtractable('7z'), isFalse);
    });
  });

  group('LRC lyrics', () {
    test('parses stamps including fractional seconds', () {
      final lines = parseLrc('[00:12.50] hello\n[01:05] world\nnot a lyric');
      expect(lines.length, 2);
      expect(lines[0].text, 'hello');
      expect(lines[0].time, const Duration(seconds: 12, milliseconds: 500));
      expect(lines[1].time, const Duration(minutes: 1, seconds: 5));
    });

    test('lyricIndexAt picks the last elapsed line', () {
      final lines = parseLrc('[00:10] a\n[00:20] b');
      expect(lyricIndexAt(lines, const Duration(seconds: 5)), -1);
      expect(lyricIndexAt(lines, const Duration(seconds: 15)), 0);
      expect(lyricIndexAt(lines, const Duration(seconds: 25)), 1);
    });
  });

  group('duplicate grouping', () {
    test('groups by size+hash and reports wasted bytes', () {
      final a = file('a.mp3', size: 100);
      final b = FsEntry(
        name: 'b.mp3',
        path: '/y/b.mp3',
        isDir: false,
        sizeBytes: 100,
        modified: DateTime(2026),
      );
      final c = file('c.mp3', size: 100);
      final groups = groupDuplicates(
        [a, b, c],
        {a.path: 'h1', b.path: 'h1', c.path: 'h2'},
      );
      expect(groups.length, 1);
      expect(groups.single.files.length, 2);
      expect(groups.single.wastedBytes, 100);
    });
  });
}
