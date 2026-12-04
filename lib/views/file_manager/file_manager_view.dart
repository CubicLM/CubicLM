/// CubicFiles — full on-device file manager.
///
/// Modern Android-file-manager feature set: storage home with categories,
/// bookmarks and recents; breadcrumb browsing; list/grid; sorting; hidden
/// files; recursive search; multi-select copy/move/share/zip/delete; new
/// folder/file; rename; properties; zip extraction; open-with-system.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/file_manager_controller.dart';
import '../../services/file_manager/fs_entry.dart';
import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

class FileManagerView extends StatefulWidget {
  const FileManagerView({super.key});

  @override
  State<FileManagerView> createState() => _FileManagerViewState();
}

class _FileManagerViewState extends State<FileManagerView> {
  late final FileManagerController c = Get.isRegistered<FileManagerController>()
      ? Get.find<FileManagerController>()
      : Get.put(FileManagerController());
  final _searchCtrl = TextEditingController();
  bool _searchOpen = false;

  @override
  void dispose() {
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
    try {
      await c.openEntry(entry);
    } catch (_) {
      _toast('No app can open this file', entry.name);
    }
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
                tooltip: c.showHidden.value ? 'Hide hidden files' : 'Show hidden files',
                icon: Icon(
                  c.showHidden.value
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  size: 20,
                ),
                onPressed: () => c.showHidden.value = !c.showHidden.value,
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
                              if (c.recursiveSearch.value) {
                                c.runRecursiveSearch(v);
                              } else {
                                c.searchQuery.value = v;
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilterChip(
                          label: const Text('All subfolders'),
                          selected: c.recursiveSearch.value,
                          onSelected: (v) {
                            c.recursiveSearch.value = v;
                            if (v) {
                              c.runRecursiveSearch(_searchCtrl.text);
                            } else {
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
        bottomNavigationBar: atHome ? null : _bottomBar(selecting),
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
          c.sortDesc.value = !c.sortDesc.value;
          return;
        }
        c.sortField.value =
            FsSortField.values.firstWhere((f) => f.name == value);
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
            const SizedBox(height: 8),
            _sectionTitle('Categories'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final kind in const [
                  FsKind.image,
                  FsKind.video,
                  FsKind.audio,
                  FsKind.document,
                  FsKind.archive,
                  FsKind.apk,
                ])
                  ActionChip(
                    avatar: Icon(
                      _iconFor(_sampleForKind(kind)),
                      size: 14,
                      color: _colorFor(_sampleForKind(kind)),
                    ),
                    label: Text(kindLabel(kind)),
                    onPressed: () => _openCategory(kind),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            _sectionTitle('Storage'),
            if (snap.connectionState != ConnectionState.done)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              for (final root in roots)
                Card(
                  child: ListTile(
                    dense: true,
                    leading:
                        const Icon(Icons.folder_rounded, color: Dt.accent),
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
              const SizedBox(height: 8),
              Card(
                color: Colors.orange.withValues(alpha: 0.12),
                child: ListTile(
                  leading: const Icon(Icons.lock_open_rounded,
                      color: Colors.orange),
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
              _sectionTitle('Recent files'),
              for (final path in c.recents.take(8))
                Card(
                  child: ListTile(
                    dense: true,
                    leading: const Icon(LucideIcons.history, size: 18),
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
    // Categories open their conventional folder with a type filter on.
    String? path;
    if (Platform.isAndroid) {
      path = switch (kind) {
        FsKind.image => '/storage/emulated/0/Pictures',
        FsKind.video => '/storage/emulated/0/Movies',
        FsKind.audio => '/storage/emulated/0/Music',
        FsKind.document => '/storage/emulated/0/Documents',
        _ => '/storage/emulated/0/Download',
      };
    } else {
      final home =
          Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
      if (home != null) {
        path = switch (kind) {
          FsKind.image => '$home/Pictures',
          FsKind.video => '$home/Videos',
          FsKind.audio => '$home/Music',
          _ => '$home/Downloads',
        };
      }
    }
    c.kindFilter.value = kind;
    if (path != null && Directory(path).existsSync()) {
      await c.openPath(path);
    } else {
      final roots = await c.roots();
      if (roots.isNotEmpty) await c.openPath(roots.first.path);
    }
  }

  // ── Browser ───────────────────────────────────────────────────────

  Widget _browser() {
    final items = c.visibleEntries;
    return Column(
      children: [
        _breadcrumb(),
        if (c.error.value != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(c.error.value!,
                style: const TextStyle(color: Colors.redAccent)),
          ),
        if (c.loading.value) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Text(
                    c.loading.value ? 'Loading…' : 'Empty folder',
                    style: GoogleFonts.plusJakartaSans(
                        color: Theme.of(context).hintColor),
                  ),
                )
              : c.viewMode.value == 'grid'
                  ? _grid(items)
                  : _list(items),
        ),
      ],
    );
  }

  Widget _breadcrumb() {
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
              : CircleAvatar(
                  radius: 16,
                  backgroundColor: _colorFor(e).withValues(alpha: 0.12),
                  child: Icon(_iconFor(e), size: 17, color: _colorFor(e)),
                ),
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
                color: selected ? Dt.accent : Colors.grey.withValues(alpha: 0.2),
              ),
              color: selected ? Dt.accent.withValues(alpha: 0.08) : null,
            ),
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(_iconFor(e), size: 30, color: _colorFor(e)),
                    const Spacer(),
                    _entryMenu(e),
                  ],
                ),
                const Spacer(),
                Text(e.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  e.isDir ? 'Folder' : formatBytes(e.sizeBytes),
                  style: GoogleFonts.firaCode(
                      fontSize: 9.5, color: Theme.of(context).hintColor),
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
        const PopupMenuItem(value: 'share', child: Text('Share')),
        const PopupMenuItem(value: 'rename', child: Text('Rename')),
        const PopupMenuItem(value: 'copypath', child: Text('Copy path')),
        const PopupMenuItem(value: 'properties', child: Text('Properties')),
        if (!e.isDir && e.extension == 'zip')
          const PopupMenuItem(value: 'extract', child: Text('Extract here')),
        const PopupMenuItem(value: 'bookmark', child: Text('Toggle bookmark')),
        const PopupMenuItem(
            value: 'delete',
            child: Text('Delete', style: TextStyle(color: Colors.redAccent))),
      ],
    );
  }

  Future<void> _entryAction(String action, FsEntry e) async {
    switch (action) {
      case 'open':
        await _openEntry(e);
        break;
      case 'share':
        try {
          await c.sharePaths([e.path]);
        } catch (_) {
          _toast('Path copied to clipboard', e.path);
        }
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
          border: Border(top: BorderSide(color: Colors.grey.withValues(alpha: 0.2))),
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
                    _barButton('Delete', LucideIcons.trash2,
                        () => _deleteDialog(c.selected.toList())),
                    _barButton('Select all', Icons.select_all_rounded,
                        c.selectAllVisible),
                    _barButton('Clear', Icons.close_rounded, c.selected.clear),
                  ]
                : [
                    _barButton('New folder', Icons.create_new_folder_rounded,
                        () => _nameDialog('New folder', 'Folder name',
                            (name) => c.createFolder(name))),
                    _barButton('New file', LucideIcons.filePlus2,
                        () => _nameDialog('New file', 'notes.txt',
                            (name) => c.createFile(name, ''))),
                    if (c.clipboard.isNotEmpty)
                      _barButton(
                          'Paste (${c.clipboard.length})',
                          Icons.paste_rounded,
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
            ? 'Delete this item?'
            : 'Delete ${paths.length} items?'),
        content: const Text('This permanently removes them from the device.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final deleted = await c.deletePaths(paths);
    _toast('Deleted', '$deleted item(s)');
  }

  Future<void> _zipDialog() async {
    await _nameDialog(
      'Compress to ZIP',
      'archive.zip',
      (name) => c.zipSelection(name.endsWith('.zip') ? name : '$name.zip'),
    );
  }

  Future<void> _propertiesDialog(FsEntry e) async {
    final stats = await c.statsFor(e);
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(e.name,
            maxLines: 1, overflow: TextOverflow.ellipsis),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _propRow('Type', e.isDir ? 'Folder' : kindLabel(e.kind)),
            _propRow('Path', e.path),
            _propRow('Size', formatBytes(stats['bytes'] ?? 0)),
            if (e.isDir) ...[
              _propRow('Files', '${stats['files']}'),
              _propRow('Subfolders', '${stats['dirs']}'),
            ],
            _propRow('Modified', e.modified.toString().substring(0, 19)),
          ],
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
