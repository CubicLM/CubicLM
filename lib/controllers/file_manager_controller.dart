/// CubicFiles — file manager controller.
///
/// Browse, search, categorize, bookmark, copy/move/rename/delete (to the
/// recycle bin), zip/unzip, share/open, storage stats. Uses `dart:io`
/// directly; on Android 11+ the public-storage roots require "All files
/// access", which is requested only when the user opens one of those
/// roots (never at app start).
///
/// Compared with a plain folder browser this controller also owns:
/// MediaStore-style category scans (isolate-backed, whole-storage),
/// whole-storage analysis + duplicate hashing, content search, trash,
/// internal-viewer preferences, and cancellable operations with progress.
library;

import 'dart:async';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';

import '../services/app_log_service.dart';
import '../services/file_manager/file_ops.dart' as file_ops;
import '../services/file_manager/fs_entry.dart';
import '../services/file_manager/media_helpers.dart';
import '../services/file_manager/trash_service.dart';
import '../services/app_storage.dart';
import '../services/hive_service.dart';
import '../services/storage_info_service.dart';

/// A shortcut tile on the manager home page.
class FmRoot {
  final String label;
  final String path;

  /// True only for the unified CubicLM home — rendered first,
  /// pinned, with its own explainer card (see file_manager_view).
  final bool isCubicHome;
  const FmRoot(this.label, this.path, {this.isCubicHome = false});
}

class FileManagerController extends GetxController {
  static const _kBookmarks = 'fm_bookmarks';
  static const _kRecents = 'fm_recents';
  static const _kViewMode = 'fm_view_mode';
  static const _kSortField = 'fm_sort_field';
  static const _kSortDesc = 'fm_sort_desc';
  static const _kShowHidden = 'fm_show_hidden';
  static const _kPrefPrefix = 'fm_open_internal_';

  final currentPath = ''.obs; // '' = home, '__fm_category_x' = category scan
  final entries = <FsEntry>[].obs;
  final loading = false.obs;
  final error = RxnString();
  final permissionNeeded = false.obs;

  final viewMode = 'list'.obs; // list | grid
  final sortField = FsSortField.name.obs;
  final sortDesc = false.obs;
  final showHidden = false.obs;
  final searchQuery = ''.obs;
  final recursiveSearch = false.obs;
  final contentSearch = false.obs;
  final kindFilter = Rxn<FsKind>();

  final selected = <String>{}.obs;
  final clipboard = <String>[].obs;
  final clipboardMove = false.obs;

  final bookmarks = <String>[].obs;
  final recents = <String>[].obs;
  final storageLabel = ''.obs;

  // ── Internal viewer preferences ────────────────────────────────────
  final openImagesInternally = true.obs;
  final openVideosInternally = true.obs;
  final openAudioInternally = true.obs;
  final openPdfsInternally = true.obs;
  final openTextInternally = true.obs;

  // ── Category scan mode ─────────────────────────────────────────────
  final categoryMode = Rxn<FsKind>();
  final categoryCounts = <FsKind, int>{}.obs;
  bool get isCategoryMode => categoryMode.value != null;

  // ── Long-operation progress ────────────────────────────────────────
  final opBusy = false.obs;
  final opTitle = ''.obs;
  final opDetail = ''.obs;
  final opProgress = 0.0.obs;
  int _opTotalBytes = 0;
  int _opCopiedBytes = 0;
  bool _opCancelled = false;
  bool get operationCancelled => _opCancelled;

  final trashService = TrashService();

  final _history = <String>[];
  bool _searchReplacedEntries = false;

  HiveService? get _hive =>
      Get.isRegistered<HiveService>() ? Get.find<HiveService>() : null;

  @override
  void onInit() {
    super.onInit();
    try {
      bookmarks.assignAll(
        (_hive?.getSetting<List>(_kBookmarks) ?? const [])
            .map((e) => e.toString()),
      );
      recents.assignAll(
        (_hive?.getSetting<List>(_kRecents) ?? const [])
            .map((e) => e.toString()),
      );
      viewMode.value = _hive?.getSetting<String>(_kViewMode) ?? 'list';
      try {
        sortField.value = FsSortField.values
            .byName(_hive?.getSetting<String>(_kSortField) ?? 'name');
      } catch (_) {}
      sortDesc.value = _hive?.getSetting<bool>(_kSortDesc) ?? false;
      showHidden.value = _hive?.getSetting<bool>(_kShowHidden) ?? false;
      openImagesInternally.value =
          _hive?.getSetting<bool>('$_kPrefPrefix${FsKind.image.name}') ?? true;
      openVideosInternally.value =
          _hive?.getSetting<bool>('$_kPrefPrefix${FsKind.video.name}') ?? true;
      openAudioInternally.value =
          _hive?.getSetting<bool>('$_kPrefPrefix${FsKind.audio.name}') ?? true;
      openPdfsInternally.value =
          _hive?.getSetting<bool>('fm_open_internal_pdf') ?? true;
      openTextInternally.value =
          _hive?.getSetting<bool>('fm_open_internal_text') ?? true;
    } catch (_) {}
    unawaited(refreshStorage());
  }

  // ── Preferences ────────────────────────────────────────────────────

  /// Persist a preference without blocking the UI action.
  void _savePref(String key, Object? value) {
    unawaited(_hive?.setSetting(key, value) ?? Future<void>.value());
  }

  /// Sort + visibility preferences (persisted across restarts,
  /// unlike the in-memory defaults above).
  void setSortField(FsSortField field) {
    sortField.value = field;
    _savePref(_kSortField, field.name);
  }

  void toggleSortDesc() {
    sortDesc.value = !sortDesc.value;
    _savePref(_kSortDesc, sortDesc.value);
  }

  void setShowHidden(bool value) {
    showHidden.value = value;
    _savePref(_kShowHidden, value);
  }

  Future<void> setOpenInternally(FsKind kind, bool value) async {
    switch (kind) {
      case FsKind.image:
        openImagesInternally.value = value;
        await _hive?.setSetting('$_kPrefPrefix${kind.name}', value);
      case FsKind.video:
        openVideosInternally.value = value;
        await _hive?.setSetting('$_kPrefPrefix${kind.name}', value);
      case FsKind.audio:
        openAudioInternally.value = value;
        await _hive?.setSetting('$_kPrefPrefix${kind.name}', value);
      case FsKind.document:
        // Documents split into PDF vs text below.
        openPdfsInternally.value = value;
        openTextInternally.value = value;
        await _hive?.setSetting('fm_open_internal_pdf', value);
        await _hive?.setSetting('fm_open_internal_text', value);
      default:
        break;
    }
  }

  Future<void> setOpenPdfInternally(bool value) async {
    openPdfsInternally.value = value;
    await _hive?.setSetting('fm_open_internal_pdf', value);
  }

  Future<void> setOpenTextInternally(bool value) async {
    openTextInternally.value = value;
    await _hive?.setSetting('fm_open_internal_text', value);
  }

  bool internalEnabledFor(FsEntry e) {
    switch (e.kind) {
      case FsKind.image:
        return openImagesInternally.value;
      case FsKind.video:
        return openVideosInternally.value;
      case FsKind.audio:
        return openAudioInternally.value;
      case FsKind.document:
        return e.extension == 'pdf'
            ? openPdfsInternally.value
            : openTextInternally.value;
      case FsKind.code:
        return openTextInternally.value;
      default:
        return false;
    }
  }

  bool shouldOpenInternally(FsEntry e) =>
      internalViewerSupported(e) && internalEnabledFor(e);

  // ── Operation progress ─────────────────────────────────────────────

  void _beginOperation(String title, {int totalBytes = 0}) {
    _opCancelled = false;
    _opTotalBytes = totalBytes;
    _opCopiedBytes = 0;
    opTitle.value = title;
    opDetail.value = totalBytes > 0 ? '0 / ${formatBytes(totalBytes)}' : '';
    opProgress.value = 0;
    opBusy.value = true;
  }

  void _endOperation() {
    opBusy.value = false;
    opProgress.value = 0;
    opDetail.value = '';
    _opTotalBytes = 0;
    _opCopiedBytes = 0;
  }

  void cancelOperation() {
    _opCancelled = true;
  }

  void reportOperationBytes(int delta) {
    if (delta <= 0) return;
    _opCopiedBytes += delta;
    if (_opTotalBytes > 0) {
      opProgress.value = (_opCopiedBytes / _opTotalBytes).clamp(0.0, 1.0);
      opDetail.value =
          '${formatBytes(_opCopiedBytes)} / ${formatBytes(_opTotalBytes)}';
    }
  }

  void reportOperationFraction(double fraction, {String? detail}) {
    opProgress.value = fraction.clamp(0.0, 1.0);
    if (detail != null) opDetail.value = detail;
  }

  // ── Roots / home ───────────────────────────────────────────────────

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

  @override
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
    await _saveList(_kRecents, recents);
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
        await _saveList(_kRecents, recents);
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
    await _saveList(_kBookmarks, bookmarks);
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
    await _saveList(_kRecents, recents);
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
    await _saveList(_kBookmarks, bookmarks);
  }

  Future<void> _saveList(String key, List<String> values) async {
    try {
      await _hive?.setSetting(key, values.toList());
    } catch (_) {}
  }

  void setViewMode(String mode) {
    viewMode.value = mode;
    try {
      _hive?.setSetting(_kViewMode, mode);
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
