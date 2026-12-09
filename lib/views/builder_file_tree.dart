/// CubicWeb Builder feature file: builder_file_tree
part of 'agent_ide_view.dart';

extension _AgentIdeFileTree on _AgentIdeViewState {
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
}
