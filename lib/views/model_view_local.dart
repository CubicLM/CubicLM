part of 'model_view.dart';

extension ModelViewLocal on ModelView {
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
}
