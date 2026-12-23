import 'dart:io' show File;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/documents/doc_models.dart';
import '../../utils/app_snackbar.dart';
import '../../utils/export_file.dart';
import 'doc_catalog.dart';
import 'doc_tool_runner.dart';
import 'documents_home_view.dart';

part 'doc_tool_actions.dart';
part 'doc_tool_widgets.dart';

const int maxDocFileBytes = 200 * 1024 * 1024;

class DocToolScreen extends StatefulWidget {
  final DocToolSpec tool;
  const DocToolScreen({super.key, required this.tool});

  @override
  State<DocToolScreen> createState() => _DocToolScreenState();
}

class _DocToolScreenState extends State<DocToolScreen> {
  final _files = <DocFile>[];
  final _opt = DocOptions();
  bool _running = false;
  bool _dragging = false;
  String _stage = '';
  String _error = '';
  (int done, int total)? _progress;
  List<DocOutput> _outputs = [];

  void _applyState(void Function() fn) => setState(fn);

  @override
  Widget build(BuildContext context) => DocShell(
        title: widget.tool.title,
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Row(
              children: [
                Icon(widget.tool.icon, size: 16, color: DocInk.of(context).cyan),
                const SizedBox(width: 8),
                Expanded(
                  child: DocHint(widget.tool.description),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _sectionLabel('01  INPUT'),
                if (_files.isNotEmpty && !_running)
                  TextButton.icon(
                    onPressed: () => setState(() {
                      _files.clear();
                      _outputs = [];
                      _error = '';
                    }),
                    icon: Icon(LucideIcons.trash2, size: 13, color: DocInk.of(context).muted),
                    label: Text('Clear all', style: GoogleFonts.firaCode(fontSize: 10.5, color: DocInk.of(context).muted)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            DropTarget(
              onDragDone: (d) => _addDropped(d.files),
              onDragEntered: (_) => setState(() => _dragging = true),
              onDragExited: (_) => setState(() => _dragging = false),
              child: GestureDetector(
                onTap: _running ? null : _pick,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: _dragging
                        ? DocInk.of(context).green.withValues(alpha: 0.08)
                        : DocInk.of(context).panel,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _dragging ? DocInk.of(context).green : DocInk.of(context).border,
                      width: _dragging ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      Icon(LucideIcons.folderOpen,
                          size: 26, color: DocInk.of(context).cyan),
                      const SizedBox(height: 8),
                      Text(
                        widget.tool.multiple
                            ? 'Tap to add files or drop them here'
                            : 'Tap to choose a file or drop it here',
                        style: GoogleFonts.firaCode(
                            fontSize: 12, color: DocInk.of(context).text),
                      ),
                      const SizedBox(height: 4),
                      DocHint(widget.tool.fileHint),
                    ],
                  ),
                ),
              ),
            ),
            if (_files.isNotEmpty) ...[
              const SizedBox(height: 10),
              if (_files.length > 1 && widget.tool.multiple)
                const Padding(
                  padding: EdgeInsets.only(bottom: 6),
                  child: DocHint('Drag items to reorder before processing:'),
                ),
              if (_files.length > 1 && widget.tool.multiple)
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _files.length,
                  onReorderItem: (oldIndex, newIndex) {
                    setState(() {
                      final item = _files.removeAt(oldIndex);
                      _files.insert(newIndex, item);
                    });
                  },
                  itemBuilder: (context, index) {
                    final f = _files[index];
                    return Container(
                      key: ValueKey(f),
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: DocInk.of(context).raised,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: DocInk.of(context).border),
                      ),
                      child: Row(
                        children: [
                          Icon(LucideIcons.gripVertical, size: 14, color: DocInk.of(context).muted),
                          const SizedBox(width: 8),
                          Icon(
                            f.ext == 'pdf'
                                ? LucideIcons.fileText
                                : imageTypes.contains(f.ext)
                                    ? LucideIcons.image
                                    : LucideIcons.file,
                            size: 15,
                            color: DocInk.of(context).green,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              f.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.firaCode(
                                  fontSize: 11.5, color: DocInk.of(context).text),
                            ),
                          ),
                          Text(formatBytes(f.size),
                              style: GoogleFonts.firaCode(
                                  fontSize: 10, color: DocInk.of(context).muted)),
                          if (!_running)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(LucideIcons.x,
                                  size: 14, color: DocInk.of(context).muted),
                              onPressed: () => setState(() => _files.remove(f)),
                            ),
                        ],
                      ),
                    );
                  },
                )
              else
                for (final f in _files)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: DocInk.of(context).raised,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: DocInk.of(context).border),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            f.ext == 'pdf'
                                ? LucideIcons.fileText
                                : imageTypes.contains(f.ext)
                                    ? LucideIcons.image
                                    : LucideIcons.file,
                            size: 15,
                            color: DocInk.of(context).green,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              f.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.firaCode(
                                  fontSize: 11.5, color: DocInk.of(context).text),
                            ),
                          ),
                          Text(formatBytes(f.size),
                              style: GoogleFonts.firaCode(
                                  fontSize: 10, color: DocInk.of(context).muted)),
                          if (!_running)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(LucideIcons.x,
                                  size: 14, color: DocInk.of(context).muted),
                              onPressed: () => setState(() => _files.remove(f)),
                            ),
                        ],
                      ),
                    ),
                  ),
            ],
            const SizedBox(height: 18),
            _sectionLabel('02  OPTIONS'),
            const SizedBox(height: 10),
            _options(),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: DocInk.of(context).green,
                  foregroundColor: DocInk.of(context).bg,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: _running ? null : _run,
                child: _running
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: DocInk.of(context).bg),
                          ),
                          const SizedBox(width: 10),
                          Text(_stage,
                              style: GoogleFonts.firaCode(fontSize: 12)),
                        ],
                      )
                    : Text(
                        'run ${widget.tool.id.replaceAll('_', '-')}',
                        style: GoogleFonts.firaCode(
                            fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
              ),
            ),
            if (_progress != null && _running) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: _progress!.$2 > 0
                    ? (_progress!.$1 / _progress!.$2).clamp(0.0, 1.0)
                    : null,
                color: DocInk.of(context).green,
                backgroundColor: DocInk.of(context).border,
              ),
            ],
            if (_error.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: DocInk.of(context).red.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: DocInk.of(context).red.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.alertCircle,
                        size: 16, color: DocInk.of(context).red),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DocHint(_error, color: DocInk.of(context).red),
                    ),
                  ],
                ),
              ),
            ],
            if (_outputs.isNotEmpty) ...[
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _sectionLabel('03  OUTPUT  (${_outputs.length})'),
                  if (_outputs.length > 1)
                    OutlinedButton.icon(
                      onPressed: _saveZip,
                      icon: const Icon(LucideIcons.archive, size: 13),
                      label: const Text('Save All (ZIP)'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: DocInk.of(context).green,
                        side: BorderSide(color: DocInk.of(context).green),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        textStyle: GoogleFonts.firaCode(fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              for (final out in _outputs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: DocInk.of(context).panel,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: DocInk.of(context).green.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(LucideIcons.checkCircle2,
                                size: 15, color: DocInk.of(context).green),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                out.name,
                                style: GoogleFonts.firaCode(
                                    fontSize: 11.5, color: DocInk.of(context).text),
                              ),
                            ),
                            Text(formatBytes(out.bytes.length),
                                style: GoogleFonts.firaCode(
                                    fontSize: 10, color: DocInk.of(context).muted)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _smallButton(
                                  icon: LucideIcons.download,
                                  label: 'Save',
                                  onTap: () => _save(out)),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _smallButton(
                                icon: LucideIcons.share2,
                                label: 'Share',
                                onTap: () => _share(out),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ),
      );

}
