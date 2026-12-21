part of '../file_manager_controller.dart';

extension FileManagerCategories on FileManagerController {
  /// Whole-storage scan for one kind (all matching files, newest first),
  /// replacing the old single-folder + filter behaviour.
  Future<void> openCategory(FsKind kind) async {
    if (kind == FsKind.folder || kind == FsKind.other) return;
    loading.value = true;
    error.value = null;
    try {
      if (!await _ensureCategoryAccess()) {
        categoryMode.value = kind;
        currentPath.value = '__fm_category_${kind.name}';
        entries.clear();
        error.value =
            'Storage permission is required to scan for ${kindLabel(kind).toLowerCase()}. '
            'Grant access, then pull to refresh.';
        return;
      }
      final roots = await scanRoots();
      final scanned = roots.isEmpty
          ? <FsEntry>[]
          : await file_ops.scanForExtensions(roots, extensionsForKind(kind));
      categoryMode.value = kind;
      currentPath.value = '__fm_category_${kind.name}';
      kindFilter.value = null;
      recursiveSearch.value = false;
      contentSearch.value = false;
      _searchReplacedEntries = false;
      searchQuery.value = '';
      selected.clear();
      entries.assignAll(scanned);
      categoryCounts[kind] = scanned.length;
      if (scanned.isEmpty) {
        error.value =
            'No ${kindLabel(kind).toLowerCase()} found on this device.';
      }
    } catch (e) {
      error.value = 'Category scan failed: $e';
    } finally {
      loading.value = false;
    }
  }

  Future<file_ops.StorageAnalysis> analyzeStorage() async {
    final root = await primaryStorageRoot();
    if (root.isEmpty) {
      throw StateError('No storage root available to analyse');
    }
    if (!await _ensureCategoryAccess()) {
      throw StateError(
          'Storage permission required — grant access, then rescan.');
    }
    final analysis = await file_ops.analyzeStorage(root);
    for (final entry in analysis.countByKind.entries) {
      final kind = FsKind.values.where((k) => k.name == entry.key).firstOrNull;
      if (kind != null) categoryCounts[kind] = entry.value;
    }
    return analysis;
  }

  /// Hash same-size candidates and return confirmed duplicate groups.
  /// Reports progress and honours cancellation via the shared operation
  /// bar; hashing is capped at 500 files.
  Future<List<DuplicateGroup>> findDuplicates(List<FsEntry> candidates) async {
    final bySize = <int, List<FsEntry>>{};
    for (final f in candidates) {
      if (f.sizeBytes <= 0) continue;
      bySize.putIfAbsent(f.sizeBytes, () => []).add(f);
    }
    final toHash = <FsEntry>[
      for (final group in bySize.values)
        if (group.length > 1) ...group,
    ].take(500).toList();
    _beginOperation('Finding duplicates');
    final hashByPath = <String, String>{};
    var hashed = 0;
    try {
      for (final f in toHash) {
        if (_opCancelled) break;
        try {
          hashByPath[f.path] = await file_ops.hashFile(f.path);
        } catch (_) {}
        hashed++;
        reportOperationFraction(hashed / toHash.length,
            detail: '$hashed/${toHash.length} files');
      }
    } finally {
      _endOperation();
    }
    return groupDuplicates(candidates, hashByPath);
  }

  Future<void> clearRecents() async {
    recents.clear();
    await _saveList(FileManagerController._kRecents, recents);
  }

  Future<String> hashEntry(FsEntry entry, {bool sha256 = false}) =>
      file_ops.hashFile(entry.path, useSha256: sha256);

  // ── Search ─────────────────────────────────────────────────────────

  /// Recursive name search with hard caps so huge trees stay responsive.
  Future<void> runRecursiveSearch(String query) async {
    final q = query.trim().toLowerCase();
    searchQuery.value = query;
    contentSearch.value = false;
    if (isCategoryMode) {
      // Category lists are already flat — local filtering applies.
      _searchReplacedEntries = false;
      return;
    }
    if (q.isEmpty || currentPath.value.isEmpty) {
      await _loadEntries();
      return;
    }
    loading.value = true;
    try {
      final results = <FsEntry>[];
      var visited = 0;
      Future<void> walk(Directory dir) async {
        if (results.length >= 300 || visited > 20000) return;
        try {
          await for (final entity in dir.list(followLinks: false)) {
            visited++;
            if (results.length >= 300 || visited > 20000) return;
            final name = fmBasename(entity.path);
            if (!showHidden.value && name.startsWith('.')) continue;
            if (name.toLowerCase().contains(q)) {
              try {
                final stat = await entity.stat();
                results.add(FsEntry(
                  name: name,
                  path: entity.path,
                  isDir: entity is Directory,
                  sizeBytes: entity is File ? stat.size : 0,
                  modified: stat.modified,
                  created: stat.changed,
                  accessed: stat.accessed,
                ));
              } catch (_) {}
            }
            if (entity is Directory) await walk(entity);
          }
        } catch (_) {}
      }

      await walk(Directory(currentPath.value));
      _searchReplacedEntries = true;
      entries.assignAll(results);
    } finally {
      loading.value = false;
    }
  }

  /// Full-text search inside text-like files (current folder tree in
  /// folder mode, the category list in category mode). Capped hard.
  Future<void> runContentSearch(String query) async {
    final q = query.trim().toLowerCase();
    searchQuery.value = query;
    recursiveSearch.value = false;
    contentSearch.value = true;
    if (q.isEmpty) {
      _searchReplacedEntries = false;
      contentSearch.value = false;
      if (isCategoryMode) {
        await openCategory(categoryMode.value!);
      } else {
        await _loadEntries();
      }
      return;
    }
    loading.value = true;
    try {
      final results = <FsEntry>[];
      var visited = 0;

      Future<void> consider(FsEntry candidate) async {
        if (results.length >= 300) return;
        if (!isTextExtension(candidate.extension)) return;
        if (candidate.sizeBytes > 512 * 1024) return;
        try {
          final text = await File(candidate.path).readAsString();
          if (text.toLowerCase().contains(q)) results.add(candidate);
        } catch (_) {}
      }

      if (isCategoryMode) {
        for (final e in entries.toList()) {
          visited++;
          if (visited > 5000 || results.length >= 300) break;
          await consider(e);
        }
      } else if (currentPath.value.isNotEmpty) {
        Future<void> walk(Directory dir) async {
          if (results.length >= 300 || visited > 20000) return;
          try {
            await for (final entity in dir.list(followLinks: false)) {
              visited++;
              if (results.length >= 300 || visited > 20000) return;
              final name = fmBasename(entity.path);
              if (!showHidden.value && name.startsWith('.')) continue;
              if (entity is Directory) {
                await walk(entity);
              } else if (entity is File) {
                try {
                  final stat = await entity.stat();
                  await consider(FsEntry(
                    name: name,
                    path: entity.path,
                    isDir: false,
                    sizeBytes: stat.size,
                    modified: stat.modified,
                    created: stat.changed,
                    accessed: stat.accessed,
                  ));
                } catch (_) {}
              }
            }
          } catch (_) {}
        }

        await walk(Directory(currentPath.value));
      }
      _searchReplacedEntries = true;
      entries.assignAll(results);
      if (results.isEmpty) {
        error.value = 'No text matches for "$query".';
      } else {
        error.value = null;
      }
    } finally {
      loading.value = false;
    }
  }

  // ── Selection / clipboard ──────────────────────────────────────────

}
