import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/utils/export_file.dart';

ExportedFile file({
  String name = 'a.txt',
  String path = '/tmp/a.txt',
  String? relPath,
}) =>
    ExportedFile(
      name: name,
      path: path,
      sizeBytes: 10,
      modified: DateTime(2026, 1, 1),
      relPath: relPath,
    );

void main() {
  group('ExportedFile cache grouping', () {
    test('App Cache relPath groups under its real subfolder', () {
      final f = file(
        name: 'a.png',
        path: '/data/cache/cubiclm_share/a.png',
        relPath: 'App Cache/cubiclm_share/a.png',
      );
      expect(f.folderLabel, 'App Cache/cubiclm_share');
      expect(f.kind, 'image');
    });

    test('parentPath returns the real on-disk directory', () {
      expect(file(path: '/data/cache/cubiclm_share/a.png').parentPath,
          '/data/cache/cubiclm_share');
      expect(file(path: r'C:\Temp\share\a.png').parentPath, 'C:/Temp/share');
      expect(file(path: 'content://media/123').parentPath, isNotNull);
    });
  });

  group('ExportedFile kinds', () {
    test('every common type maps to a tree bucket', () {
      final cases = {
        'a.pdf': 'pdf',
        'a.jpg': 'image',
        'a.mp4': 'video',
        'a.mp3': 'audio',
        'a.zip': 'archive',
        'a.pptx': 'slides',
        'a.docx': 'docs',
        'a.json': 'data',
        'a.dart': 'code',
        'a.log': 'text',
        'a.unknownext': 'other',
      };
      cases.forEach((name, kind) {
        expect(file(name: name).kind, kind, reason: name);
      });
    });
  });
}
