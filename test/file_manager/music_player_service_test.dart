import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/file_manager/fs_entry.dart';
import 'package:cubiclm/services/file_manager/music_player_service.dart';

void main() {
  group('MusicPlayerService.mediaItemFor', () {
    test('builds notification metadata from path and folder album', () {
      final entry = FsEntry(
        name: '01. My Song.mp3',
        path: '/storage/emulated/0/Music/Rock Ballads/01. My Song.mp3',
        isDir: false,
        sizeBytes: 100,
        modified: DateTime(2026),
      );
      final item = MusicPlayerService.mediaItemFor(entry);
      expect(item.id, entry.path);
      expect(item.title, '01. My Song');
      expect(item.album, 'Rock Ballads');
      expect(item.artist, 'Rock Ballads');
      expect(item.artUri, isNull);
    });

    test('title strips only the last extension', () {
      final entry = FsEntry(
        name: 'a.b.c.flac',
        path: '/music/a.b.c.flac',
        isDir: false,
        sizeBytes: 1,
        modified: DateTime(2026),
      );
      expect(MusicPlayerService.mediaItemFor(entry).title, 'a.b.c');
    });
  });
}
