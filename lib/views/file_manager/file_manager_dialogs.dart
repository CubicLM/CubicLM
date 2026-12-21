part of 'file_manager_view.dart';

extension _FileManagerDialogs on _FileManagerViewState {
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
            ? 'Move to Trash?'
            : 'Move ${paths.length} items to Trash?'),
        content: const Text(
            'Items move to the CubicFiles trash and can be restored. '
            'Empty the trash to permanently erase them.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Move to Trash'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final deleted = await c.deletePaths(paths);
    _toast('Moved to Trash', '$deleted item(s) — restore anytime from Trash');
  }

  Future<void> _zipDialog() async {
    await _nameDialog(
      'Compress to ZIP',
      'archive.zip',
      (name) => c.zipSelection(name.endsWith('.zip') ? name : '$name.zip'),
    );
  }

  String _fmtTime(DateTime t) => t.toString().substring(0, 19);

  Future<String> _imageDimensions(FsEntry e) async {
    if (e.sizeBytes > 50 * 1024 * 1024) return 'too large to probe';
    final bytes = await File(e.path).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final label = '${image.width} × ${image.height}';
      image.dispose();
      return label;
    } finally {
      codec.dispose();
    }
  }

  Widget _propFutureRow(String label, Future<String> future) {
    return FutureBuilder<String>(
      future: future,
      builder: (ctx, snap) => _propRow(
        label,
        snap.hasData
            ? snap.data!
            : snap.hasError
                ? 'unavailable'
                : 'computing…',
      ),
    );
  }

  Future<void> _propertiesDialog(FsEntry e) async {
    final stats = await c.statsFor(e);
    if (!mounted) return;
    final isImage = !e.isDir && e.kind == FsKind.image;
    final hashFuture = !e.isDir ? c.hashEntry(e) : null;
    final shaFuture = !e.isDir ? c.hashEntry(e, sha256: true) : null;
    final dimsFuture = isImage ? _imageDimensions(e) : null;
    final probeFuture =
        (!e.isDir && e.isMedia) ? MediaProbeService.instance.probe(e) : null;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        content: SizedBox(
          width: 380,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _propRow('Type', e.isDir ? 'Folder' : kindLabel(e.kind)),
                if (!e.isDir) _propRow('MIME', mimeForExtension(e.extension)),
                _propRow('Path', e.path),
                _propRow('Size', formatBytes(stats['bytes'] ?? 0)),
                if (e.isDir) ...[
                  _propRow('Files', '${stats['files']}'),
                  _propRow('Subfolders', '${stats['dirs']}'),
                ],
                if (e.created != null)
                  _propRow('Created', _fmtTime(e.created!)),
                _propRow('Modified', _fmtTime(e.modified)),
                if (e.accessed != null)
                  _propRow('Accessed', _fmtTime(e.accessed!)),
                if (dimsFuture != null)
                  _propFutureRow('Dimensions', dimsFuture),
                if (probeFuture != null) ...[
                  _propFutureRow(
                      'Duration',
                      probeFuture.then((p) => p == null
                          ? 'unavailable'
                          : formatDuration(p.duration))),
                  _propFutureRow(
                      'Resolution',
                      probeFuture.then((p) => (p != null && p.hasVideo)
                          ? '${p.width} × ${p.height}'
                          : '—')),
                  _propFutureRow('Audio', probeFuture.then((p) {
                    if (p == null) return 'unavailable';
                    final parts = <String>[
                      if (p.audioBitrateKbps != null)
                        '${p.audioBitrateKbps!.toStringAsFixed(0)} kbps',
                      if (p.audioSampleRate != null)
                        '${(p.audioSampleRate! / 1000).toStringAsFixed(1)} kHz',
                      if (p.audioChannels != null) '${p.audioChannels} ch',
                    ];
                    return parts.isEmpty ? '—' : parts.join(' · ');
                  })),
                ],
                if (hashFuture != null) _propFutureRow('MD5', hashFuture),
                if (shaFuture != null) _propFutureRow('SHA-256', shaFuture),
              ],
            ),
          ),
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
