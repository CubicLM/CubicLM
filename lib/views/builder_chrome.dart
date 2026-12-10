/// CubicWeb Builder — Chrome (pane header + Home/Preview/Files/
/// Chat tab switch).
part of 'agent_ide_view.dart';

extension _AgentIdeChrome on _AgentIdeViewState {
  Widget _paneHeader(
      BuildContext context, bool isDark, String label, Widget? trailing) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 0, 10, 0),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface : Colors.white,
        border: Border(
          bottom: BorderSide(
            color: isDark ? Colors.white.withValues(alpha: 0.07) : Dt.hairline,
          ),
        ),
      ),
      child: Row(children: [
        if (label == 'LIVE PREVIEW')
          Obx(() => Container(
                width: 7,
                height: 7,
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color:
                      c.livePreviewReady.value ? AppColors.success : Dt.accent,
                ),
              )),
        Text(label,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
                color: Theme.of(context).hintColor)),
        if (label == 'CHAT') ...[
          const Spacer(),
          Obx(() {
            if (c.pendingChanges.isEmpty) return const SizedBox.shrink();
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(
                  onPressed: () => c.pendingChanges.clear(),
                  child: const Text('Discard', style: TextStyle(fontSize: 11, color: Colors.redAccent)),
                ),
                TextButton(
                  onPressed: () => Get.to(() => DiffView(isDark: isDark, fullPage: true)),
                  child: const Text('View', style: TextStyle(fontSize: 11)),
                ),
                const SizedBox(width: 4),
                FilledButton(
                  onPressed: () => c.applyPendingChanges(),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: Dt.accent,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                  ),
                  child: const Text('Apply Changes', style: TextStyle(fontSize: 11)),
                ),
              ],
            );
          }),
        ],
        if (trailing != null) ...[
          const SizedBox(width: 12),
          Expanded(child: trailing),
        ],
      ]),
    );
  }

  Widget _tabSwitch(BuildContext context, bool isDark) {
    return _workspaceTabs(context, isDark, fullWidth: true);
  }

  Widget _workspaceTabs(BuildContext context, bool isDark,
      {bool fullWidth = false, bool includeChat = true}) {
    final effectiveTab = (!includeChat && _tab == 'chat') ? 'preview' : _tab;
    final tabs = [
      {'id': 'home', 'label': 'Home', 'icon': LucideIcons.home},
      {'id': 'preview', 'label': 'Preview', 'icon': LucideIcons.eye},
      {'id': 'files', 'label': 'Files', 'icon': LucideIcons.folderOpen},
      if (includeChat)
        {'id': 'chat', 'label': 'Chat', 'icon': LucideIcons.messageCircle},
      {'id': 'console', 'label': 'Console', 'icon': LucideIcons.terminal},
      {'id': 'grid', 'label': 'Grid', 'icon': LucideIcons.layoutGrid},
      {'id': 'graph', 'label': 'Mind Map', 'icon': LucideIcons.gitBranch},
    ];

    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: fullWidth ? (isDark ? AppColors.surface : Colors.white) : Colors.transparent,
        border: fullWidth ? Border(bottom: BorderSide(color: isDark ? Colors.white10 : Dt.hairline)) : null,
      ),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        itemCount: tabs.length,
        itemBuilder: (context, i) {
          final t = tabs[i];
          final active = effectiveTab == t['id'];
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: InkWell(
              onTap: () {
                if (t['id'] == 'preview' &&
                    c.project.value != null &&
                    (c.previewUrl.value == null ||
                        c.previewUrl.value!.isEmpty) &&
                    !c.devServerStarting.value) {
                  unawaited(c.openProject(c.project.value!));
                }
                if (_previewFullscreen && t['id'] != 'preview') {
                  _previewFullscreen = false;
                  SystemChrome.setEnabledSystemUIMode(
                      SystemUiMode.edgeToEdge);
                }
                _refresh(() => _tab = t['id'] as String);
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: active ? Dt.accent.withValues(alpha: 0.1) : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(t['icon'] as IconData, size: 14, color: active ? Dt.accent : Colors.grey),
                    const SizedBox(width: 8),
                    Text(
                      t['label'] as String,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: active ? FontWeight.bold : FontWeight.w700,
                        color: active ? Dt.accent : (isDark ? Colors.white70 : Colors.black87),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

}
