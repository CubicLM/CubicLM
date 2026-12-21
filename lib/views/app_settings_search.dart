part of 'app_settings_view.dart';

extension AppSettingsSearch on AppSettingsView {
  void _toggleSearching() {
    final on = !controller.settingsSearching.value;
    controller.settingsSearching.value = on;
    if (on) {
      _searchCtrl.clear();
      controller.settingsSearchQuery.value = '';
    }
  }

  void _goToTab(BuildContext context, int tab) {
    controller.settingsSearching.value = false;
    controller.settingsSearchQuery.value = '';
    try {
      DefaultTabController.of(context).animateTo(tab);
    } catch (_) {}
  }

  Widget _buildSearchBody(BuildContext context) {
    final query = controller.settingsSearchQuery.value;
    final results = _filterSettings(query);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: TextField(
            controller: _searchCtrl,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'Search settings…',
              prefixIcon:
                  const Icon(LucideIcons.search, size: 18),
              suffixIcon: IconButton(
                icon: const Icon(LucideIcons.x, size: 16),
                onPressed: _toggleSearching,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 12),
            ),
            onChanged: (v) =>
                controller.settingsSearchQuery.value = v,
          ),
        ),
        Expanded(
          child: query.trim().isEmpty
              ? Center(
                  child: Text(
                    'Type to jump to any setting.',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        color: Theme.of(context).hintColor),
                  ),
                )
              : results.isEmpty
                  ? Center(
                      child: Text(
                        'No settings match "$query".',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            color: Theme.of(context).hintColor),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      itemCount: results.length,
                      itemBuilder: (ctx, i) {
                        final e = results[i];
                        return _appleListTile(
                          context,
                          Theme.of(context).brightness ==
                              Brightness.dark,
                          leading: Icon(e.icon,
                              size: 20,
                              color:
                                  Theme.of(context).primaryColor),
                          title: e.title,
                          subtitle: e.hint,
                          trailing: const Icon(
                              LucideIcons.chevronRight,
                              size: 18),
                          showDivider: i != results.length - 1,
                          onTap: () {
                            if (e.open != null) {
                              controller.settingsSearching
                                  .value = false;
                              controller.settingsSearchQuery.value =
                                  '';
                              e.open!();
                            } else {
                              _goToTab(context, e.tab);
                            }
                          },
                        );
                      },
                    ),
        ),
      ],
    );
  }

  List<_SettingSearchEntry> _filterSettings(String q) {
    final query = q.trim().toLowerCase();
    if (query.isEmpty) return const [];
    return _settingsIndex()
        .where((e) =>
            e.title.toLowerCase().contains(query) ||
            e.keywords.toLowerCase().contains(query))
        .toList();
  }

  /// Jump index across all six tabs. Entries without [open] just
  /// Jump index across all six tabs. Entries without [open] just
  /// switch to their tab; entries with [open] navigate directly.
  List<_SettingSearchEntry> _settingsIndex() => [
        _SettingSearchEntry(
            title: 'Personalize',
            keywords: 'theme color font typography appearance',
            tab: 0,
            open: () => Get.toNamed(AppRoutes.personalization)),
        _SettingSearchEntry(
            title: 'Chat response style',
            keywords: 'typing stream response style blurry instant animation',
            tab: 0,
            open: () => Get.to(() => const ChatResponseStylePickerView())),
        const _SettingSearchEntry(
            title: 'Theme mode', keywords: 'dark light system', tab: 0),
        _SettingSearchEntry(
            title: 'Language',
            keywords: 'bangla english locale',
            tab: 0,
            open: () => Get.to(() => const LanguagePickerView())),
        const _SettingSearchEntry(
            title: 'Memory', keywords: 'long term recall facts', tab: 0),
        const _SettingSearchEntry(
            title: 'Read aloud',
            keywords: 'tts speech voice speaker',
            tab: 0),
        const _SettingSearchEntry(
            title: 'Thinking orbs', keywords: 'animation', tab: 0),
        const _SettingSearchEntry(
            title: 'Startup', keywords: 'autoload resume', tab: 0),
        _SettingSearchEntry(
            title: 'App info',
            keywords: 'version about update',
            tab: 0,
            open: () => Get.toNamed(AppRoutes.update)),
        const _SettingSearchEntry(
            title: 'Node server',
            keywords: 'api openai endpoint start stop',
            tab: 1),
        const _SettingSearchEntry(
            title: 'API key',
            keywords: 'token bearer security auth',
            tab: 1),
        const _SettingSearchEntry(
            title: 'Recent requests',
            keywords: 'traffic log server calls',
            tab: 1),
        const _SettingSearchEntry(
            title: 'Hardware',
            keywords: 'device ram soc cpu gpu info',
            tab: 2),
        const _SettingSearchEntry(
            title: 'Inference mode',
            keywords: 'local cloud',
            tab: 2),
        const _SettingSearchEntry(
            title: 'System prompt',
            keywords: 'persona instructions',
            tab: 2),
        const _SettingSearchEntry(
            title: 'Skills', keywords: 'extensions prompts', tab: 2),
        const _SettingSearchEntry(
            title: 'MCP server',
            keywords: 'tools remote model context protocol',
            tab: 2),
        const _SettingSearchEntry(
            title: 'Context size',
            keywords: 'context window memory tokens',
            tab: 3),
        const _SettingSearchEntry(
            title: 'Output tokens',
            keywords: 'max tokens length response',
            tab: 3),
        const _SettingSearchEntry(
            title: 'Temperature',
            keywords: 'sampling top-p top-k creativity',
            tab: 3),
        const _SettingSearchEntry(
            title: 'Image generation',
            keywords: 'steps resolution size stable diffusion',
            tab: 3),
        const _SettingSearchEntry(
            title: 'Strict RAM guard',
            keywords: 'memory safety load block',
            tab: 4),
        const _SettingSearchEntry(
            title: 'Developer tools',
            keywords: 'toolchain node python runtime install',
            tab: 4),
        const _SettingSearchEntry(
            title: 'Linux runtime',
            keywords: 'ubuntu proot terminal history',
            tab: 4),
        const _SettingSearchEntry(
            title: 'Export chats',
            keywords: 'backup json download',
            tab: 5),
        const _SettingSearchEntry(
            title: 'Import chats',
            keywords: 'restore backup upload',
            tab: 5),
        const _SettingSearchEntry(
            title: 'Auto backup',
            keywords: 'automatic schedule',
            tab: 5),
        const _SettingSearchEntry(
            title: 'Export folder',
            keywords: 'downloads directory location',
            tab: 5),
        const _SettingSearchEntry(
            title: 'Usage statistics',
            keywords: 'stats count events',
            tab: 5),
        _SettingSearchEntry(
            title: 'System logs',
            keywords: 'diagnostics errors crash debug health',
            tab: 5,
            open: () => Get.to(() => const LogView())),
      ];

  // ── Typography ──

}
