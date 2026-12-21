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

part 'file_manager/file_manager_categories.dart';
part 'file_manager/file_manager_files.dart';
part 'file_manager/file_manager_prefs.dart';
part 'file_manager/file_manager_roots.dart';
part 'file_manager/file_manager_zip.dart';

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

  /// Delegates to the Roots extension (declared there): an instance
  /// method here keeps internal `refresh()` calls resolving to the
  /// controller's own Future-returning refresh instead of the
  /// protected ListNotifierMixin.refresh.
  @override
  Future<void> refresh() => FileManagerRoots(this).refresh();

  // ── Preferences ────────────────────────────────────────────────────

}
