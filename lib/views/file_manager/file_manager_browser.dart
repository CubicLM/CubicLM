/// CubicFiles — embeddable file browser pane used by the dual-pane layout.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/file_manager_controller.dart';
import '../../services/file_manager/fs_entry.dart';
import 'fm_thumb.dart';
import 'quick_look_sheet.dart';
import '../../theme/design_tokens.dart';

class FileManagerBrowserPane extends StatefulWidget {
  final FileManagerController controller;
  final VoidCallback? onFocusPane;
  final Future<void> Function(String sourcePath)? onDropFile;

  const FileManagerBrowserPane({
    super.key,
    required this.controller,
    this.onFocusPane,
    this.onDropFile,
  });

  @override
  State<FileManagerBrowserPane> createState() => _FileManagerBrowserPaneState();
}

class _FileManagerBrowserPaneState extends State<FileManagerBrowserPane> {
  FileManagerController get c => widget.controller;
  String? _dragHoverPath;

  Future<void> _moveTo(String source, String destinationFolder) async {
    if (widget.onDropFile != null) {
      await widget.onDropFile!(source);
      return;
    }
    if (c.currentPath.value.isEmpty) return;
    c.clipboard
      ..clear()
      ..add(source);
    c.clipboardMove.value = true;
    await c.pasteClipboard();
  }

  Widget _tile(FsEntry entry) {
    final isDropTarget = _dragHoverPath == entry.path;
    final child = Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: isDropTarget ? Colors.blue.withValues(alpha: 0.16) : null,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(children: [
        FsThumb(entry: entry, size: 40),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(entry.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: appFont(
                        fontSize: 12, fontWeight: FontWeight.w600)),
                Text(entry.isDir ? 'Folder' : formatBytes(entry.sizeBytes),
                    style: GoogleFonts.firaCode(fontSize: 10)),
              ]),
        ),
      ]),
    );
    return DragTarget<String>(
      onWillAcceptWithDetails: (details) => entry.isDir,
      onMove: (_) => setState(() => _dragHoverPath = entry.path),
      onLeave: (_) => setState(() => _dragHoverPath = null),
      onAcceptWithDetails: (details) async {
        setState(() => _dragHoverPath = null);
        if (details.data == entry.path) return;
        final target = '${entry.path}/${fmBasename(details.data)}';
        final type = await FileSystemEntity.type(details.data);
        if (type == FileSystemEntityType.file) {
          await File(details.data).rename(target);
        } else if (type == FileSystemEntityType.directory) {
          await Directory(details.data).rename(target);
        }
        await c.refresh();
      },
      builder: (_, __, ___) => Draggable<String>(
        data: entry.path,
        feedback: Material(
          color: Colors.transparent,
          child: Chip(label: Text(entry.name)),
        ),
        child: InkWell(
          onTap: () {
            widget.onFocusPane?.call();
            if (entry.isDir) c.openPath(entry.path);
          },
          onLongPress: () => QuickLookSheet.show(context, entry),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final entries = c.visibleEntries;
      return Column(children: [
        Material(
          child: Row(children: [
            IconButton(
                onPressed: c.openHome, icon: const Icon(LucideIcons.home)),
            IconButton(
                onPressed: c.goUp,
                icon: const Icon(Icons.arrow_upward_rounded)),
            Expanded(
              child: Text(
                c.currentPath.value.isEmpty ? 'Storage Home' : c.currentPath.value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.firaCode(fontSize: 10),
              ),
            ),
            IconButton(
                onPressed: c.refresh, icon: const Icon(LucideIcons.refreshCw)),
          ]),
        ),
        if (c.loading.value) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: DragTarget<String>(
            onAcceptWithDetails: (details) => _moveTo(details.data, ''),
            builder: (_, __, ___) {
              if (c.currentPath.value.isEmpty) {
                return FutureBuilder<List<FmRoot>>(
                  future: c.roots(),
                  builder: (_, snapshot) => ListView(
                    children: [
                      for (final root in snapshot.data ?? const <FmRoot>[])
                        ListTile(
                          leading: const Icon(Icons.folder_rounded),
                          title: Text(root.label),
                          subtitle: Text(root.path,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          onTap: () {
                            widget.onFocusPane?.call();
                            c.openPath(root.path);
                          },
                        ),
                    ],
                  ),
                );
              }
              return ListView.builder(
                itemCount: entries.length,
                itemBuilder: (_, i) => _tile(entries[i]),
              );
            },
          ),
        ),
      ]);
    });
  }
}
