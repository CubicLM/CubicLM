import 'dart:async';
import 'dart:io' show Platform;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../controllers/chat_controller.dart';
import '../../controllers/home_controller.dart';
import '../../controllers/profile_controller.dart';
import '../profile_view.dart';
import '../../core/colors.dart';
import '../../models/chat_session.dart';
import '../../models/project_model.dart';
import '../../models/folder_model.dart';
import '../../services/hive_service.dart';
import '../../theme/design_tokens.dart';
import '../prompt_library_view.dart';
import 'memory_management_view.dart';
import 'chat_dialogs.dart';
import 'chat_format.dart';

part 'chat_sidebar_dialogs.dart';
part 'chat_sidebar_identity.dart';
part 'chat_sidebar_tiles.dart';

/// Chat history sidebar drawer.
/// Extracted from views/chat_view.dart.

class ChatSidebar extends StatefulWidget {
  final bool isDark;
  const ChatSidebar({super.key, required this.isDark});

  @override
  State<ChatSidebar> createState() => _ChatSidebarState();
}

class _ChatSidebarState extends State<ChatSidebar> {
  ChatController get _c => Get.find<ChatController>();
  final RxString _sidebarQuery = ''.obs;
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  final RxSet<String> _searchHits = RxSet<String>();

  void _applyState(void Function() fn) => setState(fn);

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    return Drawer(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.horizontal(right: Radius.circular(Dt.rDrawerEdge))),
      child: SafeArea(
        child: StatefulBuilder(
          builder: (context, setState) {
            return _sidebarContent(context, isDark, setState);
          },
        ),
      ),
    );
  }

  Widget _sidebarContent(
      BuildContext context, bool isDark, StateSetter setState) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 16, 8),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/icons/CubicLM.png',
                width: 32,
                height: 32,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 12),
            Text('CubicLM',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: isDark ? AppColors.textPrimary : Dt.textPrimary)),
          ]),
        ),
        const SizedBox(height: 8),
        // ── New chat + New Folder ──
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    _c.createNewChat();
                    Navigator.pop(context);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    child: Row(children: [
                      Icon(LucideIcons.messageSquarePlus,
                          size: 20, color: Theme.of(context).primaryColor),
                      const SizedBox(width: 10),
                      Text('chat_new_chat'.tr,
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context).primaryColor)),
                    ]),
                  ),
                ),
              ),
              IconButton(
                icon: Icon(LucideIcons.folderPlus,
                    size: 20, color: Theme.of(context).primaryColor),
                tooltip: 'New Folder',
                onPressed: () => _showNewFolderDialog(context, isDark),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // ── Search ──
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _searchController,
            focusNode: _c.historySearchFocus,
            onChanged: (v) {
              final trimmed = v.trim().toLowerCase();
              setState(() => _sidebarQuery.value = trimmed);
              _searchDebounce?.cancel();
              if (trimmed.isEmpty) {
                _searchHits.clear();
                return;
              }
              _searchDebounce =
                  Timer(const Duration(milliseconds: 300), () async {
                // Guard against stale flights: only apply hits for the
                // query that is still current when the isolate returns.
                final snapshot = trimmed;
                try {
                  final hits =
                      await Get.find<HiveService>().searchMessages(snapshot);
                  if (snapshot == _sidebarQuery.value) {
                    _searchHits.assignAll(hits);
                  }
                } catch (_) {
                  if (snapshot == _sidebarQuery.value) _searchHits.clear();
                }
              });
            },
            style: GoogleFonts.plusJakartaSans(
                fontSize: 14, fontWeight: FontWeight.w500),
            decoration: InputDecoration(
              hintText: 'chat_search_hint'.tr,
              hintStyle: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  color: AppColors.textMuted.withValues(alpha: 0.6)),
              prefixIcon: Icon(Icons.search_rounded,
                  size: 20, color: AppColors.textMuted.withValues(alpha: 0.6)),
              prefixIconConstraints:
                  const BoxConstraints(minWidth: 36, minHeight: 0),
              suffixIcon: _sidebarQuery.value.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded,
                          size: 18, color: AppColors.textMuted),
                      onPressed: () {
                        _searchController.clear();
                        _searchDebounce?.cancel();
                        _searchHits.clear();
                        setState(() => _sidebarQuery.value = '');
                      },
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 36, minHeight: 0),
                    )
                  : null,
              filled: true,
              fillColor:
                  isDark ? Colors.white.withValues(alpha: 0.06) : Dt.pillMuted,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide:
                    BorderSide(color: Theme.of(context).primaryColor.withValues(alpha: 0.4)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        // ── Projects ──
        Obx(() {
          if (_c.projects.isEmpty) return const SizedBox.shrink();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  children: [
                    Text('PROJECTS',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textMuted,
                            letterSpacing: 0.8)),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(LucideIcons.sparkles, size: 16),
                      onPressed: _c.smartOrganizeAll,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Smart Organize All',
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.add_rounded, size: 16),
                      onPressed: () => _showCreateProjectDialog(context, isDark),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      visualDensity: VisualDensity.compact,
                      tooltip: 'New Project',
                    ),
                  ],
                ),
              ),
              ..._c.projects.map((p) => _projectTile(p, isDark)),
              const SizedBox(height: 12),
            ],
          );
        }),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text('chat_recents'.tr,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                  letterSpacing: 0.3)),
        ),
        const SizedBox(height: 8),
        // Archived toggle — only takes space when archives exist.
        // NOTE: read the Rx flag FIRST so this Obx always tracks an
        // observable even when the early return below is taken.
        Obx(() {
          final showing = _c.showArchived.value;
          final n = _c.archivedCount;
          if (n == 0 && !showing) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _c.showArchived.value = !showing,
                icon: Icon(
                  showing
                      ? Icons.visibility_off_outlined
                      : Icons.archive_outlined,
                  size: 16,
                  color: AppColors.textMuted,
                ),
                label: Text(
                  showing ? 'Hide archived' : 'Show archived ($n)',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted),
                ),
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
          );
        }),
        // Hidden toggle — mirrors archived (read Rx first for tracking).
        Obx(() {
          final showing = _c.showHidden.value;
          final n = _c.hiddenCount;
          if (n == 0 && !showing) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _c.showHidden.value = !showing,
                icon: Icon(
                  showing
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 16,
                  color: AppColors.textMuted,
                ),
                label: Text(
                  showing ? 'Hide hidden' : 'Show hidden ($n)',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted),
                ),
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
          );
        }),
        // Label/folder chips — only takes space when labels exist.
        Obx(() {
          final labels = _c.chatLabels;
          final active = _c.labelFilter.value;
          if (labels.isEmpty && active.isEmpty) {
            return const SizedBox.shrink();
          }
          return Container(
            height: 36,
            margin: const EdgeInsets.only(top: 4),
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                if (active.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: const Text('All'),
                      selected: false,
                      onSelected: (_) => _c.labelFilter.value = '',
                    ),
                  ),
                for (final l in labels)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(l,
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12, fontWeight: FontWeight.w700)),
                      selected: active == l,
                      selectedColor: Dt.accent.withValues(alpha: 0.2),
                      onSelected: (_) =>
                          _c.labelFilter.value = active == l ? '' : l,
                    ),
                  ),
              ],
            ),
          );
        }),
        Expanded(
          child: Obx(() {
            // Read Rx first so the list tracks them (see NOTE above).
            final showA = _c.showArchived.value;
            final showH = _c.showHidden.value;
            final activeLabel = _c.labelFilter.value;
            var all = showA
                ? _c.sessions.toList()
                : _c.sessions.where((s) => !s.archived).toList();
            if (!showH) all = all.where((s) => !s.hidden).toList();
            if (activeLabel.isNotEmpty) {
              all = all.where((s) => s.label == activeLabel).toList();
            }
            final q = _sidebarQuery.value;
            final messageHits = _searchHits.toSet();
            final filtered = q.isEmpty
                ? all
                : all
                    .where((s) =>
                        s.title.toLowerCase().contains(q) ||
                        (s.lastMessage?.toLowerCase().contains(q) ?? false) ||
                        messageHits.contains(s.id))
                    .toList();
            if (filtered.isEmpty) {
              return Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(
                      _sidebarQuery.value.isEmpty
                          ? Icons.forum_outlined
                          : Icons.search_off_rounded,
                      size: 40,
                      color: AppColors.textMuted.withValues(alpha: 0.3)),
                  const SizedBox(height: 12),
                  Text(
                      _sidebarQuery.value.isEmpty
                          ? 'chat_no_conversations'.tr
                          : 'chat_no_matches'.tr,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted)),
                ]),
              );
            }
            return ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              children: [
                // ── Folders ──
                for (final f in _c.folders)
                  _folderTile(context, f, filtered, isDark),

                // ── Today ──
                if (q.isEmpty) ..._buildDateGroup('Today', filtered, isDark),
                
                // ── Yesterday ──
                if (q.isEmpty) ..._buildDateGroup('Yesterday', filtered, isDark),

                // ── Older ──
                if (q.isEmpty) ..._buildDateGroup('Older', filtered, isDark),

                // ── Search Results ──
                if (q.isNotEmpty)
                  for (final s in filtered)
                    _sidebarTile(context, s, _c.currentSessionId.value == s.id, isDark),
              ],
            );
          }),
        ),
        // ── AI Memory tile ──
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              Navigator.pop(context);
              Get.to(() => const MemoryManagementView());
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(children: [
                Icon(LucideIcons.brain,
                    size: 18, color: Theme.of(context).primaryColor),
                const SizedBox(width: 14),
                Text('AI Memory',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: isDark ? AppColors.textPrimary : Dt.textPrimary)),
                const Spacer(),
                const Icon(LucideIcons.chevronRight,
                    size: 16, color: Dt.textSecondary),
              ]),
            ),
          ),
        ),
        // ── Prompt Library tile ──
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              Navigator.pop(context);
              Get.to(() => const PromptLibraryView());
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(children: [
                Icon(LucideIcons.library,
                    size: 18, color: Theme.of(context).primaryColor),
                const SizedBox(width: 14),
                Text('Prompt Library',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: isDark ? AppColors.textPrimary : Dt.textPrimary)),
                const Spacer(),
                const Icon(LucideIcons.chevronRight,
                    size: 16, color: Dt.textSecondary),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 4),
        const Divider(height: 1),
        // ── Pinned footer: identity (opens Profile) + settings gear ──
        InkWell(
          onTap: () {
            Navigator.pop(context);
            Get.to(() => const ProfileView());
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 14),
            child: Row(children: [
              const _IdentityAvatar(),
              const SizedBox(width: 12),
              Expanded(
                child: _IdentityName(isDark: isDark),
              ),
              IconButton(
                tooltip: 'App Settings',
                onPressed: () {
                  Navigator.pop(context);
                  Get.find<HomeController>().changeTab(3);
                },
                icon: Icon(LucideIcons.settings,
                    size: 20,
                    color: isDark ? AppColors.textPrimary : Dt.iconDefault),
              ),
            ]),
          ),
        ),
      ],
    );
  }
}

