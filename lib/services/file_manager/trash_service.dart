/// CubicFiles — recycle bin.
///
/// Deleting a file/folder moves it into the app-private trash directory
/// (same-volume copy semantics via chunked copy when needed) with a JSON
/// index persisted in Hive, so items survive restarts and can be restored
/// to their original location or permanently erased.
library;

import 'dart:convert';
import 'dart:io';

import 'package:get/get.dart';

import '../app_storage.dart';
import '../hive_service.dart';
import 'file_ops.dart';
import 'fs_entry.dart';

class TrashItem {
  final String id;
  final String name;
  final String originalPath;
  final String trashPath;
  final bool isDir;
  final int sizeBytes;
  final DateTime deletedAt;

  const TrashItem({
    required this.id,
    required this.name,
    required this.originalPath,
    required this.trashPath,
    required this.isDir,
    required this.sizeBytes,
    required this.deletedAt,
  });

  FsEntry toEntry() => FsEntry(
        name: name,
        path: trashPath,
        isDir: isDir,
        sizeBytes: sizeBytes,
        modified: deletedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'originalPath': originalPath,
        'trashPath': trashPath,
        'isDir': isDir,
        'sizeBytes': sizeBytes,
        'deletedAt': deletedAt.toIso8601String(),
      };

  factory TrashItem.fromJson(Map<String, dynamic> json) => TrashItem(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        originalPath: json['originalPath']?.toString() ?? '',
        trashPath: json['trashPath']?.toString() ?? '',
        isDir: json['isDir'] == true,
        sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
        deletedAt: DateTime.tryParse(json['deletedAt']?.toString() ?? '') ??
            DateTime.now(),
      );
}

class TrashService {
  static const _kIndex = 'fm_trash_index_v1';

  final Directory? _rootOverride;
  Directory? _root;
  final items = <TrashItem>[].obs;
  bool _loaded = false;

  TrashService({Directory? rootOverride}) : _rootOverride = rootOverride {
    _loadIndex();
  }

  HiveService? get _hive =>
      Get.isRegistered<HiveService>() ? Get.find<HiveService>() : null;

  void _loadIndex() {
    if (_loaded) return;
    _loaded = true;
    try {
      final raw = _hive?.getSetting<List>(_kIndex) ?? const [];
      items.assignAll([
        for (final e in raw)
          if (e is Map) TrashItem.fromJson(Map<String, dynamic>.from(e)),
      ]);
    } catch (_) {}
  }

  Future<void> _saveIndex() async {
    try {
      await _hive?.setSetting(
        _kIndex,
        items.map((e) => e.toJson()).toList(),
      );
    } catch (_) {}
  }

  Future<Directory> root() async {
    if (_root != null) return _root!;
    if (_rootOverride != null) {
      await _rootOverride.create(recursive: true);
      _root = _rootOverride;
      return _root!;
    }
    // Unified layout: <docs>/CubicLM/Trash (migrates legacy
    // .cubic_trash on first launch). Cross-volume copies for
    // shared-storage items still happen transparently.
    await AppStorage.ensureMigrated();
    final dir = await AppStorage.trash();
    await dir.create(recursive: true);
    _root = dir;
    return dir;
  }

  int get totalBytes => items.fold(0, (sum, e) => sum + e.sizeBytes);

  Future<void> reload() async {
    _loadIndex();
    // Drop entries whose payload vanished externally (async check:
    // dart:io has no sync exists on FileSystemEntity).
    final kept = <TrashItem>[];
    for (final e in items) {
      if (await FileSystemEntity.type(e.trashPath, followLinks: false) !=
          FileSystemEntityType.notFound) {
        kept.add(e);
      }
    }
    items.assignAll(kept);
    await _saveIndex();
  }

  /// Move [path] (file or directory) into the trash. Returns the created
  /// [TrashItem], or null when the item no longer exists.
  Future<TrashItem?> moveToTrash(
    String path, {
    bool Function()? isCancelled,
    void Function(int copiedBytes)? onBytes,
  }) async {
    final type = await FileSystemEntity.type(path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return null;
    final isDir = type == FileSystemEntityType.directory;
    final name = fmBasename(path);
    final size = isDir
        ? await treeSizeBytes(path)
        : await File(path).length().catchError((_) => 0);

    final trashRoot = await root();
    final id =
        '${DateTime.now().microsecondsSinceEpoch}_${identityHashCode(path).abs()}';
    final dest = '${trashRoot.path}${Platform.pathSeparator}$id';
    // If the source is already inside the trash dir, rename in place.
    if (path.startsWith(trashRoot.path)) {
      if (isDir) {
        await Directory(path).rename(dest);
      } else {
        await File(path).rename(dest);
      }
    } else if (isDir) {
      final ok = await copyDirectoryChunked(path, dest,
          isCancelled: isCancelled, onBytes: onBytes);
      if (!ok) {
        try {
          await Directory(dest).delete(recursive: true);
        } catch (_) {}
        return null;
      }
      await Directory(path).delete(recursive: true);
    } else {
      final ok = await copyFileChunked(path, dest,
          isCancelled: isCancelled, onBytes: onBytes);
      if (!ok) {
        try {
          await File(dest).delete();
        } catch (_) {}
        return null;
      }
      await File(path).delete();
    }

    final item = TrashItem(
      id: id,
      name: name,
      originalPath: path,
      trashPath: dest,
      isDir: isDir,
      sizeBytes: size,
      deletedAt: DateTime.now(),
    );
    items.insert(0, item);
    await _saveIndex();
    return item;
  }

  /// Restore [item] to its original location (name-conflict safe).
  /// Returns an error string, or null on success.
  Future<String?> restore(
    TrashItem item, {
    bool Function()? isCancelled,
    void Function(int copiedBytes)? onBytes,
  }) async {
    try {
      final parent = Directory(item.originalPath).parent;
      if (!await parent.exists()) await parent.create(recursive: true);
      final existing = await Directory(parent.path)
          .list(followLinks: false)
          .map((e) => fmBasename(e.path))
          .toSet();
      final unique = uniqueNameFor(item.name, existing);
      final dest = '${parent.path}${Platform.pathSeparator}$unique';
      bool ok;
      if (item.isDir) {
        ok = await copyDirectoryChunked(item.trashPath, dest,
            isCancelled: isCancelled, onBytes: onBytes);
        if (ok) {
          await Directory(item.trashPath).delete(recursive: true);
        } else {
          try {
            await Directory(dest).delete(recursive: true);
          } catch (_) {}
        }
      } else if (FileSystemEntity.isFileSync(item.trashPath)) {
        ok = await copyFileChunked(item.trashPath, dest,
            isCancelled: isCancelled, onBytes: onBytes);
        if (ok) await File(item.trashPath).delete();
      } else {
        return 'Trashed file is missing';
      }
      if (!ok) return 'Restore cancelled';
      items.removeWhere((e) => e.id == item.id);
      await _saveIndex();
      return null;
    } catch (e) {
      return '$e';
    }
  }

  /// Permanently erase one trashed item.
  Future<void> deleteForever(TrashItem item) async {
    try {
      if (item.isDir) {
        await Directory(item.trashPath).delete(recursive: true);
      } else {
        await File(item.trashPath).delete();
      }
    } catch (_) {}
    items.removeWhere((e) => e.id == item.id);
    await _saveIndex();
  }

  /// Empty the whole bin.
  Future<void> emptyAll() async {
    for (final item in items.toList()) {
      try {
        if (item.isDir) {
          await Directory(item.trashPath).delete(recursive: true);
        } else {
          await File(item.trashPath).delete();
        }
      } catch (_) {}
    }
    items.clear();
    await _saveIndex();
  }

  /// Serialised index snapshot (used by tests/diagnostics).
  String debugIndexJson() => jsonEncode(items.map((e) => e.toJson()).toList());
}
