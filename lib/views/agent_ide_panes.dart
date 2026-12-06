/// Preview, dev-tools, terminal, and status panes.
///
/// Split from `agent_ide_view.dart` - behavior is unchanged.
/// Contains: _previewPane(), _devToolsPane(), _devTabBtn(), _terminalPane(), _buildStatusView()
part of 'agent_ide_view.dart';

extension _AgentIdePanes on _AgentIdeViewState {
  Widget _previewPane(BuildContext context, bool isDark, int revision) {
    final status = c.buildStatus.value;
    final working = c.generating.value || c.fixing.value || status != null;
    final live = c.streamingActive.value && c.livePreviewReady.value;

    if (c.project.value == null) {
      // Preview is output-only: templates/recents/model info live on the
      // Chat (home) surface — never in Preview.
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(LucideIcons.monitorOff,
                size: 36, color: Theme.of(context).hintColor),
            const SizedBox(height: 12),
            Text('Nothing to preview yet',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 15, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(
                'Your generated website will appear here once a project '
                'exists. Pick a template or describe your idea in Chat.',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    height: 1.5,
                    color: Theme.of(context).hintColor)),
            const SizedBox(height: 14),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: Dt.accent,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10))),
              onPressed: () => _refresh(() => _tab = 'chat'),
              icon: const Icon(LucideIcons.messageSquare, size: 15),
              label: const Text('Go to Chat'),
            ),
          ]),
        ),
      );
    }
    if (working && !live) {
      return _buildStatusView(context, isDark, status);
    }
    final url = c.previewUrl.value;
    if (url == null || url.isEmpty) {
      final p = c.project.value;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(LucideIcons.monitorOff,
                size: 34, color: Theme.of(context).hintColor),
            const SizedBox(height: 10),
            Text('Preview unavailable.',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13, color: Theme.of(context).hintColor)),
            const SizedBox(height: 4),
            Text('The files are safe. Restart the local preview server.',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5, color: Theme.of(context).hintColor)),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: p == null ? null : () => c.openProject(p),
              icon: const Icon(LucideIcons.refreshCw, size: 15),
              label: const Text('Retry preview'),
            ),
          ]),
        ),
      );
    }
    // Preview is output-only: the console/terminal live in their own
    // Console tab, never embedded here.
    return Column(children: [
      _previewDiagnosisCard(context, isDark),
      if (working) _liveProgressPill(context, isDark, status),
      Expanded(
        child: AgentPreview(
          url: url,
          pickMode: c.elementPickMode.value,
          onConsoleError: (e) => c.onConsoleError(e),
          onElementPicked: (info) => c.onElementPicked(info),
        ),
      ),
      _previewToolsBar(context, isDark),
    ]);
  }

  /// Preview-related AI tools, pinned under the preview in a row:
  /// Magic Polish, Auto-fix toggle, element Inspect, Auto-Test.
  Widget _previewToolsBar(BuildContext context, bool isDark) {
    return Obx(() {
      final busy = c.generating.value || c.fixing.value;
      final picking = c.elementPickMode.value;
      final autoFixOn = c.autoFix.value;

      Widget btn(IconData icon, String label, bool active, VoidCallback? onTap) {
        final enabled = onTap != null;
        final color = !enabled
            ? Theme.of(context).hintColor.withValues(alpha: 0.5)
            : active
                ? Dt.accent
                : (isDark ? Colors.white70 : Dt.textPrimary);
        return Expanded(
          child: InkWell(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                color: active && enabled
                    ? Dt.accent.withValues(alpha: 0.12)
                    : Colors.transparent,
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(height: 3),
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: color)),
              ]),
            ),
          ),
        );
      }

      return Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.surface : Colors.white,
          border: Border(
              top: BorderSide(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Dt.hairline)),
        ),
        child: Row(children: [
          btn(LucideIcons.wand2, 'Polish UI', false,
              busy ? null : () => c.autoPolish()),
          btn(Icons.bolt_rounded, 'Auto-fix ${autoFixOn ? 'ON' : 'OFF'}',
              autoFixOn, () => c.autoFix.value = !autoFixOn),
          btn(LucideIcons.crosshair, picking ? 'Picking…' : 'Inspect',
              picking, () => c.toggleElementPick()),
          btn(LucideIcons.shieldCheck, 'Auto-Test', false,
              busy ? null : () => c.runAutoTest()),
        ]),
      );
    });
  }

  /// Full-height Console|Terminal host for the Console tab.
  Widget _consoleTabPane(BuildContext context, bool isDark) {
    return LayoutBuilder(builder: (_, cons) {
      final h = cons.maxHeight.isFinite ? cons.maxHeight - 28 : 400.0;
      return _devToolsPane(context, isDark, height: h < 200 ? 200 : h);
    });
  }

  Widget _devToolsPane(BuildContext context, bool isDark, {double height = 240}) {
    return Container(
      height: height,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0D0D12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isDark ? Colors.white10 : Dt.hairline),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10)],
      ),
      child: Column(
        children: [
          // DevTools Header/Tabs
          Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.black.withValues(alpha: 0.03),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Row(
              children: [
                _devTabBtn('console', LucideIcons.terminal, 'Console'),
                _devTabBtn('terminal', LucideIcons.command, 'Terminal'),
                const Spacer(),
                if (_devTab == 'console')
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(LucideIcons.trash2, size: 14, color: Colors.grey),
                    onPressed: () => c.clearConsole(),
                  ),
                if (_devTab == 'terminal')
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(LucideIcons.trash2, size: 14, color: Colors.grey),
                    onPressed: () => c.clearTerminal(),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _devTab == 'console' ? _consolePane(context, isDark) : _terminalPane(context, isDark),
          ),
        ],
      ),
    );
  }

  Widget _devTabBtn(String id, IconData icon, String label) {
    final active = _devTab == id;
    return InkWell(
      onTap: () => _refresh(() => _devTab = id),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? Dt.accent : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 12, color: active ? Dt.accent : Colors.grey),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: active ? FontWeight.bold : FontWeight.w500,
                color: active ? Colors.white : Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _terminalPane(BuildContext context, bool isDark) {
    return Column(
      children: [
        Expanded(
          child: Obx(() {
            final lines = c.terminal.toList();
            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: lines.length,
              itemBuilder: (context, i) {
                return Text(
                  lines[i],
                  style: GoogleFonts.firaCode(fontSize: 11, color: _termColor(lines[i])),
                );
              },
            );
          }),
        ),
        // Terminal Input
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.02),
            border: const Border(top: BorderSide(color: Colors.white10)),
          ),
          child: Row(
            children: [
              Obx(() {
                final symbol = c.activeCliId.value != null ? '›' : r'$';
                return Text(
                  symbol,
                  style: const TextStyle(color: Dt.accent, fontWeight: FontWeight.bold),
                );
              }),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _termCtrl,
                  style: GoogleFonts.firaCode(fontSize: 12, color: Colors.white70),
                  decoration: const InputDecoration(
                    hintText: 'Type command or response...',
                    hintStyle: TextStyle(color: Colors.white24, fontSize: 11),
                    border: InputBorder.none,
                    filled: false,
                    isDense: true,
                  ),
                  onSubmitted: (val) {
                    if (val.trim().isNotEmpty) {
                      c.sendStdin(val);
                      _termCtrl.clear();
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatusView(BuildContext context, bool isDark, String? status) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF101014),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Obx(() => c.attachedImage.value != null
            ? Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Dt.accent.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(LucideIcons.image, size: 13, color: Dt.accent),
                  const SizedBox(width: 6),
                  Text('Screenshot attached',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11, color: Dt.accent)),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () => c.clearAttachment(),
                    child:
                        const Icon(LucideIcons.x, size: 12, color: Dt.accent),
                  ),
                ]),
              )
            : const SizedBox.shrink()),
        Row(children: [
          const SizedBox(
            width: 15,
            height: 15,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(status ?? 'Working…',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white)),
          ),
        ]),
        const SizedBox(height: 12),
        Expanded(
          child: Obx(() => ListView.builder(
                itemCount: c.terminal.length > 12 ? 12 : c.terminal.length,
                itemBuilder: (_, i) {
                  final lines = c.terminal.toList();
                  final line =
                      lines[lines.length - (i < lines.length ? i + 1 : 1)];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Text(
                      line,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.firaCode(
                          fontSize: 11, height: 1.5, color: _termColor(line)),
                    ),
                  );
                },
              )),
        ),
        Text('Output appears here when the structure is complete.',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 11, color: const Color(0xFF8E8B85))),
      ]),
    );
  }

  /// First-run home: real starter templates + recent projects + model
  /// readiness. This makes the builder immediately useful instead of a blank
  /// "Preview unavailable" screen.
  Widget _emptyBuilderHome(BuildContext context, bool isDark) {
    final projects = c.projectsOf();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [Color(0xFFF97316), Color(0xFFEA580C)]),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(LucideIcons.globe,
                size: 21, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Build a website',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 19, fontWeight: FontWeight.w800)),
              Text('Start from a template or describe your idea below.',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      color: Theme.of(context).hintColor)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        _modelReadinessCard(context, isDark),
        const SizedBox(height: 14),
        // Scratch entry: no template — describe it below and AI builds
        // the whole site from zero.
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            // Scratch builds happen in Chat: shift there, then focus.
            _refresh(() => _tab = 'chat');
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _askFocus.requestFocus();
            });
            AppSnackbar.showTop('Start from scratch',
                'Describe your website below — AI will build it from zero.',
                logHistory: false);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [Color(0xFF0F766E), Color(0xFF115E59)]),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(children: [
              const Icon(LucideIcons.filePlus, size: 22, color: Colors.white),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Start from Scratch',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white)),
                      Text(
                          'No template — describe your idea below and AI builds it from zero.',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 11.5, color: Colors.white70)),
                    ]),
              ),
              const Icon(LucideIcons.arrowRight,
                  size: 18, color: Colors.white70),
            ]),
          ),
        ),
        const SizedBox(height: 22),
        Row(children: [
          Text('Start from a template',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 14, fontWeight: FontWeight.w800)),
          const Spacer(),
          Text('Works offline',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11, color: Theme.of(context).hintColor)),
        ]),
        const SizedBox(height: 10),
        SizedBox(
          height: 146,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: webTemplates.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final t = webTemplates[i];
              return InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  _refresh(() => _tab = 'preview');
                  c.startFromTemplate(t);
                },
                child: Container(
                  width: 216,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.surface : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Dt.hairline),
                  ),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: t.accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(t.icon, size: 18, color: t.accent),
                        ),
                        const Spacer(),
                        Text(t.name,
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 13.5, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 3),
                        Text(t.tagline,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 10.5,
                                height: 1.35,
                                color: Theme.of(context).hintColor)),
                      ]),
                ),
              );
            },
          ),
        ),
        if (projects.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('Recent projects',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 14, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          for (final p in projects.take(6))
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(LucideIcons.folderGit2, size: 19),
              title: Text(p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13, fontWeight: FontWeight.w600)),
              subtitle: Text(p.framework,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 10.5,
                      color: Theme.of(context).hintColor)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  tooltip: 'Delete project',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(LucideIcons.trash2,
                      size: 16, color: AppColors.error),
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (dctx) => AlertDialog(
                        title: Text('Delete "${p.name}"?'),
                        content: const Text(
                            'This permanently deletes the project and its files. This cannot be undone.'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(dctx, false),
                              child: const Text('Cancel')),
                          FilledButton(
                              style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.error),
                              onPressed: () => Navigator.pop(dctx, true),
                              child: const Text('Delete')),
                        ],
                      ),
                    );
                    if (ok != true) return;
                    await c.deleteProject(p.id);
                    _refresh(() {});
                    AppSnackbar.showTop('Project deleted', p.name,
                        logHistory: false);
                  },
                ),
                const Icon(LucideIcons.arrowUpRight, size: 15),
              ]),
              onTap: () {
                _refresh(() => _tab = 'preview');
                c.openProject(p);
              },
            ),
        ],
        const SizedBox(height: 18),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(LucideIcons.sparkles,
              size: 14, color: Theme.of(context).hintColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
                'Templates are complete HTML projects with live preview. '
                'Connect a model to edit them with AI or generate a new site from scratch.',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    height: 1.5,
                    color: Theme.of(context).hintColor)),
          ),
        ]),
      ]),
    );
  }

  Widget _modelReadinessCard(BuildContext context, bool isDark) {
    final settings = Get.find<SettingsController>();
    return Obx(() {
      final cloud = settings.inferenceMode.value == 'cloud';
      final label = builderModelLabel();
      var ready = false;
      if (cloud) {
        try {
          ready = Get.find<CloudService>().isConfigured;
        } catch (_) {}
      } else {
        try {
          ready = Get.find<InferenceService>().isModelLoaded.value;
        } catch (_) {}
      }
      return InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => showModelSwitcherSheet(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            color: (ready ? AppColors.success : const Color(0xFFF59E0B))
                .withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: (ready ? AppColors.success : const Color(0xFFF59E0B))
                    .withValues(alpha: 0.28)),
          ),
          child: Row(children: [
            Icon(ready ? LucideIcons.checkCircle2 : LucideIcons.plugZap,
                size: 16,
                color:
                    ready ? AppColors.success : const Color(0xFFF59E0B)),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                  ready
                      ? 'AI ready · $label'
                      : 'No model connected — templates still work',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
            ),
            Text('Change',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Dt.accent)),
          ]),
        ),
      );
    });
  }

  Widget _errorBanner(BuildContext context, bool isDark) {
    final raw = c.lastError.value;
    if (raw == null || raw.trim().isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 2),
      padding: const EdgeInsets.fromLTRB(12, 9, 6, 9),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(LucideIcons.alertTriangle,
            size: 15, color: AppColors.error),
        const SizedBox(width: 8),
        Expanded(
          child: Text(_friendlyError(raw),
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12, height: 1.4, color: AppColors.error)),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: 'Dismiss',
          icon: const Icon(LucideIcons.x, size: 14),
          onPressed: () => c.lastError.value = null,
        ),
      ]),
    );
  }
}
