/// CubicWeb Builder feature file: builder_files_pane
part of 'agent_ide_view.dart';

extension _AgentIdeFilesPane on _AgentIdeViewState {
  /// Tap the on-device path chip: copy it + offer File Manager.
  void _openStorageLocation(BuildContext context, String path) {
    Clipboard.setData(ClipboardData(text: path));
    AppSnackbar.showTop('Copied path', path, logHistory: false);
  }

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
          // Where these files live on device (unified CubicLM root).
          FutureBuilder<Directory?>(
            future: c.projectPathDir(),
            builder: (context, snap) {
              final path = snap.data?.path;
              if (path == null || path.isEmpty) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _openStorageLocation(context, path),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: Dt.accent.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: Dt.accent.withValues(alpha: 0.25)),
                    ),
                    child: Row(children: [
                      const Icon(LucideIcons.folderOpen,
                          size: 15, color: Dt.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Stored on this device',
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Dt.accent)),
                            Text(path,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.firaCode(
                                    fontSize: 10,
                                    color:
                                        Theme.of(context).hintColor)),
                          ],
                        ),
                      ),
                      const Icon(LucideIcons.externalLink,
                          size: 13, color: Dt.accent),
                    ]),
                  ),
                ),
              );
            },
          ),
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
}
