part of 'explore_dashboard.dart';

extension _ExploreActive on _ExploreDashboardState {
  Widget _activeCard(
    BuildContext context, {
    required bool loaded,
    required String name,
    required String backend,
    required int ctxUsed,
    required int ctxTotal,
    required double? tps,
    required double ramFrac,
    required double ctxFrac,
    required double availRam,
    required double totalRam,
    required String tierLabel,
    required int roomMb,
    required String? quant,
    required String? best,
    required ChipAdvice advice,
    required SocFamily socFam,
    required bool showImpact,
    required double snapBefore,
    required double snapAfter,
    required double impactDelta,
    required bool isLoading,
    required VoidCallback? onUnload,
    required VoidCallback onRefresh,
  }) {
    final primary = Theme.of(context).primaryColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final usedRam = (totalRam - availRam).clamp(0.0, totalRam);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: primary.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(LucideIcons.cpu, color: primary, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                loaded ? name : 'No local model loaded',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 15, fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (loaded)
              const Icon(LucideIcons.checkCircle,
                  color: AppColors.success, size: 22)
            else
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Theme.of(context).hintColor.withValues(alpha: 0.35),
                ),
              ),
          ]),
          const SizedBox(height: 4),
          Text(
            loaded
                ? '$backend${ctxTotal > 0 ? ' · ctx $ctxTotal' : ''}${tps != null ? ' · ${tps.toStringAsFixed(1)} tok/s' : ''}'
                : 'Pick a model below to run it on this device',
            style: GoogleFonts.firaCode(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurfaceVariant),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          _RingsZone(
            ramFrac: ramFrac,
            ctxFrac: ctxFrac,
            availRam: availRam,
            totalRam: totalRam,
            ctxUsed: ctxUsed,
            ctxTotal: ctxTotal,
            primary: primary,
          ),
          const SizedBox(height: 14),
          Container(
              height: 1,
              color: Theme.of(context).dividerColor.withValues(alpha: 0.4)),
          const SizedBox(height: 12),
          // SoC + Details live on one level, right above RAM Status.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SocBrandIcon(
                  family: socFam,
                  size: 16,
                  fallbackColor: Theme.of(context).hintColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${advice.chipLabel} · ${advice.quantLine} · ${advice.sizeLine}',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).hintColor),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () =>
                    Get.to(() => const DeviceInfoView()),
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.activity,
                          size: 11, color: primary),
                      const SizedBox(width: 4),
                      Text('Details',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: primary)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // ── RAM zone: label + refresh + info ──
          Row(children: [
            const Icon(LucideIcons.memoryStick, size: 15),
            const SizedBox(width: 8),
            Text('RAM Status',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5, fontWeight: FontWeight.w800)),
            const Spacer(),
            const SizedBox(width: 4),
            InkWell(
              onTap: onRefresh,
              borderRadius: BorderRadius.circular(20),
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(LucideIcons.refreshCw, size: 14),
              ),
            ),
            InkWell(
              onTap: () => _showHubInfoDialog(context,
                  totalGb: totalRam,
                  availGb: availRam,
                  usedGb: usedRam,
                  roomMb: roomMb,
                  tierLabel: tierLabel,
                  advice: advice,
                  modelLine: loaded
                      ? '$name · $backend${ctxTotal > 0 ? ' · ctx $ctxTotal' : ''}'
                      : null,
                  showImpact: showImpact,
                  snapBefore: snapBefore,
                  snapAfter: snapAfter,
                  impactDelta: impactDelta),
              borderRadius: BorderRadius.circular(20),
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(LucideIcons.info, size: 14),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          if (totalRam <= 0)
            // Service not ready yet (or unreadable): never show zeros
            // as fact — invite a retry instead of a false "critical".
            Row(children: [
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Reading device memory…',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).hintColor)),
              ),
            ])
          else ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Container(
                height: 8,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.07),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: ramFrac,
                  child: Container(
                      color: ramFrac > 0.85 ? AppColors.warning : primary),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Text('${usedRam.toStringAsFixed(1)} GB used',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).hintColor)),
              const Spacer(),
              Text(
                  '${availRam.toStringAsFixed(1)} GB free of ${totalRam.toStringAsFixed(1)} GB',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: availRam < 1.5 ? AppColors.warning : null)),
            ]),
            const SizedBox(height: 4),
            Text(
              roomMb > 0
                  ? 'Room for ≈$roomMb MB${quant != null ? ' · $quant' : ''}${best != null ? ' · ⚡ $best' : ''}'
                  : 'Memory critically low — close other apps before loading',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: roomMb > 0 ? FontWeight.w500 : FontWeight.w600,
                  color: roomMb > 0
                      ? Theme.of(context).hintColor
                      : AppColors.warning),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (showImpact) ...[
              const SizedBox(height: 4),
              Text(
                'Load impact: ${snapBefore.toStringAsFixed(1)} → ${snapAfter.toStringAsFixed(1)} GB free (${impactDelta >= 0 ? '−' : '+'}${impactDelta.abs().toStringAsFixed(1)} by this model)',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).primaryColor),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
          // Loaded state keeps the card (rings/RAM above stay visible)
          // and gains its Unload action here — same model card below in
          // Downloaded Models also offers Benchmark/Delete.
          if (loaded) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: (isLoading || onUnload == null) ? null : onUnload,
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.onSurface,
                side: BorderSide(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.8),
                ),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: Text(isLoading ? 'Loading…' : 'Unload'),
            ),
          ],
        ],
      ),
    );
  }

  /// Full explainer dialog: every number on the card, what it means, and
  /// what to do about it (chip WHY included).
  void _showHubInfoDialog(
    BuildContext context, {
    required double totalGb,
    required double availGb,
    required double usedGb,
    required int roomMb,
    required String tierLabel,
    required ChipAdvice advice,
    required String? modelLine,
    required bool showImpact,
    required double snapBefore,
    required double snapAfter,
    required double impactDelta,
  }) {
    final needForRoom =
        roomMb > 0 ? (roomMb * 1.25 / 1024 + 0.25) : availGb;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Active Intelligence'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (modelLine != null)
                _hubInfoRow('Active model', modelLine),
              if (showImpact)
                _hubInfoRow('Load impact',
                    '${snapBefore.toStringAsFixed(1)} → ${snapAfter.toStringAsFixed(1)} GB free — this model costs about ${impactDelta.abs().toStringAsFixed(1)} GB of working RAM.'),
              _hubInfoRow('Total RAM',
                  '${totalGb.toStringAsFixed(1)} GB — your phone\u2019s full memory.'),
              _hubInfoRow('Used',
                  '${usedGb.toStringAsFixed(1)} GB — Android system plus all running apps.'),
              _hubInfoRow('Free',
                  '${availGb.toStringAsFixed(1)} GB — free right now and available for loading a model.'),
              _hubInfoRow(
                  roomMb > 0 ? 'Room for ≈$roomMb MB' : 'No room right now',
                  roomMb > 0
                      ? 'A model file up to ≈$roomMb MB should load (file size × 1.25 working space + safety reserve ≈ ${needForRoom.toStringAsFixed(1)} GB free needed).'
                      : 'Free space is below the safety reserve — close other apps, then tap refresh.'),
              if (tierLabel.isNotEmpty)
                _hubInfoRow('Tier: $tierLabel',
                    'Your device class. Higher tiers run bigger models with longer context windows.'),
              _hubInfoRow('Chip: ${advice.chipLabel}',
                  '${advice.quantLine}. ${advice.sizeLine}.\n\n${advice.explainWhy}${advice.warning != null ? '\n\n${advice.warning}' : ''}'),
              _hubInfoRow('Tips',
                  '• Close heavy apps before loading\n• Prefer smaller (Q4) models on low RAM\n• Rings turn warning-colored past 85–90% — that\u2019s your cue to free space or trim context'),
              _hubInfoRow('Strict RAM guard',
                  'ON blocks loads that would crash the app; OFF asks to proceed anyway instead. Change it in Settings → Strict RAM guard.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  Widget _hubInfoRow(String title, String body) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(body,
              style:
                  GoogleFonts.plusJakartaSans(fontSize: 12.5, height: 1.45)),
        ],
      ),
    );
  }

}
