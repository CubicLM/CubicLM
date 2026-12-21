/// CubicFiles — Extended Archive Service (ZIP, TAR, GZ).
library;

import 'dart:io';
import 'package:archive/archive_io.dart';

import 'fs_entry.dart';

class ArchiveService {
  /// Extract an archive file (zip, tar, gz) to target directory.
  static Future<bool> extractArchive(
    String archivePath,
    String targetDir, {
    void Function(double progress)? onProgress,
  }) async {
    final file = File(archivePath);
    if (!await file.exists()) return false;

    try {
      final bytes = await file.readAsBytes();
      Archive? archive;

      if (archivePath.endsWith('.zip')) {
        archive = ZipDecoder().decodeBytes(bytes);
      } else if (archivePath.endsWith('.tar')) {
        archive = TarDecoder().decodeBytes(bytes);
      } else if (archivePath.endsWith('.tar.gz') || archivePath.endsWith('.tgz')) {
        final gzBytes = const GZipDecoder().decodeBytes(bytes);
        archive = TarDecoder().decodeBytes(gzBytes);
      } else {
        archive = ZipDecoder().decodeBytes(bytes); // Best-effort fallback
      }

      final totalFiles = archive.length;
      int processed = 0;

      for (final f in archive) {
        // Zip-Slip guard: entry names must never escape targetDir
        // (same sanitizer the controller extraction path uses).
        final safeName = safeArchiveName(f.name);
        if (safeName.isEmpty) continue;
        final filename = '$targetDir${Platform.pathSeparator}$safeName';
        if (f.isFile) {
          final outFile = File(filename);
          await outFile.create(recursive: true);
          await outFile.writeAsBytes(f.content as List<int>);
        } else {
          await Directory(filename).create(recursive: true);
        }
        processed++;
        onProgress?.call(processed / (totalFiles == 0 ? 1 : totalFiles));
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Compress entries into a zip archive.
  static Future<String?> compressEntries(
    List<String> paths,
    String zipPath, {
    void Function(double progress)? onProgress,
  }) async {
    final encoder = ZipFileEncoder();
    try {
      encoder.create(zipPath);
      for (var i = 0; i < paths.length; i++) {
        final path = paths[i];
        final type = await FileSystemEntity.type(path);
        if (type == FileSystemEntityType.file) {
          encoder.addFile(File(path));
        } else if (type == FileSystemEntityType.directory) {
          encoder.addDirectory(Directory(path));
        }
        onProgress?.call((i + 1) / paths.length);
      }
      encoder.close();
      return zipPath;
    } catch (_) {
      return null;
    }
  }
}
