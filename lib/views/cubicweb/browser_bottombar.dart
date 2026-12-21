part of 'browser_view.dart';

extension _BrowserBottomBar on _BrowserViewState {
  Widget _buildBottomBar(BuildContext context, bool isDark) {
    final tab = _browser.currentTab;
    final iconColor = Theme.of(context).iconTheme.color ?? Dt.accent;
    return Container(
      height: 56,
      decoration: BoxDecoration(
        color: isDark ? Dt.canvasDark : Dt.canvas,
        border: Border(top: BorderSide(color: Dt.borderColor(isDark))),
      ),
      child: Obx(() => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragEnd: (details) {
              if (!_settings.browserGesturesEnabled.value) return;
              if (details.primaryVelocity == null) return;
              if (details.primaryVelocity! < 0) {
                // Swipe Left -> Next Tab
                if (_browser.tabs.length > 1) {
                  final next = (_browser.currentTabIndex.value + 1) %
                      _browser.tabs.length;
                  _browser.switchTab(next);
                  _haptic();
                }
              } else if (details.primaryVelocity! > 0) {
                // Swipe Right -> Prev Tab
                if (_browser.tabs.length > 1) {
                  final prev = (_browser.currentTabIndex.value - 1 +
                          _browser.tabs.length) %
                      _browser.tabs.length;
                  _browser.switchTab(prev);
                  _haptic();
                }
              }
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: () {
                final tools = _settings.browserToolbarTools.toList();
                final list = <Widget>[];
                for (var i = 0; i < tools.length; i++) {
                  list.add(_buildToolbarItem(tools[i], tab, iconColor, context, isDark));
                  // Insert Resource Monitor between 'back' and 'forward'
                  if (tools[i] == 'back' && i + 1 < tools.length && tools[i+1] == 'forward') {
                    list.add(_buildResourceMonitor(isDark, isBottom: true));
                  }
                }
                return list;
              }(),
            ),
          )),
    );
  }

  Widget _buildToolbarItem(
      String id, WebTab? tab, Color iconColor, BuildContext context, bool isDark) {
    final customAccent = _parseColor(_settings.browserCustomTheme['accent'], iconColor);
    final finalIconColor = customAccent;

    switch (id) {
      case 'back':
        return IconButton(
          icon: Icon(LucideIcons.chevronLeft, color: finalIconColor),
          onPressed: (tab != null && tab.backStack.isNotEmpty)
              ? () => _goBack(tab)
              : null,
        );
      case 'forward':
        return IconButton(
          icon: Icon(LucideIcons.chevronRight, color: finalIconColor),
          onPressed: (tab != null && tab.fwdStack.isNotEmpty)
              ? () => _goForward(tab)
              : null,
        );
      case 'home':
        return IconButton(
          icon: Icon(LucideIcons.home, color: finalIconColor),
          onPressed: tab == null ? null : () => _goHome(tab),
        );
      case 'tabs':
        return GestureDetector(
          onTap: _showTabSwitcher,
          child: Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border.all(color: finalIconColor, width: 2),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              '${_browser.tabs.length}',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: finalIconColor),
            ),
          ),
        );
      case 'menu':
        return IconButton(
          icon: Icon(LucideIcons.menu, color: finalIconColor),
          onPressed: () => _showMenu(context, isDark, tab),
        );
      case 'qr':
        return IconButton(
          icon: Icon(LucideIcons.qrCode, color: finalIconColor),
          onPressed: () => _showQrScanner(),
        );
      case 'snapshot':
        return IconButton(
          icon: Icon(LucideIcons.camera, color: finalIconColor),
          onPressed: tab == null ? null : () => _aiSnapshot(tab),
        );
      case 'summarize':
        return IconButton(
          icon: Icon(LucideIcons.list, color: finalIconColor),
          onPressed: tab == null ? null : () => _summarizePage(tab),
        );
      case 'helper':
        return IconButton(
          icon: Icon(LucideIcons.sparkles, color: finalIconColor),
          tooltip: 'CubicAi Helper',
          onPressed: () => _openCubicAiHelper(),
        );
      case 'split':
        return Obx(() => IconButton(
              icon: Icon(LucideIcons.columns,
                  color: _settings.browserSplitEnabled.value
                      ? Dt.accentGx
                      : finalIconColor),
              onPressed: () => _settings.browserSplitEnabled.toggle(),
            ));
      case 'translate':
        return IconButton(
          icon: Icon(LucideIcons.languages, color: finalIconColor),
          onPressed: tab == null ? null : () => _translatePage(tab),
        );
      case 'downloads':
        return Obx(() {
          final active =
              _dl.downloads.where((d) => d.isActive).length;
          return GestureDetector(
            onTap: () =>
                _showDownloadsSheet(context, isDark),
            child: SizedBox(
              width: 28,
              height: 28,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(LucideIcons.download,
                      color: finalIconColor, size: 20),
                  if (active > 0)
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
                          active > 99 ? '99+' : '$active',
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
      default:
        return const SizedBox.shrink();
    }
  }


  Widget _buildResourceMonitor(bool isDark, {bool isBottom = false}) {
    if (!_settings.browserResourceMonitor.value) return const SizedBox.shrink();
    if (!Get.isRegistered<DeviceInfoService>()) return const SizedBox.shrink();
    final dev = Get.find<DeviceInfoService>();
    return Obx(() {
      final total = dev.totalRamGB.value;
      final avail = dev.availableRamGB.value;
      if (total <= 0) return const SizedBox.shrink();
      final used = total - avail;
      final pct = (used / total).clamp(0.0, 1.0);
      final color = pct > 0.8 ? Colors.red : (pct > 0.6 ? Colors.orange : Dt.accent);
      return GestureDetector(
        onTap: () => _boostRam(),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          margin: isBottom ? EdgeInsets.zero : const EdgeInsets.only(right: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.zap, size: 10, color: color),
              const SizedBox(width: 3),
              Text(
                '${(pct * 100).toStringAsFixed(0)}%',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

}
