part of 'model_view.dart';

extension ModelViewUsage on ModelView {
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
}
