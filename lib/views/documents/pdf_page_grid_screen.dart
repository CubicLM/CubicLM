import 'dart:io' show File;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../services/documents/doc_models.dart';
import '../../services/documents/pdf_ops.dart';
import '../../utils/app_snackbar.dart';
import '../../utils/export_file.dart';
import 'doc_catalog.dart';
import 'documents_home_view.dart';

class PdfPageGridScreen extends StatefulWidget {
  final DocToolSpec tool;
  const PdfPageGridScreen({super.key, required this.tool});

  @override
  State<PdfPageGridScreen> createState() => _PdfPageGridScreenState();
}

class _PdfPageGridScreenState extends State<PdfPageGridScreen> {
  DocFile? _file;
  List<Uint8List> _renders = [];
  List<int> _pageIndices = []; // 0-based original indices representing current order
  final Map<int, int> _rotations = {}; // origIdx -> clockwise degrees
  bool _busy = false;
  String _error = '';
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final res = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    var bytes = res?.files.first.bytes;
    if ((bytes == null || bytes.isEmpty) && res?.files.first.path != null) {
      try {
        bytes = await File(res!.files.first.path!).readAsBytes();
      } catch (_) {}
    }
    if (bytes == null || bytes.isEmpty) return;
    setState(() {
      _busy = true;
      _error = '';
      _file = DocFile(name: res!.files.first.name, bytes: bytes!);
    });
    try {
      final pw = _password.text.isEmpty ? null : _password.text;
      final pngs = await PdfOps.rasterPages(bytes, dpi: 100, password: pw);
      if (!mounted) return;
      setState(() {
        _renders = pngs;
        _pageIndices = List.generate(pngs.length, (i) => i);
        _rotations.clear();
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is DocException ? e.message : e.toString();
        _busy = false;
      });
    }
  }

  Future<void> _save() async {
    final file = _file;
    if (file == null || _pageIndices.isEmpty) return;
    setState(() => _busy = true);
    try {
      // 1-based page numbers in new order
      final targetPages = _pageIndices.map((i) => i + 1).toList();
      var out = await PdfOps.extractPages(
        file.bytes,
        targetPages,
        password: _password.text.isEmpty ? null : _password.text,
      );
      // Apply per-page rotations (grouped by angle, in output positions).
      final byAngle = <int, Set<int>>{};
      for (var pos = 0; pos < _pageIndices.length; pos++) {
        final deg = _rotations[_pageIndices[pos]] ?? 0;
        if (deg != 0) byAngle.putIfAbsent(deg, () => {}).add(pos);
      }
      for (final entry in byAngle.entries) {
        out = await PdfOps.rotate(out, degrees: entry.key, pages: entry.value);
      }
      final path = await ExportFile.saveBytes(
        bytes: out,
        fileName: '${file.stem}-organized.pdf',
        mimeType: 'application/pdf',
      );
      if (path != null && mounted) {
        AppSnackbar.showTop('Saved', '${file.stem}-organized.pdf', logHistory: false);
      }
    } catch (e) {
      setState(() => _error = e is DocException ? e.message : e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => DocShell(
        title: widget.tool.title,
        actions: [
          if (_file != null && !_busy)
            IconButton(
              tooltip: 'Save organized PDF',
              icon: const Icon(LucideIcons.download, size: 18),
              onPressed: _save,
            ),
        ],
        body: _file == null ? _pickView() : _gridView(),
      );

  Widget _pickView() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.layoutGrid, size: 44, color: DocInk.of(context).cyan),
              const SizedBox(height: 14),
              const DocHint('Choose a PDF to visually reorder, rotate, or delete pages.'),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: DocInk.of(context).green),
                onPressed: _pick,
                child: const Text('Choose PDF'),
              ),
            ],
          ),
        ),
      );

  Widget _gridView() => Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            color: DocInk.of(context).panel,
            child: Row(
              children: [
                const Expanded(
                    child: DocHint('Drag pages to reorder. Tap the rotate icon to turn a page, X to remove.')),
                OutlinedButton.icon(
                  onPressed: () => setState(() {
                    _file = null;
                    _renders = [];
                    _pageIndices = [];
                    _rotations.clear();
                  }),
                  icon: const Icon(LucideIcons.refreshCw, size: 13),
                  label: const Text('Change PDF'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: DocInk.of(context).text,
                    side: BorderSide(color: DocInk.of(context).border),
                    textStyle: GoogleFonts.plusJakartaSans(fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: DocHint(_error, color: DocInk.of(context).red),
            ),
          Expanded(
            child: _busy
                ? Center(child: CircularProgressIndicator(color: DocInk.of(context).green))
                : ReorderableListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _pageIndices.length,
                    onReorderItem: (oldIndex, newIndex) {
                      setState(() {
                        final item = _pageIndices.removeAt(oldIndex);
                        _pageIndices.insert(newIndex, item);
                      });
                    },
                    itemBuilder: (context, index) {
                      final origIdx = _pageIndices[index];
                      return Container(
                        key: ValueKey(origIdx),
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: DocInk.of(context).panel,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: DocInk.of(context).border),
                        ),
                        child: Row(
                          children: [
                            Icon(LucideIcons.gripVertical, size: 16, color: DocInk.of(context).muted),
                            const SizedBox(width: 12),
                            Container(
                              width: 60,
                              height: 80,
                              decoration: BoxDecoration(
                                border: Border.all(color: DocInk.of(context).border),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: Transform.rotate(
                                  angle: (_rotations[origIdx] ?? 0) * 3.14159265 / 180,
                                  child: Image.memory(_renders[origIdx], fit: BoxFit.fill),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Page ${origIdx + 1}',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: DocInk.of(context).text,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  DocHint('Position in new PDF: ${index + 1}'),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Rotate page 90°',
                              icon: Icon(LucideIcons.rotateCw,
                                  size: 16,
                                  color: (_rotations[origIdx] ?? 0) == 0
                                      ? DocInk.of(context).muted
                                      : DocInk.of(context).cyan),
                              onPressed: () {
                                setState(() {
                                  final next =
                                      ((_rotations[origIdx] ?? 0) + 90) % 360;
                                  if (next == 0) {
                                    _rotations.remove(origIdx);
                                  } else {
                                    _rotations[origIdx] = next;
                                  }
                                });
                              },
                            ),
                            IconButton(
                              tooltip: 'Remove page',
                              icon: Icon(LucideIcons.trash2, size: 16, color: DocInk.of(context).red),
                              onPressed: () {
                                setState(() {
                                  _pageIndices.removeAt(index);
                                });
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      );
}
