/// CubicFiles — full on-device file manager.
///
/// Modern Android-file-manager feature set: storage home with categories,
/// bookmarks and recents; breadcrumb browsing; list/grid; sorting; hidden
/// files; recursive search; multi-select copy/move/share/zip/delete; new
/// folder/file; rename; properties; zip extraction; open-with-system.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/file_manager_controller.dart';
import '../../services/file_manager/ai_file_helper.dart';
import '../../services/file_manager/fs_entry.dart';
import '../../services/file_manager/media_helpers.dart';
import '../../services/file_manager/media_probe_service.dart';
import '../../services/file_manager/music_player_service.dart';
import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';
import '../../services/hive_service.dart';
import '../log_view.dart';
import 'fm_operation_bar.dart';
import 'fm_tab_bar_widget.dart';
import 'fm_thumb.dart';
import 'image_gallery_viewer.dart';
import 'music_player_view.dart';
import 'pdf_file_viewer.dart';
import 'ai_file_result_view.dart';
import 'apk_manager_view.dart';
import 'batch_rename_dialog.dart';
import 'fm_dual_pane_view.dart';
import 'junk_cleaner_view.dart';
import 'quick_look_sheet.dart';
import 'storage_analyzer_view.dart';
import 'text_file_viewer.dart';
import 'trash_view.dart';
import 'vault_view.dart';
import 'video_player_view.dart';
import 'wifi_transfer_view.dart';

part 'file_manager_actions.dart';
part 'file_manager_browser_section.dart';
part 'file_manager_dialogs.dart';
part 'file_manager_open.dart';
part 'file_manager_tabs.dart';

/// Live [FileManagerView] instances on the navigation stack.
/// Lets cross-feature navigation (e.g. System Logs Saved Files)
/// pop back to the existing manager instead of stacking a second
/// instance whose tab state would fight the first one's.
int _fmViewInstanceCount = 0;
bool get isFileManagerInStack => _fmViewInstanceCount > 0;

class FileManagerView extends StatefulWidget {
  const FileManagerView({super.key});

  @override
  State<FileManagerView> createState() => _FileManagerViewState();
}

class _FileManagerViewState extends State<FileManagerView>
    with WidgetsBindingObserver {
  late final FileManagerController c = Get.isRegistered<FileManagerController>()
      ? Get.find<FileManagerController>()
      : Get.put(FileManagerController());
  final _searchCtrl = TextEditingController();
  bool _searchOpen = false;

  // ── Browser tabs ────────────────────────────────────────────────
  final List<FmTabItem> _tabs = [];
  String? _activeTabId;
  Worker? _tabSyncWorker;

  FmTabItem? get _activeTab {
    for (final t in _tabs) {
      if (t.id == _activeTabId) return t;
    }
    return null;
  }


  static const _kTabs = 'fm_browser_tabs';
  static const _kActiveTab = 'fm_browser_active_tab';


  @override
  void initState() {
    super.initState();
    _fmViewInstanceCount++;
    WidgetsBinding.instance.addObserver(this);
    // Restore last session's tabs when present.
    var restored = <String>[];
    var restoredActive = 0;
    try {
      if (Get.isRegistered<HiveService>()) {
        final hive = Get.find<HiveService>();
        restored = (hive.getSetting<List>(_kTabs) ?? const [])
            .map((e) => e.toString())
            .where((p) => !p.startsWith('__fm_'))
            .toList();
        restoredActive = hive.getSetting<int>(_kActiveTab) ?? 0;
      }
    } catch (_) {}
    if (restored.isEmpty) {
      final home = FmTabItem(id: _newTabId(), path: '', title: 'Home');
      _tabs.add(home);
      _activeTabId = home.id;
    } else {
      for (final p in restored) {
        _tabs.add(FmTabItem(id: _newTabId(), path: p, title: ''));
      }
      _activeTabId =
          _tabs[restoredActive.clamp(0, _tabs.length - 1)].id;
    }
    // Keep the active tab pointed at wherever the user navigated,
    // so switching away and back restores the right folder.
    _tabSyncWorker = ever<String>(c.currentPath, (path) {
      if (!mounted || path.startsWith('__fm_')) return;
      final tab = _activeTab;
      if (tab == null || tab.path == path) return;
      setState(() => tab.path = path);
      // No _saveTabs here: a second (covered) FM instance would
      // also sync and overwrite the foreground one's tab list.
      // Explicit tab operations persist instead.
    });
    final activePath = _activeTab?.path ?? '';
    if (activePath.isNotEmpty) c.openPath(activePath);
  }


  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Returning from system settings (e.g. after granting All
    // Files Access) or from another app: refresh so the grant and
    // any external changes show immediately.
    if (state == AppLifecycleState.resumed && mounted) {
      c.refreshStorage();
      if (c.currentPath.value.isNotEmpty) c.refresh();
    }
  }

  @override
  void dispose() {
    _fmViewInstanceCount--;
    WidgetsBinding.instance.removeObserver(this);
    _tabSyncWorker?.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  // ── Small helpers ─────────────────────────────────────────────────

  /// Representative entry used only to render category chip icons/colors.
  FsEntry _sampleForKind(FsKind kind) {
    final name = switch (kind) {
      FsKind.image => 'sample.png',
      FsKind.video => 'sample.mp4',
      FsKind.audio => 'sample.mp3',
      FsKind.document => 'sample.pdf',
      FsKind.archive => 'sample.zip',
      FsKind.apk => 'sample.apk',
      FsKind.code => 'sample.dart',
      FsKind.other => 'sample.bin',
      FsKind.folder => '',
    };
    return FsEntry(
      name: name,
      path: '',
      isDir: kind == FsKind.folder,
      sizeBytes: 0,
      modified: DateTime(0),
    );
  }

  IconData _iconFor(FsEntry e) {
    switch (e.kind) {
      case FsKind.folder:
        return Icons.folder_rounded;
      case FsKind.image:
        return LucideIcons.image;
      case FsKind.video:
        return LucideIcons.video;
      case FsKind.audio:
        return LucideIcons.music;
      case FsKind.document:
        return LucideIcons.fileText;
      case FsKind.archive:
        return LucideIcons.folderArchive;
      case FsKind.code:
        return LucideIcons.fileCode2;
      case FsKind.apk:
        return LucideIcons.package;
      case FsKind.other:
        return LucideIcons.file;
    }
  }

  Color _colorFor(FsEntry e) {
    switch (e.kind) {
      case FsKind.folder:
        return const Color(0xFFF59E0B);
      case FsKind.image:
        return const Color(0xFF8B5CF6);
      case FsKind.video:
        return const Color(0xFFEC4899);
      case FsKind.audio:
        return const Color(0xFFF97316);
      case FsKind.document:
        return const Color(0xFF3B82F6);
      case FsKind.archive:
        return const Color(0xFFD97706);
      case FsKind.code:
        return const Color(0xFF6366F1);
      case FsKind.apk:
        return const Color(0xFF10B981);
      case FsKind.other:
        return const Color(0xFF94A3B8);
    }
  }

  void _toast(String title, [String? message]) =>
      AppSnackbar.showTop(title, message ?? '', logHistory: false);


  // ── Build ─────────────────────────────────────────────────────────

  /// Rebuild trigger for part-file extensions (setState is @protected).
  void applyState(VoidCallback fn) => setState(fn);

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final atHome = c.currentPath.value.isEmpty;
      final selecting = c.selected.isNotEmpty;
      return Scaffold(
        appBar: AppBar(
          title: Text(
            atHome ? 'CubicFiles' : _basename(c.currentPath.value),
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () {
              if (selecting) {
                c.selected.clear();
              } else if (atHome) {
                Get.back();
              } else {
                c.goUp();
              }
            },
          ),
          actions: [
            if (!atHome) ...[
              IconButton(
                tooltip: 'Search',
                icon: const Icon(LucideIcons.search, size: 20),
                onPressed: () => setState(() => _searchOpen = !_searchOpen),
              ),
              IconButton(
                tooltip: c.viewMode.value == 'list' ? 'Grid view' : 'List view',
                icon: Icon(
                  c.viewMode.value == 'list'
                      ? Icons.grid_view_rounded
                      : Icons.view_list_rounded,
                  size: 20,
                ),
                onPressed: () =>
                    c.setViewMode(c.viewMode.value == 'list' ? 'grid' : 'list'),
              ),
              _sortMenu(),
              IconButton(
                tooltip: c.showHidden.value
                    ? 'Hide hidden files'
                    : 'Show hidden files',
                icon: Icon(
                  c.showHidden.value
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  size: 20,
                ),
                onPressed: () =>
                    c.setShowHidden(!c.showHidden.value),
              ),
              IconButton(
                tooltip: c.bookmarks.contains(c.currentPath.value)
                    ? 'Remove bookmark'
                    : 'Bookmark this folder',
                icon: Icon(
                  c.bookmarks.contains(c.currentPath.value)
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  size: 20,
                  color: c.bookmarks.contains(c.currentPath.value)
                      ? Dt.accent
                      : null,
                ),
                onPressed: () => c.toggleBookmark(c.currentPath.value),
              ),
            ],
            IconButton(
              tooltip: 'Home',
              icon: const Icon(Icons.home_outlined, size: 20),
              onPressed: c.openHome,
            ),
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(LucideIcons.refreshCw, size: 19),
              onPressed: atHome ? c.refreshStorage : c.refresh,
            ),
            IconButton(
              tooltip: 'Built-in viewers',
              icon: const Icon(Icons.settings_rounded, size: 20),
              onPressed: _viewerSettingsDialog,
            ),
          ],
          bottom: atHome || !_searchOpen
              ? null
              : PreferredSize(
                  preferredSize: const Size.fromHeight(56),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            autofocus: true,
                            decoration: const InputDecoration(
                              isDense: true,
                              hintText: 'Search by name…',
                              prefixIcon: Icon(LucideIcons.search, size: 16),
                            ),
                            onChanged: (v) {
                              if (c.contentSearch.value) {
                                c.runContentSearch(v);
                              } else if (c.recursiveSearch.value) {
                                c.runRecursiveSearch(v);
                              } else {
                                c.searchQuery.value = v;
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilterChip(
                          label: const Text('Subfolders'),
                          selected: c.recursiveSearch.value,
                          onSelected: (v) {
                            c.recursiveSearch.value = v;
                            c.contentSearch.value = false;
                            if (v) {
                              c.runRecursiveSearch(_searchCtrl.text);
                            } else {
                              c.refresh();
                            }
                          },
                        ),
                        const SizedBox(width: 6),
                        FilterChip(
                          label: const Text('In files'),
                          selected: c.contentSearch.value,
                          onSelected: (v) {
                            c.contentSearch.value = v;
                            c.recursiveSearch.value = false;
                            if (v && _searchCtrl.text.trim().isNotEmpty) {
                              c.runContentSearch(_searchCtrl.text);
                            } else if (!v) {
                              c.refresh();
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
        ),
        body: atHome ? _home() : _browser(),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const FmMiniPlayer(),
            FmOperationBar(controller: c),
            if (!atHome) _bottomBar(selecting),
          ],
        ),
      );
    });
  }



}
