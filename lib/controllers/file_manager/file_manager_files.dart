part of '../file_manager_controller.dart';

extension FileManagerFiles on FileManagerController {
  void toggleSelect(String path) {
    if (selected.contains(path)) {
      selected.remove(path);
    } else {
      selected.add(path);
    }
  }

  void selectAllVisible() {
    final paths = visibleEntries.map((e) => e.path).toSet();
    if (selected.length == paths.length) {
      selected.clear();
    } else {
      selected.assignAll(paths);
    }
  }

  void setClipboard(bool move) {
    clipboard.assignAll(selected);
    clipboardMove.value = move;
    selected.clear();
  }

  List<FsEntry> get selectedEntries =>
      entries.where((e) => selected.contains(e.path)).toList();

  /// Public transfer API shared by the clipboard and dual-pane drag/drop.
  Future<String?> transferPaths(
    List<String> paths,
    String destination, {
    bool move = false,
  }) async {
    if (paths.isEmpty) return 'Nothing selected';
    if (destination.isEmpty || !await Directory(destination).exists()) {
      return 'Destination folder not found';
    }
    clipboard.assignAll(paths);
    clipboardMove.value = move;
    final previousPath = currentPath.value;
    currentPath.value = destination;
    try {
      return await pasteClipboard();
    } finally {
      currentPath.value = previousPath;
    }
  }

  bool get _inFolderMode => !isCategoryMode && currentPath.value.isNotEmpty;

  // ── Operations ─────────────────────────────────────────────────────

  Future<Set<String>> _namesIn(String dir) async {
    final names = <String>{};
    try {
      await for (final e in Directory(dir).list(followLinks: false)) {
        names.add(fmBasename(e.path));
      }
    } catch (_) {}
    return names;
  }

  Future<String?> createFolder(String name) async {
    if (!_inFolderMode) return 'Open a folder first';
    final base = currentPath.value;
    if (name.trim().isEmpty) return 'Name required';
    try {
      final existing = await _namesIn(base);
      final unique = uniqueNameFor(name.trim(), existing);
      await Directory('$base/$unique').create(recursive: true);
      await refresh();
      return null;
    } catch (e) {
      return '$e';
    }
  }

  Future<String?> createFile(String name, String content) async {
    if (!_inFolderMode) return 'Open a folder first';
    final base = currentPath.value;
    if (name.trim().isEmpty) return 'Name required';
    try {
      final existing = await _namesIn(base);
      final unique = uniqueNameFor(name.trim(), existing);
      await File('$base/$unique').writeAsString(content);
      await refresh();
      return null;
    } catch (e) {
      return '$e';
    }
  }

  Future<String?> renameEntry(FsEntry entry, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty || trimmed.contains('/') || trimmed.contains('\\')) {
      return 'Invalid name';
    }
    try {
      final parent = Directory(entry.path).parent.path;
      if (trimmed == entry.name) return null;
      final existing = await _namesIn(parent);
      if (existing.any((n) => n.toLowerCase() == trimmed.toLowerCase())) {
        return 'A file with that name already exists';
      }
      final target = '$parent/$trimmed';
      if (entry.isDir) {
        await Directory(entry.path).rename(target);
      } else {
        await File(entry.path).rename(target);
      }
      // Recents/bookmarks point at the old path — follow the rename.
      final idx = recents.indexOf(entry.path);
      if (idx >= 0) {
        recents[idx] = target;
        await _saveList(FileManagerController._kRecents, recents);
      }
      await refresh();
      return null;
    } catch (e) {
      return '$e';
    }
  }

  /// Move items to the recycle bin (restorable from the Trash screen).
  /// Returns how many items were trashed.
  Future<int> deletePaths(List<String> paths) async {
    if (paths.isEmpty) return 0;
    var total = 0;
    for (final path in paths) {
      try {
        final type = await FileSystemEntity.type(path, followLinks: false);
        if (type == FileSystemEntityType.directory) {
          total += await file_ops.treeSizeBytes(path);
        } else if (type == FileSystemEntityType.file) {
          total += await File(path).length();
        }
      } catch (_) {}
    }
    _beginOperation('Moving to Trash', totalBytes: total);
    var deleted = 0;
    try {
      for (final path in paths) {
        if (_opCancelled) break;
        try {
          final item = await trashService.moveToTrash(
            path,
            isCancelled: () => _opCancelled,
            onBytes: reportOperationBytes,
          );
          if (item != null) deleted++;
        } catch (e) {
          _log('trash failed: $path', e);
        }
      }
    } finally {
      _endOperation();
    }
    selected.clear();
    bookmarks.removeWhere((p) => paths.any((d) => p == d));
    await _saveList(FileManagerController._kBookmarks, bookmarks);
    await refresh();
    return deleted;
  }

  Future<String?> pasteClipboard() async {
    if (clipboard.isEmpty || !_inFolderMode) return null;
    final move = clipboardMove.value;
    var total = 0;
    for (final src in clipboard) {
      try {
        final type = await FileSystemEntity.type(src, followLinks: false);
        if (type == FileSystemEntityType.directory) {
          total += await file_ops.treeSizeBytes(src);
        } else if (type == FileSystemEntityType.file) {
          total += await File(src).length();
        }
      } catch (_) {}
    }
    _beginOperation(move ? 'Moving' : 'Copying', totalBytes: total);
    var failed = 0;
    try {
      for (final src in clipboard) {
        if (_opCancelled) break;
        try {
          await _copyOrMove(src, currentPath.value, move);
        } catch (e) {
          failed++;
          _log('paste failed: $src', e);
        }
      }
    } finally {
      _endOperation();
    }
    if (_opCancelled) {
      await refresh();
      return 'Operation cancelled';
    }
    clipboard.clear();
    await refresh();
    return failed == 0 ? null : '$failed item(s) could not be pasted';
  }

  Future<void> _copyOrMove(String src, String destDir, bool move) async {
    final name = fmBasename(src);
    final existing = await _namesIn(destDir);
    final unique = uniqueNameFor(name, existing);
    final target = '$destDir/$unique';
    final type = await FileSystemEntity.type(src, followLinks: false);
    if (type == FileSystemEntityType.directory) {
      // Same-volume rename is instant; cross-volume needs a real copy.
      if (move && !_isDifferentVolume(src, destDir)) {
        await Directory(src).rename(target);
        return;
      }
      final ok = await file_ops.copyDirectoryChunked(src, target,
          isCancelled: () => _opCancelled, onBytes: reportOperationBytes);
      if (!ok) {
        try {
          await Directory(target).delete(recursive: true);
        } catch (_) {}
        throw StateError('cancelled');
      }
      if (move) await Directory(src).delete(recursive: true);
    } else {
      if (move && !_isDifferentVolume(src, destDir)) {
        await File(src).rename(target);
        return;
      }
      final ok = await file_ops.copyFileChunked(src, target,
          isCancelled: () => _opCancelled, onBytes: reportOperationBytes);
      if (!ok) throw StateError('cancelled');
      if (move) await File(src).delete();
    }
  }

}
