/// CubicFiles — trash (recycle bin) screen: restore, erase forever,
/// empty-all, with sizes and original locations.
library;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/file_manager_controller.dart';
import '../../services/file_manager/fs_entry.dart';
import '../../services/file_manager/trash_service.dart';
import '../../utils/app_snackbar.dart';
import 'fm_operation_bar.dart';
import 'fm_thumb.dart';
import '../../theme/design_tokens.dart';

class TrashView extends StatefulWidget {
  const TrashView({super.key});

  @override
  State<TrashView> createState() => _TrashViewState();
}

class _TrashViewState extends State<TrashView> {
  late final FileManagerController _fm = Get.find<FileManagerController>();
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _fm.trashService.reload();
  }

  TrashService get _trash => _fm.trashService;

  Future<void> _withBusy(String id, Future<void> Function() action) async {
    setState(() => _busy.add(id));
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _restore(TrashItem item) async {
    await _withBusy(item.id, () async {
      final err = await _trash.restore(
        item,
        isCancelled: () => _fm.operationCancelled,
        onBytes: (copied) => _fm.reportOperationBytes(copied),
      );
      if (!mounted) return;
      if (err == null) {
        AppSnackbar.showTop('Restored', item.name, logHistory: false);
        await _fm.refresh();
      } else {
        AppSnackbar.showTop('Restore failed', err, logHistory: false);
      }
    });
  }

  Future<void> _deleteForever(TrashItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete forever?'),
        content: Text('${item.name} will be permanently erased.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete forever'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _withBusy(item.id, () => _trash.deleteForever(item));
  }

  Future<void> _emptyAll() async {
    final count = _trash.items.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Empty trash?'),
        content: Text('All $count item(s) will be permanently erased.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Empty trash'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _trash.emptyAll();
    if (mounted) {
      AppSnackbar.showTop('Trash emptied', '', logHistory: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final items = _trash.items.toList();
      return Scaffold(
        appBar: AppBar(
          title: const Text('Trash'),
          actions: [
            if (items.isNotEmpty)
              IconButton(
                tooltip: 'Empty trash',
                icon: const Icon(LucideIcons.trash2, size: 20),
                onPressed: _emptyAll,
              ),
          ],
        ),
        body: items.isEmpty
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.trash2,
                        size: 52, color: Theme.of(context).hintColor),
                    const SizedBox(height: 12),
                    Text('Trash is empty',
                        style: appFont(
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('Deleted files can be restored from here.',
                        style: TextStyle(color: Theme.of(context).hintColor)),
                  ],
                ),
              )
            : Column(
                children: [
                  ListTile(
                    dense: true,
                    title: Text(
                        '${items.length} item(s) · ${formatBytes(_trash.totalBytes)}'),
                    subtitle: const Text(
                        'Items keep their original location for restore.'),
                  ),
                  FmOperationBar(controller: _fm),
                  Expanded(
                    child: ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (context, i) {
                        final item = items[i];
                        final busy = _busy.contains(item.id);
                        return ListTile(
                          leading: FsThumb(entry: item.toEntry()),
                          title: Text(item.name,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                            '${item.originalPath}\n${formatBytes(item.sizeBytes)} · deleted ${formatModified(item.deletedAt)}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.firaCode(fontSize: 10),
                          ),
                          isThreeLine: true,
                          trailing: busy
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2))
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'Restore',
                                      icon: const Icon(Icons.restore_rounded,
                                          size: 20),
                                      onPressed: () => _restore(item),
                                    ),
                                    IconButton(
                                      tooltip: 'Delete forever',
                                      icon: const Icon(LucideIcons.trash2,
                                          size: 19, color: Colors.redAccent),
                                      onPressed: () => _deleteForever(item),
                                    ),
                                  ],
                                ),
                        );
                      },
                    ),
                  ),
                ],
              ),
      );
    });
  }
}
