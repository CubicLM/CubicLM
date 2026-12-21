part of 'agent_workspace_view.dart';

/// One node of the project file tree.
class WsFileNode {
  final String name;
  final String path;
  final bool isDir;
  final List<WsFileNode> children = [];

  WsFileNode({required this.name, required this.path, required this.isDir});
}


extension _AgentWorkspaceTree on _AgentWorkspaceViewState {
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
