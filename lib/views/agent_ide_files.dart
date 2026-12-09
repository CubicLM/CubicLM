/// Files pane, tree, console, editor, and file helpers.
///
/// Split from `agent_ide_view.dart` - behavior is unchanged.
/// Contains: _tabBar(), _filesPane(), _buildFileTree(), _renderTree(), _consolePane(), _logColor()
///   _fileSkeleton(), _iconFor(), _allFilePaths(), _fileEditor()
part of 'agent_ide_view.dart';

extension _AgentIdeFiles on _AgentIdeViewState {
  Widget _tabBar(BuildContext context, bool isDark) {
    return Obx(() {
      if (_openTabs.isEmpty) return const SizedBox.shrink();
      return Container(
        height: 38,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF16161E) : const Color(0xFFF3F4F6),
          border: Border(
            bottom: BorderSide(
              color: isDark ? Colors.white10 : Dt.hairline,
            ),
          ),
        ),
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          itemCount: _openTabs.length,
          itemBuilder: (context, i) {
            final path = _openTabs[i];
            final active = path == _openFile;
            final name = path.split('/').last;

            return InkWell(
              onTap: () => _refresh(() => _openFile = path),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: active
                      ? (isDark ? AppColors.surface : Colors.white)
                      : Colors.transparent,
                  border: Border(
                    right: BorderSide(color: isDark ? Colors.white10 : Dt.hairline),
                    bottom: BorderSide(
                      color: active ? Dt.accent : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _fileBadge(path, size: 14),
                    const SizedBox(width: 8),
                    Text(
                      name,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: active
                            ? (isDark ? Colors.white : Colors.black87)
                            : Colors.grey,
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () {
                        _openTabs.removeAt(i);
                        if (active) {
                          _refresh(() => _openFile = _openTabs.isNotEmpty ? _openTabs.last : null);
                        }
                      },
                      child: Icon(LucideIcons.x,
                          size: 12, color: active ? Dt.accent : Colors.grey),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    });
  }

  Widget _filesPane(BuildContext context, bool isDark) {
    if (c.project.value == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(
              'Start a template or describe a site — its files will land here.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  height: 1.5,
                  color: Theme.of(context).hintColor),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _refresh(() => _tab = 'preview'),
              icon: const Icon(LucideIcons.layoutTemplate, size: 15),
              label: const Text('Browse starter templates'),
            ),
          ]),
        ),
      );
    }
    return Obx(() {
      final paths = _allFilePaths();
      final root = _buildFileTree(paths);
      final extra =
          c.streamingFiles.keys.where((k) => !c.files.contains(k)).length;
      final total = c.files.length + extra;

      // Editor-first: an opened file takes the whole pane with a clear
      // way back to the tree — manual editing must never be buried
      // below the file list.
      if (_openFile != null) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 12, 0),
              child: Row(children: [
                TextButton.icon(
                  onPressed: () => _refresh(() => _openFile = null),
                  icon: const Icon(LucideIcons.arrowLeft, size: 16),
                  label: const Text('All files'),
                ),
                const Spacer(),
                Text(
                  extra > 0 ? '$total files ($extra writing…)' : '$total files',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).hintColor),
                ),
              ]),
            ),
            if (_openTabs.isNotEmpty) _tabBar(context, isDark),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: _fileEditor(context, isDark, _openFile!),
              ),
            ),
          ],
        );
      }

      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          // Header: count + icon actions only — the labeled buttons
          // overflowed by 39px with the New file/folder actions in.
          Row(children: [
            Expanded(
              child: Text(
                  extra > 0 ? '$total files ($extra writing…)' : '$total files',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).hintColor)),
            ),
            IconButton(
              tooltip: 'Search Content',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              padding: EdgeInsets.zero,
              icon: const Icon(LucideIcons.search, size: 17),
              onPressed: () => _showGlobalSearch(context, isDark),
            ),
            IconButton(
              tooltip: 'Gen Asset',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              padding: EdgeInsets.zero,
              icon: const Icon(LucideIcons.sparkles, size: 17),
              onPressed: () => _showAssetGenDialog(context, isDark),
            ),
            IconButton(
              tooltip: 'Add',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              padding: EdgeInsets.zero,
              icon: const Icon(LucideIcons.plus, size: 17),
              onPressed: () => showAddDialog(context, isDark,
                  onPickFile: (p) => _openFileTab(p ?? '')),
            ),
            IconButton(
              tooltip: 'New file',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              padding: EdgeInsets.zero,
              icon: const Icon(LucideIcons.filePlus2, size: 17),
              onPressed: () => _showCreateFileDialog(context, isDark),
            ),
            IconButton(
              tooltip: 'New folder',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              padding: EdgeInsets.zero,
              icon: const Icon(LucideIcons.folderPlus, size: 17),
              onPressed: () => _showCreateFolderDialog(context, isDark),
            ),
          ]),
          TextField(
            decoration: InputDecoration(
              hintText: 'Search in code…',
              isDense: true,
              prefixIcon: const Icon(LucideIcons.search, size: 16),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
            onSubmitted: (q) => showSearchResults(context, isDark, q,
                onPickFile: (p) => _openFileTab(p ?? '')),
          ),
          const SizedBox(height: 12),
          Text(
            'Tap a file (or its ⋮ menu → Edit) to open the editor.',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 11, color: Theme.of(context).hintColor),
          ),
          const SizedBox(height: 8),
          if (c.generating.value && paths.isEmpty)
            ...List.generate(5, (i) => _fileSkeleton(isDark))
          else
            ..._renderTree(context, isDark, root.children, 0),
          if (_openTabs.isNotEmpty) ...[
            const SizedBox(height: 16),
            _tabBar(context, isDark),
          ],
        ],
      );
    });
  }

  Future<void> _showCreateFileDialog(BuildContext context, bool isDark) async {
    final p = c.project.value;
    if (p == null) return;
    final ctrl = TextEditingController();
    final name = await Get.dialog<String>(
      AlertDialog(
        title: const Text('New file'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'e.g. pages/about.html',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (_) => Get.back(result: ctrl.text.trim()),
        ),
        actions: [
          TextButton(
              onPressed: () => Get.back(), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Get.back(result: ctrl.text.trim()),
              child: const Text('Create')),
        ],
      ),
    );
    // Dispose AFTER the pop animation settles — disposing while the
    // dialog's TextField is still attached trips framework asserts.
    Future.delayed(const Duration(milliseconds: 400), ctrl.dispose);
    if (name == null || name.isEmpty) return;
    final ws = Get.find<AgentWorkspaceService>();
    final err = await ws.writeFile(p.id, name, '');
    if (err != null) {
      AppSnackbar.showTop('Could not create file', err);
      return;
    }
    await c.notifyFilesChanged();
    _openFileTab(name);
  }

  Future<void> _showCreateFolderDialog(
      BuildContext context, bool isDark) async {
    final p = c.project.value;
    if (p == null) return;
    final ctrl = TextEditingController();
    final name = await Get.dialog<String>(
      AlertDialog(
        title: const Text('New folder'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'e.g. components/cards',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (_) => Get.back(result: ctrl.text.trim()),
        ),
        actions: [
          TextButton(
              onPressed: () => Get.back(), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Get.back(result: ctrl.text.trim()),
              child: const Text('Create')),
        ],
      ),
    );
    Future.delayed(const Duration(milliseconds: 400), ctrl.dispose);
    if (name == null || name.isEmpty) return;
    final ws = Get.find<AgentWorkspaceService>();
    final err = await ws.createDirectory(p.id, name);
    if (err != null) {
      AppSnackbar.showTop('Could not create folder', err);
      return;
    }
    // Empty dirs are invisible to the file list — keep folder alive.
    await ws.writeFile(p.id, '$name/.gitkeep', '');
    await c.notifyFilesChanged();
    AppSnackbar.showTop('Folder created', name, logHistory: false);
  }

  FileNode _buildFileTree(List<String> paths) {
    final root = FileNode(name: '', path: '', isDir: true, children: []);
    for (final path in paths) {
      final parts = path.split('/');
      FileNode current = root;
      String currentPath = '';
      for (int i = 0; i < parts.length; i++) {
        final name = parts[i];
        currentPath = currentPath.isEmpty ? name : '$currentPath/$name';
        final isLast = i == parts.length - 1;
        var existing = current.children.firstWhereOrNull((n) => n.name == name);
        if (existing == null) {
          existing = FileNode(
            name: name,
            path: currentPath,
            isDir: !isLast,
            children: [],
          );
          current.children.add(existing);
          current.children.sort((a, b) {
            if (a.isDir != b.isDir) return a.isDir ? -1 : 1;
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });
        }
        current = existing;
      }
    }
    return root;
  }

  List<Widget> _renderTree(
      BuildContext context, bool isDark, List<FileNode> nodes, int depth,
      [List<bool> ancestorsHasNext = const []]) {
    final items = <Widget>[];
    for (var idx = 0; idx < nodes.length; idx++) {
      final node = nodes[idx];
      final isLast = idx == nodes.length - 1;
      final isExpanded = _expandedFolders.contains(node.path);
      final isWriting = c.streamingFiles.containsKey(node.path);

      items.add(
        InkWell(
          onTap: () {
            if (node.isDir) {
              if (isExpanded) {
                _expandedFolders.remove(node.path);
              } else {
                _expandedFolders.add(node.path);
              }
            } else {
              _openFileTab(node.path);
            }
          },
          child: SizedBox(
              height: 38,
              child: Row(
                children: [
                  // Box-drawing guides (├ └ │): verticals continue
                  // past ancestors that have more siblings below.
                  for (var d = 0; d < depth; d++)
                    SizedBox(
                      width: 16,
                      height: 38,
                      child: Stack(children: [
                        if (d == depth - 1) ...[
                          Positioned(
                            left: 0,
                            top: 18.5,
                            child: Container(
                              width: 16,
                              height: 1,
                              color: Theme.of(context)
                                  .dividerColor
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            top: 0,
                            child: Container(
                              width: 1,
                              height: isLast ? 19 : 38,
                              color: Theme.of(context)
                                  .dividerColor
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                        ] else if (d < ancestorsHasNext.length &&
                            ancestorsHasNext[d])
                          Positioned(
                            left: 0,
                            top: 0,
                            bottom: 0,
                            child: Container(
                              width: 1,
                              color: Theme.of(context)
                                  .dividerColor
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                      ]),
                    ),
                  const SizedBox(width: 8),
                  if (node.isDir)
                    Icon(
                      isExpanded
                          ? LucideIcons.chevronDown
                          : LucideIcons.chevronRight,
                      size: 14,
                      color: Theme.of(context).hintColor,
                    )
                  else
                    _fileBadge(node.path, size: 16),
                  const SizedBox(width: 8),
                  if (node.isDir)
                    const Icon(LucideIcons.folder, size: 16, color: Color(0xFFF59E0B)),
                  if (node.isDir) const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      node.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: node.isDir ? FontWeight.w600 : FontWeight.w400,
                        color: node.path == _openFile ? Dt.accent : (isDark ? AppColors.textPrimary : Dt.textPrimary),
                      ),
                    ),
                  ),
                  if (isWriting)
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Dt.accent,
                      ),
                    ),
                  if (!node.isDir)
                    PopupMenuButton<String>(
                      icon: const Icon(LucideIcons.moreVertical, size: 14),
                      onSelected: (v) async {
                        if (v == 'update-deps') {
                          Get.to(() => const DependencyUpdatesView(),
                              transition: Transition.rightToLeft,
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic);
                        } else if (v == 'edit') {
                          _openFileTab(node.path);
                        } else if (v == 'delete') {
                          final ok = await Get.dialog<bool>(AlertDialog(
                            title: const Text('Delete file?'),
                            content: Text('"${node.path}" will be removed.'),
                            actions: [
                              TextButton(
                                  onPressed: () => Get.back(result: false),
                                  child: const Text('Cancel')),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.error),
                                onPressed: () => Get.back(result: true),
                                child: const Text('Delete'),
                              ),
                            ],
                          ));
                          if (ok != true) return;
                          final ws = Get.find<AgentWorkspaceService>();
                          await ws.deleteFile(c.project.value!.id, node.path);
                          if (_openFile == node.path) {
                            _refresh(() => _openFile = null);
                          }
                          await c.notifyFilesChanged();
                        } else if (v == 'rename') {
                          showRenameDialog(context, isDark, node.path,
                              openFile: _openFile,
                              onPickFile: (p) => _openFileTab(p ?? ''));
                        }
                      },
                      itemBuilder: (_) => [
                        if (node.name == 'package.json' ||
                            node.name == 'requirements.txt')
                          const PopupMenuItem(
                              value: 'update-deps',
                              child: Text('Check for updates…',
                                  style: TextStyle(fontSize: 14))),
                        const PopupMenuItem(
                            value: 'edit',
                            child: Text('Edit file',
                                style: TextStyle(fontSize: 14))),
                        const PopupMenuItem(
                            value: 'rename',
                            child: Text('Rename', style: TextStyle(fontSize: 14))),
                        const PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete',
                                style: TextStyle(
                                    fontSize: 14, color: AppColors.error))),
                      ],
                    ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
        ),
      );

      if (node.isDir && isExpanded) {
        items.addAll(_renderTree(context, isDark, node.children, depth + 1,
            [...ancestorsHasNext, !isLast]));
      }
    }
    return items;
  }

  Widget _consolePane(BuildContext context, bool isDark) {
    return Obx(() {
      if (c.consoleBuffer.isEmpty) {
        return Center(
          child: Text('No logs captured yet.', style: TextStyle(color: Theme.of(context).hintColor, fontSize: 11)),
        );
      }
      return ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: c.consoleBuffer.length,
        itemBuilder: (context, i) {
          final log = c.consoleBuffer[i];
          final level = log['level'].toString().toLowerCase();
          final color = _logColor(level);
          final isError = level == 'error';

          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.05))),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '[$level]',
                  style: GoogleFonts.firaCode(fontSize: 10, fontWeight: FontWeight.bold, color: color),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SelectableText(
                    log['message'],
                    style: GoogleFonts.firaCode(fontSize: 11, color: isDark ? Colors.white70 : Colors.black87),
                  ),
                ),
                if (isError)
                  Tooltip(
                    message: 'Fix this error with AI',
                    child: InkWell(
                      onTap: () {
                        c.consoleError.value = log['message'];
                        c.repairFromError();
                      },
                      child: const Icon(LucideIcons.sparkles, size: 14, color: Dt.accent),
                    ),
                  ),
              ],
            ),
          );
        },
      );
    });
  }

  Color _logColor(String level) {
    switch (level.toLowerCase()) {
      case 'error':
        return Colors.redAccent;
      case 'warning':
        return Colors.orangeAccent;
      case 'debug':
        return Colors.blueAccent;
      default:
        return Colors.grey;
    }
  }

  Widget _fileSkeleton(bool isDark) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Container(width: 14, height: 14, decoration: BoxDecoration(color: isDark ? Colors.white10 : Colors.black12, shape: BoxShape.circle)),
          const SizedBox(width: 12),
          Container(width: 120, height: 12, decoration: BoxDecoration(color: isDark ? Colors.white10 : Colors.black12, borderRadius: BorderRadius.circular(4))),
        ],
      ),
    );
  }

  IconData _iconFor(String path) {
    final p = path.toLowerCase();
    if (p.endsWith('.html') || p.endsWith('.htm')) {
      return LucideIcons.globe;
    }
    if (p.endsWith('.css')) return LucideIcons.palette;
    if (p.endsWith('.js') || p.endsWith('.jsx') || p.endsWith('.ts')) {
      return LucideIcons.fileCode2;
    }
    if (p.endsWith('.json')) return LucideIcons.braces;
    if (p.endsWith('.md')) return LucideIcons.fileText;
    if (p.endsWith('.png') || p.endsWith('.jpg') || p.endsWith('.svg')) {
      return LucideIcons.image;
    }
    return LucideIcons.file;
  }

  /// Real brand icon (Simple Icons) or letter badge per language /
  /// framework, like VS Code's file-icon themes.
  Widget _fileBadge(String path, {double size = 16}) {
    final p = path.toLowerCase();
    FrameworkIcon? brand;
    String? letters;
    Color? badgeColor;
    if (p.endsWith('package-lock.json') || p.endsWith('package.json')) {
      brand = const FrameworkIcon(SimpleIcons.npm, Color(0xFFCB3837));
    } else if (p.endsWith('.vue')) {
      brand = frameworkIcons['Vue 3'];
    } else if (p.endsWith('.svelte')) {
      brand = frameworkIcons['SvelteKit'];
    } else if (p.endsWith('.astro')) {
      brand = frameworkIcons['Astro'];
    } else if (p.endsWith('.php')) {
      brand = frameworkIcons['PHP'];
    } else if (p.endsWith('.py')) {
      brand = frameworkIcons['Python (Flask)'];
    } else if (p.endsWith('.jsx') || p.endsWith('.tsx')) {
      brand = const FrameworkIcon(SimpleIcons.react, Color(0xFF61DAFB));
    } else if (p.endsWith('.html') || p.endsWith('.htm') || p.endsWith('.xhtml')) {
      brand = frameworkIcons['Single HTML'];
    } else if (p.endsWith('.css') || p.endsWith('.scss')) {
      brand = const FrameworkIcon(SimpleIcons.css, Color(0xFF1572B6));
    } else if (p.endsWith('.js') || p.endsWith('.mjs') || p.endsWith('.cjs')) {
      brand = frameworkIcons['HTML + CSS + JS'];
    } else if (p.endsWith('.ts') || p.endsWith('.mts') || p.endsWith('.cts')) {
      letters = 'TS';
      badgeColor = const Color(0xFF3178C6);
    } else if (p.endsWith('.json')) {
      letters = '{}';
      badgeColor = const Color(0xFFCB9206);
    } else if (p.endsWith('.md') || p.endsWith('.markdown')) {
      letters = 'M↓';
      badgeColor = const Color(0xFF6B7280);
    } else if (p.endsWith('.dart')) {
      brand = const FrameworkIcon(SimpleIcons.dart, Color(0xFF0175C2));
    }
    if (brand != null) {
      return Icon(brand.icon, size: size, color: brand.color);
    }
    if (letters != null) {
      return Container(
        width: size + 2,
        height: size + 2,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: badgeColor,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(letters,
            style: TextStyle(
                color: Colors.white,
                fontSize: size * 0.52,
                fontWeight: FontWeight.w800,
                height: 1)),
      );
    }
    return Icon(_iconFor(path), size: size, color: Dt.accent);
  }

  List<String> _allFilePaths() {
    final out = [...c.files];
    for (final k in c.streamingFiles.keys) {
      if (!out.contains(k)) out.add(k);
    }
    return out;
  }

  /// Local files referenced from [fromPath]'s content (imports,
  /// src/href, css url()). Resolution mirrors the template audit.
  List<String> _refsIn(String fromPath, String content, List<String> all) {
    final refs = <String>{};
    final dir = fromPath.contains('/')
        ? fromPath.substring(0, fromPath.lastIndexOf('/'))
        : '';
    void consider(String raw) {
      var r = raw.split('?').first.split('#').first.trim();
      if (r.isEmpty ||
          r.startsWith('http') ||
          r.startsWith('data:') ||
          r.startsWith('#')) {
        return;
      }
      if (r.startsWith('/')) r = r.substring(1);
      final parts = <String>[];
      for (final seg in (dir.isEmpty ? r : '$dir/$r').split('/')) {
        if (seg.isEmpty || seg == '.') continue;
        if (seg == '..') {
          if (parts.isNotEmpty) parts.removeLast();
          continue;
        }
        parts.add(seg);
      }
      final base = parts.join('/');
      const exts = ['', '.js', '.jsx', '.ts', '.tsx', '.vue', '.svelte', '.css', '.json'];
      for (final e in exts) {
        final cand = '$base$e';
        if (cand != fromPath && all.contains(cand)) {
          refs.add(cand);
          return;
        }
      }
      for (final e in exts) {
        final cand = '$base/index$e';
        if (all.contains(cand)) {
          refs.add(cand);
          return;
        }
      }
    }

    for (final m in RegExp(r'''(?:from\s+|import\s+|require\()['"]([^'"]+)['"]''')
        .allMatches(content)) {
      consider(m.group(1)!);
    }
    for (final m in RegExp(r'''(?:src|href)=["']([^"']+)["']''')
        .allMatches(content)) {
      consider(m.group(1)!);
    }
    for (final m in RegExp(r'''url\(([^)]+)\)''').allMatches(content)) {
      consider(m.group(1)!.replaceAll("'", '').replaceAll('"', '').trim());
    }
    return refs.toList();
  }

  Future<List<String>> _incomingRefs(String target, List<String> all) async {
    final out = <String>[];
    var scanned = 0;
    for (final p in all) {
      if (p == target || scanned++ > 40) continue;
      if (p.endsWith('package-lock.json')) continue;
      try {
        final content = await c.readFile(p);
        if (content != null && _refsIn(p, content, all).contains(target)) {
          out.add(p);
        }
      } catch (_) {}
    }
    return out;
  }

  /// "Connected files" strip under the editor: outgoing references
  /// (accent chips) and incoming references (grey chips). Tap to open.
  Widget _connectionsBar(
      BuildContext context, bool isDark, String path, String content) {
    final all = _allFilePaths();
    final outgoing = _refsIn(path, content, all);
    return FutureBuilder<List<String>>(
      key: ValueKey('conn-$path-${c.revision.value}'),
      future: _incomingRefs(path, all),
      builder: (_, snap) {
        final incoming = snap.data ?? const <String>[];
        if (outgoing.isEmpty && incoming.isEmpty) {
          return const SizedBox.shrink();
        }
        Widget chip(String p, bool isOut) {
          final dir = p.contains('/')
              ? p.substring(0, p.lastIndexOf('/'))
              : '';
          return InkWell(
            onTap: () => _openFileTab(p),
            borderRadius: BorderRadius.circular(999),
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isOut
                    ? Dt.accent.withValues(alpha: 0.12)
                    : (isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF3F4F6)),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                    color: isOut
                        ? Dt.accent.withValues(alpha: 0.45)
                        : (isDark ? Colors.white10 : Dt.hairline)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                _fileBadge(p, size: 14),
                const SizedBox(width: 6),
                Text(p.split('/').last,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5, fontWeight: FontWeight.w700)),
                if (dir.isNotEmpty)
                  Text(' · $dir',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 10,
                          color: Theme.of(context).hintColor)),
              ]),
            ),
          );
        }

        return Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surface : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: isDark ? Colors.white10 : Dt.hairline),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 5, right: 10),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(LucideIcons.link2,
                      size: 13, color: Dt.accent.withValues(alpha: 0.8)),
                  const SizedBox(width: 5),
                  Text('Connected',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Theme.of(context).hintColor)),
                ]),
              ),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final p in outgoing) chip(p, true),
                    for (final p in incoming) chip(p, false),
                  ]),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _fileEditor(BuildContext context, bool isDark, String path) {
    if (c.streamingActive.value && c.streamingFiles.containsKey(path)) {
      return StreamingFileCard(
          path: path, isDark: isDark, themeId: c.codeTheme.value);
    }
    // Cache the load future per path+revision: Obx builders re-run on
    // unrelated rebuilds (keyboard insets!), and a fresh future would
    // reset this FutureBuilder to its spinner, disposing the editor
    // (and its text focus) mid-typing.
    final cacheKey = '$path@${c.revision.value}';
    if (_editorFutureKey != cacheKey) {
      _editorFutureKey = cacheKey;
      _editorFuture = c.readFile(path);
    }
    return FutureBuilder<String?>(
      key: ValueKey('editor-$path-${c.revision.value}'),
      future: _editorFuture,
      builder: (_, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(
                child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))),
          );
        }
        final content = snap.data ?? '';
        return Column(
          children: [
            Expanded(
              child: FileEditorCard(
                key: ValueKey('card-$path'),
                path: path,
                // Minified AI/template output is re-indented for readability;
                // save writes back what the user sees.
                initial: prettyCode(content, path),
                isDark: isDark,
                fillHeight: true,
                wordWrap: c.wordWrap.value,
                themeId: c.codeTheme.value,
              ),
            ),
            _connectionsBar(context, isDark, path, content),
          ],
        );
      },
    );
  }
}

