part of 'artifact_renderer.dart';

extension _ArtifactLayouts on _ArtifactRendererState {
  Widget _ideLayout(BuildContext context, bool isDark) {
    final ctrl = Get.find<ChatController>();
    final projectId = ctrl.currentProjectId.value;
    final project = ctrl.projects.firstWhereOrNull((p) => p.id == projectId);
    
    return Row(
      children: [
        // File Tree Sidebar
        Container(
          width: 200,
          decoration: BoxDecoration(
            border: Border(right: BorderSide(color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.1))),
          ),
          child: project == null || project.filePaths.isEmpty
              ? const Center(child: Text('No files', style: TextStyle(fontSize: 10)))
              : ListView(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  children: project.filePaths.map((path) {
                    final name = path.split(Platform.pathSeparator).last;
                    final active = ctrl.activeProjectFile.value == path;
                    return ListTile(
                      dense: true,
                      selected: active,
                      selectedTileColor: AppColors.primary.withValues(alpha: 0.1),
                      leading: Icon(LucideIcons.fileCode, size: 14, color: active ? AppColors.primary : Dt.textSecondary),
                      title: Text(name, style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: active ? FontWeight.bold : FontWeight.normal)),
                      onTap: () async {
                        try {
                          final content = await File(path).readAsString();
                          applyState(() {
                            ctrl.activeProjectFile.value = path;
                            _editController.text = content;
                            _isEditing = false;
                            _showPreview = false;
                          });
                        } catch (e) {
                          Get.snackbar('Error', 'Could not read file: $e');
                        }
                      },
                    );
                  }).toList(),
                ),
        ),
        // Editor/Preview Area
        Expanded(
          child: Column(
            children: [
              if (ctrl.activeProjectFile.value == null)
                const Expanded(child: Center(child: Text('Select a file to edit')))
              else ...[
                _tabBar(isDark, ctrl.activeProjectFile.value?.split('.').last),
                Expanded(
                  child: _isEditing
                      ? _editingLayout(context, isDark, _editController.text, ctrl.activeProjectFile.value?.split('.').last)
                      : _body(context, isDark, _editController.text, ctrl.activeProjectFile.value?.split('.').last),
                ),
              ]
            ],
          ),
        ),
      ],
    );
  }

  // ── Split Editor + Live Preview Layout ──────────────────

  Widget _editingLayout(
      BuildContext context, bool isDark, String content, String? type) {
    final canPreview = type == 'html' || type == 'mermaid';
    String editorPref = 'split';
    try {
      if (Get.isRegistered<SettingsController>()) {
        editorPref = Get.find<SettingsController>().codeEditorType.value;
      }
    } catch (_) {}

    return LayoutBuilder(builder: (ctx, constraints) {
      // Wide screens: side-by-side editor + preview if preferred and previewable.
      if (editorPref == 'split' && canPreview && constraints.maxWidth > 600) {
        return Row(
          children: [
            Expanded(child: _editorWithLineNumbers(isDark)),
            VerticalDivider(
                width: 1,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.08)),
            Expanded(child: _livePreview(isDark, type)),
          ],
        );
      }
      // Narrow, plain preference, or non-previewable: editor only.
      return _editorWithLineNumbers(isDark);
    });
  }

  Widget _livePreview(bool isDark, String? type) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.02)
                : Colors.black.withValues(alpha: 0.02),
            border: Border(
              bottom: BorderSide(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.05)
                      : Colors.black.withValues(alpha: 0.05)),
            ),
          ),
          child: Row(
            children: [
              const Icon(LucideIcons.eye, size: 13, color: Dt.textSecondary),
              const SizedBox(width: 6),
              Text('Live Preview',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Dt.textSecondary)),
            ],
          ),
        ),
        Expanded(
          child: InAppWebView(
            initialData: InAppWebViewInitialData(
              data: type == 'mermaid'
                  ? _mermaidHtml(_editController.text, isDark)
                  : _editController.text,
              mimeType: 'text/html',
              encoding: 'utf-8',
            ),
            initialSettings: InAppWebViewSettings(
              transparentBackground: true,
              supportZoom: true,
              javaScriptEnabled: true,
            ),
            onWebViewCreated: (ctrl) => _webController = ctrl,
            onConsoleMessage: (ctrl, msg) {
              if (mounted) {
                applyState(() {
                  _consoleOutput += '${msg.message}\n';
                  _showConsole = true;
                });
              }
            },
          ),
        ),
      ],
    );
  }

  // ── Editor with Line Numbers ────────────────────────────

  Widget _editorWithLineNumbers(bool isDark) {
    return Column(
      children: [
        // Editor toolbar.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.02)
                : Colors.black.withValues(alpha: 0.02),
            border: Border(
              bottom: BorderSide(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.05)
                      : Colors.black.withValues(alpha: 0.05)),
            ),
          ),
          child: Row(
            children: [
              const Icon(LucideIcons.code2, size: 13, color: Dt.textSecondary),
              const SizedBox(width: 6),
              Text('Editor',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Dt.textSecondary)),
              const Spacer(),
              // Bracket auto-close hint.
              Text('Auto-close: () {} [] <>',
                  style: GoogleFonts.firaCode(
                      fontSize: 9, color: Dt.textSecondary)),
            ],
          ),
        ),
        // Editor body with line numbers.
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Line number gutter.
              _LineNumberGutter(
                controller: _editController,
                isDark: isDark,
              ),
              // Vertical separator.
              Container(
                width: 1,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.black.withValues(alpha: 0.05),
              ),
              // Code editor.
              Expanded(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: TextField(
                    controller: _editController,
                    maxLines: null,
                    expands: true,
                    keyboardType: TextInputType.multiline,
                    onChanged: _onCodeChanged,
                    style: GoogleFonts.firaCode(
                      fontSize: 13,
                      height: 1.5,
                      color: isDark ? Colors.white : Dt.textPrimary,
                    ),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      hintText: 'Edit your code here...',
                      hintStyle: GoogleFonts.firaCode(
                        fontSize: 13,
                        color: isDark ? Colors.white38 : Colors.black38,
                      ),
                      isCollapsed: true,
                    ),
                    inputFormatters: [_BracketAutoCloseFormatter()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Console Panel ───────────────────────────────────────

  Widget _consolePanel(bool isDark) {
    return Container(
      height: 120,
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDark
            ? Colors.black.withValues(alpha: 0.3)
            : Colors.black.withValues(alpha: 0.03),
        border: Border(
          top: BorderSide(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.08)),
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                const Icon(LucideIcons.terminal,
                    size: 13, color: Dt.textSecondary),
                const SizedBox(width: 6),
                Text('Console',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Dt.textSecondary)),
                const Spacer(),
                InkWell(
                  onTap: () => applyState(() => _showConsole = false),
                  child: const Icon(LucideIcons.x,
                      size: 14, color: Dt.textSecondary),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: SelectableText(
                _consoleOutput,
                style: GoogleFonts.firaCode(
                    fontSize: 11,
                    color: isDark ? Colors.white70 : Colors.black87),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Ask AI Bar ──────────────────────────────────────────

  Widget _askAiBar(bool isDark) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.primary.withValues(alpha: 0.08)
            : AppColors.primary.withValues(alpha: 0.05),
        border: Border(
          top: BorderSide(color: AppColors.primary.withValues(alpha: 0.2)),
        ),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.sparkles, size: 16, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _askAiCtrl,
              autofocus: true,
              style: GoogleFonts.plusJakartaSans(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'What should I change?',
                hintStyle: GoogleFonts.plusJakartaSans(
                    fontSize: 13, color: Dt.textSecondary),
                border: InputBorder.none,
                isCollapsed: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
              onSubmitted: (_) => _submitAskAi(),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(LucideIcons.x, size: 16),
            visualDensity: VisualDensity.compact,
            onPressed: () => applyState(() {
              _showAskAi = false;
              _askAiCtrl.clear();
            }),
          ),
          IconButton(
            icon: const Icon(LucideIcons.send,
                size: 16, color: AppColors.primary),
            visualDensity: VisualDensity.compact,
            onPressed: _submitAskAi,
          ),
        ],
      ),
    );
  }

  /// Opens the current HTML artifact in a full page (same renderer as
  /// chat code-block previews, with reload / save / share).

  Widget _tabBar(bool isDark, String? type) {
    const canPreview = true;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.05)
                : Colors.black.withValues(alpha: 0.05),
          ),
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SegmentedButton<String>(
            segments: [
              if (canPreview)
                const ButtonSegment(
                    value: 'preview',
                    label: Text('Preview'),
                    icon: Icon(LucideIcons.eye, size: 14)),
              const ButtonSegment(
                  value: 'code',
                  label: Text('Code'),
                  icon: Icon(LucideIcons.code, size: 14)),
              if (widget.versions.length > 1)
                const ButtonSegment(
                    value: 'diff',
                    label: Text('Diff'),
                    icon: Icon(LucideIcons.diff, size: 14)),
              if (type == 'csv' || type == 'table')
                const ButtonSegment(
                    value: 'chart',
                    label: Text('Chart'),
                    icon: Icon(LucideIcons.barChart, size: 14)),
            ],
            selected: {
              _showChart
                  ? 'chart'
                  : (_showDiff ? 'diff' : (_showPreview ? 'preview' : 'code'))
            },
            onSelectionChanged: (s) => applyState(() {
              final val = s.first;
              _showDiff = val == 'diff';
              _showChart = val == 'chart';
              _showPreview = val == 'preview';
            }),
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
          ),
        ),
      ),
    );
  }


  Widget _hbtn({
    required Widget icon,
    required VoidCallback? onPressed,
    required String tooltip,
  }) {
    return IconButton(
      icon: icon,
      onPressed: onPressed,
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _header(
      BuildContext context, bool isDark, String title, String? type) {
    final ctrl = Get.find<ChatController>();
    final hasProject = ctrl.currentProjectId.value != null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.05)
                : Colors.black.withValues(alpha: 0.05),
          ),
        ),
      ),
      child: Row(
        children: [
          if (hasProject)
            _hbtn(
              icon: Icon(_ideMode ? LucideIcons.layout : LucideIcons.folderTree,
                  size: 18,
                  color: _ideMode ? AppColors.primary : Dt.textSecondary),
              onPressed: () => applyState(() => _ideMode = !_ideMode),
              tooltip: _ideMode ? 'Artifact Mode' : 'Project IDE Mode',
            ),
          Icon(_getIcon(type), size: 18, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _ideMode 
                ? (ctrl.activeProjectFile.value?.split(Platform.pathSeparator).last ?? 'Project Explorer')
                : title,
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: isDark ? AppColors.textPrimary : Dt.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (_isEditing) ...[
            if (_editController.selection.isValid &&
                !_editController.selection.isCollapsed)
              _hbtn(
                icon: const Icon(LucideIcons.scissors,
                    size: 18, color: AppColors.primary),
                onPressed: () {
                  final sel = _editController.selection;
                  final text = _editController.text.substring(sel.start, sel.end);
                  applyState(() {
                    _showAskAi = true;
                    _askAiCtrl.text = 'Regarding this selection: "$text"\n\n';
                    _askAiCtrl.selection = TextSelection.collapsed(
                        offset: _askAiCtrl.text.length);
                  });
                },
                tooltip: 'Ask about selection',
              ),
            // Ask AI button.
            _hbtn(
              icon: const Icon(LucideIcons.sparkles,
                  size: 18, color: AppColors.primary),
              onPressed: () => applyState(() => _showAskAi = !_showAskAi),
              tooltip: 'Ask AI to iterate',
            ),
            _hbtn(
              icon: const Icon(LucideIcons.save,
                  size: 20, color: AppColors.success),
              onPressed: _save,
              tooltip: 'Save changes',
            ),
          ] else ...[
            // HTML artifacts open in a full page (games need the space).
            if (type == 'html')
              _hbtn(
                icon: const Icon(LucideIcons.maximize2,
                    size: 18, color: AppColors.primary),
                onPressed: () => _openFullPreview(title),
                tooltip: 'Open full page',
              ),
            _hbtn(
              icon: const Icon(LucideIcons.save,
                  size: 18, color: AppColors.primary),
              onPressed: _syncToDisk,
              tooltip: 'Save to Project Disk',
            ),
            _hbtn(
              icon: const Icon(LucideIcons.copy, size: 18),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: _editController.text));
                Get.snackbar('Copied', 'Artifact content copied to clipboard',
                    snackPosition: SnackPosition.BOTTOM);
              },
              tooltip: 'Copy content',
            ),
            _hbtn(
              icon: const Icon(LucideIcons.download, size: 18),
              onPressed: () => PromptExport.shareAsMarkdown(
                  _editController.text,
                  baseName: title),
              tooltip: 'Download as Markdown',
            ),
            // Ask AI (also available in view mode).
            _hbtn(
              icon: const Icon(LucideIcons.sparkles,
                  size: 18, color: AppColors.primary),
              onPressed: () => applyState(() => _showAskAi = !_showAskAi),
              tooltip: 'Ask AI to iterate',
            ),
            _hbtn(
              icon: const Icon(LucideIcons.edit3, size: 18),
              onPressed: () => applyState(() => _isEditing = true),
              tooltip: 'Edit artifact',
            ),
          ],
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(LucideIcons.x, size: 20),
            onPressed: widget.onClose,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  Widget _historyBar(bool isDark) {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.02)
            : Colors.black.withValues(alpha: 0.02),
      ),
      child: Row(
        children: [
          Text(
            'Version ${_currentIndex + 1} of ${widget.versions.length}',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Dt.textSecondary),
          ),
          const Spacer(),
          IconButton(
            icon: const Icon(LucideIcons.chevronLeft, size: 16),
            onPressed: _currentIndex > 0
                ? () => applyState(() {
                      _currentIndex--;
                      _editController.text =
                          widget.versions[_currentIndex]['content'] ?? '';
                    })
                : null,
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            icon: const Icon(LucideIcons.chevronRight, size: 16),
            onPressed: _currentIndex < widget.versions.length - 1
                ? () => applyState(() {
                      _currentIndex++;
                      _editController.text =
                          widget.versions[_currentIndex]['content'] ?? '';
                    })
                : null,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }


}
