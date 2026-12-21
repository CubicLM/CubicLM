part of 'agent_workspace_view.dart';

extension _AgentWorkspaceViewer on _AgentWorkspaceViewState {
  Widget _fileViewerPane(BuildContext context, bool isDark) {
    return Obx(() {
      final path = controller.openFile.value ?? _openFile;
      if (path == null) {
        return Center(
          child: Text('Select a file to view it.',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5, color: Theme.of(context).hintColor)),
        );
      }
      return _fileViewerCard(context, isDark, path);
    });
  }

  /// Viewer record loader: documents show extracted text (the raw
  /// preview read would dump binary bytes).
  Future<({String text, bool truncated})> _loadViewerRecord(
      String pid, AgentWorkspaceService ws, String path) async {
    final ext = path.split('.').last.toLowerCase();
    const docExts = {'pdf', 'docx', 'pptx', 'xlsx', 'odt', 'ods', 'odp'};
    if (docExts.contains(ext)) {
      await controller.openProjectFile(path);
      final rec = controller.fileContents[path];
      if (rec != null) return rec;
    }
    return ws.readFilePreview(pid, path);
  }

  /// Open a document properly: PDFs get the internal CubicFiles PDF
  /// viewer; other Office files go to the system handler app.
  Future<void> _openProjectDocument(
      String? pid, AgentWorkspaceService? ws, String path) async {
    if (pid == null || ws == null) return;
    final dir = await ws.dirFor(pid);
    final abs = '${dir.path}/$path';
    final file = File(abs);
    if (!await file.exists()) {
      AppSnackbar.showTop('Not found', path);
      return;
    }
    final ext = path.split('.').last.toLowerCase();
    if (ext == 'pdf') {
      final entry = FsEntry(
        name: path.split('/').last,
        path: abs,
        isDir: false,
        sizeBytes: await file.length(),
        modified: await file.lastModified(),
      );
      Get.to(() => PdfFileViewer(entry: entry));
      return;
    }
    final result = await OpenFile.open(abs);
    if (result.type != ResultType.done) {
      AppSnackbar.showTop('No app found',
          'No app on this device can open .$ext files. Use Share to send it elsewhere.');
    }
  }

  /// Share/download a project file through the system share sheet
  /// (save to device storage, Drive, WhatsApp, …).
  Future<void> _shareProjectFile(
      String? pid, AgentWorkspaceService? ws, String path) async {
    if (pid == null || ws == null) return;
    final dir = await ws.dirFor(pid);
    final file = File('${dir.path}/$path');
    if (!await file.exists()) {
      AppSnackbar.showTop('Not found', path);
      return;
    }
    final ok = await ExportFile.shareBytes(
      bytes: await file.readAsBytes(),
      fileName: path.split('/').last,
    );
    if (!ok) {
      AppSnackbar.showTop(
          'Share failed', 'Could not open the share sheet for $path.');
    }
  }

  Widget _fileViewerCard(
      BuildContext context, bool isDark, String path) {
    final pid = controller.projectId.value;
    final ws = Get.isRegistered<AgentWorkspaceService>()
        ? Get.find<AgentWorkspaceService>()
        : null;
    final docExt = path.split('.').last.toLowerCase();
    final isDoc = const {
      'pdf', 'docx', 'pptx', 'xlsx', 'odt', 'ods', 'odp'
    }.contains(docExt);
    return FutureBuilder<({String text, bool truncated})>(
      key: ValueKey('viewer-$path-$pid'),
      future: (pid == null || ws == null)
          ? Future.value((text: '', truncated: false))
          : _loadViewerRecord(pid, ws, path),
      builder: (context, snap) {
        final rec = snap.data;
        if (snap.connectionState != ConnectionState.done || rec == null) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(
                child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))),
          );
        }
      return Container(
        margin: EdgeInsets.all(isWide ? 12 : 0),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF111116) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.grey.withValues(alpha: 0.25),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.04)
                    : const Color(0xFFF7F7FA),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(10)),
              ),
              child: Row(
                children: [
                  Icon(_fileIconFor(path),
                      size: 14, color: Theme.of(context).hintColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      path,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.firaCode(fontSize: 11.5),
                    ),
                  ),
                  if (_editing && _editPath == path) ...[
                    if (_editDirty)
                      Container(
                        margin: const EdgeInsets.only(right: 6),
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                            shape: BoxShape.circle, color: Colors.orange),
                      ),
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 28),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => _cancelEdit(),
                      child: const Text('Cancel',
                          style: TextStyle(fontSize: 11)),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Dt.accent,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        minimumSize: const Size(0, 28),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => _saveEdit(pid, path),
                      child: const Text('Save',
                          style: TextStyle(fontSize: 11)),
                    ),
                  ] else ...[
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 28),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(LucideIcons.pencil, size: 12),
                      label:
                          const Text('Edit', style: TextStyle(fontSize: 11)),
                      onPressed: rec.truncated
                          ? null
                          : () => _beginEdit(path, rec.text),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 28),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(LucideIcons.atSign, size: 12),
                      label: const Text('Mention',
                          style: TextStyle(fontSize: 11)),
                      onPressed: () => controller.insertMention(path),
                    ),
                    if (isDoc)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 28),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(LucideIcons.externalLink, size: 12),
                        label: const Text('Open',
                            style: TextStyle(fontSize: 11)),
                        onPressed: () =>
                            _openProjectDocument(pid, ws, path),
                      ),
                    IconButton(
                      tooltip: 'Share / download',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(LucideIcons.share2, size: 14),
                      onPressed: () => _shareProjectFile(pid, ws, path),
                    ),
                  ],
                  if (rec.truncated)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: Text('truncated',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              color: AppColors.warning)),
                    ),
                ],
              ),
            ),
            Expanded(
              child: (_editing && _editPath == path)
                  ? _editorBody(context, isDark)
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(12),
                      child: _numberedCode(context, rec.text, isDark),
                    ),
            ),
          ],
        ),
      );
      }
    );
  }

  // ── In-jail editor ───────────────────────────────────────────────

  void _beginEdit(String path, String text) {
    _refresh(() {
      _editing = true;
      _editPath = path;
      _editDirty = false;
      _editCtrl.path = path;
      _editCtrl.text = text;
      _editCtrl.selection =
          TextSelection.collapsed(offset: _editCtrl.text.length);
    });
  }

  Future<bool> _confirmDiscardIfDirty() async {
    if (!_editing || !_editDirty) return true;
    final discard = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Discard unsaved edits?'),
        content: Text('You have unsaved changes in "${_editPath ?? 'this file'}".'),
        actions: [
          TextButton(
              onPressed: () => Get.back(result: false),
              child: const Text('Keep editing')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Get.back(result: true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return discard == true;
  }

  Future<void> _cancelEdit() async {
    if (!await _confirmDiscardIfDirty()) return;
    _refresh(() {
      _editing = false;
      _editPath = null;
      _editDirty = false;
    });
  }

  Future<void> _saveEdit(String? pid, String path) async {
    if (pid == null) return;
    final err = await Get.find<AgentWorkspaceService>()
        .writeFile(pid, path, _editCtrl.text);
    if (err != null) {
      AppSnackbar.showTop('Save failed', err);
      return;
    }
    await controller.openProjectFile(path);
    await controller.refreshFiles();
    _refresh(() {
      _editing = false;
      _editPath = null;
      _editDirty = false;
    });
    AppSnackbar.showTop('Saved', path);
  }

  Widget _editorBody(BuildContext context, bool isDark) {
    _editCtrl
      ..path = _editPath ?? ''
      ..isDark = isDark;
    return Container(
      color: isDark ? const Color(0xFF0D0D12) : const Color(0xFFFBFBFD),
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: TextField(
                controller: _editCtrl,
                maxLines: null,
                expands: true,
                keyboardType: TextInputType.multiline,
                textAlignVertical: TextAlignVertical.top,
                style: GoogleFonts.firaCode(
                  fontSize: 11.5,
                  height: 1.5,
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.92)
                      : const Color(0xFF1F2430),
                ),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  isCollapsed: true,
                ),
                onChanged: (_) {
                  if (!_editDirty) _refresh(() => _editDirty = true);
                },
              ),
            ),
          ),
          _editorStatusBar(context, isDark),
        ],
      ),
    );
  }

  /// Ln/Col + language readout, Claude-Code editor parity.
  Widget _editorStatusBar(BuildContext context, bool isDark) {
    final muted = Theme.of(context).hintColor;
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.black12,
        border: Border(
          top: BorderSide(
            color: isDark ? Colors.white10 : Dt.hairline,
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _editPath ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.firaCode(fontSize: 10, color: muted),
            ),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _editCtrl,
            builder: (context, value, _) {
              final offset = value.selection.isValid
                  ? value.selection.extentOffset.clamp(0, value.text.length)
                  : 0;
              final before = value.text.substring(0, offset);
              final line = '\n'.allMatches(before).length + 1;
              final col = offset - before.lastIndexOf('\n');
              return Text(
                'Ln $line, Col $col · ${detectLangFromPath(_editPath ?? '')}',
                style: GoogleFonts.firaCode(fontSize: 10, color: muted),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _numberedCode(BuildContext context, String text, bool isDark) {
    final lines = text.split('\n');
    final tokens = highlight(text, _openFile ?? '', isDark: isDark);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 44,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 1; i <= lines.length; i++)
                Text('$i',
                    textAlign: TextAlign.right,
                    style: GoogleFonts.firaCode(
                        fontSize: 11,
                        height: 1.5,
                        color:
                            Theme.of(context).hintColor.withValues(alpha: 0.5))),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SelectableText.rich(
            TextSpan(
              style: GoogleFonts.firaCode(
                  fontSize: 11.5,
                  height: 1.5,
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.9)
                      : const Color(0xFF1F2430)),
              children: [
                for (final token in tokens)
                  TextSpan(
                    text: token.text,
                    style: TextStyle(color: token.color),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── Changed files (diff + accept/undo) ───────────────────────────

}
