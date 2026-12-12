part of '../cubicapp_builder_view.dart';

extension _CubicAppFiles on _CubicAppBuilderViewState {
  Future<void> _exportZip() async {
    if (_generatedFiles.isEmpty) {
      AppSnackbar.showTop('No files to export', 'Generate a project first.');
      return;
    }
    try {
      final archive = Archive();
      for (final entry in _generatedFiles.entries) {
        final bytes = utf8.encode(entry.value);
        archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
      }
      final out = ZipEncoder().encode(archive);
      if (out.isEmpty) throw Exception('ZIP encoder returned nothing.');

      final stamp = DateTime.now().millisecondsSinceEpoch;
      final name = 'cubicapp_$stamp.zip';
      await ExportFile.quickExport(
        bytes: Uint8List.fromList(out),
        fileName: name,
        mimeType: 'application/zip',
        category: 'cubicapp',
      );
      AppSnackbar.showTop('Exported', '$name saved successfully.');
    } catch (e) {
      AppSnackbar.showTop('Export failed', '$e');
    }
  }

  // ─── On-device build + install ─────────────────────────────────────

  CubicAppBuildService get _buildService =>
      Get.isRegistered<CubicAppBuildService>()
          ? Get.find<CubicAppBuildService>()
          : Get.put(CubicAppBuildService());

  ApkInstallerService get _apkInstaller =>
      Get.isRegistered<ApkInstallerService>()
          ? Get.find<ApkInstallerService>()
          : Get.put(ApkInstallerService());

  /// Clear guidance instead of a confusing failure when the on-device
  /// Android toolchain (PRoot sandbox) is not installed yet.
  // ─── Files pane ─────────────────────────────────────────────────────

  Future<Directory> _projectStorageDir() async {
    final base = await AppStorage.cubicAppProjects();
    return Directory(
        '${base.path}${Platform.pathSeparator}${_project.value?.id ?? 'project'}.json');
  }

  Widget _filesPane(BuildContext context, bool isDark) {
    if (_generatedFiles.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Pick a template or describe an app — its Kotlin/XML files will land here.',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13, height: 1.5, color: Theme.of(context).hintColor)),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _backToGallery,
              icon: const Icon(LucideIcons.layoutGrid, size: 15),
              label: const Text('Browse starter templates'),
            ),
          ]),
        ),
      );
    }

    final paths = _generatedFiles.keys.toList()..sort();
    final root = buildCubicAppFileTree(paths);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        // Where the project lives on device (unified CubicLM root).
        FutureBuilder<Directory>(
          future: _projectStorageDir(),
          builder: (context, snap) {
            final path = snap.data?.path;
            if (path == null || path.isEmpty) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: path));
                  AppSnackbar.showTop('Copied path', path,
                      logHistory: false);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: Dt.accent.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border:
                        Border.all(color: Dt.accent.withValues(alpha: 0.25)),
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
                                  color: Theme.of(context).hintColor)),
                        ],
                      ),
                    ),
                    const Icon(LucideIcons.copy,
                        size: 13, color: Dt.accent),
                  ]),
                ),
              ),
            );
          },
        ),
        Row(children: [
          Text('${paths.length} files',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).hintColor)),
          const Spacer(),
          IconButton(
            tooltip: 'Check Gradle dependency updates',
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.refreshCw,
                size: 16, color: Dt.accent),
            onPressed: () => Get.to(() => CubicAppDependencyUpdatesView(
                  files: _generatedFiles,
                  onFileUpdated: (path, content) {
                    _generatedFiles[path] = content;
                    _persist();
                    _refresh(() {});
                  },
                )),
          ),
        ]),
        const SizedBox(height: 8),
        ..._renderTree(context, isDark, root.children, 0, ''),
        if (_openFile != null) ...[
          const SizedBox(height: 16),
          _fileViewer(context, isDark, _openFile!),
        ],
      ],
    );
  }

  List<Widget> _renderTree(BuildContext context, bool isDark,
      List<CubicAppFileNode> nodes, int depth, String prefix) {
    final items = <Widget>[];
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes[i];
      final isLast = i == nodes.length - 1;
      final isExpanded = _expandedFolders.contains(node.path);
      final connector = depth == 0 ? '' : (isLast ? '└── ' : '├── ');

      items.add(
        InkWell(
          onTap: () {
            if (node.isDir) {
              if (isExpanded) {
                _expandedFolders.remove(node.path);
              } else {
                _expandedFolders.add(node.path);
              }
              _refresh(() {});
            } else {
              _refresh(() {
                _openFile = node.path;
                _editingFile = false;
                _editCtrl?.dispose();
                _editCtrl = null;
              });
            }
          },
          child: Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Container(
              height: 36,
              decoration: BoxDecoration(
                color: node.path == _openFile
                    ? Dt.accent.withValues(alpha: 0.08)
                    : Colors.transparent,
              ),
              child: Row(
                children: [
                  if (connector.isNotEmpty)
                    Text('$prefix$connector',
                        style: GoogleFonts.firaCode(
                            fontSize: 11,
                            color: Theme.of(context)
                                .hintColor
                                .withValues(alpha: 0.55))),
                  const SizedBox(width: 8),
                  Icon(
                    node.isDir
                        ? (isExpanded
                            ? LucideIcons.chevronDown
                            : LucideIcons.chevronRight)
                        : _iconForFile(node.path),
                    size: node.isDir ? 14 : 14,
                    color: node.isDir
                        ? Theme.of(context).hintColor
                        : Dt.accent,
                  ),
                  if (node.isDir) ...[
                    const SizedBox(width: 4),
                    const Icon(LucideIcons.folder,
                        size: 14, color: Color(0xFFF59E0B)),
                  ],
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      node.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight:
                            node.isDir ? FontWeight.w600 : FontWeight.w400,
                        color: node.path == _openFile
                            ? Dt.accent
                            : (isDark
                                ? AppColors.textPrimary
                                : Dt.textPrimary),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      if (node.isDir && isExpanded) {
        final childPrefix =
            depth == 0 ? '' : '$prefix${isLast ? '    ' : '│   '}';
        items.addAll(_renderTree(
            context, isDark, node.children, depth + 1, childPrefix));
      }
    }
    return items;
  }

  /// Other project files that reference [path] by class/layout name
  /// (manifest ↔ MainActivity, Kotlin ↔ R.layout.*), capped at 8.
  List<String> _connectedTo(String path) {
    final files = _generatedFiles;
    if (files.isEmpty) return const [];
    final base = path.split('/').last;
    final stem =
        base.contains('.') ? base.substring(0, base.lastIndexOf('.')) : base;
    if (stem.length <= 2) return const [];
    final out = <String>[];
    for (final e in files.entries) {
      if (e.key == path) continue;
      if (e.value.contains(stem)) out.add(e.key);
    }
    out.sort();
    return out.take(8).toList();
  }

  Widget _fileViewer(BuildContext context, bool isDark, String path) {
    final content = _generatedFiles[path] ?? '';
    return Container(
      constraints: const BoxConstraints(maxHeight: 400),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Row(
              children: [
                Icon(_iconForFile(path), size: 12, color: Dt.accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(path.split('/').last,
                      style: GoogleFonts.firaCode(
                          fontSize: 11, color: Colors.white70)),
                ),
                IconButton(
                  tooltip: _viewerWrap ? 'Word wrap on' : 'Word wrap off',
                  icon: const Icon(LucideIcons.wrapText, size: 13),
                  color: _viewerWrap ? Dt.accent : Colors.white54,
                  onPressed: () => _refresh(() => _viewerWrap = !_viewerWrap),
                ),
                IconButton(
                  icon: const Icon(LucideIcons.copy, size: 12),
                  color: Colors.white54,
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: content));
                    AppSnackbar.showTop('Copied', 'File content copied.');
                  },
                ),
                IconButton(
                  tooltip: _editingFile ? 'Save changes' : 'Edit file',
                  icon: Icon(
                      _editingFile ? LucideIcons.check : LucideIcons.pencil,
                      size: 12),
                  color: Colors.white54,
                  onPressed: () {
                    if (_editingFile) {
                      final edited = _editCtrl?.text;
                      if (edited != null && edited != content) {
                        _generatedFiles[path] = edited;
                        _persist();
                        AppSnackbar.showTop('Saved', '$path updated.');
                      }
                      _refresh(() {
                        _editingFile = false;
                        _editCtrl?.dispose();
                        _editCtrl = null;
                      });
                    } else {
                      _refresh(() {
                        _editingFile = true;
                        _editCtrl = SyntaxHighlightingController(
                            text: content, path: path, isDark: true);
                      });
                    }
                  },
                ),
              ],
            ),
          ),
          if (!_editingFile && _connectedTo(path).isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  Text('Connected ',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white54)),
                  for (final cp in _connectedTo(path))
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => _refresh(() {
                          _openFile = cp;
                          _editingFile = false;
                          _editCtrl?.dispose();
                          _editCtrl = null;
                        }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Dt.accent.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(cp.split('/').last,
                              style: GoogleFonts.firaCode(
                                  fontSize: 10, color: Colors.white70)),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
          Expanded(
            child: _editingFile
                ? TextField(
                    controller: _editCtrl,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    style: GoogleFonts.firaCode(
                        fontSize: 11, color: Colors.white70, height: 1.5),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.all(12),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: _viewerWrap
                        ? SelectableText.rich(
                            buildHighlightedSpan(
                                highlight(content, path, isDark: true),
                                fontSize: 11),
                          )
                        : SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: SelectableText.rich(
                              buildHighlightedSpan(
                                  highlight(content, path, isDark: true),
                                  fontSize: 11),
                            ),
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  // ─── Chat pane & Improvements ─────────────────────────────────────

  static const _chatSuggestions = [
    '✨ Add Dark Mode theme',
    '🚀 Add Floating Action Button',
    '🗄️ Setup Room Database',
    '🌐 Add Retrofit API Client',
    '📱 Create Settings Screen',
    '🔒 Integrate Firebase Auth',
    '🎨 Redesign with Material 3',
    '📊 Add Live Data Chart',
  ];

  /// Contextual chips (CubicWeb parity): errors and missing
  /// capabilities first, then the static starter ideas.
  List<String> get _suggestions {
    final out = <String>[];
    final files = _generatedFiles;
    bool hasPath(String n) =>
        files.keys.any((k) => k.toLowerCase().contains(n));
    bool hasContent(String n) =>
        files.values.any((c) => c.toLowerCase().contains(n));
    if (_lastError.value != null) out.add('Fix the generation error');
    if (_lastBuildError.value != null) out.add('Fix the build error');
    if (!hasPath('room') && !hasContent('roomdatabase')) {
      out.add('🗄️ Setup Room Database');
    }
    if (!hasContent('retrofit')) out.add('🌐 Add Retrofit API Client');
    if (!hasContent('issystemindarktheme') && !hasContent('darktheme')) {
      out.add('✨ Add Dark Mode theme');
    }
    if (!hasPath('/nav') && !hasContent('navhost')) {
      out.add('🧭 Add Navigation');
    }
    for (var i = _chatMsgs.length - 1; i >= 0; i--) {
      if (_chatMsgs[i].role == 'user') {
        if (_chatMsgs[i].text.toLowerCase().contains('dark')) {
          out.add('Refine dark mode contrast and colors');
        }
        break;
      }
    }
    for (final s in _chatSuggestions) {
      if (!out.contains(s)) out.add(s);
    }
    return out.take(6).toList();
  }

}
