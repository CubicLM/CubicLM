part of '../file_manager_controller.dart';

extension FileManagerRoots on FileManagerController {
  List<String> _androidVolumePaths() {
    final out = <String>[];
    try {
      final storage = Directory('/storage');
      if (storage.existsSync()) {
        for (final e in storage.listSync(followLinks: false)) {
          final name = fmBasename(e.path);
          if (name == 'emulated' || name == 'self') continue;
          if (e is Directory) out.add(e.path);
        }
      }
    } catch (_) {}
    return out;
  }

  List<String> _windowsDrivePaths() {
    final out = <String>[];
    if (!Platform.isWindows) return out;
    for (var code = 67; code <= 90; code++) {
      final path = '${String.fromCharCode(code)}:\\';
      try {
        if (Directory(path).existsSync()) out.add(path);
      } catch (_) {}
    }
    return out;
  }

  Future<List<FmRoot>> roots() async {
    final out = <FmRoot>[];
    if (!kIsWeb && Platform.isAndroid) {
      out.addAll(const [
        FmRoot('Internal storage', '/storage/emulated/0'),
        FmRoot('Download', '/storage/emulated/0/Download'),
        FmRoot('Documents', '/storage/emulated/0/Documents'),
        FmRoot('Pictures', '/storage/emulated/0/Pictures'),
        FmRoot('DCIM / Camera', '/storage/emulated/0/DCIM'),
        FmRoot('Movies', '/storage/emulated/0/Movies'),
        FmRoot('Music', '/storage/emulated/0/Music'),
      ]);
      for (final volume in _androidVolumePaths()) {
        final name = volume.split('/').where((p) => p.isNotEmpty).last;
        out.add(FmRoot('SD / USB · $name', volume));
      }
      try {
        final externals = await getExternalStorageDirectories(
            type: StorageDirectory.documents);
        for (final dir in externals ?? const <Directory>[]) {
          // App-specific path: <volume>/Android/data/.../files → <volume>.
          final marker =
              '${Platform.pathSeparator}Android${Platform.pathSeparator}';
          final cut = dir.path.indexOf(marker);
          final volumeRoot = cut > 0 ? dir.path.substring(0, cut) : dir.path;
          if (!out.any((r) => r.path == volumeRoot)) {
            out.add(FmRoot('External storage', volumeRoot));
          }
        }
      } catch (_) {}
    } else if (!kIsWeb) {
      final home = Platform.environment['USERPROFILE'] ??
          Platform.environment['HOME'] ??
          '';
      if (home.isNotEmpty) {
        out.add(FmRoot('Home', home));
        for (final name in ['Documents', 'Downloads', 'Desktop']) {
          final dir = Directory('$home${Platform.pathSeparator}$name');
          if (dir.existsSync()) out.add(FmRoot(name, dir.path));
        }
      }
      for (final drive in _windowsDrivePaths()) {
        if (!out.any((r) => r.path == drive)) {
          out.add(FmRoot('Drive ${drive.substring(0, 1)}:', drive));
        }
      }
    }
    try {
      // Unified CubicLM home FIRST (pinned): every app-owned file
      // lives under <docs>/CubicLM. The legacy bare docs root is
      // kept below it for pre-migration stragglers only.
      await AppStorage.ensureMigrated();
      final cubicRoot = await AppStorage.root();
      out.insert(
        0,
        FmRoot('CubicLM', cubicRoot.path, isCubicHome: true),
      );
      final docs = await getApplicationDocumentsDirectory();
      if (!out.any((r) => r.path == docs.path)) {
        out.add(FmRoot('App files (legacy)', docs.path));
      }
    } catch (_) {}
    try {
      final tmp = await getTemporaryDirectory();
      out.add(FmRoot('App cache', tmp.path));
    } catch (_) {}
    return out;
  }

  /// Roots scanned by category/analysis passes.
  Future<List<String>> scanRoots() async {
    if (!kIsWeb && Platform.isAndroid) {
      final roots = <String>['/storage/emulated/0', ..._androidVolumePaths()];
      return roots.where((p) => Directory(p).existsSync()).toList();
    }
    if (!kIsWeb) {
      final home = Platform.environment['USERPROFILE'] ??
          Platform.environment['HOME'] ??
          '';
      return home.isEmpty ? const [] : [home];
    }
    return const [];
  }

  Future<String> primaryStorageRoot() async {
    final roots = await scanRoots();
    return roots.isEmpty ? '' : roots.first;
  }

  Future<void> refreshStorage() async {
    try {
      final stats = await StorageInfoService.getStats();
      if (stats == null || stats.totalBytes <= 0) {
        storageLabel.value = '';
        return;
      }
      storageLabel.value =
          '${formatBytes(stats.usedBytes)} used of ${formatBytes(stats.totalBytes)} · '
          '${formatBytes(stats.freeBytes)} free';
    } catch (_) {}
  }

  // ── Permissions ────────────────────────────────────────────────────

  bool _isPublicAndroidPath(String path) =>
      !kIsWeb && Platform.isAndroid && path.startsWith('/storage/');

  Future<bool> _ensurePermission(String path) async {
    if (!_isPublicAndroidPath(path)) return true;
    try {
      if (await Permission.manageExternalStorage.isGranted) return true;
      if (await Permission.storage.isGranted) return true;
      final status = await Permission.manageExternalStorage.request();
      if (status.isGranted) return true;
      final legacy = await Permission.storage.request();
      if (legacy.isGranted) return true;
      permissionNeeded.value = true;
      return false;
    } catch (_) {
      try {
        final legacy = await Permission.storage.request();
        return legacy.isGranted;
      } catch (_) {
        return false;
      }
    }
  }

  /// Access check for whole-storage scans (categories/analyser). Tries
  /// all-files access first, then the Android 13+ granular media
  /// permissions. Returns false only when nothing was granted.
  Future<bool> _ensureCategoryAccess() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      if (await Permission.manageExternalStorage.isGranted) return true;
      if (await Permission.storage.isGranted) return true;
      final status = await Permission.manageExternalStorage.request();
      if (status.isGranted) return true;
      final media = await [
        Permission.photos,
        Permission.videos,
        Permission.audio,
      ].request();
      if (media.values.any((s) => s.isGranted)) return true;
    } catch (_) {}
    permissionNeeded.value = true;
    return false;
  }

  Future<void> openSystemPermissionSettings() async {
    try {
      await openAppSettings();
    } catch (_) {}
  }

  // ── Navigation ─────────────────────────────────────────────────────

  Future<void> openHome() async {
    _history.clear();
    currentPath.value = '';
    entries.clear();
    selected.clear();
    searchQuery.value = '';
    kindFilter.value = null;
    categoryMode.value = null;
    _searchReplacedEntries = false;
    error.value = null;
    permissionNeeded.value = false;
    unawaited(refreshStorage());
  }

  /// Opens the same folder in another controller, useful for tabs and panes.
  Future<void> restorePath(String path) => openPath(path);

  Future<void> openPath(String path, {bool push = true}) async {
    if (path.isEmpty) return openHome();
    loading.value = true;
    error.value = null;
    permissionNeeded.value = false;
    try {
      if (!await _ensurePermission(path)) {
        error.value = 'Storage permission is required to browse this folder. '
            'Grant "All files access" to continue.';
        loading.value = false;
        return;
      }
      final dir = Directory(path);
      if (!await dir.exists()) {
        error.value = 'Folder not found: $path';
        loading.value = false;
        return;
      }
      if (push && currentPath.value.isNotEmpty && !isCategoryMode) {
        _history.add(currentPath.value);
      }
      categoryMode.value = null;
      currentPath.value = path;
      selected.clear();
      await _loadEntries();
    } catch (e) {
      error.value = 'Cannot open folder: $e';
    } finally {
      loading.value = false;
    }
  }

  Future<void> goBack() async {
    if (isCategoryMode) return openHome();
    if (_history.isEmpty) return openHome();
    final previous = _history.removeLast();
    await openPath(previous, push: false);
  }

  Future<void> goUp() async {
    if (isCategoryMode) return openHome();
    final path = currentPath.value;
    if (path.isEmpty) return;
    final normalized = path.replaceAll('\\', '/');
    if (normalized == '/' || normalized == '/storage/emulated/0') {
      return openHome();
    }
    final parent = Directory(path).parent.path;
    if (parent == path) return openHome();
    await openPath(parent);
  }

  // (was @override in-class; extensions cannot override — the root
  // class declares the overriding refresh() delegating here.)
  Future<void> refresh() {
    if (isCategoryMode) {
      final kind = categoryMode.value!;
      return openCategory(kind);
    }
    return openPath(currentPath.value, push: false);
  }

  Future<void> _loadEntries() async {
    final path = currentPath.value;
    if (path.isEmpty || isCategoryMode) return;
    _searchReplacedEntries = false;
    try {
      final list = <FsEntry>[];
      await for (final entity in Directory(path).list(followLinks: false)) {
        try {
          final stat = await entity.stat();
          list.add(FsEntry(
            name: fmBasename(entity.path),
            path: entity.path,
            isDir: entity is Directory,
            sizeBytes: entity is File ? stat.size : 0,
            modified: stat.modified,
            created: stat.changed,
            accessed: stat.accessed,
          ));
        } catch (_) {}
      }
      entries.assignAll(list);
    } catch (e) {
      error.value = 'Cannot read folder: $e';
      entries.clear();
    }
  }

  /// Entries after hidden/search/category filters and sorting.
  List<FsEntry> get visibleEntries {
    var list = entries.toList();
    if (!showHidden.value) {
      list = list.where((e) => !e.isHidden).toList();
    }
    if (!isCategoryMode) {
      final kind = kindFilter.value;
      if (kind != null) {
        list = list.where((e) => e.isDir || e.kind == kind).toList();
      }
    }
    final q = searchQuery.value.trim().toLowerCase();
    if (q.isNotEmpty && !_searchReplacedEntries) {
      list = list.where((e) => e.name.toLowerCase().contains(q)).toList();
    }
    return sortEntries(list, sortField.value, sortDesc.value);
  }

  // ── Category scan / analysis ───────────────────────────────────────

}
