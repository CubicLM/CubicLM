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

  String _newTabId() =>
      'tab${DateTime.now().microsecondsSinceEpoch}${_tabs.length}';

  static const _kTabs = 'fm_browser_tabs';
  static const _kActiveTab = 'fm_browser_active_tab';

  /// Persists tab paths + active index so an app restart reopens
  /// the same folders (category pseudo-paths are never synced in).
  void _saveTabs() {
    try {
      if (!Get.isRegistered<HiveService>()) return;
      final hive = Get.find<HiveService>();
      hive.setSetting(_kTabs, _tabs.map((t) => t.path).toList());
      hive.setSetting(
          _kActiveTab, _tabs.indexWhere((t) => t.id == _activeTabId));
    } catch (_) {}
  }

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

  void _openInNewTab(String path) {
    final tab = FmTabItem(id: _newTabId(), path: path, title: '');
    setState(() {
      _tabs.add(tab);
      _activeTabId = tab.id;
    });
    _saveTabs();
    if (path.isEmpty) {
      c.openHome();
    } else {
      c.openPath(path);
    }
  }

  void _selectTab(String id) {
    FmTabItem? tab;
    for (final t in _tabs) {
      if (t.id == id) tab = t;
    }
    if (tab == null) return;
    setState(() => _activeTabId = id);
    _saveTabs();
    if (tab.path.isEmpty) {
      c.openHome();
    } else {
      c.openPath(tab.path);
    }
  }

  void _closeTab(String id) {
    if (_tabs.length <= 1) return;
    final wasActive = id == _activeTabId;
    setState(() {
      _tabs.removeWhere((t) => t.id == id);
      if (wasActive) _activeTabId = _tabs.last.id;
    });
    _saveTabs();
    if (wasActive) _selectTab(_activeTabId!);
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

  Future<void> _openEntry(FsEntry entry) async {
    if (entry.isDir) {
      await c.openPath(entry.path);
      return;
    }
    await c.recordRecent(entry.path);
    if (c.shouldOpenInternally(entry)) {
      try {
        if (await _openInternal(entry)) return;
      } catch (_) {
        _toast('Built-in viewer failed — opening externally', entry.name);
      }
    }
    try {
      await c.openExternal(entry.path);
    } catch (_) {
      _toast('No app can open this file', entry.name);
    }
  }

  /// Same-kind siblings from the current listing (folder playlist).
  List<FsEntry> _playlistFor(FsEntry entry) {
    final list = c.visibleEntries
        .where((e) => !e.isDir && e.kind == entry.kind)
        .toList();
    if (list.any((e) => e.path == entry.path)) return list;
    return [entry, ...list.where((e) => e.path != entry.path)];
  }

  /// Open [entry] in the matching built-in viewer regardless of the
  /// per-type preference. Returns true when a viewer was opened.
  Future<bool> _openInternal(FsEntry entry) async {
    switch (entry.kind) {
      case FsKind.image:
        final list = _playlistFor(entry);
        final index = list.indexWhere((e) => e.path == entry.path);
        await Get.to(() => ImageGalleryViewer(
              images: list,
              initialIndex: index < 0 ? 0 : index,
              onDeleted: (p) async => c.deletePaths([p]),
              onExternal: (p) async => c.openExternal(p),
              onSaved: () async => c.refresh(),
            ));
        return true;
      case FsKind.video:
        final list = _playlistFor(entry);
        final index = list.indexWhere((e) => e.path == entry.path);
        await Get.to(() => VideoPlayerView(
              videos: list,
              initialIndex: index < 0 ? 0 : index,
              onExternal: (p) async => c.openExternal(p),
            ));
        return true;
      case FsKind.audio:
        final list = _playlistFor(entry);
        final index = list.indexWhere((e) => e.path == entry.path);
        final music = MusicPlayerService.ensureRegistered();
        await music.playFiles(list, index < 0 ? 0 : index);
        await Get.to(() => const MusicPlayerView());
        return true;
      case FsKind.document:
        if (entry.extension == 'pdf') {
          await Get.to(() => PdfFileViewer(entry: entry));
          return true;
        }
        if (isTextExtension(entry.extension)) {
          await Get.to(() => TextFileViewer(
                entry: entry,
                onSaved: () async => c.refresh(),
              ));
          return true;
        }
        return false;
      case FsKind.code:
        await Get.to(() => TextFileViewer(
              entry: entry,
              onSaved: () async => c.refresh(),
            ));
        return true;
      default:
        return false;
    }
  }

  Future<void> _showOpenWith(FsEntry entry) async {
    final internal = internalViewerSupported(entry);
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              dense: true,
              title: Text(entry.name,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                  '${kindLabel(entry.kind)} · ${formatBytes(entry.sizeBytes)}'),
            ),
            if (internal)
              ListTile(
                leading: const Icon(Icons.open_in_full_rounded),
                title: Text('Open in ${internalViewerName(entry)}'),
                subtitle: const Text('Built-in viewer'),
                onTap: () async {
                  Navigator.pop(ctx);
                  try {
                    if (!await _openInternal(entry)) {
                      await c.openExternal(entry.path);
                    }
                  } catch (_) {
                    _toast('Built-in viewer failed', entry.name);
                  }
                },
              ),
            ListTile(
              leading: const Icon(Icons.open_in_new_rounded),
              title: const Text('Open in external app'),
              subtitle: const Text('Let the system choose the app'),
              onTap: () async {
                Navigator.pop(ctx);
                try {
                  await c.openExternal(entry.path);
                } catch (_) {
                  _toast('No app can open this file', entry.name);
                }
              },
            ),
            ListTile(
              leading: const Icon(LucideIcons.share2, size: 20),
              title: const Text('Share'),
              onTap: () async {
                Navigator.pop(ctx);
                try {
                  await c.sharePaths([entry.path]);
                } catch (_) {
                  _toast('Path copied to clipboard', entry.path);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _viewerSettingsDialog() async {
    Widget row(String title, String subtitle, RxBool pref,
        Future<void> Function(bool) apply) {
      return Obx(() => SwitchListTile(
            dense: true,
            title: Text(title),
            subtitle: Text(subtitle),
            value: pref.value,
            onChanged: (v) async => apply(v),
          ));
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Built-in viewers'),
        content: SizedBox(
          width: 380,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Tap a file to open it here instead of jumping to another app. '
                  '“Open with…” in a file menu can still override per file.',
                ),
                row(
                    'Images',
                    'Gallery viewer with swipe + zoom',
                    c.openImagesInternally,
                    (v) => c.setOpenInternally(FsKind.image, v)),
                row(
                    'Videos',
                    'Player with playlist, speed, subtitles',
                    c.openVideosInternally,
                    (v) => c.setOpenInternally(FsKind.video, v)),
                row(
                    'Audio',
                    'Music player with queue and lyrics',
                    c.openAudioInternally,
                    (v) => c.setOpenInternally(FsKind.audio, v)),
                row('PDFs', 'Page viewer rendered inside CubicFiles',
                    c.openPdfsInternally, c.setOpenPdfInternally),
                row('Text & code', 'Reader with edit + save',
                    c.openTextInternally, c.setOpenTextInternally),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Done')),
        ],
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────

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

  String _basename(String path) {
    final norm = path.replaceAll('\\', '/');
    if (norm == '/') return '/';
    final parts = norm.split('/')..removeWhere((p) => p.isEmpty);
    return parts.isEmpty ? norm : parts.last;
  }

  Widget _sortMenu() {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.sort_rounded, size: 20),
      onSelected: (value) {
        if (value == 'toggle_dir') {
          c.toggleSortDesc();
          return;
        }
        c.setSortField(
            FsSortField.values.firstWhere((f) => f.name == value));
      },
      itemBuilder: (_) => [
        for (final field in FsSortField.values)
          PopupMenuItem(
            value: field.name,
            child: Row(
              children: [
                if (c.sortField.value == field)
                  const Icon(Icons.check_rounded, size: 16, color: Dt.accent)
                else
                  const SizedBox(width: 16),
                const SizedBox(width: 6),
                Text('Sort by ${field.name}'),
              ],
            ),
          ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'toggle_dir',
          child: Text(c.sortDesc.value ? 'Descending ↓' : 'Ascending ↑'),
        ),
      ],
    );
  }

  // ── Home ──────────────────────────────────────────────────────────

  Widget _home() {
    return FutureBuilder<List<FmRoot>>(
      future: c.roots(),
      builder: (context, snap) {
        final roots = snap.data ?? const <FmRoot>[];
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            if (c.storageLabel.value.isNotEmpty)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Icon(LucideIcons.database,
                          size: 22, color: Dt.accent),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          c.storageLabel.value,
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            // ── CubicLM home (pinned #1) ─────────────────────────
            // One root for everything CubicLM owns. It sits above
            // every device root because nothing else in this list
            // belongs to the app — projects, models, decks, logs,
            // cache and trash all live inside it, feature by
            // feature, so they are always findable in one place.
            if (roots.isNotEmpty && roots.first.isCubicHome)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                color: Dt.accent.withValues(alpha: 0.08),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: Dt.accent.withValues(alpha: 0.35)),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => c.openPath(roots.first.path),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Dt.accent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(LucideIcons.folderGit2,
                                color: Colors.white, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Text('CubicLM',
                                      style: GoogleFonts.plusJakartaSans(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w900)),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Dt.accent,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text('APP HOME · PINNED',
                                        style: GoogleFonts.plusJakartaSans(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w900,
                                            color: Colors.white)),
                                  ),
                                ]),
                                Text(roots.first.path,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.firaCode(fontSize: 10)),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded,
                              color: Dt.accent),
                        ]),
                        const SizedBox(height: 10),
                        Text(
                          'Every file CubicLM creates lives here — '
                          'CubicWeb Builder projects, CubicApp projects, '
                          'Slide Maker decks, downloaded Models, Chat, '
                          'CubicData, Runtime toolchains, Logs, Cache '
                          'and Trash, each in its own feature folder. '
                          'Open it to see or manage anything the app '
                          'stored, in one place.',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              height: 1.45,
                              color: Theme.of(context).hintColor),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                dense: true,
                leading: const Icon(LucideIcons.database, color: Dt.accent),
                title: Text('Storage Analyzer',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700, fontSize: 13)),
                subtitle:
                    const Text('Usage by type · largest files · duplicates'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Get.to(() => StorageAnalyzerView(
                      onOpenEntry: _openEntry,
                      onTrashPaths: (paths) async => c.deletePaths(paths),
                    )),
              ),
            ),
            Obx(() {
              final trash = c.trashService;
              final count = trash.items.length;
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  dense: true,
                  leading: const Icon(LucideIcons.trash2, color: Dt.accent),
                  title: Text('Trash',
                      style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w700, fontSize: 13)),
                  subtitle: Text(count == 0
                      ? 'Recycle bin is empty'
                      : '$count item(s) · ${formatBytes(trash.totalBytes)}'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Get.to(() => const TrashView()),
                ),
              );
            }),
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                dense: true,
                leading:
                    const Icon(LucideIcons.package, color: Color(0xFF10B981)),
                title: Text('APK Files',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700, fontSize: 13)),
                subtitle: const Text(
                    'Install, share or remove packages on this device'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Get.to(() => ApkManagerView(
                      onTrashPaths: (paths) async => c.deletePaths(paths),
                    )),
              ),
            ),
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                dense: true,
                leading:
                    const Icon(LucideIcons.folderLock, color: Color(0xFF8B5CF6)),
                title: Text('Vault',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700, fontSize: 13)),
                subtitle: const Text(
                    'Password-protected encrypted folder for private files'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Get.to(() => const VaultView()),
              ),
            ),
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                dense: true,
                leading:
                    const Icon(LucideIcons.sparkles, color: Color(0xFFEC4899)),
                title: Text('Junk Cleaner',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700, fontSize: 13)),
                subtitle: const Text(
                    'Find cache, junk and leftover files taking space'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Get.to(() => const JunkCleanerView()),
              ),
            ),
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                dense: true,
                leading:
                    const Icon(LucideIcons.wifi, color: Color(0xFF0EA5E9)),
                title: Text('Wi-Fi Transfer',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700, fontSize: 13)),
                subtitle: const Text(
                    'Send and receive files over your local Wi-Fi'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Get.to(() => const WifiTransferView()),
              ),
            ),
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                dense: true,
                leading:
                    const Icon(LucideIcons.layoutGrid, color: Color(0xFF14B8A6)),
                title: Text('Dual Pane',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700, fontSize: 13)),
                subtitle: const Text(
                    'Two folders side by side — drag between panes to move'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Get.to(() => const FmDualPaneView()),
              ),
            ),
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                dense: true,
                leading: const Icon(LucideIcons.folderArchive,
                    color: Color(0xFFF59E0B)),
                title: Text('Saved Files',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700, fontSize: 13)),
                subtitle: const Text(
                    'System Logs · every export & download with its folder path'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Get.to(
                    () => const LogView(initialTab: LogView.savedFilesTab)),
              ),
            ),
            const SizedBox(height: 12),
            _sectionTitle('Categories'),
            Text(
              'Whole-device media scan — tap to browse matching files',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5, color: Theme.of(context).hintColor),
            ),
            const SizedBox(height: 10),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: MediaQuery.of(context).size.width > 600 ? 3 : 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.1,
              children: [
                for (final kind in const [
                  FsKind.image,
                  FsKind.video,
                  FsKind.audio,
                  FsKind.document,
                  FsKind.archive,
                  FsKind.apk,
                ])
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _openCategory(kind),
                    child: Container(
                      decoration: BoxDecoration(
                        color: _colorFor(_sampleForKind(kind)).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _colorFor(_sampleForKind(kind)).withValues(alpha: 0.25),
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: _colorFor(_sampleForKind(kind)).withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(_iconFor(_sampleForKind(kind)),
                                size: 18, color: _colorFor(_sampleForKind(kind))),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  kindLabel(kind),
                                  style: GoogleFonts.plusJakartaSans(
                                      fontWeight: FontWeight.w700, fontSize: 13),
                                ),
                                Text(
                                  c.categoryCounts.containsKey(kind)
                                      ? '${c.categoryCounts[kind]} files'
                                      : 'Browse',
                                  style: GoogleFonts.firaCode(
                                      fontSize: 10,
                                      color: Theme.of(context).hintColor),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _sectionTitle('Storage'),
            if (snap.connectionState != ConnectionState.done)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              for (final root in roots)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.folder_rounded, color: Dt.accent),
                    title: Text(root.label,
                        style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w700, fontSize: 13)),
                    subtitle: Text(root.path,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.firaCode(fontSize: 10)),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => c.openPath(root.path),
                  ),
                ),
            if (c.permissionNeeded.value) ...[
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                color: Colors.orange.withValues(alpha: 0.12),
                child: ListTile(
                  leading:
                      const Icon(Icons.lock_open_rounded, color: Colors.orange),
                  title: const Text('All files access required'),
                  subtitle: const Text(
                      'Android 11+ needs this to browse shared storage.'),
                  trailing: TextButton(
                    onPressed: c.openSystemPermissionSettings,
                    child: const Text('Grant'),
                  ),
                ),
              ),
            ],
            if (c.bookmarks.isNotEmpty) ...[
              const SizedBox(height: 14),
              _sectionTitle('Bookmarks'),
              for (final path in c.bookmarks)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.bookmark_rounded,
                        color: Dt.accent, size: 20),
                    title: Text(_basename(path)),
                    subtitle: Text(path,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => c.toggleBookmark(path),
                    ),
                    onTap: () => c.openPath(path),
                  ),
                ),
            ],
            if (c.recents.isNotEmpty) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: _sectionTitle('Recent files')),
                  TextButton.icon(
                    onPressed: c.clearRecents,
                    icon: const Icon(LucideIcons.trash2, size: 14),
                    label: const Text('Clear'),
                  ),
                ],
              ),
              for (final path in c.recents.take(8))
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    dense: true,
                    leading: FsThumb(
                      entry: FsEntry(
                        name: _basename(path),
                        path: path,
                        isDir: false,
                        sizeBytes: 0,
                        modified: DateTime.now(),
                      ),
                      size: 40,
                    ),
                    title: Text(_basename(path),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(path,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    onTap: () => _openEntry(FsEntry(
                      name: _basename(path),
                      path: path,
                      isDir: false,
                      sizeBytes: 0,
                      modified: DateTime.now(),
                    )),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
        child: Text(text,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12, fontWeight: FontWeight.w800)),
      );

  Future<void> _openCategory(FsKind kind) async {
    // Whole-device scan (isolate) instead of one conventional folder.
    await c.openCategory(kind);
    if (c.error.value != null && c.entries.isEmpty && mounted) {
      // Controller shows the message inline in the browser; keep the
      // category page open so the user sees why it is empty.
    }
  }

  // ── Browser ───────────────────────────────────────────────────────

  Widget _browser() {
    final items = c.visibleEntries;
    return Column(
      children: [
        if (_tabs.length > 1)
          FmTabBarWidget(
            tabs: _tabs,
            activeTabId: _activeTabId ?? '',
            onSelectTab: _selectTab,
            onCloseTab: _closeTab,
            onNewTab: () => _openInNewTab(''),
          ),
        _breadcrumb(),
        if (c.error.value != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Expanded(
                child: Text(c.error.value!,
                    style: const TextStyle(color: Colors.redAccent)),
              ),
              if (c.permissionNeeded.value)
                TextButton(
                  onPressed: c.openSystemPermissionSettings,
                  child: const Text('Grant access'),
                ),
            ]),
          ),
        if (c.loading.value) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: RefreshIndicator(
            color: Dt.accent,
            onRefresh: c.refresh,
            child: items.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: MediaQuery.sizeOf(context).height * 0.45,
                        child: Center(
                          child: Text(
                            c.loading.value ? 'Loading…' : 'Empty folder',
                            style: GoogleFonts.plusJakartaSans(
                                color: Theme.of(context).hintColor),
                          ),
                        ),
                      ),
                    ],
                  )
                : c.viewMode.value == 'grid'
                    ? _grid(items)
                    : _list(items),
          ),
        ),
      ],
    );
  }

  Widget _breadcrumb() {
    if (c.isCategoryMode) {
      final kind = c.categoryMode.value!;
      return SizedBox(
        height: 38,
        child: Row(
          children: [
            TextButton.icon(
              onPressed: c.openHome,
              icon: const Icon(Icons.home_outlined, size: 16),
              label: const Text('All files'),
            ),
            Text('› ${kindLabel(kind)} · ${c.entries.length} file(s)',
                style: GoogleFonts.firaCode(
                    fontSize: 11, color: Theme.of(context).hintColor)),
          ],
        ),
      );
    }
    final path = c.currentPath.value.replaceAll('\\', '/');
    final parts = path.split('/')..removeWhere((p) => p.isEmpty);
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          for (var i = 0; i < parts.length; i++)
            TextButton(
              style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6)),
              onPressed: () {
                final target = path.startsWith('/')
                    ? '/${parts.take(i + 1).join('/')}'
                    : parts.take(i + 1).join('/');
                c.openPath(target);
              },
              child: Text(
                i == 0 && path.startsWith('/storage/emulated/0')
                    ? (i == 2 ? 'Internal' : parts[i])
                    : parts[i],
                style: GoogleFonts.firaCode(
                    fontSize: 11,
                    color: i == parts.length - 1
                        ? Dt.accent
                        : Theme.of(context).hintColor),
              ),
            ),
        ],
      ),
    );
  }

  Widget _list(List<FsEntry> items) {
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, i) {
        final e = items[i];
        final selected = c.selected.contains(e.path);
        return ListTile(
          dense: true,
          selected: selected,
          leading: c.selected.isNotEmpty
              ? Checkbox(
                  value: selected,
                  onChanged: (_) => c.toggleSelect(e.path),
                )
              : FsThumb(entry: e, size: 42),
          title: Text(e.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13, fontWeight: FontWeight.w600)),
          subtitle: Text(
            e.isDir
                ? formatModified(e.modified)
                : '${formatBytes(e.sizeBytes)} · ${formatModified(e.modified)}',
            style: GoogleFonts.firaCode(fontSize: 10),
          ),
          trailing: _entryMenu(e),
          onTap: () {
            if (c.selected.isNotEmpty) {
              c.toggleSelect(e.path);
            } else {
              _openEntry(e);
            }
          },
          onLongPress: () => c.toggleSelect(e.path),
        );
      },
    );
  }

  Widget _grid(List<FsEntry> items) {
    final width = MediaQuery.of(context).size.width;
    final columns = (width / 170).floor().clamp(2, 6);
    return GridView.builder(
      padding: const EdgeInsets.all(10),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.9,
      ),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final e = items[i];
        final selected = c.selected.contains(e.path);
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            if (c.selected.isNotEmpty) {
              c.toggleSelect(e.path);
            } else {
              _openEntry(e);
            }
          },
          onLongPress: () => c.toggleSelect(e.path),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color:
                    selected ? Dt.accent : Colors.grey.withValues(alpha: 0.2),
              ),
              color: selected ? Dt.accent.withValues(alpha: 0.08) : null,
            ),
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: FsThumb(entry: e, expand: true)),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(
                            e.isDir ? 'Folder' : formatBytes(e.sizeBytes),
                            style: GoogleFonts.firaCode(
                                fontSize: 9.5,
                                color: Theme.of(context).hintColor),
                          ),
                        ],
                      ),
                    ),
                    _entryMenu(e),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _entryMenu(FsEntry e) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert_rounded, size: 18),
      onSelected: (action) => _entryAction(action, e),
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'open', child: Text('Open')),
        const PopupMenuItem(value: 'quicklook', child: Text('Quick look')),
        if (e.isDir)
          const PopupMenuItem(
              value: 'newtab', child: Text('Open in new tab')),
        if (!e.isDir)
          PopupMenuItem(
              value: 'openwith',
              child: Text(internalViewerSupported(e)
                  ? 'Open with…'
                  : 'Open with external app…')),
        const PopupMenuItem(value: 'share', child: Text('Share')),
        if (AiFileHelper.supports(e))
          const PopupMenuItem(
              value: 'ai_summarize', child: Text('Summarize with CubicLM')),
        if (AiFileHelper.supports(e))
          const PopupMenuItem(
              value: 'ai_translate', child: Text('Translate to English')),
        if (AiFileHelper.supportsAction(e, FileAiAction.explainCode))
          const PopupMenuItem(
              value: 'ai_explain', child: Text('Explain code with CubicLM')),
        if (e.kind == FsKind.image)
          const PopupMenuItem(
              value: 'ai_ocr', child: Text('Extract text (OCR)')),
        const PopupMenuItem(value: 'rename', child: Text('Rename')),
        const PopupMenuItem(value: 'copypath', child: Text('Copy path')),
        const PopupMenuItem(value: 'properties', child: Text('Properties')),
        if (!e.isDir && isExtractable(e.extension))
          const PopupMenuItem(value: 'extract', child: Text('Extract here')),
        if (!e.isDir && (e.extension == 'rar' || e.extension == '7z'))
          const PopupMenuItem(
              value: 'extract_anyway',
              child: Text('Extract (needs external app)')),
        const PopupMenuItem(value: 'bookmark', child: Text('Toggle bookmark')),
        const PopupMenuItem(
            value: 'delete',
            child: Text('Move to Trash',
                style: TextStyle(color: Colors.redAccent))),
      ],
    );
  }

  Future<void> _entryAction(String action, FsEntry e) async {
    switch (action) {
      case 'open':
        await _openEntry(e);
        break;
      case 'quicklook':
        await QuickLookSheet.show(context, e);
        break;
      case 'newtab':
        _openInNewTab(e.path);
        break;
      case 'openwith':
        await _showOpenWith(e);
        break;
      case 'share':
        try {
          await c.sharePaths([e.path]);
        } catch (_) {
          _toast('Path copied to clipboard', e.path);
        }
        break;
      case 'ai_summarize':
      case 'ai_translate':
      case 'ai_explain':
        final aiAction = switch (action) {
          'ai_translate' => FileAiAction.translate,
          'ai_explain' => FileAiAction.explainCode,
          _ => FileAiAction.summarize,
        };
        await Get.to(() => AiFileResultView(entry: e, action: aiAction));
        break;
      case 'ai_ocr':
        await Get.to(() => AiFileResultView(entry: e, imageOcr: true));
        break;
      case 'rename':
        await _renameDialog(e);
        break;
      case 'copypath':
        await Clipboard.setData(ClipboardData(text: e.path));
        _toast('Path copied', e.path);
        break;
      case 'properties':
        await _propertiesDialog(e);
        break;
      case 'extract':
        final err = await c.extractZip(e);
        _toast(err == null ? 'Extracted' : 'Extract failed', err ?? e.name);
        break;
      case 'extract_anyway':
        try {
          await c.openExternal(e.path);
        } catch (_) {
          _toast('No app can open this archive', e.name);
        }
        break;
      case 'bookmark':
        await c.toggleBookmark(e.path);
        break;
      case 'delete':
        await _deleteDialog([e.path]);
        break;
    }
  }

  // ── Bottom bar ────────────────────────────────────────────────────

  Widget _bottomBar(bool selecting) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          border: Border(
              top: BorderSide(color: Colors.grey.withValues(alpha: 0.2))),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: selecting
                ? [
                    Text('${c.selected.length} selected',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 12, fontWeight: FontWeight.w700)),
                    _barButton('Copy', Icons.copy_rounded,
                        () => c.setClipboard(false)),
                    _barButton('Move', Icons.drive_file_move_rounded,
                        () => c.setClipboard(true)),
                    _barButton('Share', LucideIcons.share2, () async {
                      try {
                        await c.sharePaths(c.selected.toList());
                      } catch (_) {
                        _toast('Paths copied to clipboard');
                      }
                    }),
                    _barButton('Zip', LucideIcons.folderArchive, _zipDialog),
                    _barButton('Rename', LucideIcons.pencil, () {
                      BatchRenameDialog.show(
                        context,
                        paths: c.selected.toList(),
                        onRenamed: () => c.refresh(),
                      );
                    }),
                    _barButton('Trash', LucideIcons.trash2,
                        () => _deleteDialog(c.selected.toList())),
                    _barButton('Select all', Icons.select_all_rounded,
                        c.selectAllVisible),
                    _barButton('Clear', Icons.close_rounded, c.selected.clear),
                  ]
                : [
                    _barButton(
                        'New folder',
                        Icons.create_new_folder_rounded,
                        () => _nameDialog('New folder', 'Folder name',
                            (name) => c.createFolder(name))),
                    _barButton(
                        'New file',
                        LucideIcons.filePlus2,
                        () => _nameDialog('New file', 'notes.txt',
                            (name) => c.createFile(name, ''))),
                    if (c.clipboard.isNotEmpty)
                      _barButton(
                          'Paste (${c.clipboard.length})', Icons.paste_rounded,
                          () async {
                        final err = await c.pasteClipboard();
                        if (err != null) _toast('Paste', err);
                      }),
                    _barButton('Select all', Icons.select_all_rounded,
                        c.selectAllVisible),
                    _barButton('Up', Icons.arrow_upward_rounded, c.goUp),
                  ],
          ),
        ),
      ),
    );
  }

  Widget _barButton(String label, IconData icon, VoidCallback onTap) {
    return TextButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 17),
      label: Text(label, style: const TextStyle(fontSize: 12)),
    );
  }

  // ── Dialogs ───────────────────────────────────────────────────────

  Future<void> _nameDialog(
    String title,
    String hint,
    Future<String?> Function(String name) action,
  ) async {
    final ctrl = TextEditingController(text: hint.contains('.') ? hint : '');
    final err = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final result = await action(ctrl.text);
              if (ctx.mounted) Navigator.pop(ctx, result);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (err != null) _toast(title, err);
  }

  Future<void> _renameDialog(FsEntry e) async {
    final ctrl = TextEditingController(text: e.name);
    final err = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename'),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final result = await c.renameEntry(e, ctrl.text);
              if (ctx.mounted) Navigator.pop(ctx, result);
            },
            child: const Text('Rename'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (err != null) _toast('Rename failed', err);
  }

  Future<void> _deleteDialog(List<String> paths) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(paths.length == 1
            ? 'Move to Trash?'
            : 'Move ${paths.length} items to Trash?'),
        content: const Text(
            'Items move to the CubicFiles trash and can be restored. '
            'Empty the trash to permanently erase them.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Move to Trash'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final deleted = await c.deletePaths(paths);
    _toast('Moved to Trash', '$deleted item(s) — restore anytime from Trash');
  }

  Future<void> _zipDialog() async {
    await _nameDialog(
      'Compress to ZIP',
      'archive.zip',
      (name) => c.zipSelection(name.endsWith('.zip') ? name : '$name.zip'),
    );
  }

  String _fmtTime(DateTime t) => t.toString().substring(0, 19);

  Future<String> _imageDimensions(FsEntry e) async {
    if (e.sizeBytes > 50 * 1024 * 1024) return 'too large to probe';
    final bytes = await File(e.path).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final label = '${image.width} × ${image.height}';
      image.dispose();
      return label;
    } finally {
      codec.dispose();
    }
  }

  Widget _propFutureRow(String label, Future<String> future) {
    return FutureBuilder<String>(
      future: future,
      builder: (ctx, snap) => _propRow(
        label,
        snap.hasData
            ? snap.data!
            : snap.hasError
                ? 'unavailable'
                : 'computing…',
      ),
    );
  }

  Future<void> _propertiesDialog(FsEntry e) async {
    final stats = await c.statsFor(e);
    if (!mounted) return;
    final isImage = !e.isDir && e.kind == FsKind.image;
    final hashFuture = !e.isDir ? c.hashEntry(e) : null;
    final shaFuture = !e.isDir ? c.hashEntry(e, sha256: true) : null;
    final dimsFuture = isImage ? _imageDimensions(e) : null;
    final probeFuture =
        (!e.isDir && e.isMedia) ? MediaProbeService.instance.probe(e) : null;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        content: SizedBox(
          width: 380,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _propRow('Type', e.isDir ? 'Folder' : kindLabel(e.kind)),
                if (!e.isDir) _propRow('MIME', mimeForExtension(e.extension)),
                _propRow('Path', e.path),
                _propRow('Size', formatBytes(stats['bytes'] ?? 0)),
                if (e.isDir) ...[
                  _propRow('Files', '${stats['files']}'),
                  _propRow('Subfolders', '${stats['dirs']}'),
                ],
                if (e.created != null)
                  _propRow('Created', _fmtTime(e.created!)),
                _propRow('Modified', _fmtTime(e.modified)),
                if (e.accessed != null)
                  _propRow('Accessed', _fmtTime(e.accessed!)),
                if (dimsFuture != null)
                  _propFutureRow('Dimensions', dimsFuture),
                if (probeFuture != null) ...[
                  _propFutureRow(
                      'Duration',
                      probeFuture.then((p) => p == null
                          ? 'unavailable'
                          : formatDuration(p.duration))),
                  _propFutureRow(
                      'Resolution',
                      probeFuture.then((p) => (p != null && p.hasVideo)
                          ? '${p.width} × ${p.height}'
                          : '—')),
                  _propFutureRow('Audio', probeFuture.then((p) {
                    if (p == null) return 'unavailable';
                    final parts = <String>[
                      if (p.audioBitrateKbps != null)
                        '${p.audioBitrateKbps!.toStringAsFixed(0)} kbps',
                      if (p.audioSampleRate != null)
                        '${(p.audioSampleRate! / 1000).toStringAsFixed(1)} kHz',
                      if (p.audioChannels != null) '${p.audioChannels} ch',
                    ];
                    return parts.isEmpty ? '—' : parts.join(' · ');
                  })),
                ],
                if (hashFuture != null) _propFutureRow('MD5', hashFuture),
                if (shaFuture != null) _propFutureRow('SHA-256', shaFuture),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  Widget _propRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 82,
            child: Text(label,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).hintColor)),
          ),
          Expanded(
            child: SelectableText(value,
                style: GoogleFonts.firaCode(fontSize: 11)),
          ),
        ],
      ),
    );
  }
}
