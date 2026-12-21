part of 'battle_arena_view.dart';

extension _BattleMonitor on _BattleArenaViewState {
  Widget _promptCard(BuildContext context, bool isDark) {
    return _card(isDark, [
      TextField(
        controller: _promptCtrl,
        enabled: !c.running.value,
        maxLines: 4,
        minLines: 2,
        onChanged: (v) => c.prompt.value = v,
        style: GoogleFonts.plusJakartaSans(fontSize: 14, height: 1.45),
        decoration: InputDecoration(
          hintText: 'One prompt for every contender…',
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12)),
          contentPadding: const EdgeInsets.all(12),
        ),
      ),
      const SizedBox(height: 12),
      SizedBox(
        width: double.infinity,
        child: SegmentedButton<String>(
          segments: const [
            ButtonSegment(
              value: 'parallel',
              icon: Icon(LucideIcons.zap, size: 15),
              label: Text('Same-time'),
            ),
            ButtonSegment(
              value: 'sequential',
              icon: Icon(LucideIcons.listOrdered, size: 15),
              label: Text('One-by-one'),
            ),
          ],
          selected: {c.mode.value},
          onSelectionChanged:
              c.running.value ? null : (s) => c.setMode(s.first),
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            visualDensity: VisualDensity.compact,
          ),
        ),
      ),
      if (c.mode.value == 'sequential')
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Runs in pick order — each starts instantly when the previous finishes. On-device contender allowed.',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5, color: Theme.of(context).hintColor),
          ),
        ),
      const SizedBox(height: 12),
      SizedBox(
        width: double.infinity,
        child: c.running.value
            ? OutlinedButton.icon(
                onPressed: c.stop,
                icon: const Icon(LucideIcons.square, size: 16),
                label: const Text('Stop battle'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: BorderSide(
                      color: AppColors.error.withValues(alpha: 0.4)),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              )
            : FilledButton.icon(
                onPressed: c.canFight ? c.fight : null,
                icon: const Icon(LucideIcons.swords, size: 18),
                label: const Text('FIGHT'),
                style: FilledButton.styleFrom(
                  backgroundColor: Dt.accent,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
      ),
    ]);
  }

  // ── Monitor ──

  Widget _monitorCard(BuildContext context, bool isDark) {
    return _card(isDark, [
      Row(children: [
        const Icon(LucideIcons.activity, size: 18, color: Dt.accent),
        const SizedBox(width: 10),
        Text('Monitor',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 15, fontWeight: FontWeight.w800)),
        const Spacer(),
        if (c.running.value)
          Text('LIVE',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppColors.error)),
      ]),
      const SizedBox(height: 8),
      for (final e in c.entries) _monitorRow(context, e),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          c.mode.value == 'sequential'
              ? 'One-by-one: finish order = run order; speed + length decide.'
              : 'Finish 40% · speed 30% · length 30%. Speed ≈ output ÷ time.',
          style: GoogleFonts.plusJakartaSans(
              fontSize: 11, color: Theme.of(context).hintColor),
        ),
      ),
    ]);
  }

  Widget _monitorRow(BuildContext context, BattleEntry e) {
    return Obx(() {
      final place = c.placeOf(e.pick.id);
      final medal = place == 1
          ? '🥇'
          : place == 2
              ? '🥈'
              : place == 3
                  ? '🥉'
                  : '';
      final st = e.status.value;
      final secs = (e.elapsedMs.value / 1000).toStringAsFixed(1);
      final ttft = e.firstTokenMs == null
          ? ''
          : ' · TTFT ${(e.firstTokenMs! / 1000).toStringAsFixed(1)}s';
      final detail = st == 'error'
          ? (e.error ?? 'error')
          : st == 'running'
              ? '$secs s · ${e.tokensPerSec.toStringAsFixed(1)} tok/s · ${e.chars} chars$ttft'
              : '$secs s · ${e.tokensPerSec.toStringAsFixed(1)} tok/s · ${e.chars} chars$ttft';
      // Normalize bars against the best finished contender.
      final best = _bestMetrics();
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(children: [
          SizedBox(
            width: 26,
            child: st == 'running'
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(medal,
                    style: const TextStyle(fontSize: 16)),
          ),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.pick.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                  Text(detail,
                      maxLines: st == 'error' ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          color: st == 'error'
                              ? AppColors.error
                              : Theme.of(context).hintColor)),
                  if (st != 'error') ...[
                    const SizedBox(height: 5),
                    _metricBar(
                        'SPD',
                        best.speed <= 0
                            ? 0
                            : (e.tokensPerSec / best.speed)
                                .clamp(0.0, 1.0),
                        Dt.accent),
                    const SizedBox(height: 3),
                    _metricBar(
                        'INFO',
                        best.chars <= 0
                            ? 0
                            : (e.chars / best.chars).clamp(0.0, 1.0),
                        AppColors.success),
                  ],
                ]),
          ),
        ]),
      );
    });
  }

  ({double speed, int chars}) _bestMetrics() {
    var speed = 0.0;
    var chars = 0;
    for (final e in c.entries) {
      if (e.status.value == 'error') continue;
      if (e.tokensPerSec > speed) speed = e.tokensPerSec;
      if (e.chars > chars) chars = e.chars;
    }
    return (speed: speed, chars: chars);
  }

  Widget _metricBar(String tag, double ratio, Color color) {
    return Row(children: [
      SizedBox(
        width: 30,
        child: Text(tag,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: color)),
      ),
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            minHeight: 5,
            value: ratio,
            backgroundColor: color.withValues(alpha: 0.12),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ),
    ]);
  }

  // ── Verdict ──

}
