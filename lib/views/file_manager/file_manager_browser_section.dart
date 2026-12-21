part of 'file_manager_view.dart';

extension _FileManagerBrowser on _FileManagerViewState {
  String _basename(String path) {
    final norm = path.replaceAll('\\', '/');
    if (norm == '/') return '/';
    final parts = norm.split('/')..removeWhere((p) => p.isEmpty);
    return parts.isEmpty ? norm : parts.last;
  }

  Widget _sortMenu() {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.sort_rounded, size: 20),
      onSelected: (value) {
        if (value == 'toggle_dir') {
          c.toggleSortDesc();
          return;
        }
        c.setSortField(
            FsSortField.values.firstWhere((f) => f.name == value));
      },
      itemBuilder: (_) => [
        for (final field in FsSortField.values)
          PopupMenuItem(
            value: field.name,
            child: Row(
              children: [
                if (c.sortField.value == field)
                  const Icon(Icons.check_rounded, size: 16, color: Dt.accent)
                else
                  const SizedBox(width: 16),
                const SizedBox(width: 6),
                Text('Sort by ${field.name}'),
              ],
            ),
          ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'toggle_dir',
          child: Text(c.sortDesc.value ? 'Descending ↓' : 'Ascending ↑'),
        ),
      ],
    );
  }

  // ── Home ──────────────────────────────────────────────────────────

  Widget _home() {
    return FutureBuilder<List<FmRoot>>(
      future: c.roots(),
      builder: (context, snap) {
        final roots = snap.data ?? const <FmRoot>[];
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            if (c.storageLabel.value.isNotEmpty)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Icon(LucideIcons.database,
                          size: 22, color: Dt.accent),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          c.storageLabel.value,
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            // ── CubicLM home (pinned #1) ─────────────────────────
            // One root for everything CubicLM owns. It sits above
            // every device root because nothing else in this list
            // belongs to the app — projects, models, decks, logs,
            // cache and trash all live inside it, feature by
            // feature, so they are always findable in one place.
            if (roots.isNotEmpty && roots.first.isCubicHome)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                color: Dt.accent.withValues(alpha: 0.08),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: Dt.accent.withValues(alpha: 0.35)),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => c.openPath(roots.first.path),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Dt.accent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(LucideIcons.folderGit2,
                                color: Colors.white, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Text('CubicLM',
                                      style: GoogleFonts.plusJakartaSans(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w900)),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Dt.accent,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text('APP HOME · PINNED',
                                        style: GoogleFonts.plusJakartaSans(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w900,
                                            color: Colors.white)),
                                  ),
                                ]),
                                Text(roots.first.path,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.firaCode(fontSize: 10)),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded,
                              color: Dt.accent),
                        ]),
                        const SizedBox(height: 10),
                        Text(
                          'Every file CubicLM creates lives here — '
                          'CubicWeb Builder projects, CubicApp projects, '
                          'Slide Maker decks, downloaded Models, Chat, '
                          'CubicData, Runtime toolchains, Logs, Cache '
                          'and Trash, each in its own feature folder. '
                          'Open it to see or manage anything the app '
                          'stored, in one place.',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              height: 1.45,
                              color: Theme.of(context).hintColor),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                dense: true,
                leading: const Icon(LucideIcons.database, color: Dt.accent),
                title: Text('Storage Analyzer',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700, fontSize: 13)),
                subtitle:
                    const Text('Usage by type · largest files · duplicates'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Get.to(() => StorageAnalyzerView(
                      onOpenEntry: _openEntry,
                      onTrashPaths: (paths) async => c.deletePaths(paths),
                    )),
              ),
            ),
            Obx(() {
              final trash = c.trashService;
              final count = trash.items.length;
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  dense: true,
                  leading: const Icon(LucideIcons.trash2, color: Dt.accent),
                  title: Text('Trash',
                      style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w700, fontSize: 13)),
                  subtitle: Text(count == 0
                      ? 'Recycle bin is empty'
                      : '$count item(s) · ${formatBytes(trash.totalBytes)}'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Get.to(() => const TrashView()),
                ),
              );
            }),
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                dense: true,
                leading:
                    const Icon(LucideIcons.package, color: Color(0xFF10B981)),
                title: Text('APK Files',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700, fontSize: 13)),
                subtitle: const Text(
                    'Install, share or remove packages on this device'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Get.to(() => ApkManagerView(
                      onTrashPaths: (paths) async => c.deletePaths(paths),
                    )),
              ),
            ),
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                dense: true,
                leading:
                    const Icon(LucideIcons.folderLock, color: Color(0xFF8B5CF6)),
                title: Text('Vault',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700, fontSize: 13)),
                subtitle: const Text(
                    'Password-protected encrypted folder for private files'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Get.to(() => const VaultView()),
              ),
            ),
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                dense: true,
                leading:
                    const Icon(LucideIcons.sparkles, color: Color(0xFFEC4899)),
                title: Text('Junk Cleaner',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700, fontSize: 13)),
                subtitle: const Text(
                    'Find cache, junk and leftover files taking space'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Get.to(() => const JunkCleanerView()),
              ),
            ),
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                dense: true,
                leading:
                    const Icon(LucideIcons.wifi, color: Color(0xFF0EA5E9)),
                title: Text('Wi-Fi Transfer',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700, fontSize: 13)),
                subtitle: const Text(
                    'Send and receive files over your local Wi-Fi'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Get.to(() => const WifiTransferView()),
              ),
            ),
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                dense: true,
                leading:
                    const Icon(LucideIcons.layoutGrid, color: Color(0xFF14B8A6)),
                title: Text('Dual Pane',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700, fontSize: 13)),
                subtitle: const Text(
                    'Two folders side by side — drag between panes to move'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Get.to(() => const FmDualPaneView()),
              ),
            ),
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                dense: true,
                leading: const Icon(LucideIcons.folderArchive,
                    color: Color(0xFFF59E0B)),
                title: Text('Saved Files',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700, fontSize: 13)),
                subtitle: const Text(
                    'System Logs · every export & download with its folder path'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Get.to(
                    () => const LogView(initialTab: LogView.savedFilesTab)),
              ),
            ),
            const SizedBox(height: 12),
            _sectionTitle('Categories'),
            Text(
              'Whole-device media scan — tap to browse matching files',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5, color: Theme.of(context).hintColor),
            ),
            const SizedBox(height: 10),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: MediaQuery.of(context).size.width > 600 ? 3 : 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.1,
              children: [
                for (final kind in const [
                  FsKind.image,
                  FsKind.video,
                  FsKind.audio,
                  FsKind.document,
                  FsKind.archive,
                  FsKind.apk,
                ])
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _openCategory(kind),
                    child: Container(
                      decoration: BoxDecoration(
                        color: _colorFor(_sampleForKind(kind)).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _colorFor(_sampleForKind(kind)).withValues(alpha: 0.25),
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: _colorFor(_sampleForKind(kind)).withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(_iconFor(_sampleForKind(kind)),
                                size: 18, color: _colorFor(_sampleForKind(kind))),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  kindLabel(kind),
                                  style: GoogleFonts.plusJakartaSans(
                                      fontWeight: FontWeight.w700, fontSize: 13),
                                ),
                                Text(
                                  c.categoryCounts.containsKey(kind)
                                      ? '${c.categoryCounts[kind]} files'
                                      : 'Browse',
                                  style: GoogleFonts.firaCode(
                                      fontSize: 10,
                                      color: Theme.of(context).hintColor),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _sectionTitle('Storage'),
            if (snap.connectionState != ConnectionState.done)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              for (final root in roots)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.folder_rounded, color: Dt.accent),
                    title: Text(root.label,
                        style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w700, fontSize: 13)),
                    subtitle: Text(root.path,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.firaCode(fontSize: 10)),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => c.openPath(root.path),
                  ),
                ),
            if (c.permissionNeeded.value) ...[
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                color: Colors.orange.withValues(alpha: 0.12),
                child: ListTile(
                  leading:
                      const Icon(Icons.lock_open_rounded, color: Colors.orange),
                  title: const Text('All files access required'),
                  subtitle: const Text(
                      'Android 11+ needs this to browse shared storage.'),
                  trailing: TextButton(
                    onPressed: c.openSystemPermissionSettings,
                    child: const Text('Grant'),
                  ),
                ),
              ),
            ],
            if (c.bookmarks.isNotEmpty) ...[
              const SizedBox(height: 14),
              _sectionTitle('Bookmarks'),
              for (final path in c.bookmarks)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.bookmark_rounded,
                        color: Dt.accent, size: 20),
                    title: Text(_basename(path)),
                    subtitle: Text(path,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => c.toggleBookmark(path),
                    ),
                    onTap: () => c.openPath(path),
                  ),
                ),
            ],
            if (c.recents.isNotEmpty) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: _sectionTitle('Recent files')),
                  TextButton.icon(
                    onPressed: c.clearRecents,
                    icon: const Icon(LucideIcons.trash2, size: 14),
                    label: const Text('Clear'),
                  ),
                ],
              ),
              for (final path in c.recents.take(8))
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    dense: true,
                    leading: FsThumb(
                      entry: FsEntry(
                        name: _basename(path),
                        path: path,
                        isDir: false,
                        sizeBytes: 0,
                        modified: DateTime.now(),
                      ),
                      size: 40,
                    ),
                    title: Text(_basename(path),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(path,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    onTap: () => _openEntry(FsEntry(
                      name: _basename(path),
                      path: path,
                      isDir: false,
                      sizeBytes: 0,
                      modified: DateTime.now(),
                    )),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
        child: Text(text,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12, fontWeight: FontWeight.w800)),
      );

  Future<void> _openCategory(FsKind kind) async {
    // Whole-device scan (isolate) instead of one conventional folder.
    await c.openCategory(kind);
    if (c.error.value != null && c.entries.isEmpty && mounted) {
      // Controller shows the message inline in the browser; keep the
      // category page open so the user sees why it is empty.
    }
  }

  // ── Browser ───────────────────────────────────────────────────────

  Widget _browser() {
    final items = c.visibleEntries;
    return Column(
      children: [
        if (_tabs.length > 1)
          FmTabBarWidget(
            tabs: _tabs,
            activeTabId: _activeTabId ?? '',
            onSelectTab: _selectTab,
            onCloseTab: _closeTab,
            onNewTab: () => _openInNewTab(''),
          ),
        _breadcrumb(),
        if (c.error.value != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Expanded(
                child: Text(c.error.value!,
                    style: const TextStyle(color: Colors.redAccent)),
              ),
              if (c.permissionNeeded.value)
                TextButton(
                  onPressed: c.openSystemPermissionSettings,
                  child: const Text('Grant access'),
                ),
            ]),
          ),
        if (c.loading.value) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: RefreshIndicator(
            color: Dt.accent,
            onRefresh: c.refresh,
            child: items.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: MediaQuery.sizeOf(context).height * 0.45,
                        child: Center(
                          child: Text(
                            c.loading.value ? 'Loading…' : 'Empty folder',
                            style: GoogleFonts.plusJakartaSans(
                                color: Theme.of(context).hintColor),
                          ),
                        ),
                      ),
                    ],
                  )
                : c.viewMode.value == 'grid'
                    ? _grid(items)
                    : _list(items),
          ),
        ),
      ],
    );
  }

  Widget _breadcrumb() {
    if (c.isCategoryMode) {
      final kind = c.categoryMode.value!;
      return SizedBox(
        height: 38,
        child: Row(
          children: [
            TextButton.icon(
              onPressed: c.openHome,
              icon: const Icon(Icons.home_outlined, size: 16),
              label: const Text('All files'),
            ),
            Text('› ${kindLabel(kind)} · ${c.entries.length} file(s)',
                style: GoogleFonts.firaCode(
                    fontSize: 11, color: Theme.of(context).hintColor)),
          ],
        ),
      );
    }
    final path = c.currentPath.value.replaceAll('\\', '/');
    final parts = path.split('/')..removeWhere((p) => p.isEmpty);
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          for (var i = 0; i < parts.length; i++)
            TextButton(
              style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6)),
              onPressed: () {
                final target = path.startsWith('/')
                    ? '/${parts.take(i + 1).join('/')}'
                    : parts.take(i + 1).join('/');
                c.openPath(target);
              },
              child: Text(
                i == 0 && path.startsWith('/storage/emulated/0')
                    ? (i == 2 ? 'Internal' : parts[i])
                    : parts[i],
                style: GoogleFonts.firaCode(
                    fontSize: 11,
                    color: i == parts.length - 1
                        ? Dt.accent
                        : Theme.of(context).hintColor),
              ),
            ),
        ],
      ),
    );
  }

  Widget _list(List<FsEntry> items) {
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, i) {
        final e = items[i];
        final selected = c.selected.contains(e.path);
        return ListTile(
          dense: true,
          selected: selected,
          leading: c.selected.isNotEmpty
              ? Checkbox(
                  value: selected,
                  onChanged: (_) => c.toggleSelect(e.path),
                )
              : FsThumb(entry: e, size: 42),
          title: Text(e.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13, fontWeight: FontWeight.w600)),
          subtitle: Text(
            e.isDir
                ? formatModified(e.modified)
                : '${formatBytes(e.sizeBytes)} · ${formatModified(e.modified)}',
            style: GoogleFonts.firaCode(fontSize: 10),
          ),
          trailing: _entryMenu(e),
          onTap: () {
            if (c.selected.isNotEmpty) {
              c.toggleSelect(e.path);
            } else {
              _openEntry(e);
            }
          },
          onLongPress: () => c.toggleSelect(e.path),
        );
      },
    );
  }

  Widget _grid(List<FsEntry> items) {
    final width = MediaQuery.of(context).size.width;
    final columns = (width / 170).floor().clamp(2, 6);
    return GridView.builder(
      padding: const EdgeInsets.all(10),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.9,
      ),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final e = items[i];
        final selected = c.selected.contains(e.path);
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            if (c.selected.isNotEmpty) {
              c.toggleSelect(e.path);
            } else {
              _openEntry(e);
            }
          },
          onLongPress: () => c.toggleSelect(e.path),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color:
                    selected ? Dt.accent : Colors.grey.withValues(alpha: 0.2),
              ),
              color: selected ? Dt.accent.withValues(alpha: 0.08) : null,
            ),
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: FsThumb(entry: e, expand: true)),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(
                            e.isDir ? 'Folder' : formatBytes(e.sizeBytes),
                            style: GoogleFonts.firaCode(
                                fontSize: 9.5,
                                color: Theme.of(context).hintColor),
                          ),
                        ],
                      ),
                    ),
                    _entryMenu(e),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
