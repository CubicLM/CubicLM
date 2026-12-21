part of 'browser_view.dart';

extension _BrowserTabs on _BrowserViewState {
  void _showTabSwitcher() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Get.bottomSheet(
      Container(
        height: Get.height * 0.7,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? Dt.canvasDark : Dt.canvas,
          borderRadius:
              const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Tabs (${_browser.tabs.length}/${BrowserController.maxTabs})',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 18, fontWeight: FontWeight.bold)),
            Row(children: [
              IconButton(
                icon: const Icon(LucideIcons.bomb, color: Colors.red, size: 20),
                tooltip: 'Privacy Bomb',
                onPressed: () async {
                  final ok = await Get.dialog<bool>(
                    AlertDialog(
                      title: const Text('Privacy Bomb'),
                      content: const Text('Close all tabs and wipe history?'),
                      actions: [
                        TextButton(onPressed: () => Get.back(), child: const Text('No')),
                        TextButton(
                            onPressed: () => Get.back(result: true),
                            child: const Text('YES', style: TextStyle(color: Colors.red))),
                      ],
                    ),
                  );
                  if (ok == true) {
                    Get.back();
                    await _browser.privacyBomb();
                  }
                },
              ),
              IconButton(
                icon: const Icon(LucideIcons.shieldAlert,
                    color: Colors.purple, size: 20),
                tooltip: 'New Incognito Tab',
                onPressed: () {
                  if (!_browser.addTab(incognito: true)) {
                    _toast('Tab limit',
                        'Close a tab first (max ${BrowserController.maxTabs}).');
                    return;
                  }
                  Get.back();
                },
              ),
              IconButton(
                  icon: const Icon(LucideIcons.plus),
                  onPressed: () {
                    if (!_browser.addTab()) {
                      _toast('Tab limit',
                          'Close a tab first (max ${BrowserController.maxTabs}).');
                      return;
                    }
                    Get.back();
                  }),
            ]),
          ]),
          const SizedBox(height: 16),
          Expanded(
            child: Obx(() {
              final groups = <String, List<int>>{};
              final noGroup = <int>[];
              for (var i = 0; i < _browser.tabs.length; i++) {
                final g = _browser.tabs[i].groupName.value;
                if (g.isEmpty) {
                  noGroup.add(i);
                } else {
                  groups.putIfAbsent(g, () => []).add(i);
                }
              }

              return ListView(
                children: [
                  ...groups.entries.map((e) => _buildTabGroup(context, isDark, e.key, e.value)),
                  if (noGroup.isNotEmpty)
                    _buildTabGroup(context, isDark, 'Ungrouped', noGroup, isDefault: true),
                ],
              );
            }),
          ),
          // Recently closed tabs
          Obx(() {
            if (_browser.closedTabs.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Recently closed',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 13, fontWeight: FontWeight.w700)),
                    TextButton(
                      onPressed: () {
                        _browser.closedTabs.clear();
                      },
                      child: const Text('Clear'),
                    ),
                  ],
                ),
                SizedBox(
                  height: 80,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _browser.closedTabs.length.clamp(0, 8),
                    itemBuilder: (context, i) {
                      final closed = _browser.closedTabs[i];
                      return GestureDetector(
                        onTap: () {
                          _browser.reopenClosedTab();
                          Get.back();
                        },
                        child: Container(
                          width: 140,
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isDark ? Dt.cardDark : Dt.card,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Dt.borderColor(isDark)),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SiteFavicon(
                                url: closed.url,
                                size: 18,
                                fallbackColor: Dt.accent.withValues(alpha: 0.4),
                              ),
                              const SizedBox(height: 4),
                              Text(closed.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 10)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          }),
        ]),
      ),
    );
  }


  Widget _buildTabGroup(BuildContext context, bool isDark, String name, List<int> indices, {bool isDefault = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Icon(isDefault ? LucideIcons.layers : LucideIcons.folder, 
                  size: 14, color: isDefault ? Colors.grey : Dt.accent),
              const SizedBox(width: 8),
              Text(
                name.toUpperCase(),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.1,
                  color: isDefault ? Colors.grey : Dt.accent,
                ),
              ),
            ],
          ),
        ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 1.5,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: indices.length,
          itemBuilder: (context, i) {
            final index = indices[i];
            final t = _browser.tabs[index];
            final isCurrent = _browser.currentTabIndex.value == index;
            return GestureDetector(
              onTap: () {
                _haptic();
                _browser.switchTab(index);
                Get.back();
              },
              child: Container(
                decoration: BoxDecoration(
                  color: isDark ? Dt.cardDark : Dt.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: isCurrent ? Dt.accent : Dt.borderColor(isDark),
                      width: 2),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: Obx(() => t.isIncognito.value
                          ? const Icon(LucideIcons.shieldAlert,
                              size: 24, color: Colors.purple)
                          : SiteFavicon(
                              url: t.url.value,
                              faviconUrl: t.faviconUrl.value,
                              size: 26,
                              fallbackColor: Dt.accent.withValues(alpha: 0.3),
                            )),
                    ),
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.black26 : Colors.black.withValues(alpha: 0.05),
                          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(10)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Obx(() => Text(t.title.value,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 10))),
                            ),
                            GestureDetector(
                              onTap: () {
                                _browser.closeTab(index);
                                if (_browser.currentTab != null) {
                                  _syncUrl();
                                }
                              },
                              child: const Icon(LucideIcons.x, size: 12),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
      ],
    );
  }

}
