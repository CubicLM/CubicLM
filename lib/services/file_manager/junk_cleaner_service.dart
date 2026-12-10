/// CubicFiles — Junk & Storage Cache Cleaning Service.
library;

import 'dart:io';
import 'fs_entry.dart';

class JunkCategory {
  final String title;
  final String description;
  final List<String> filePaths;
  int totalBytes;

  JunkCategory({
    required this.title,
    required this.description,
    required this.filePaths,
    required this.totalBytes,
  });
}

class JunkCleanerService {
  /// Scans for app cache, temp files, empty folders, and log files.
  Future<List<JunkCategory>> scanJunkFiles() async {
    final results = <JunkCategory>[];
    final root = Directory('/storage/emulated/0');
    if (!await root.exists()) return results;

    final tempFiles = <String>[];
    int tempBytes = 0;
    final emptyDirs = <String>[];
    final thumbFiles = <String>[];
    int thumbBytes = 0;

    try {
      await for (final entity in root.list(recursive: true, followLinks: false)) {
        final path = entity.path;
        if (path.contains('/Android/data') || path.contains('/Android/obb')) continue; // Skip restricted system dirs

        if (entity is File) {
          final name = fmBasename(path).toLowerCase();
          final stat = await entity.stat();

          if (name.endsWith('.tmp') || name.endsWith('.log') || name.endsWith('.bak')) {
            tempFiles.add(path);
            tempBytes += stat.size;
          } else if (path.contains('/.thumbnails') || name.endsWith('.thumb')) {
            thumbFiles.add(path);
            thumbBytes += stat.size;
          }
        } else if (entity is Directory) {
          try {
            final children = await entity.list().toList();
            if (children.isEmpty) {
              emptyDirs.add(path);
            }
          } catch (_) {}
        }
      }
    } catch (_) {}

    results.add(
      JunkCategory(
        title: 'Temporary & Log Files',
        description: 'Temporary files (.tmp, .log, .bak) left behind by apps',
        filePaths: tempFiles,
        totalBytes: tempBytes,
      ),
    );

    results.add(
      JunkCategory(
        title: 'Image Thumbnails',
        description: 'Cached image thumbnails (.thumbnails)',
        filePaths: thumbFiles,
        totalBytes: thumbBytes,
      ),
    );

    results.add(
      JunkCategory(
        title: 'Empty Folders',
        description: 'Unused empty directory folders',
        filePaths: emptyDirs,
        totalBytes: 0,
      ),
    );

    return results;
  }

  /// Cleans selected junk files and empty directories.
  Future<int> cleanJunk(List<String> paths) async {
    int count = 0;
    for (final path in paths) {
      try {
        final type = await FileSystemEntity.type(path);
        if (type == FileSystemEntityType.file) {
          await File(path).delete();
          count++;
        } else if (type == FileSystemEntityType.directory) {
          await Directory(path).delete();
          count++;
        }
      } catch (_) {}
    }
    return count;
  }
}
