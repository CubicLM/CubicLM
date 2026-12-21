part of 'doc_tool_screen.dart';

extension _DocToolActions on _DocToolScreenState {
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
      if (bytes == null ||
          bytes.isEmpty ||
          bytes.length > maxDocFileBytes) {
        skipped.add(f.name);
        continue;
      }
      added.add(DocFile(name: f.name, bytes: bytes));
    }
    if (added.isEmpty) {
      if (skipped.isNotEmpty) {
        _applyState(() => _error = _skippedMessage(skipped));
      }
      return;
    }
    _applyState(() {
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
        if (bytes.isEmpty || bytes.length > maxDocFileBytes) {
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
        _applyState(() => _error = _skippedMessage(skipped));
      }
      return;
    }
    _applyState(() {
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
      _applyState(() => _error = 'Choose a file first.');
      return;
    }
    if (widget.tool.id == 'protect_pdf' && _opt.newPassword.length < 4) {
      _applyState(() => _error = 'Set a password of at least 4 characters.');
      return;
    }
    if (widget.tool.id == 'unlock_pdf' && _opt.inputPassword.isEmpty) {
      _applyState(() => _error = 'Enter the PDF password.');
      return;
    }
    _applyState(() {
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
          if (mounted) _applyState(() => _stage = s);
        },
        onProgress: (done, total) {
          if (mounted) _applyState(() => _progress = (done, total));
        },
      );
      if (!mounted) return;
      _applyState(() {
        _outputs = result;
        _stage = '';
      });
      AppSnackbar.showTop('Done', '${result.length} file(s) ready',
          logHistory: false);
    } catch (e) {
      if (!mounted) return;
      _applyState(() {
        _error = e is DocException ? e.message : e.toString();
        _stage = '';
      });
    } finally {
      if (mounted) _applyState(() => _running = false);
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

  Future<void> _saveZip() async {
    if (_outputs.isEmpty) return;
    try {
      final archive = Archive();
      for (final out in _outputs) {
        archive.addFile(ArchiveFile(out.name, out.bytes.length, out.bytes));
      }
      final encoder = ZipEncoder();
      final zipData = encoder.encode(archive);
      final bytes = Uint8List.fromList(zipData);
      final stem = _files.isNotEmpty ? _files.first.stem : 'converted';
      final path = await ExportFile.saveBytes(
        bytes: bytes,
        fileName: '$stem-converted.zip',
        dialogTitle: 'Save Zip Archive',
        mimeType: 'application/zip',
      );
      if (path != null && mounted) {
        AppSnackbar.showTop('Saved', '$stem-converted.zip', logHistory: false);
      }
    } catch (e) {
      AppSnackbar.showTop('Zip Failed', e.toString(), logHistory: false);
    }
  }

}
