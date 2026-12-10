/// CubicFiles — internal text/code viewer & editor.
///
/// Reads text files with a size/binary guard, shows line numbers with
/// find-in-file, and can edit + save plain-text formats in place. Binary
/// files and oversized files are refused with an external-app fallback.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:open_file/open_file.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/file_manager/fs_entry.dart';
import '../../services/file_manager/media_helpers.dart';
import '../../utils/app_snackbar.dart';

class TextFileViewer extends StatefulWidget {
  final FsEntry entry;
  final Future<void> Function()? onSaved;

  const TextFileViewer({super.key, required this.entry, this.onSaved});

  @override
  State<TextFileViewer> createState() => _TextFileViewerState();
}

class _TextFileViewerState extends State<TextFileViewer> {
  static const _maxBytes = 5 * 1024 * 1024;

  String? _error;
  bool _loading = true;
  bool _isBinary = false;
  bool _editing = false;
  bool _wrap = true;
  double _fontSize = 13;
  bool _dirty = false;
  List<String> _lines = const [];
  final _editCtrl = TextEditingController();
  final _findCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  bool get _canEdit => isTextExtension(widget.entry.extension);

  /// Fixed row height for the virtualised line list (font-size aware so
  /// find-jump offsets stay correct after zooming the font).
  double get _rowHeight => _fontSize * 1.55 + 4;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _editCtrl.dispose();
    _findCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final file = File(widget.entry.path);
      final size = await file.length();
      if (size > _maxBytes) {
        setState(() {
          _loading = false;
          _error =
              'File is ${formatBytes(size)} — too large for the built-in viewer (limit 5 MB).';
        });
        return;
      }
      final bytes = await file.readAsBytes();
      final probe = bytes.length > 8192 ? bytes.sublist(0, 8192) : bytes;
      _isBinary = probe.contains(0);
      if (_isBinary) {
        setState(() {
          _loading = false;
          _error = 'This looks like a binary file, not text.';
        });
        return;
      }
      final text = utf8.decode(bytes, allowMalformed: true);
      _editCtrl.text = text;
      setState(() {
        _lines = text.split('\n');
        _loading = false;
        _dirty = false;
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Could not read this file.\n$e';
      });
    }
  }

  Future<void> _save() async {
    try {
      await File(widget.entry.path).writeAsString(_editCtrl.text);
      setState(() {
        _lines = _editCtrl.text.split('\n');
        _dirty = false;
        _editing = false;
      });
      await widget.onSaved?.call();
      if (mounted) {
        AppSnackbar.showTop('Saved', widget.entry.name, logHistory: false);
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showTop('Save failed', '$e', logHistory: false);
      }
    }
  }

  int get _matchCount {
    final q = _findCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return 0;
    return _lines.where((l) => l.toLowerCase().contains(q)).length;
  }

  void _jumpToNextMatch() {
    final q = _findCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return;
    final rowHeight = _rowHeight;
    final currentLine =
        ((_scrollCtrl.hasClients ? _scrollCtrl.offset : 0) / rowHeight).floor();
    for (var step = 1; step <= _lines.length; step++) {
      final i = (currentLine + step) % _lines.length;
      if (_lines[i].toLowerCase().contains(q)) {
        _scrollCtrl.animateTo(
          (i * rowHeight).clamp(0, _scrollCtrl.position.maxScrollExtent),
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
        return;
      }
    }
  }

  Future<void> _openExternal() async {
    try {
      await OpenFile.open(widget.entry.path);
    } catch (_) {
      if (mounted) {
        AppSnackbar.showTop('No app can open this file', widget.entry.name,
            logHistory: false);
      }
    }
  }

  Future<void> _share() async {
    try {
      await Share.shareXFiles([XFile(widget.entry.path)]);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = _canEdit;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.entry.name,
            maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Share',
            icon: const Icon(LucideIcons.share2, size: 20),
            onPressed: _share,
          ),
          if (canEdit && !_editing)
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(LucideIcons.pencil, size: 20),
              onPressed: () => setState(() => _editing = true),
            ),
          if (_editing)
            IconButton(
              tooltip: _dirty ? 'Save changes' : 'Done editing',
              icon: Icon(_dirty ? Icons.save_rounded : Icons.check_rounded),
              onPressed:
                  _dirty ? _save : () => setState(() => _editing = false),
            ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'wrap') {
                setState(() => _wrap = !_wrap);
              } else if (v == 'bigger') {
                setState(() => _fontSize = (_fontSize + 1).clamp(10, 22));
              } else if (v == 'smaller') {
                setState(() => _fontSize = (_fontSize - 1).clamp(10, 22));
              } else if (v == 'external') {
                _openExternal();
              } else if (v == 'reload') {
                _load();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                  value: 'wrap',
                  child: Text(_wrap ? 'Wrap lines: on' : 'Wrap lines: off')),
              const PopupMenuItem(value: 'bigger', child: Text('Font bigger')),
              const PopupMenuItem(
                  value: 'smaller', child: Text('Font smaller')),
              const PopupMenuItem(value: 'reload', child: Text('Reload file')),
              const PopupMenuItem(
                  value: 'external', child: Text('Open in external app')),
            ],
          ),
        ],
        bottom: _editing || _error != null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(52),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: TextField(
                    controller: _findCtrl,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Find in file…',
                      prefixIcon: const Icon(LucideIcons.search, size: 16),
                      suffixIcon: _findCtrl.text.isEmpty
                          ? null
                          : TextButton(
                              onPressed: _jumpToNextMatch,
                              child: Text(
                                  '$_matchCount match${_matchCount == 1 ? '' : 'es'} ▼')),
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _jumpToNextMatch(),
                  ),
                ),
              ),
      ),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.description_outlined,
                  size: 52, color: Colors.grey),
              const SizedBox(height: 14),
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(height: 1.5)),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _openExternal,
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Open in external app'),
              ),
            ],
          ),
        ),
      );
    }
    if (_editing) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: TextField(
          controller: _editCtrl,
          maxLines: null,
          expands: true,
          style: GoogleFonts.firaCode(fontSize: _fontSize, height: 1.55),
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            alignLabelWithHint: true,
          ),
          onChanged: (_) => setState(() => _dirty = true),
        ),
      );
    }
    final q = _findCtrl.text.trim().toLowerCase();
    final rowHeight = _rowHeight;

    Widget lineRow(int i, double? contentWidth) {
      final line = _lines[i];
      final matched = q.isNotEmpty && line.toLowerCase().contains(q);
      final text = Container(
        color: matched ? Colors.amber.withValues(alpha: 0.25) : null,
        child: Text(
          line.isEmpty ? ' ' : line,
          maxLines: 1,
          overflow: contentWidth == null
              ? TextOverflow.ellipsis
              : TextOverflow.visible,
          softWrap: false,
          style: GoogleFonts.firaCode(
            fontSize: _fontSize,
            height: 1.55,
            color:
                matched ? null : Theme.of(context).textTheme.bodyMedium?.color,
          ),
        ),
      );
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 52,
            child: Text(
              '${i + 1}',
              textAlign: TextAlign.right,
              style: GoogleFonts.firaCode(
                fontSize: _fontSize - 2,
                color: Theme.of(context).hintColor,
              ),
            ),
          ),
          const SizedBox(width: 12),
          if (contentWidth != null)
            SizedBox(width: contentWidth, child: text)
          else
            Expanded(child: text),
        ],
      );
    }

    if (_wrap) {
      return ListView.builder(
        controller: _scrollCtrl,
        itemExtent: rowHeight,
        itemCount: _lines.length,
        itemBuilder: (context, i) => lineRow(i, null),
      );
    }

    // Unwrapped: horizontal scroll over a canvas sized to the longest line.
    var longest = 0;
    for (final line in _lines) {
      if (line.length > longest) longest = line.length;
    }
    final contentWidth =
        (longest * _fontSize * 0.65 + 32).clamp(200.0, 200000.0);
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: 64 + contentWidth,
          height: constraints.maxHeight,
          child: ListView.builder(
            controller: _scrollCtrl,
            itemExtent: rowHeight,
            itemCount: _lines.length,
            itemBuilder: (context, i) => lineRow(i, contentWidth),
          ),
        ),
      ),
    );
  }
}
