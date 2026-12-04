import 'dart:io' show File;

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

  Future<void> _share(DocOutput out) async {
    try {
      await Share.shareXFiles([
        XFile.fromData(out.bytes, name: out.name, mimeType: out.mime)
      ]);
    } catch (e) {
      AppSnackbar.showTop('Share failed', e.toString(), logHistory: false);
    }
  }

  bool get _isPdf =>
      widget.tool.extensions.length == 1 &&
      widget.tool.extensions.first == 'pdf';

  Future<void> _pick() async {
    final res = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: widget.tool.extensions,
      allowMultiple: widget.tool.multiple,
    );
    if (res == null) return;
    final added = <DocFile>[];
    final skipped = <String>[];
    for (final f in res.files) {
      var bytes = f.bytes;
      if ((bytes == null || bytes.isEmpty) && f.path != null) {
        try {
          bytes = await File(f.path!).readAsBytes();
        } catch (_) {}
      }
      if (bytes == null || bytes.isEmpty) {
        skipped.add(f.name);
        continue;
      }
      added.add(DocFile(name: f.name, bytes: bytes));
    }
    if (added.isEmpty) {
      if (skipped.isNotEmpty) {
        setState(() => _error = _skippedMessage(skipped));
      }
      return;
    }
    setState(() {
      if (widget.tool.multiple) {
        _files.addAll(added);
      } else {
        _files
          ..clear()
          ..add(added.first);
      }
      _outputs = [];
      _error = skipped.isEmpty ? '' : _skippedMessage(skipped);
    });
  }
  Future<void> _addDropped(List<XFile> dropped) async {
    final added = <DocFile>[];
    final skipped = <String>[];
    for (final x in dropped) {
      final ext =
          x.name.contains('.') ? x.name.split('.').last.toLowerCase() : '';
      if (!widget.tool.extensions.contains(ext)) {
        skipped.add(x.name);
        continue;
      }
      try {
        final bytes = x.path.isNotEmpty
            ? await File(x.path).readAsBytes()
            : await x.readAsBytes();
        if (bytes.isEmpty) {
          skipped.add(x.name);
          continue;
        }
        added.add(DocFile(name: x.name, bytes: bytes));
      } catch (_) {
        skipped.add(x.name);
      }
    }
    if (added.isEmpty) {
      if (skipped.isNotEmpty) {
        setState(() => _error = _skippedMessage(skipped));
      }
      return;
    }
    setState(() {
      if (widget.tool.multiple) {
        _files.addAll(added);
      } else {
        _files
          ..clear()
          ..add(added.first);
      }
      _outputs = [];
      _error = skipped.isEmpty ? '' : _skippedMessage(skipped);
    });
  }

  String _skippedMessage(List<String> names) {
    final shown = names.take(3).join(', ');
    final more = names.length > 3 ? ' (+${names.length - 3} more)' : '';
    return 'Skipped ${names.length} file(s): $shown$more';
  }
  Future<void> _run() async {
    if (_files.isEmpty) {
      setState(() => _error = 'Choose a file first.');
      return;
    }
    if (widget.tool.id == 'protect_pdf' && _opt.newPassword.length < 4) {
      setState(() => _error = 'Set a password of at least 4 characters.');
      return;
    }
    if (widget.tool.id == 'unlock_pdf' && _opt.inputPassword.isEmpty) {
      setState(() => _error = 'Enter the PDF password.');
      return;
    }
    setState(() {
      _running = true;
      _error = '';
      _outputs = [];
      _stage = 'Working…';
      _progress = null;
    });
    try {
      final result = await DocToolRunner.run(
        widget.tool,
        _files,
        _opt,
        onStage: (s) {
          if (mounted) setState(() => _stage = s);
        },
        onProgress: (done, total) {
          if (mounted) setState(() => _progress = (done, total));
        },
      );
      if (!mounted) return;
      setState(() {
        _outputs = result;
        _stage = '';
      });
      AppSnackbar.showTop('Done', '${result.length} file(s) ready',
          logHistory: false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is DocException ? e.message : e.toString();
        _stage = '';
      });
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  Future<void> _save(DocOutput out) async {
    final path = await ExportFile.saveBytes(
      bytes: out.bytes,
      fileName: out.name,
      dialogTitle: 'Save ${out.name}',
      mimeType: out.mime,
    );
    if (path != null && mounted) {
      AppSnackbar.showTop('Saved', out.name, logHistory: false);
    }
  }

  @override
  Widget build(BuildContext context) => DocShell(
        title: widget.tool.title,
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Row(
              children: [
                Icon(widget.tool.icon, size: 16, color: DocInk.cyan),
                const SizedBox(width: 8),
                Expanded(
                  child: DocHint(widget.tool.description),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _sectionLabel('01  INPUT'),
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
                        ? DocInk.green.withValues(alpha: 0.08)
                        : DocInk.panel,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _dragging ? DocInk.green : DocInk.border,
                      width: _dragging ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      const Icon(LucideIcons.folderOpen,
                          size: 26, color: DocInk.cyan),
                      const SizedBox(height: 8),
                      Text(
                        widget.tool.multiple
                            ? 'Tap to add files or drop them here'
                            : 'Tap to choose a file or drop it here',
                        style: GoogleFonts.firaCode(
                            fontSize: 12, color: DocInk.text),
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
              for (final f in _files)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: DocInk.raised,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: DocInk.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(LucideIcons.fileText,
                            size: 15, color: DocInk.green),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            f.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.firaCode(
                                fontSize: 11.5, color: DocInk.text),
                          ),
                        ),
                        Text(formatBytes(f.size),
                            style: GoogleFonts.firaCode(
                                fontSize: 10, color: DocInk.muted)),
                        if (!_running)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(LucideIcons.x,
                                size: 14, color: DocInk.muted),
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
                  backgroundColor: DocInk.green,
                  foregroundColor: DocInk.bg,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: _running ? null : _run,
                child: _running
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: DocInk.bg),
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
                color: DocInk.green,
                backgroundColor: DocInk.border,
              ),
            ],
            if (_error.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: DocInk.red.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: DocInk.red.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.alertCircle,
                        size: 16, color: DocInk.red),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DocHint(_error, color: DocInk.red),
                    ),
                  ],
                ),
              ),
            ],
            if (_outputs.isNotEmpty) ...[
              const SizedBox(height: 20),
              _sectionLabel('03  OUTPUT  (${_outputs.length})'),
              const SizedBox(height: 8),
              for (final out in _outputs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: DocInk.panel,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: DocInk.green.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(LucideIcons.checkCircle2,
                                size: 15, color: DocInk.green),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                out.name,
                                style: GoogleFonts.firaCode(
                                    fontSize: 11.5, color: DocInk.text),
                              ),
                            ),
                            Text(formatBytes(out.bytes.length),
                                style: GoogleFonts.firaCode(
                                    fontSize: 10, color: DocInk.muted)),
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

  Widget _sectionLabel(String label) => Text(
        label,
        style: GoogleFonts.firaCode(
          fontSize: 10.5,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w700,
          color: DocInk.cyan,
        ),
      );

  Widget _smallButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) =>
      OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 14),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          foregroundColor: DocInk.text,
          side: const BorderSide(color: DocInk.border),
          padding: const EdgeInsets.symmetric(vertical: 8),
          textStyle: GoogleFonts.firaCode(fontSize: 11),
        ),
      );

  Widget _options() {
    final id = widget.tool.id;
    final pages = <Widget>[];
    if (['split_pdf', 'delete_pages', 'rotate_pdf'].contains(id)) {
      pages.add(_field(
        label: 'Pages  (e.g. 1-3,5,9- ; empty = all)',
        controller: TextEditingController(text: _opt.pageSpec),
        onChanged: (v) => _opt.pageSpec = v,
      ));
      if (id == 'split_pdf') {
        pages.add(_toggle('One PDF per page', _opt.splitEach,
            (v) => setState(() => _opt.splitEach = v)));
      }
      if (id == 'rotate_pdf') {
        pages.add(_segment(
          'Direction',
          ['90°', '180°', '270°'],
          [90, 180, 270].indexOf(_opt.rotate),
          (i) => setState(() => _opt.rotate = [90, 180, 270][i]),
        ));
      }
    }
    if (id == 'merge_pdf') {
      pages.add(const DocHint(
          'Files are merged in the order shown above. Any page rotation is preserved.'));
    }
    if (_isPdf && id != 'unlock_pdf') {
      pages.add(_field(
        label: 'PDF password (if protected)',
        controller: TextEditingController(text: _opt.inputPassword),
        onChanged: (v) => _opt.inputPassword = v,
        obscure: true,
      ));
    }
    if (id == 'protect_pdf') {
      pages.add(_field(
        label: 'New password',
        controller: TextEditingController(text: _opt.newPassword),
        onChanged: (v) => _opt.newPassword = v,
        obscure: true,
      ));
      pages.add(_field(
        label: 'Owner password (optional)',
        controller: TextEditingController(text: _opt.ownerPassword),
        onChanged: (v) => _opt.ownerPassword = v,
        obscure: true,
      ));
      pages.add(const DocHint('AES-256 encryption; keep your password safe.'));
    }
    if (id == 'unlock_pdf') {
      pages.add(_field(
        label: 'Current password',
        controller: TextEditingController(text: _opt.inputPassword),
        onChanged: (v) => _opt.inputPassword = v,
        obscure: true,
      ));
    }
    if (id == 'jpg_to_pdf') {
      pages.add(_dropdown(
        'Page size',
        ['auto', 'a4', 'letter', 'a5'],
        _opt.pageSize,
        (v) => setState(() => _opt.pageSize = v!),
      ));
      pages.add(_toggle('Landscape', _opt.landscape,
          (v) => setState(() => _opt.landscape = v)));
      pages.add(_toggle(
          'Fit inside page', _opt.fit, (v) => setState(() => _opt.fit = v)));
    }
    if (id == 'pdf_to_jpg' || id == 'ocr_pdf') {
      pages.add(_dropdown(
        'Resolution',
        ['100', '150', '200', '300'],
        _opt.dpi.round().toString(),
        (v) => setState(() => _opt.dpi = double.parse(v!)),
      ));
    }
    if (id == 'pdf_to_jpg') {
      pages.add(_toggle(
          'JPEG (off = PNG)', _opt.jpeg, (v) => setState(() => _opt.jpeg = v)));
      if (_opt.jpeg) {
        pages.add(_field(
          label: 'Quality  (1-100)',
          controller: TextEditingController(text: '${_opt.quality}'),
          onChanged: (v) =>
              _opt.quality = (int.tryParse(v) ?? 90).clamp(1, 100),
          number: true,
        ));
      }
    }
    if (id == 'ocr_pdf') {
      pages.add(_dropdown(
        'Language',
        ['latin', 'chinese', 'devanagari', 'japanese', 'korean'],
        _opt.script,
        (v) => setState(() => _opt.script = v!),
      ));
      pages.add(const DocHint(
          'OCR uses ML Kit on-device and is available on Android / iOS.'));
    }
    if (id == 'compress_pdf') {
      pages.add(const DocHint(
          'Streams are re-encoded at maximum compression. The smaller of the two files is kept.'));
    }
    if (id == 'extract_images') {
      pages.add(const DocHint(
          'Embedded JPEGs are saved as-is; Flate / RGB / CMYK / indexed images become PNG. Fax scans are skipped.'));
    }
    if (id == 'ai_summary') {
      pages.add(_field(
        label: 'Focus',
        controller: TextEditingController(text: _opt.focus),
        onChanged: (v) => _opt.focus = v,
      ));
      pages.add(const DocHint(
          'Uses your active cloud model, or the loaded on-device model. Long documents are summarized in sections.'));
    }
    if (pages.isEmpty) {
      pages.add(const DocHint('No options needed — just run the tool.'));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: pages
          .map((w) =>
              Padding(padding: const EdgeInsets.only(bottom: 10), child: w))
          .toList(),
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    required ValueChanged<String> onChanged,
    bool obscure = false,
    bool number = false,
  }) =>
      TextField(
        controller: controller,
        onChanged: onChanged,
        obscureText: obscure,
        keyboardType: number ? TextInputType.number : null,
        style: GoogleFonts.firaCode(fontSize: 12, color: DocInk.text),
        cursorColor: DocInk.green,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: GoogleFonts.firaCode(fontSize: 10.5, color: DocInk.muted),
          filled: true,
          fillColor: DocInk.panel,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: DocInk.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: DocInk.green),
          ),
        ),
      );

  Widget _toggle(String label, bool value, ValueChanged<bool> onChanged) =>
      InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Icon(
                value ? LucideIcons.checkSquare : LucideIcons.square,
                size: 16,
                color: value ? DocInk.green : DocInk.muted,
              ),
              const SizedBox(width: 8),
              Text(label,
                  style:
                      GoogleFonts.firaCode(fontSize: 11.5, color: DocInk.text)),
            ],
          ),
        ),
      );

  Widget _dropdown(String label, List<String> values, String value,
          ValueChanged<String?> onChanged) =>
      InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          labelStyle: GoogleFonts.firaCode(fontSize: 10.5, color: DocInk.muted),
          filled: true,
          fillColor: DocInk.panel,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: DocInk.border),
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: DocInk.border),
          ),
        ),
        child: DropdownButton<String>(
          value: values.contains(value) ? value : values.first,
          dropdownColor: DocInk.panel,
          isExpanded: true,
          underline: const SizedBox.shrink(),
          style: GoogleFonts.firaCode(fontSize: 12, color: DocInk.text),
          items: [
            for (final v in values) DropdownMenuItem(value: v, child: Text(v)),
          ],
          onChanged: onChanged,
        ),
      );

  Widget _segment(
    String label,
    List<String> labels,
    int selected,
    ValueChanged<int> onChanged,
  ) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DocHint(label),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < labels.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => onChanged(i),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: selected == i
                          ? DocInk.green.withValues(alpha: 0.15)
                          : null,
                      foregroundColor:
                          selected == i ? DocInk.green : DocInk.text,
                      side: BorderSide(
                          color: selected == i ? DocInk.green : DocInk.border),
                      textStyle: GoogleFonts.firaCode(fontSize: 11),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    child: Text(labels[i]),
                  ),
                ),
              ],
            ],
          ),
        ],
      );
}
