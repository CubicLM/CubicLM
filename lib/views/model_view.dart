import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../controllers/cloud_model_controller.dart';
import '../controllers/model_controller.dart';
import '../controllers/settings_controller.dart';
import '../core/colors.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../models/cloud_provider_info.dart';
import '../theme/design_tokens.dart';
import '../services/usage_tracker_service.dart';
import 'explore_skills_mcp_tabs.dart';
import 'explore/add_model_sheet.dart';
import 'explore/explore_dashboard.dart';
import 'explore/local_model_card.dart';
import 'explore/provider_cards.dart';
import 'explore/provider_dialogs.dart';
import 'gallery_view.dart';
import 'storage_status_bar.dart';
import '../widgets/app_ui.dart';

class ModelView extends GetView<ModelController> {
  const ModelView({super.key});

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final isBold = Get.isRegistered<SettingsController>() && Get.find<SettingsController>().isBoldTheme.value;
    
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: isBold ? bg : bg.withValues(alpha: 0.85),
        flexibleSpace: isBold ? null : ClipRRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Container(color: Colors.transparent),
          ),
        ),
        title: Text('model_hub_title'.tr,
            style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w900,
                fontSize: 28,
                color: Theme.of(context).colorScheme.onSurface,
                letterSpacing: -1.0)),
        actions: [
          Obx(() {
            if (controller.modelScope.value != 'local') {
              return const SizedBox.shrink();
            }
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(LucideIcons.link),
                  tooltip: 'model_add_url_title'.tr,
                  onPressed: () => showAddModelUrlDialog(context, controller),
                ),
                IconButton(
                  icon: const Icon(Icons.file_upload_outlined),
                  tooltip: 'Import from Storage',
                  onPressed: () => controller.importModelFromStorage(),
                ),
              ],
            );
          }),
        ],
      ),
      body: MaxWidthBody(
        child: Column(
          children: [
            const SizedBox(height: 10),
            Expanded(
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _buildScopeToggle(context),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: _buildHubList(context),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHubList(BuildContext context) {
    return Column(children: [
      Expanded(
        child: Obx(() {
          if (controller.modelScope.value == 'local') {
            return _buildLocalTab(context);
          }
          return RefreshIndicator(
            onRefresh: () async {},
            color: Theme.of(context).primaryColor,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (controller.modelScope.value == 'dashboard') ...[
                  const ExploreDashboard(),
                ] else if (controller.modelScope.value == 'online') ...[
                  _buildOnlineProviders(context),
                ] else if (controller.modelScope.value == 'skills') ...[
                  _buildSkillsTab(context),
                ] else if (controller.modelScope.value == 'mcp') ...[
                  _buildMcpTab(context),
                ] else if (controller.modelScope.value == 'gallery') ...[
                  _buildGalleryTab(context),
                ],
              ],
            ),
          );
        }),
      )
    ]);
  }

  /// Local catalog tab: filter chips + LOCAL MODELS header + search box
  /// stay pinned on top — only the model cards scroll underneath.
  Widget _buildLocalTab(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildImportingProgress(context),
              const StorageStatusBar(),
              const SizedBox(height: 8),
              _buildLocalFilterChips(context),
              const SizedBox(height: 8),
              _buildLocalHeaderRow(context),
              const SizedBox(height: 8),
              const _LocalSearchBox(),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              await controller.refreshDownloaded();
            },
            color: Theme.of(context).primaryColor,
            child: Obx(() {
              final items = controller.filteredDisplayedModels;
              if (items.isEmpty) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding:
                      const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [_buildEmptyLocalState(context)],
                );
              }
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding:
                    const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: items
                    .map((model) => buildModelCard(context, model))
                    .toList(),
              );
            }),
          ),
        ),
      ],
    );
  }

  /// LOCAL MODELS (n) + sort chooser. Tap opens a real chooser menu
  /// (Size / Name) instead of instantly flipping the order.
  Widget _buildLocalHeaderRow(BuildContext context) {
    return Obx(() {
      final bySize = controller.sortSmallestFirst.value;
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              "${'model_local_models'.tr} (${controller.filteredDisplayedModels.length})",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).hintColor,
                letterSpacing: 1.2,
              ),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Sort models',
            onSelected: (v) =>
                controller.sortSmallestFirst.value = (v == 'size'),
            itemBuilder: (_) => [
              CheckedPopupMenuItem(
                value: 'size',
                checked: bySize,
                child: Text('model_sort_size'.tr),
              ),
              CheckedPopupMenuItem(
                value: 'name',
                checked: !bySize,
                child: Text('model_sort_name'.tr),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: 4, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.sort,
                    size: 14,
                    color: Theme.of(context).hintColor,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    bySize
                        ? 'model_sort_size'.tr
                        : 'model_sort_name'.tr,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).hintColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    });
  }

  Widget _buildScopeToggle(BuildContext context) {
    return Obx(() {
      // Ensure legacy value still works; dashboard leads the toggle.
      final sel = controller.modelScope.value;
      final normalized = (sel == 'dashboard' ||
              sel == 'local' ||
              sel == 'online' ||
              sel == 'skills' ||
              sel == 'mcp' ||
              sel == 'gallery')
          ? sel
          : 'local';
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SegmentedButton<String>(
          segments: [
            const ButtonSegment(
              value: 'dashboard',
              icon: Icon(LucideIcons.layoutDashboard, size: 16),
              label: Text('Dashboard', style: TextStyle(fontSize: 13)),
            ),
            ButtonSegment(
              value: 'local',
              icon: const Icon(LucideIcons.smartphone, size: 16),
              label: Text('explore_local'.tr,
                  style: const TextStyle(fontSize: 13)),
            ),
            ButtonSegment(
              value: 'online',
              icon: const Icon(LucideIcons.cloud, size: 16),
              label: Text('explore_online'.tr,
                  style: const TextStyle(fontSize: 13)),
            ),
            ButtonSegment(
              value: 'skills',
              icon: const Icon(LucideIcons.sparkles, size: 16),
              label: Text('explore_skills'.tr,
                  style: const TextStyle(fontSize: 13)),
            ),
            ButtonSegment(
              value: 'mcp',
              icon: const Icon(LucideIcons.plug, size: 16),
              label:
                  Text('explore_mcp'.tr, style: const TextStyle(fontSize: 13)),
            ),
            const ButtonSegment(
              value: 'gallery',
              icon: Icon(LucideIcons.image, size: 16),
              label: Text('Gallery', style: TextStyle(fontSize: 13)),
            ),
          ],
          selected: {normalized},
          onSelectionChanged: (selection) =>
              controller.modelScope.value = selection.first,
          style: const ButtonStyle(
            visualDensity: VisualDensity.compact,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
      );
    });
  }

  Widget _buildLocalFilterChips(BuildContext context) {
    final labels = {
      'general': 'model_filter_general'.tr,
      'fits': 'model_filter_fits'.tr,
      'image': 'model_filter_image'.tr,
      'uncensored': 'model_filter_uncensored'.tr,
      'vision': 'model_filter_vision'.tr,
    };
    return Obx(() {
      final selected = controller.localFilter.value.isEmpty
          ? controller.defaultLocalFilter
          : controller.localFilter.value;
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final entry in labels.entries) ...[
              InkWell(
                onTap: () => controller.setLocalFilter(entry.key),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: selected == entry.key
                        ? Theme.of(context).primaryColor.withValues(alpha: 0.18)
                        : Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest
                            .withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: selected == entry.key
                          ? Theme.of(context).primaryColor.withValues(alpha: 0.3)
                          : Theme.of(context)
                              .dividerColor
                              .withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (selected == entry.key) ...[
                        Icon(Icons.check, size: 16, color: Theme.of(context).primaryColor),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        entry.value,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: selected == entry.key
                              ? Theme.of(context).primaryColor
                              : Theme.of(context).hintColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ],
        ),
      );
    });
  }

  Widget _buildEmptyLocalState(BuildContext context) {
    final filter = controller.localFilter.value.isEmpty
        ? controller.defaultLocalFilter
        : controller.localFilter.value;
    final q = controller.localSearchQuery.value.trim();
    final title = q.isNotEmpty
        ? 'No match for "$q"'
        : 'No ${filter == 'vision' ? 'vision' : filter == 'image' ? 'image generation' : filter} models found';
    const subtitle = 'model_no_models_filtered';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor, width: 0.5),
      ),
      child: Column(
        children: [
          Icon(Icons.search_off, size: 32, color: Theme.of(context).hintColor),
          const SizedBox(height: 10),
          Text(
            title,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            subtitle.tr,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              color: Theme.of(context).hintColor,
            ),
          ),
        ],
      ),
    );
  }



  Widget _buildImportingProgress(BuildContext context) {
    return Obx(() {
      if (!controller.isImporting.value) return const SizedBox.shrink();
      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Theme.of(context).primaryColor.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Theme.of(context).primaryColor)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'model_importing'.tr,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                minHeight: 4,
                backgroundColor: Colors.transparent,
                color: Theme.of(context).primaryColor,
              ),
            ),
          ],
        ),
      );
    });
  }

  /// Estimated cloud usage (chars/4 tokens — no pricing table) & connection testing.
  Widget _usageCard(BuildContext context) {
    return Obx(() {
      final cloudModels = Get.find<CloudModelController>();
      final configuredCount = cloudModels.orderedProviders().length;
      final t = Get.isRegistered<UsageTrackerService>()
          ? Get.find<UsageTrackerService>()
          : null;
      final _ = t?.version.value;
      final totals = t?.totals() ?? {'in': 0, 'out': 0, 'calls': 0};
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final accent = Theme.of(context).primaryColor;

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: isDark ? Colors.white.withValues(alpha: 0.06) : Dt.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(LucideIcons.cloud, size: 18, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cloud AI Overview',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 14, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '$configuredCount active key${configuredCount == 1 ? '' : 's'} · ${totals['calls']} total calls',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5, color: Theme.of(context).hintColor),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => cloudModels.testAllConfiguredKeys(),
                  style: FilledButton.styleFrom(
                    backgroundColor: accent.withValues(alpha: 0.12),
                    foregroundColor: accent,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(LucideIcons.zap, size: 14),
                  label: Text(
                    'Test All',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Estimated Tokens',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).hintColor),
                ),
                Text(
                  '↓ ${UsageTrackerService.compact(totals['in'] ?? 0)} in · ↑ ${UsageTrackerService.compact(totals['out'] ?? 0)} out',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ],
        ),
      );
    });
  }

  Widget _buildGlobalCloudSearchAndFilter(
      BuildContext context, CloudModelController cloudModels) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = Theme.of(context).primaryColor;

    final categories = [
      {'id': 'all', 'label': 'All', 'icon': LucideIcons.layers},
      {'id': 'free', 'label': 'Free Only', 'icon': LucideIcons.gift},
      {'id': 'fast', 'label': 'Low Latency', 'icon': LucideIcons.zap},
      {'id': 'vision', 'label': 'Vision', 'icon': LucideIcons.eye},
      {'id': 'coding', 'label': 'Coding', 'icon': LucideIcons.code},
    ];

    return Obx(() {
      final selectedCat = cloudModels.globalCategoryFilter.value;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            onChanged: (v) => cloudModels.globalModelSearchQuery.value = v,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 13, fontWeight: FontWeight.w500),
            decoration: InputDecoration(
              hintText: 'Search all cloud models (e.g. Claude 3.5, DeepSeek R1)...',
              prefixIcon: const Icon(LucideIcons.search, size: 18),
              suffixIcon: cloudModels.globalModelSearchQuery.value.isNotEmpty
                  ? IconButton(
                      icon: const Icon(LucideIcons.x, size: 16),
                      onPressed: () {
                        cloudModels.globalModelSearchQuery.value = '';
                      },
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: categories.map((cat) {
                final isSelected = selectedCat == cat['id'];
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(cat['icon'] as IconData,
                            size: 14,
                            color: isSelected
                                ? Colors.white
                                : Theme.of(context).hintColor),
                        const SizedBox(width: 6),
                        Text(
                          cat['label'] as String,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected
                                ? Colors.white
                                : Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                    selected: isSelected,
                    onSelected: (_) {
                      cloudModels.globalCategoryFilter.value = cat['id'] as String;
                    },
                    selectedColor: accent,
                    backgroundColor: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : Colors.black.withValues(alpha: 0.04),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                        color: isSelected
                            ? accent
                            : (isDark
                                ? Colors.white.withValues(alpha: 0.1)
                                : Colors.black.withValues(alpha: 0.08)),
                      ),
                    ),
                    showCheckmark: false,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      );
    });
  }

  Widget _buildGlobalSearchResults(
      BuildContext context, CloudModelController cloudModels) {
    return Obx(() {
      final query = cloudModels.globalModelSearchQuery.value.trim().toLowerCase();
      final catFilter = cloudModels.globalCategoryFilter.value;
      if (query.isEmpty && catFilter == 'all') return const SizedBox.shrink();

      final results = <({CloudProviderInfo provider, String model, bool isFree})>[];

      for (final p in cloudModels.allProviders) {
        final models = cloudModels.modelsByProvider[p.id] ?? [];
        for (final m in models) {
          final matchesQuery = query.isEmpty ||
              m.toLowerCase().contains(query) ||
              p.name.toLowerCase().contains(query);

          bool matchesCategory = true;
          if (catFilter == 'free') {
            matchesCategory = cloudModels.isFreeModel(p.id, m);
          } else if (catFilter == 'fast') {
            matchesCategory = cloudModels.isFastModel(p.id, m);
          } else if (catFilter == 'vision') {
            matchesCategory = cloudModels.isVisionModel(p.id, m);
          } else if (catFilter == 'coding') {
            matchesCategory = cloudModels.isCodingModel(p.id, m);
          }

          if (matchesQuery && matchesCategory) {
            results.add((
              provider: p,
              model: m,
              isFree: cloudModels.isFreeModel(p.id, m),
            ));
          }
        }
      }

      final isDark = Theme.of(context).brightness == Brightness.dark;
      final accent = Theme.of(context).primaryColor;

      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: accent.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Global Search Results (${results.length})',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
                TextButton(
                  onPressed: () {
                    cloudModels.globalModelSearchQuery.value = '';
                    cloudModels.globalCategoryFilter.value = 'all';
                  },
                  child: Text('Clear Filters',
                      style: GoogleFonts.plusJakartaSans(fontSize: 11)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (results.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text(
                    'No models match your search & category filters.',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: Theme.of(context).hintColor,
                    ),
                  ),
                ),
              )
            else
              Container(
                constraints: const BoxConstraints(maxHeight: 320),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: results.length,
                  itemBuilder: (ctx, idx) {
                    final item = results[idx];
                    final p = item.provider;
                    final m = item.model;
                    final configured = cloudModels.isConfigured(p.id);
                    final isActive =
                        Get.find<SettingsController>().cloudProvider.value == p.id &&
                            cloudModels.activeModelFor(p.id) == m;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: isActive
                            ? accent.withValues(alpha: 0.12)
                            : (isDark
                                ? Colors.white.withValues(alpha: 0.04)
                                : Colors.black.withValues(alpha: 0.03)),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              p.name,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              m,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.firaCode(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (item.isFree) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 5, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.success.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'FREE',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 8,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.success,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () {
                              if (!configured) {
                                showProviderKeyDialog(context, cloudModels, p);
                              } else {
                                Get.find<SettingsController>()
                                    .setCloudProvider(p.id);
                                cloudModels.selectModel(p.id, m);
                              }
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: isActive
                                    ? AppColors.success
                                    : (configured
                                        ? accent
                                        : Theme.of(context).hintColor),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                isActive
                                    ? 'Active'
                                    : configured
                                        ? 'Select'
                                        : 'Add Key',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      );
    });
  }

  Widget _buildOnlineProviders(BuildContext context) {
    final cloudModels = Get.find<CloudModelController>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _usageCard(context),
        const SizedBox(height: 14),
        _buildGlobalCloudSearchAndFilter(context, cloudModels),
        const SizedBox(height: 14),
        _buildGlobalSearchResults(context, cloudModels),
        Row(
          children: [
            Expanded(
              child: Text(
                'model_cloud_providers'.tr,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.primary,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            Obx(() => Row(mainAxisSize: MainAxisSize.min, children: [
                  _sortChip(context, cloudModels, 'Time', 'time'),
                  const SizedBox(width: 6),
                  _sortChip(context, cloudModels, 'Name', 'name'),
                ])),
          ],
        ),
        const SizedBox(height: 8),
        _buildSyncRow(context, cloudModels),
        const SizedBox(height: 12),
        Obx(() {
          // Track ordering inputs so pin/sort/key changes rebuild order.
          cloudModels.providerSortMode.value;
          cloudModels.pinnedProviders.length;
          cloudModels.modelsByProvider.length;
          cloudModels.allProviders.length;
          cloudModels.providerSearchQuery.value;
          final keyed = cloudModels.orderedProviders();
          final unkeyedAll = cloudModels.unkeyedProviders;
          final query =
              cloudModels.providerSearchQuery.value.toLowerCase().trim();
          final unkeyed = query.isEmpty
              ? unkeyedAll
              : unkeyedAll
                  .where((p) =>
                      p.name.toLowerCase().contains(query) ||
                      p.id.toLowerCase().contains(query) ||
                      p.description.toLowerCase().contains(query))
                  .toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ...keyed.map((p) => buildProviderCard(context, p)),
              if (unkeyedAll.isNotEmpty) ...[
                const SizedBox(height: 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ADD API KEY',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color:
                                  Theme.of(context).colorScheme.primary,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Set a key to unlock these providers',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _ProviderSearchBox(cloudModels: cloudModels),
                  ],
                ),
                const SizedBox(height: 8),
                if (unkeyed.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'No provider matches “${cloudModels.providerSearchQuery.value.trim()}”.',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: Theme.of(context).hintColor,
                      ),
                    ),
                  )
                else
                  ...unkeyed.map(
                      (p) => buildAddKeyCard(context, p, cloudModels)),
              ],
            ],
          );
        }),
      ],
    );
  }

  /// Global model-list sync row: last auto-sync, cadence picker
  /// (MODEL SYNC INTERVAL HOURS), and manual sync-now.
  Widget _buildSyncRow(BuildContext context, CloudModelController cloudModels) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Obx(() {
      final hours = cloudModels.modelSyncIntervalHours.value;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: isDark ? AppColors.border : AppColors.borderLightMode),
        ),
        child: Row(children: [
          Icon(LucideIcons.refreshCw, size: 14, color: Theme.of(context).primaryColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              cloudModels.autoSyncLabel(),
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w600),
            ),
          ),
          InkWell(
            onTap: () => _showSyncIntervalDialog(context, cloudModels),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('Every ${hours}h',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).primaryColor)),
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: () => cloudModels.syncAllNow(),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : Colors.black.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('Sync now',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).hintColor)),
            ),
          ),
        ]),
      );
    });
  }

  void _showSyncIntervalDialog(
      BuildContext context, CloudModelController cloudModels) {
    const options = [6, 12, 24, 48, 168];
    Get.dialog(AlertDialog(
      title: const Text('Model sync interval'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
              'MODEL SYNC INTERVAL HOURS — how often the model list auto-refreshes from each provider.'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final h in options)
                ChoiceChip(
                  label: Text(h == 168 ? 'Weekly' : 'Every ${h}h'),
                  selected: cloudModels.modelSyncIntervalHours.value == h,
                  onSelected: (_) {
                    cloudModels.setSyncIntervalHours(h);
                    Get.back();
                  },
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Get.back(), child: const Text('Close')),
      ],
    ));
  }

  /// Time|Name sort chip for the provider list order.
  Widget _sortChip(BuildContext context, CloudModelController cloudModels,
      String label, String mode) {
    final selected = cloudModels.providerSortMode.value == mode;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: () => cloudModels.setProviderSortMode(mode),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? Theme.of(context).primaryColor.withValues(alpha: 0.15)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.black.withValues(alpha: 0.05)),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: selected
                  ? Theme.of(context).primaryColor.withValues(alpha: 0.4)
                  : Colors.transparent),
        ),
        child: Text(label,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: selected ? Theme.of(context).primaryColor : Theme.of(context).hintColor)),
      ),
    );
  }

  Widget _buildSkillsTab(BuildContext context) {
    return const ExploreSkillsTab();
  }

  Widget _buildMcpTab(BuildContext context) {
    return const ExploreMcpTab();
  }

  Widget _buildGalleryTab(BuildContext context) {
    return const GalleryView();
  }
}

/// Sticky Local-catalog search box (one per tab via the shared query —
/// it filters inside whichever filter tab is active). Stateful so
/// typing focus/text survive parent Obx rebuilds.
class _LocalSearchBox extends StatefulWidget {
  const _LocalSearchBox();

  @override
  State<_LocalSearchBox> createState() => _LocalSearchBoxState();
}

class _LocalSearchBoxState extends State<_LocalSearchBox> {
  late final TextEditingController _ctrl;

  ModelController get _mc {
    try {
      return Get.find<ModelController>();
    } catch (_) {
      throw StateError('ModelController not registered');
    }
  }

  @override
  void initState() {
    super.initState();
    String initial = '';
    try {
      initial = _mc.localSearchQuery.value;
    } catch (_) {}
    _ctrl = TextEditingController(text: initial);
    _ctrl.addListener(() {
      try {
        _mc.localSearchQuery.value = _ctrl.text;
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _ctrl,
      onChanged: (_) => setState(() {}),
      style: GoogleFonts.plusJakartaSans(fontSize: 13),
      decoration: InputDecoration(
        hintText: 'Search local models…',
        hintStyle: GoogleFonts.plusJakartaSans(fontSize: 13),
        prefixIcon: const Icon(LucideIcons.search, size: 17),
        suffixIcon: _ctrl.text.isEmpty
            ? null
            : IconButton(
                icon: const Icon(LucideIcons.x, size: 16),
                onPressed: () => _ctrl.clear(),
              ),
        border:
            OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        isDense: true,
      ),
    );
  }
}

/// Compact provider search box for the ADD API KEY header.
/// Stateful so typing focus/text survive parent Obx rebuilds; the
/// query itself lives in [CloudModelController.providerSearchQuery].
class _ProviderSearchBox extends StatefulWidget {
  final CloudModelController cloudModels;

  const _ProviderSearchBox({required this.cloudModels});

  @override
  State<_ProviderSearchBox> createState() => _ProviderSearchBoxState();
}

class _ProviderSearchBoxState extends State<_ProviderSearchBox> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
        text: widget.cloudModels.providerSearchQuery.value);
    _ctrl.addListener(() {
      widget.cloudModels.providerSearchQuery.value = _ctrl.text;
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      child: TextField(
        controller: _ctrl,
        onChanged: (_) => setState(() {}),
        style: GoogleFonts.plusJakartaSans(fontSize: 12),
        decoration: InputDecoration(
          hintText: 'Search providers',
          hintStyle: GoogleFonts.plusJakartaSans(fontSize: 12),
          prefixIcon: const Icon(LucideIcons.search, size: 15),
          suffixIcon: _ctrl.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(LucideIcons.x, size: 14),
                  onPressed: () => _ctrl.clear(),
                ),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12)),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          isDense: true,
        ),
      ),
    );
  }
}
