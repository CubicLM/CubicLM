part of 'browser_view.dart';

extension _BrowserTopBar on _BrowserViewState {
  Widget _buildTopBar(BuildContext context, bool isDark) {
    final tab = _browser.currentTab;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: isDark ? Dt.canvasDark : Dt.canvas,
        border: Border(bottom: BorderSide(color: Dt.borderColor(isDark))),
      ),
      child: Row(children: [
        _buildShieldButton(isDark, tab),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            height: 40,
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(children: [
              Obx(() {
                final u = tab?.url.value ?? '';
                if (u.isEmpty || u == 'about:blank' || u.startsWith('file:')) {
                  return const SizedBox(width: 4);
                }
                return Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: SiteFavicon(
                    url: u,
                    faviconUrl: tab?.faviconUrl.value,
                    size: 16,
                  ),
                );
              }),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _urlCtrl,
                  focusNode: _suggestFocus,
                  style: GoogleFonts.plusJakartaSans(fontSize: 13),
                  decoration: const InputDecoration(
                    hintText: 'Search or enter address',
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  onChanged: _onUrlChanged,
                  onSubmitted: (v) {
                    _suggestTimer?.cancel();
                    _suggestions.clear();
                    _go(v);
                  },
                ),
              ),
              Obx(() => _isReading.value
                  ? IconButton(
                      icon: const Icon(LucideIcons.stopCircle,
                          size: 16, color: Colors.red),
                      onPressed: () =>
                          tab == null ? null : _toggleListeningMode(tab),
                    )
                  : const SizedBox.shrink()),
              Obx(() {
                final loading = tab?.loading.value ?? false;
                return IconButton(
                  icon: Icon(loading ? LucideIcons.x : LucideIcons.refreshCw,
                      size: 16),
                  onPressed: tab == null
                      ? null
                      : () => loading ? _stop(tab) : _reload(tab),
                );
              }),
            ]),
          ),
        ),
        IconButton(
          icon: const Icon(LucideIcons.sparkles,
              size: 19, color: Dt.accent),
          tooltip: 'CubicAi Helper',
          onPressed: () => _openCubicAiHelper(),
        ),
        IconButton(
          icon: const Icon(LucideIcons.moreVertical, size: 20),
          onPressed: () => _showMenu(context, isDark, tab),
        ),
      ]),
    );
  }

  /// Scheme indicator + blocked-trackers badge. Taps open the shield sheet.
  Widget _buildShieldButton(bool isDark, WebTab? tab) {
    return Obx(() {
      final url = tab?.url.value ?? '';
      final blocked = tab?.blockedCount.value ?? 0;
      final kind = classifyUrl(url);
      final IconData icon;
      final Color color;
      switch (kind) {
        case BrowserUrlKind.https:
          icon = LucideIcons.lock;
          color = Dt.accent;
          break;
        case BrowserUrlKind.http:
          icon = LucideIcons.alertTriangle;
          color = Colors.orange;
          break;
        case BrowserUrlKind.blank:
        case BrowserUrlKind.other:
          icon = LucideIcons.globe;
          color = Theme.of(context).hintColor;
          break;
      }
      return GestureDetector(
        onTap: tab == null ? null : () => _showShieldSheet(context, isDark, tab),
        child: SizedBox(
          width: 34,
          height: 34,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(icon, size: 18, color: color),
              if (blocked > 0)
                Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: Dt.accent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      blocked > 99 ? '99+' : '$blocked',
                      style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: Colors.white),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }

  /// Opera-style autocomplete dropdown under the address bar.
  Widget _buildSuggestBox(BuildContext context, bool isDark) {
    return Container(
      constraints: const BoxConstraints(maxHeight: 240),
      decoration: BoxDecoration(
        color: isDark ? Dt.canvasDark : Dt.canvas,
        border: Border(bottom: BorderSide(color: Dt.borderColor(isDark))),
      ),
      child: ListView.builder(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount: _suggestions.length,
        itemBuilder: (context, i) {
          final s = _suggestions[i];
          return ListTile(
            dense: true,
            leading: Icon(LucideIcons.search,
                size: 15, color: Theme.of(context).hintColor),
            title: Text(s,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(fontSize: 13)),
            trailing: Icon(LucideIcons.arrowUpLeft,
                size: 15, color: Theme.of(context).hintColor),
            onTap: () {
              _suggestTimer?.cancel();
              _suggestions.clear();
              _urlCtrl.text = s;
              _go(s);
            },
          );
        },
      ),
    );
  }

  Widget _buildFindBar(BuildContext context, bool isDark) {
    final tab = _browser.currentTab;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      decoration: BoxDecoration(
        color: isDark ? Dt.canvasDark : Dt.canvas,
        border: Border(bottom: BorderSide(color: Dt.borderColor(isDark))),
      ),
      child: Row(children: [
        const Icon(LucideIcons.fileSearch, size: 16),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: _findCtrl,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Find in page',
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.zero,
            ),
            onSubmitted: (_) => tab == null ? null : _runFind(tab),
          ),
        ),
        if (tab != null)
          Obx(() => tab.findTotal.value > 0
              ? Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Text(
                    '${tab.findActive.value}/${tab.findTotal.value}',
                    style: GoogleFonts.plusJakartaSans(fontSize: 12),
                  ),
                )
              : const SizedBox.shrink()),
        IconButton(
          icon: const Icon(LucideIcons.arrowUp, size: 18),
          onPressed: tab == null ? null : () => _runFind(tab, forward: false),
        ),
        IconButton(
          icon: const Icon(LucideIcons.arrowDown, size: 18),
          onPressed: tab == null ? null : () => _runFind(tab),
        ),
        IconButton(
          icon: const Icon(LucideIcons.x, size: 18),
          onPressed: tab == null ? null : () => _stopFind(tab),
        ),
      ]),
    );
  }

}
