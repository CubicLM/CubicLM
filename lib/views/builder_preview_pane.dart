/// CubicWeb Builder — Preview pane (output-only WebView,
/// tools bar, fullscreen). Feature file: preview bugs live here.
part of 'agent_ide_view.dart';

extension _AgentIdePreviewPane on _AgentIdeViewState {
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
      // Blurred building overlay + mini terminal box at the bottom —
      // raw terminal output never fills the main preview while building.
      return _buildingPreviewPane(context, isDark, status);
    }
    final url = c.previewUrl.value;
    if (url == null || url.isEmpty) {
      final p = c.project.value;
      // Keep the diagnosis card (with Install-runtime / Recheck actions)
      // visible even when no URL is servable yet.
      return Column(children: [
        Expanded(
          child: Center(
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
          ),
        ),
        _previewDiagnosisCard(context, isDark),
      ]);
    }
    // Preview is output-only: the console/terminal live in their own
    // Console tab, never embedded here.
    return Column(children: [
      if (working) _liveProgressPill(context, isDark, status),
      Expanded(
        child: AgentPreview(
          url: url,
          pickMode: c.elementPickMode.value,
          onConsoleError: (e) => c.onConsoleError(e),
          onElementPicked: (info) => c.onElementPicked(info),
          onToggleFullscreen: _togglePreviewFullscreen,
        ),
      ),
      _previewDiagnosisCard(context, isDark),
      _previewToolsBar(context, isDark),
    ]);
  }

  /// Fullscreen preview: immersive system UI + WebView-only body
  /// (handled at the top of the body Obx in agent_ide_view).
  void _togglePreviewFullscreen() {
    final next = !_previewFullscreen;
    _refresh(() => _previewFullscreen = next);
    if (next) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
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
          btn(LucideIcons.maximize2, 'Full', _previewFullscreen,
              _togglePreviewFullscreen),
        ]),
      );
    });
  }

}
