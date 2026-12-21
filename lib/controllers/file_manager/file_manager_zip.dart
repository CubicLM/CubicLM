part of '../file_manager_controller.dart';

extension FileManagerZip on FileManagerController {
  bool _isDifferentVolume(String a, String b) {
    // Cheap heuristic: different drive letter (Windows) or different
    // /storage/<volume> segment (Android SD/USB vs internal).
    final normA = a.replaceAll('\\', '/');
    final normB = b.replaceAll('\\', '/');
    if (Platform.isWindows) {
      return normA.isNotEmpty &&
          normB.isNotEmpty &&
          normA[0].toLowerCase() != normB[0].toLowerCase();
    }
    if (normA.startsWith('/storage/') && normB.startsWith('/storage/')) {
      final segA = normA.split('/')[2];
      final segB = normB.split('/')[2];
      return segA != segB;
    }
    return false;
  }

  // ── Zip / extract ──────────────────────────────────────────────────

  Future<String?> zipSelection(String zipName) async {
    if (!_inFolderMode) return 'Open a folder first';
    final base = currentPath.value;
    final paths = selected.toList();
    if (paths.isEmpty) return 'Nothing selected';
    try {
      final existing = await _namesIn(base);
      final name = uniqueNameFor(
        zipName.trim().isEmpty ? 'archive.zip' : zipName.trim(),
        existing,
      );
      // Collect files first so progress is honest.
      final files = <File>[];
      Future<void> collect(String path) async {
        final type = await FileSystemEntity.type(path, followLinks: false);
        if (type == FileSystemEntityType.directory) {
          await for (final entity
              in Directory(path).list(recursive: true, followLinks: false)) {
            if (entity is File) files.add(entity);
          }
        } else if (type == FileSystemEntityType.file) {
          files.add(File(path));
        }
      }

      for (final path in paths) {
        await collect(path);
      }
      _beginOperation('Creating ZIP');
      final archive = Archive();
      var done = 0;
      try {
        for (final file in files) {
          if (_opCancelled) {
            return 'ZIP creation cancelled';
          }
          final relative = file.path.startsWith(base)
              ? file.path.substring(base.length + 1).replaceAll('\\', '/')
              : fmBasename(file.path);
          final bytes = await file.readAsBytes();
          archive.addFile(ArchiveFile(relative, bytes.length, bytes));
          done++;
          reportOperationFraction(files.isEmpty ? 1 : done / files.length,
              detail: '$done/${files.length} files');
        }
      } finally {
        _endOperation();
      }
      final bytes = ZipEncoder().encode(archive);
      await File('$base/$name').writeAsBytes(bytes, flush: true);
      selected.clear();
      await refresh();
      return null;
    } catch (e) {
      return '$e';
    }
  }

  bool _zipNeedsPassword(List<int> bytes) {
    // End of central directory gives us the local file header offset without
    // parsing or decompressing the archive.
    for (var i = bytes.length - 22; i >= 0 && i >= bytes.length - 65557; i--) {
      if (i + 20 > bytes.length ||
          bytes[i] != 0x50 ||
          bytes[i + 1] != 0x4b ||
          bytes[i + 2] != 0x05 ||
          bytes[i + 3] != 0x06) {
        continue;
      }
      final offset = bytes[i + 16] |
          (bytes[i + 17] << 8) |
          (bytes[i + 18] << 16) |
          (bytes[i + 19] << 24);
      return offset + 7 < bytes.length && (bytes[offset + 6] & 1) != 0;
    }
    return false;
  }

  /// Extracts a password-protected ZIP after user confirmation.
  Future<String?> extractProtectedZip(FsEntry entry, String password) async {
    _beginOperation('Extracting ${entry.name}');
    try {
      final bytes = await File(entry.path).readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes, password: password);
      final parent = Directory(entry.path).parent.path;
      final stem = entry.name.replaceAll(RegExp(r'\.zip$'), '');
      final existing = await _namesIn(parent);
      final dest = Directory('$parent/${uniqueNameFor(stem, existing)}');
      await dest.create(recursive: true);
      var done = 0;
      for (final file in archive.files) {
        if (_opCancelled) {
          await dest.delete(recursive: true);
          return 'Extraction cancelled';
        }
        final safe = safeArchiveName(file.name);
        if (safe.isEmpty) continue;
        if (file.isFile) {
          final out = File('${dest.path}/$safe');
          await out.parent.create(recursive: true);
          await out.writeAsBytes(file.content as List<int>, flush: true);
        }
        done++;
        reportOperationFraction(
            archive.files.isEmpty ? 1 : done / archive.files.length);
      }
      await refresh();
      return null;
    } catch (_) {
      return 'Wrong password or unsupported ZIP encryption';
    } finally {
      _endOperation();
    }
  }

  /// Extract ZIP/TAR/TGZ/GZ/BZ2/XZ next to the archive. RAR/7Z report an
  /// error (external app needed) instead of silently doing nothing.
  Future<String?> extractZip(FsEntry entry) async {
    final ext = entry.extension;
    if (!isExtractable(ext)) {
      return ext == 'rar' || ext == '7z'
          ? 'RAR/7Z extraction needs an external app — use Open with…'
          : 'Unsupported archive type';
    }
    if (ext == 'zip') {
      final encrypted = await File(entry.path).readAsBytes();
      if (_zipNeedsPassword(encrypted)) {
        return 'PASSWORD_REQUIRED';
      }
    }
    _beginOperation('Extracting ${entry.name}');
    try {
      final bytes = await File(entry.path).readAsBytes();
      final parent = Directory(entry.path).parent.path;
      final stem = entry.name.contains('.')
          ? entry.name.substring(0, entry.name.lastIndexOf('.'))
          : entry.name;
      // `.tar.gz` → stem without both suffixes.
      final cleanStem = stem.toLowerCase().endsWith('.tar')
          ? stem.substring(0, stem.length - 4)
          : stem;
      final existing = await _namesIn(parent);
      final folder = uniqueNameFor(cleanStem, existing);
      final dest = Directory('$parent/$folder');
      await dest.create(recursive: true);

      Archive archive;
      switch (ext) {
        case 'zip':
          archive = ZipDecoder().decodeBytes(bytes);
        case 'tar':
          archive = TarDecoder().decodeBytes(bytes);
        case 'tgz':
          archive =
              TarDecoder().decodeBytes(const GZipDecoder().decodeBytes(bytes));
        case 'gz':
        case 'bz2':
        case 'xz':
          final singleName = cleanStem.isEmpty ? entry.name : cleanStem;
          final out = File('${dest.path}${Platform.pathSeparator}$singleName');
          final decoded = switch (ext) {
            'gz' => const GZipDecoder().decodeBytes(bytes),
            'bz2' => BZip2Decoder().decodeBytes(bytes),
            _ => XZDecoder().decodeBytes(bytes),
          };
          await out.writeAsBytes(decoded, flush: true);
          await refresh();
          return null;
        default:
          return 'Unsupported archive type';
      }

      final totalFiles = archive.files.length;
      var done = 0;
      for (final file in archive.files) {
        if (_opCancelled) {
          try {
            await dest.delete(recursive: true);
          } catch (_) {}
          return 'Extraction cancelled';
        }
        final safe = safeArchiveName(file.name);
        if (safe.isEmpty) continue;
        if (file.isFile) {
          final out = File('${dest.path}/$safe');
          await out.parent.create(recursive: true);
          await out.writeAsBytes(file.content as List<int>, flush: true);
        }
        done++;
        reportOperationFraction(totalFiles == 0 ? 1 : done / totalFiles,
            detail: '$done/$totalFiles files');
      }
      await refresh();
      return null;
    } catch (e) {
      return '$e';
    } finally {
      _endOperation();
    }
  }

  // ── Open / share / properties ──────────────────────────────────────

  Future<void> recordRecent(String path) async {
    recents
      ..remove(path)
      ..insert(0, path);
    if (recents.length > 20) recents.removeRange(20, recents.length);
    await _saveList(FileManagerController._kRecents, recents);
  }

  /// Legacy entry point: always opens externally. The view routes
  /// internal-capable types through the built-in viewers instead.
  Future<void> openEntry(FsEntry entry) async {
    if (entry.isDir) return openPath(entry.path);
    await recordRecent(entry.path);
    await openExternal(entry.path);
  }

  Future<void> openExternal(String path) async {
    try {
      if (!kIsWeb && Platform.isWindows) {
        await Process.run('cmd', ['/c', 'start', '', path]);
      } else if (!kIsWeb && Platform.isMacOS) {
        await Process.run('open', [path]);
      } else if (!kIsWeb && Platform.isLinux) {
        await Process.run('xdg-open', [path]);
      } else {
        await OpenFile.open(path);
      }
    } catch (e) {
      _log('open failed: $path', e);
      rethrow;
    }
  }

  Future<void> sharePaths(List<String> paths) async {
    try {
      await Share.shareXFiles(paths.map((p) => XFile(p)).toList());
    } catch (e) {
      await Clipboard.setData(ClipboardData(text: paths.join('\n')));
      rethrow;
    }
  }

  /// Folder size + item counts for the properties sheet.
  Future<Map<String, int>> statsFor(FsEntry entry) async {
    var files = 0;
    var dirs = 0;
    var bytes = 0;
    if (!entry.isDir) {
      return {'files': 1, 'dirs': 0, 'bytes': entry.sizeBytes};
    }
    try {
      await for (final entity
          in Directory(entry.path).list(recursive: true, followLinks: false)) {
        if (entity is Directory) {
          dirs++;
        } else if (entity is File) {
          files++;
          try {
            bytes += await entity.length();
          } catch (_) {}
        }
        if (files + dirs > 20000) break;
      }
    } catch (_) {}
    return {'files': files, 'dirs': dirs, 'bytes': bytes};
  }

  // ── Bookmarks / recents ────────────────────────────────────────────

  Future<void> toggleBookmark(String path) async {
    if (path.isEmpty) return;
    if (bookmarks.contains(path)) {
      bookmarks.remove(path);
    } else {
      bookmarks.add(path);
    }
    await _saveList(FileManagerController._kBookmarks, bookmarks);
  }

  Future<void> _saveList(String key, List<String> values) async {
    try {
      await _hive?.setSetting(key, values.toList());
    } catch (_) {}
  }

  void setViewMode(String mode) {
    viewMode.value = mode;
    try {
      _hive?.setSetting(FileManagerController._kViewMode, mode);
    } catch (_) {}
  }

  void _log(String message, Object error) {
    try {
      if (Get.isRegistered<AppLogService>()) {
        Get.find<AppLogService>().warning('[Files] $message', details: error);
      }
    } catch (_) {}
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
