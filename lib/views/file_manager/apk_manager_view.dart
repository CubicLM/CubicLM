/// CubicFiles — APK files manager.
///
/// Scans the whole device storage for installer packages (APK/AAB/XAPK),
/// newest first by default, with size sorting, total-size summary, and
/// install / share / move-to-trash actions. Installing goes through the
/// system installer (external), as Android requires.
library;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import '../../controllers/file_manager_controller.dart';
import '../../services/file_manager/file_ops.dart';
import '../../services/file_manager/fs_entry.dart';
import '../../utils/app_snackbar.dart';
import 'fm_thumb.dart';

class ApkManagerView extends StatefulWidget {
  final Future<void> Function(List<String> paths)? onTrashPaths;

  const ApkManagerView({super.key, this.onTrashPaths});

  @override
  State<ApkManagerView> createState() => _ApkManagerViewState();
}

class _ApkManagerViewState extends State<ApkManagerView> {
  late final FileManagerController _fm = Get.find<FileManagerController>();
  List<FsEntry> _apks = const [];
  bool _loading = true;
  String? _error;
  bool _sortBySize = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final roots = await _fm.scanRoots();
      final found = roots.isEmpty
          ? <FsEntry>[]
          : await scanForExtensions(roots, apkExtensions);
      if (!mounted) return;
      setState(() {
        _apks = found;
        _loading = false;
      });
      _applySort();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  void _applySort() {
    setState(() {
      if (_sortBySize) {
        _apks = List.of(_apks)
          ..sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
      } else {
        _apks = List.of(_apks)
          ..sort((a, b) => b.modified.compareTo(a.modified));
      }
    });
  }

  void _toggleSort() {
    _sortBySize = !_sortBySize;
    _applySort();
  }

  int get _totalBytes => _apks.fold(0, (sum, e) => sum + e.sizeBytes);

  Future<void> _install(FsEntry entry) async {
    try {
      await _fm.openExternal(entry.path);
    } catch (_) {
      if (mounted) {
        AppSnackbar.showTop(
            'Install blocked', 'Allow installs from CubicFiles, then retry.',
            logHistory: false);
      }
    }
  }

  Future<void> _share(FsEntry entry) async {
    try {
      await Share.shareXFiles([XFile(entry.path)]);
    } catch (_) {
      if (mounted) {
        AppSnackbar.showTop('Share failed', entry.name, logHistory: false);
      }
    }
  }

  Future<void> _trash(FsEntry entry) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Move to Trash?'),
        content: Text('${entry.name} will move to the CubicFiles trash.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Move to Trash')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (widget.onTrashPaths != null) {
      await widget.onTrashPaths!([entry.path]);
    } else {
      await _fm.deletePaths([entry.path]);
    }
    if (!mounted) return;
    setState(() => _apks = _apks.where((e) => e.path != entry.path).toList());
    AppSnackbar.showTop('Moved to Trash', entry.name, logHistory: false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('APK Files'),
        actions: [
          IconButton(
            tooltip: _sortBySize ? 'Sort by date' : 'Sort by size',
            icon: Icon(_sortBySize
                ? Icons.calendar_month_rounded
                : Icons.storage_rounded),
            onPressed: _loading ? null : _toggleSort,
          ),
          IconButton(
            tooltip: 'Rescan',
            icon: const Icon(LucideIcons.refreshCw, size: 19),
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text('Scanning for APK files…',
                style: GoogleFonts.plusJakartaSans(
                    color: Theme.of(context).hintColor)),
          ],
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded,
                  size: 48, color: Colors.grey),
              const SizedBox(height: 12),
              Text('Scan failed\n$_error', textAlign: TextAlign.center),
              const SizedBox(height: 14),
              FilledButton(onPressed: _load, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }
    if (_apks.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.package,
                size: 52, color: Theme.of(context).hintColor),
            const SizedBox(height: 12),
            Text('No APK files found',
                style:
                    GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('Packages you download will appear here.',
                style: TextStyle(color: Theme.of(context).hintColor)),
          ],
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: ListTile(
            dense: true,
            leading: const Icon(LucideIcons.package, color: Color(0xFF10B981)),
            title: Text('${_apks.length} package(s)',
                style:
                    GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
            subtitle: Text(
                '${formatBytes(_totalBytes)} total · sorted by ${_sortBySize ? 'size' : 'date'}'),
          ),
        ),
        const SizedBox(height: 8),
        for (final entry in _apks)
          Card(
            child: ListTile(
              leading: FsThumb(entry: entry),
              title: Text(entry.name,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                '${entry.path}\n${formatBytes(entry.sizeBytes)} · ${formatModified(entry.modified)}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.firaCode(fontSize: 10),
              ),
              isThreeLine: true,
              trailing: PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded, size: 18),
                onSelected: (action) {
                  if (action == 'install') {
                    _install(entry);
                  } else if (action == 'share') {
                    _share(entry);
                  } else if (action == 'trash') {
                    _trash(entry);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                      value: 'install', child: Text('Install / Open')),
                  PopupMenuItem(value: 'share', child: Text('Share')),
                  PopupMenuItem(
                      value: 'trash',
                      child: Text('Move to Trash',
                          style: TextStyle(color: Colors.redAccent))),
                ],
              ),
              onTap: () => _install(entry),
            ),
          ),
      ],
    );
  }
}
