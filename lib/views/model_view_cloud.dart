part of 'model_view.dart';

extension ModelViewCloud on ModelView {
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
}
