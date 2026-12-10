/// CubicFiles — pattern-based batch rename dialog.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../services/file_manager/batch_rename_service.dart';
import '../../services/file_manager/fs_entry.dart';
import '../../utils/app_snackbar.dart';

class BatchRenameDialog extends StatefulWidget {
  final List<String> paths;
  final VoidCallback onRenamed;
  const BatchRenameDialog(
      {super.key, required this.paths, required this.onRenamed});

  static Future<void> show(BuildContext context,
      {required List<String> paths, required VoidCallback onRenamed}) {
    return showDialog(
      context: context,
      builder: (_) => BatchRenameDialog(paths: paths, onRenamed: onRenamed),
    );
  }

  @override
  State<BatchRenameDialog> createState() => _BatchRenameDialogState();
}

class _BatchRenameDialogState extends State<BatchRenameDialog> {
  final _prefixCtrl = TextEditingController();
  final _suffixCtrl = TextEditingController();
  final _findCtrl = TextEditingController();
  final _replaceCtrl = TextEditingController();
  final _indexCtrl = TextEditingController(text: '1');
  bool _addIndex = true;
  bool _busy = false;
  List<String> _preview = const [];

  @override
  void initState() {
    super.initState();
    _updatePreview();
  }

  @override
  void dispose() {
    _prefixCtrl.dispose();
    _suffixCtrl.dispose();
    _findCtrl.dispose();
    _replaceCtrl.dispose();
    _indexCtrl.dispose();
    super.dispose();
  }

  void _updatePreview() {
    final start = int.tryParse(_indexCtrl.text) ?? 1;
    _preview = [
      for (var i = 0; i < widget.paths.length && i < 4; i++)
        batchRenameName(
          fmBasename(widget.paths[i]),
          prefix: _prefixCtrl.text,
          suffix: _suffixCtrl.text,
          find: _findCtrl.text,
          replace: _replaceCtrl.text,
          index: _addIndex ? start + i : null,
        ),
    ];
  }

  Future<void> _performBatchRename() async {
    setState(() => _busy = true);
    try {
      final plans = await planBatchRename(
        widget.paths,
        prefix: _prefixCtrl.text,
        suffix: _suffixCtrl.text,
        find: _findCtrl.text,
        replace: _replaceCtrl.text,
        addIndex: _addIndex,
        startIndex: int.tryParse(_indexCtrl.text) ?? 1,
      );
      final count = await executeBatchRename(plans);
      if (mounted) {
        Navigator.pop(context);
        AppSnackbar.showTop(
            'Batch Rename', 'Renamed $count files successfully.',
            logHistory: false);
        widget.onRenamed();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        AppSnackbar.showTop('Rename failed', e.toString(), logHistory: false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(children: [
        Icon(LucideIcons.pencilLine, color: theme.primaryColor, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Text('Batch Rename (${widget.paths.length} items)',
              style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w700, fontSize: 16)),
        ),
      ]),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: _prefixCtrl,
              decoration: const InputDecoration(
                  labelText: 'Prefix', hintText: 'e.g. Photo_'),
              onChanged: (_) => setState(_updatePreview)),
          const SizedBox(height: 12),
          TextField(
              controller: _suffixCtrl,
              decoration: const InputDecoration(
                  labelText: 'Suffix', hintText: 'e.g. _edited'),
              onChanged: (_) => setState(_updatePreview)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: TextField(
                    controller: _findCtrl,
                    decoration: const InputDecoration(labelText: 'Find text'),
                    onChanged: (_) => setState(_updatePreview))),
            const SizedBox(width: 8),
            Expanded(
                child: TextField(
                    controller: _replaceCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Replace with'),
                    onChanged: (_) => setState(_updatePreview))),
          ]),
          CheckboxListTile(
            value: _addIndex,
            onChanged: (v) => setState(() {
              _addIndex = v ?? true;
              _updatePreview();
            }),
            title: Text('Append counter (001, 002)',
                style: GoogleFonts.plusJakartaSans(fontSize: 13)),
            contentPadding: EdgeInsets.zero,
          ),
          if (_addIndex)
            TextField(
              controller: _indexCtrl,
              decoration: const InputDecoration(labelText: 'Start number'),
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(_updatePreview),
            ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: Text('Preview',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 5),
          for (final name in _preview)
            Align(
              alignment: Alignment.centerLeft,
              child: Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.firaCode(fontSize: 11)),
            ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: const Text('Cancel')),
        FilledButton(
            onPressed: _busy ? null : _performBatchRename,
            child: Text(_busy ? 'Renaming…' : 'Rename All')),
      ],
    );
  }
}
