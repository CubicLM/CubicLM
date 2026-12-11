/// CubicFiles — multi-tab navigation bar widget.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../services/file_manager/fs_entry.dart';

class FmTabItem {
  final String id;
  String path;
  String title;

  FmTabItem({
    required this.id,
    required this.path,
    required this.title,
  });
}

class FmTabBarWidget extends StatelessWidget {
  final List<FmTabItem> tabs;
  final String activeTabId;
  final ValueChanged<String> onSelectTab;
  final ValueChanged<String> onCloseTab;
  final VoidCallback onNewTab;

  const FmTabBarWidget({
    super.key,
    required this.tabs,
    required this.activeTabId,
    required this.onSelectTab,
    required this.onCloseTab,
    required this.onNewTab,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      height: 42,
      color: isDark ? const Color(0xFF181825) : const Color(0xFFF1F5F9),
      child: Row(
        children: [
          Expanded(
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: tabs.length,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              itemBuilder: (context, index) {
                final tab = tabs[index];
                final isActive = tab.id == activeTabId;
                return Container(
                  margin: const EdgeInsets.only(right: 4),
                  decoration: BoxDecoration(
                    color: isActive
                        ? (isDark ? const Color(0xFF2B2B3D) : Colors.white)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: isActive
                        ? Border.all(
                            color: theme.primaryColor.withValues(alpha: 0.3), width: 1)
                        : null,
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => onSelectTab(tab.id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            tab.path.isEmpty
                                ? LucideIcons.home
                                : Icons.folder_rounded,
                            size: 14,
                            color: isActive
                                ? theme.primaryColor
                                : theme.hintColor,
                          ),
                          const SizedBox(width: 6),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 120),
                            child: Text(
                              tab.path.isEmpty ? 'Home' : fmBasename(tab.path),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: isActive
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isActive
                                    ? theme.textTheme.bodyLarge?.color
                                    : theme.hintColor,
                              ),
                            ),
                          ),
                          if (tabs.length > 1) ...[
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: () => onCloseTab(tab.id),
                              child: Icon(
                                LucideIcons.x,
                                size: 12,
                                color: theme.hintColor,
                              ),
                            ),
                          ]
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          IconButton(
            icon: const Icon(LucideIcons.plus, size: 16),
            onPressed: onNewTab,
            tooltip: 'New Tab',
          ),
        ],
      ),
    );
  }
}
