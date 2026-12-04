/// CubicFiles — file manager controller.
///
/// Browse, search, categorize, bookmark, copy/move/rename/delete, zip/unzip,
/// share/open, storage stats. Uses `dart:io` directly; on Android 11+ the
/// public-storage roots require "All files access", which is requested only
/// when the user opens one of those roots (never at app start).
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
import '../services/file_manager/fs_entry.dart';
import '../services/hive_service.dart';
import '../services/storage_info_service.dart';

/// A shortcut tile on the manager home page.
class FmRoot {
  final String label;
  final String path;
  const FmRoot(this.label, this.path);
}

class FileManagerController extends GetxController {
  static const _kBookmarks = 'fm_bookmarks';
  static const _kRecents = 'fm_recents';
  static const _kViewMode = 'fm_view_mode';

  final currentPath = ''.obs; // '' = home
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
  final kindFilter = Rxn<FsKind>();

  final selected = <String>{}.obs;
  final clipboard = <String>[].obs;
  final clipboardMove = false.obs;

  final bookmarks = <String>[].obs;
  final recents = <String>[].obs;
  final storageLabel = ''.obs;

  final _history = <String>[];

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
      viewMode.value =
          _hive?.getSetting<String>(_kViewMode) ?? 'list';
    } catch (_) {}
    unawaited(refreshStorage());
  }

  // ── Roots / home ──────────────────────────────────────────────────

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
    } else if (!kIsWeb) {
      final home = Platform.environment['USERPROFILE'] ??
          Platform.environment['HOME'] ??
          '';
      if (home.isNotEmpty) {
        out.add(FmRoot('Home', home));
        for (final name in ['Documents', 'Downloads', 'Desktop']) {
          final dir = Directory('$home/$name');
          if (dir.existsSync()) out.add(FmRoot(name, dir.path));
        }
      }
    }
    try {
      final docs = await getApplicationDocumentsDirectory();
      out.add(FmRoot('App files', docs.path));
    } catch (_) {}
    try {
      final tmp = await getTemporaryDirectory();
      out.add(FmRoot('App cache', tmp.path));
    } catch (_) {}
    return out;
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

  // ── Permissions ───────────────────────────────────────────────────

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
      // Older permission_handler builds: fall back to legacy storage only.
      try {
        final legacy = await Permission.storage.request();
        return legacy.isGranted;
      } catch (_) {
        return false;
      }
    }
  }

  Future<void> openSystemPermissionSettings() async {
    try {
      await openAppSettings();
    } catch (_) {}
  }

  // ── Navigation ────────────────────────────────────────────────────

  Future<void> openHome() async {
    _history.clear();
    currentPath.value = '';
    entries.clear();
    selected.clear();
    searchQuery.value = '';
    kindFilter.value = null;
    error.value = null;
    permissionNeeded.value = false;
    unawaited(refreshStorage());
  }

  Future<void> openPath(String path, {bool push = true}) async {
    if (path.isEmpty) return openHome();
    loading.value = true;
    error.value = null;
    permissionNeeded.value = false;
    try {
      if (!await _ensurePermission(path)) {
        error.value =
            'Storage permission is required to browse this folder. '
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
      if (push && currentPath.value.isNotEmpty) {
        _history.add(currentPath.value);
      }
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
    if (_history.isEmpty) return openHome();
    final previous = _history.removeLast();
    await openPath(previous, push: false);
  }

  Future<void> goUp() async {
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
  Future<void> refresh() => openPath(currentPath.value, push: false);

  Future<void> _loadEntries() async {
    final path = currentPath.value;
    if (path.isEmpty) return;
    try {
      final list = <FsEntry>[];
      await for (final entity
          in Directory(path).list(followLinks: false)) {
        try {
          final stat = await entity.stat();
          list.add(FsEntry(
            name: entity.path.split(Platform.pathSeparator).last,
            path: entity.path,
            isDir: entity is Directory,
            sizeBytes: entity is File ? stat.size : 0,
            modified: stat.modified,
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
    final kind = kindFilter.value;
    if (kind != null) {
      list = list.where((e) => e.isDir || e.kind == kind).toList();
    }
    final q = searchQuery.value.trim().toLowerCase();
    if (q.isNotEmpty && !recursiveSearch.value) {
      list = list.where((e) => e.name.toLowerCase().contains(q)).toList();
    }
    return sortEntries(list, sortField.value, sortDesc.value);
  }

  // ── Search ────────────────────────────────────────────────────────

  /// Recursive name search with hard caps so huge trees stay responsive.
  Future<void> runRecursiveSearch(String query) async {
    final q = query.trim().toLowerCase();
    searchQuery.value = query;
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
            final name = entity.path.split(Platform.pathSeparator).last;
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
                ));
              } catch (_) {}
            }
            if (entity is Directory) await walk(entity);
          }
        } catch (_) {}
      }

      await walk(Directory(currentPath.value));
      entries.assignAll(results);
    } finally {
      loading.value = false;
    }
  }

  // ── Selection / clipboard ─────────────────────────────────────────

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

  // ── Operations ────────────────────────────────────────────────────

  Future<Set<String>> _namesIn(String dir) async {
    final names = <String>{};
    try {
      await for (final e in Directory(dir).list(followLinks: false)) {
        names.add(e.path.split(Platform.pathSeparator).last);
      }
    } catch (_) {}
    return names;
  }

  Future<String?> createFolder(String name) async {
    final base = currentPath.value;
    if (base.isEmpty || name.trim().isEmpty) return 'Name required';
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
    final base = currentPath.value;
    if (base.isEmpty || name.trim().isEmpty) return 'Name required';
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
      await refresh();
      return null;
    } catch (e) {
      return '$e';
    }
  }

  Future<int> deletePaths(List<String> paths) async {
    var deleted = 0;
    for (final path in paths) {
      try {
        final type = await FileSystemEntity.type(path, followLinks: false);
        if (type == FileSystemEntityType.directory) {
          await Directory(path).delete(recursive: true);
          deleted++;
        } else if (type != FileSystemEntityType.notFound) {
          await File(path).delete();
          deleted++;
        }
      } catch (e) {
        _log('delete failed: $path', e);
      }
    }
    selected.clear();
    bookmarks.removeWhere((p) => paths.any((d) => p == d));
    await _saveList(_kBookmarks, bookmarks);
    await refresh();
    return deleted;
  }

  Future<String?> pasteClipboard() async {
    if (clipboard.isEmpty || currentPath.value.isEmpty) return null;
    final move = clipboardMove.value;
    var failed = 0;
    for (final src in clipboard) {
      try {
        await _copyOrMove(src, currentPath.value, move);
      } catch (e) {
        failed++;
        _log('paste failed: $src', e);
      }
    }
    clipboard.clear();
    await refresh();
    return failed == 0 ? null : '$failed item(s) could not be pasted';
  }

  Future<void> _copyOrMove(String src, String destDir, bool move) async {
    final name = src.split(Platform.pathSeparator).last;
    final existing = await _namesIn(destDir);
    final unique = uniqueNameFor(name, existing);
    final target = '$destDir/$unique';
    final type = await FileSystemEntity.type(src, followLinks: false);
    if (type == FileSystemEntityType.directory) {
      await _copyDirectory(Directory(src), Directory(target));
      if (move) await Directory(src).delete(recursive: true);
    } else {
      await File(src).copy(target);
      if (move) await File(src).delete();
    }
  }

  Future<void> _copyDirectory(Directory src, Directory dest) async {
    await dest.create(recursive: true);
    await for (final entity in src.list(followLinks: false)) {
      final name = entity.path.split(Platform.pathSeparator).last;
      final target = '${dest.path}/$name';
      if (entity is Directory) {
        await _copyDirectory(entity, Directory(target));
      } else if (entity is File) {
        await entity.copy(target);
      }
    }
  }

  // ── Zip / extract ─────────────────────────────────────────────────

  Future<String?> zipSelection(String zipName) async {
    final base = currentPath.value;
    final paths = selected.toList();
    if (base.isEmpty || paths.isEmpty) return 'Nothing selected';
    try {
      final existing = await _namesIn(base);
      final name = uniqueNameFor(
        zipName.trim().isEmpty ? 'archive.zip' : zipName.trim(),
        existing,
      );
      final archive = Archive();
      for (final path in paths) {
        await _addToArchive(archive, path, base);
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

  Future<void> _addToArchive(Archive archive, String path, String base) async {
    final relative = path.startsWith(base)
        ? path.substring(base.length + 1).replaceAll('\\', '/')
        : path.split(Platform.pathSeparator).last;
    final type = await FileSystemEntity.type(path, followLinks: false);
    if (type == FileSystemEntityType.directory) {
      await for (final entity
          in Directory(path).list(recursive: true, followLinks: false)) {
        if (entity is File) await _addToArchive(archive, entity.path, base);
      }
      return;
    }
    final bytes = await File(path).readAsBytes();
    archive.addFile(ArchiveFile(relative, bytes.length, bytes));
  }

  Future<String?> extractZip(FsEntry entry) async {
    try {
      final bytes = await File(entry.path).readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes);
      final parent = Directory(entry.path).parent.path;
      final stem = entry.name.contains('.')
          ? entry.name.substring(0, entry.name.lastIndexOf('.'))
          : entry.name;
      final existing = await _namesIn(parent);
      final folder = uniqueNameFor(stem, existing);
      final dest = Directory('$parent/$folder');
      await dest.create(recursive: true);
      for (final file in archive.files) {
        final safe = safeArchiveName(file.name);
        if (safe.isEmpty) continue;
        final out = File('${dest.path}/$safe');
        await out.parent.create(recursive: true);
        if (file.isFile) {
          await out.writeAsBytes(file.content as List<int>, flush: true);
        }
      }
      await refresh();
      return null;
    } catch (e) {
      return '$e';
    }
  }

  // ── Open / share / properties ─────────────────────────────────────

  Future<void> openEntry(FsEntry entry) async {
    if (entry.isDir) return openPath(entry.path);
    try {
      recents
        ..remove(entry.path)
        ..insert(0, entry.path);
      if (recents.length > 20) recents.removeRange(20, recents.length);
      await _saveList(_kRecents, recents);
      if (!kIsWeb && Platform.isWindows) {
        await Process.run('cmd', ['/c', 'start', '', entry.path]);
      } else if (!kIsWeb && Platform.isMacOS) {
        await Process.run('open', [entry.path]);
      } else if (!kIsWeb && Platform.isLinux) {
        await Process.run('xdg-open', [entry.path]);
      } else {
        await OpenFile.open(entry.path);
      }
    } catch (e) {
      _log('open failed: ${entry.path}', e);
      rethrow;
    }
  }

  Future<void> sharePaths(List<String> paths) async {
    try {
      await Share.shareXFiles(paths.map((p) => XFile(p)).toList());
    } catch (e) {
      // Desktop fallback: at least put the path(s) on the clipboard.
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

  // ── Bookmarks / recents ───────────────────────────────────────────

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
        Get.find<AppLogService>()
            .warning('[Files] $message', details: error);
      }
    } catch (_) {}
  }
}
