/// Agent Workspace — Files tab: project tree, viewer, changed-file diffs.
///
/// OpenCode/Claude-Code parity for working with an imported project:
/// hierarchical tree (jail-safe relative paths), read-only viewer with
/// line numbers + rename/delete, and the per-file accept/undo diff cards
/// backed by the run checkpoint.
part of 'agent_workspace_view.dart';

/// One node of the project file tree.
class WsFileNode {
  final String name;
  final String path;
  final bool isDir;
  final List<WsFileNode> children = [];

  WsFileNode({required this.name, required this.path, required this.isDir});
}

extension _AgentWorkspaceFiles on _AgentWorkspaceViewState {
  Widget _filesPane(BuildContext context, bool isDark) {
    if (controller.projectId.value == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Import a folder (sidebar on desktop, Project card above on mobile) —\nits files will appear here and the agent will be jailed to it.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 13, height: 1.6, color: Theme.of(context).hintColor),
          ),
        ),
      );
    }
    return Obx(() {
      final q = _fileFilter.trim().toLowerCase();
      final visibleFiles = q.isEmpty
          ? controller.files.toList()
          : controller.files
              .where((f) => f.toLowerCase().contains(q))
              .toList();
      final root = _buildWsTree(visibleFiles);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: isWide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 280,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
                          children: [
                            _filesHeader(context),
                            _fileSearchField(context),
                            ..._renderWsTree(
                                context, isDark, root.children, 0),
                          ],
                        ),
                      ),
                      const VerticalDivider(width: 1, color: Dt.hairline),
                      Expanded(child: _fileViewerPane(context, isDark)),
                    ],
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
                    children: [
                      _filesHeader(context),
                      _fileSearchField(context),
                      ..._renderWsTree(
                          context, isDark, root.children, 0),
                      if (_openFile != null) ...[
                        const SizedBox(height: 12),
                        // Bounded height: the card's internal Expanded
                        // needs a finite constraint inside the list
                        // (previously collapsed to nothing on phones).
                        SizedBox(
                          height: 430,
                          child: _fileViewerCard(context, isDark, _openFile!),
                        ),
                      ],
                      const SizedBox(height: 16),
                      _changedFilesPane(context, isDark),
                    ],
                  ),
          ),
          if (isWide) _changedFilesPane(context, isDark),
        ],
      );
    });
  }

  Widget _fileSearchField(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: _fileFilterCtrl,
        onChanged: (v) => _refresh(() => _fileFilter = v),
        style: GoogleFonts.firaCode(fontSize: 11.5),
        decoration: InputDecoration(
          isDense: true,
          hintText: 'Filter files…',
          prefixIcon: const Icon(LucideIcons.search, size: 13),
          suffixIcon: _fileFilter.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close, size: 13),
                  onPressed: () {
                    _fileFilterCtrl.clear();
                    _refresh(() => _fileFilter = '');
                  },
                ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }

  Widget _filesHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Text(
            '${controller.files.length} files',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).hintColor),
          ),
          const Spacer(),
          TextButton.icon(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 28),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(LucideIcons.filePlus, size: 13),
            label: const Text('New file', style: TextStyle(fontSize: 11)),
            onPressed: controller.projectId.value == null
                ? null
                : () => _newFileDialog(context),
          ),
        ],
      ),
    );
  }

  Future<void> _newFileDialog(BuildContext context) async {
    final pid = controller.projectId.value;
    if (pid == null) return;
    final ctrl = TextEditingController();
    final path = await Get.dialog<String>(AlertDialog(
      title: const Text('New file'),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        style: GoogleFonts.firaCode(fontSize: 12),
        decoration: const InputDecoration(
          hintText: 'src/components/Button.tsx',
          helperText: 'Relative to the project root',
        ),
        onSubmitted: (v) => Get.back(result: v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Get.back(result: ctrl.text.trim()),
          child: const Text('Create'),
        ),
      ],
    ));
    if (path == null || path.isEmpty) return;
    final err =
        await Get.find<AgentWorkspaceService>().writeFile(pid, path, '');
    if (err != null) {
      AppSnackbar.showTop('Could not create file', err);
      return;
    }
    await controller.refreshFiles();
    await controller.openProjectFile(path);
    _openFile = path;
    _refresh(() {});
  }

  WsFileNode _buildWsTree(List<String> paths) {
    final root = WsFileNode(name: '', path: '', isDir: true);
    for (final path in paths) {
      final parts = path.split('/');
      WsFileNode current = root;
      var currentPath = '';
      for (var i = 0; i < parts.length; i++) {
        final name = parts[i];
        currentPath =
            currentPath.isEmpty ? name : '$currentPath/$name';
        final isLast = i == parts.length - 1;
        var existing = current.children
            .firstWhereOrNull((n) => n.name == name);
        if (existing == null) {
          existing = WsFileNode(
              name: name,
              path: currentPath,
              isDir: !isLast);
          current.children.add(existing);
          current.children.sort((a, b) {
            if (a.isDir != b.isDir) return a.isDir ? -1 : 1;
            return a.name
                .toLowerCase()
                .compareTo(b.name.toLowerCase());
          });
        }
        current = existing;
      }
    }
    return root;
  }

  List<Widget> _renderWsTree(BuildContext context, bool isDark,
      List<WsFileNode> nodes, int depth) {
    final items = <Widget>[];
    for (final node in nodes) {
      final isExpanded =
          _fileFilter.trim().isNotEmpty || _expandedFolders.contains(node.path);
      final changed = controller.changedFiles.contains(node.path);
      items.add(InkWell(
        onTap: () async {
          if (node.isDir) {
            _expandedFolders.contains(node.path)
                ? _expandedFolders.remove(node.path)
                : _expandedFolders.add(node.path);
          } else {
            if (!await _confirmDiscardIfDirty()) return;
            await controller.openProjectFile(node.path);
            _refresh(() {
              _editing = false;
              _editPath = null;
              _editDirty = false;
              _openFile = node.path;
            });
            if (!isWide) _tabs.animateTo(1);
          }
        },
        child: Container(
          height: 34,
          padding: EdgeInsets.only(left: depth * 14.0),
          child: Row(
            children: [
              Icon(
                node.isDir
                    ? (isExpanded
                        ? LucideIcons.chevronDown
                        : LucideIcons.chevronRight)
                    : _fileIconFor(node.path),
                size: node.isDir ? 14 : 15,
                color: node.isDir
                    ? Theme.of(context).hintColor
                    : Dt.accent.withValues(alpha: 0.9),
              ),
              const SizedBox(width: 6),
              if (node.isDir)
                const Icon(LucideIcons.folder,
                    size: 14, color: Color(0xFFF59E0B)),
              if (node.isDir) const SizedBox(width: 6),
              Expanded(
                child: Text(
                  node.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.firaCode(
                    fontSize: 11.5,
                    color: node.path == (_openFile ?? controller.openFile.value)
                        ? Dt.accent
                        : (changed ? Colors.green : null),
                  ),
                ),
              ),
              if (changed)
                Container(
                  margin: const EdgeInsets.only(right: 6),
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                      shape: BoxShape.circle, color: Colors.green),
                ),
              if (!node.isDir)
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: const Icon(LucideIcons.moreVertical, size: 13),
                  onSelected: (v) async {
                    if (v == 'mention') {
                      controller.insertMention(node.path);
                    } else if (v == 'rename') {
                      _renameDialog(context, node.path);
                    } else if (v == 'delete') {
                      _deleteDialog(context, node.path);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                        value: 'mention',
                        child: Text('Mention in prompt',
                            style: TextStyle(fontSize: 13))),
                    PopupMenuItem(
                        value: 'rename',
                        child: Text('Rename',
                            style: TextStyle(fontSize: 13))),
                    PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete',
                            style: TextStyle(
                                fontSize: 13, color: Colors.red))),
                  ],
                ),
            ],
          ),
        ),
      ));
      if (node.isDir && isExpanded) {
        items.addAll(
            _renderWsTree(context, isDark, node.children, depth + 1));
      }
    }
    return items;
  }

  Future<void> _deleteDialog(BuildContext context, String path) async {
    final ok = await Get.dialog<bool>(AlertDialog(
      title: const Text('Delete file?'),
      content: Text('"$path" will be removed.'),
      actions: [
        TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel')),
        FilledButton(
          style:
              FilledButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: () => Get.back(result: true),
          child: const Text('Delete'),
        ),
      ],
    ));
    if (ok != true) return;
    final pid = controller.projectId.value;
    if (pid == null) return;
    await Get.find<AgentWorkspaceService>().deleteFile(pid, path);
    if (_openFile == path || controller.openFile.value == path) {
      controller.openFile.value = null;
      _openFile = null;
    }
    await controller.refreshFiles();
    _refresh(() {});
  }

  Future<void> _renameDialog(BuildContext context, String oldPath) async {
    final ctrl = TextEditingController(text: oldPath);
    final newPath = await Get.dialog<String>(AlertDialog(
      title: const Text('Rename file'),
      content: TextField(
        controller: ctrl,
        style: GoogleFonts.firaCode(fontSize: 12),
        decoration: const InputDecoration(hintText: 'relative/path'),
      ),
      actions: [
        TextButton(
            onPressed: () => Get.back(), child: const Text('Cancel')),
        FilledButton(
            onPressed: () => Get.back(result: ctrl.text.trim()),
            child: const Text('Rename')),
      ],
    ));
    if (newPath == null || newPath.isEmpty || newPath == oldPath) return;
    final pid = controller.projectId.value;
    if (pid == null) return;
    await Get.find<AgentWorkspaceService>()
        .renameFile(pid, oldPath, newPath);
    if (_openFile == oldPath) _openFile = newPath;
    await controller.refreshFiles();
    _refresh(() {});
  }

  // ── Viewer ───────────────────────────────────────────────────────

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

  Widget _changedFilesPane(BuildContext context, bool isDark) {
    return Obx(() {
      final files = controller.changedFiles.toList();
      final cpId = controller.checkpointId.value;
      return Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Dt.accent.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.fileDiff, size: 15, color: Dt.accent),
                const SizedBox(width: 8),
                Text('Changed files',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5, fontWeight: FontWeight.w800)),
                const Spacer(),
                Wrap(
                  spacing: 6,
                  children: [
                    if (files.isNotEmpty)
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 0)),
                        onPressed: controller.running.value
                            ? null
                            : () => controller.undoAll(),
                        child: const Text('Undo all',
                            style: TextStyle(fontSize: 11.5)),
                      ),
                    if (files.isNotEmpty)
                      FilledButton(
                        style: FilledButton.styleFrom(
                            backgroundColor: Dt.accent,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 0)),
                        onPressed: controller.running.value
                            ? null
                            : () => controller.acceptAll(),
                        child: const Text('Accept all',
                            style: TextStyle(fontSize: 11.5)),
                      ),
                    if (cpId != null)
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 0)),
                        onPressed: controller.running.value
                            ? null
                            : () => controller.rollbackCheckpoint(),
                        child: const Text('Rollback',
                            style: TextStyle(fontSize: 11.5)),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (files.isEmpty && cpId == null)
              Text('No changes yet.',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      color: Theme.of(context).hintColor))
            else if (files.isEmpty)
              Text('Working tree matches the checkpoint baseline.',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      color: Theme.of(context).hintColor)),
            for (final f in files) _diffFileCard(context, f, isDark),
          ],
        ),
      );
    });
  }

  Widget _diffFileCard(BuildContext context, String filePath, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FutureBuilder<List<DiffLine>>(
            key: ValueKey('diff-$filePath-${controller.changedFiles.length}'),
            future: _computeDiff(controller, filePath),
            builder: (_, snap) {
              final diffLines = snap.data;
              if (diffLines == null || diffLines.isEmpty) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.grey.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(_fileIconFor(filePath),
                          size: 14, color: Theme.of(context).hintColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(filePath,
                            style: GoogleFonts.firaCode(fontSize: 11.5)),
                      ),
                    ],
                  ),
                );
              }
              return DiffViewer(filePath: filePath, lines: diffLines);
            },
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                icon: const Icon(LucideIcons.maximize2, size: 13),
                label: const Text('Full diff', style: TextStyle(fontSize: 12)),
                onPressed: () async {
                  final lines = await _computeDiff(controller, filePath);
                  if (!context.mounted) return;
                  await showDiffDialog(context,
                      filePath: filePath, lines: lines);
                },
              ),
              TextButton(
                onPressed: controller.running.value
                    ? null
                    : () => controller.undoFile(filePath),
                child: const Text('Undo', style: TextStyle(fontSize: 12)),
              ),
              TextButton(
                onPressed: controller.running.value
                    ? null
                    : () => controller.acceptFile(filePath),
                child: const Text('Accept', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<List<DiffLine>> _computeDiff(
      AgentRunnerController c, String filePath) async {
    try {
      final ws = Get.find<AgentWorkspaceService>();
      final cpId = c.checkpointId.value;
      final pid = c.projectId.value;
      if (cpId == null || pid == null) return const [];
      final oldBytes = await ws.readCheckpointFile(pid, cpId, filePath);
      final oldContent =
          oldBytes != null ? String.fromCharCodes(oldBytes) : '';
      final newContent = await ws.readFile(pid, filePath) ?? '';
      return buildDiffLines(oldContent, newContent);
    } catch (_) {
      return const [];
    }
  }
}

/// Icon for a file path (heuristic by extension).
IconData _fileIconFor(String path) {
  final p = path.toLowerCase();
  if (p.endsWith('.html') || p.endsWith('.htm')) return LucideIcons.globe;
  if (p.endsWith('.css')) return LucideIcons.palette;
  if (p.endsWith('.js') ||
      p.endsWith('.mjs') ||
      p.endsWith('.jsx') ||
      p.endsWith('.ts') ||
      p.endsWith('.tsx')) {
    return LucideIcons.fileCode2;
  }
  if (p.endsWith('.dart')) return LucideIcons.fileCode;
  if (p.endsWith('.json')) return LucideIcons.braces;
  if (p.endsWith('.yaml') || p.endsWith('.yml')) return LucideIcons.settings2;
  if (p.endsWith('.md')) return LucideIcons.fileText;
  if (p.endsWith('.png') || p.endsWith('.jpg') || p.endsWith('.svg')) {
    return LucideIcons.image;
  }
  if (p.endsWith('.php')) return LucideIcons.fileCode2;
  if (p.endsWith('.c') || p.endsWith('.cpp') || p.endsWith('.h')) {
    return LucideIcons.fileCode;
  }
  if (p.endsWith('.py')) return LucideIcons.fileCode;
  if (p.endsWith('.sh')) return LucideIcons.terminal;
  return LucideIcons.file;
}
