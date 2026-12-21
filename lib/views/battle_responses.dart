part of 'battle_arena_view.dart';

extension _BattleResponses on _BattleArenaViewState {
  Widget _verdictCard(BuildContext context, bool isDark) {
    final v = c.verdict.value!;
    final winnerId = v.winnerId;
    final winner = c.entries.firstWhere((e) => e.pick.id == winnerId,
        orElse: () => c.entries.first);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Dt.accent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Dt.accent.withValues(alpha: 0.35)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(LucideIcons.trophy, size: 20, color: Dt.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text('Overall best: ${winner.pick.label}',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 15, fontWeight: FontWeight.w800)),
          ),
        ]),
        const SizedBox(height: 10),
        Builder(builder: (_) {
          final worst = v.rows.values.fold<double>(
              0, (a, r) => r.score > a ? r.score : a);
          return Column(children: [
            for (final id in v.order)
              Builder(builder: (_) {
                final row = v.rows[id]!;
                final entry =
                    c.entries.firstWhere((e) => e.pick.id == id,
                        orElse: () => c.entries.first);
                final secs =
                    ((entry.doneMs ?? entry.elapsedMs.value) / 1000)
                        .toStringAsFixed(1);
                // Lower score = better → invert for bar length.
                final ratio = worst <= 0
                    ? 1.0
                    : (1 - (row.score - 1) / (worst <= 1 ? 1 : worst - 1))
                        .clamp(0.0, 1.0);
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                            child: Text(
                              '#${v.order.indexOf(id) + 1} ${entry.pick.label}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800),
                            ),
                          ),
                          Text('${row.score.toStringAsFixed(2)} pts',
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Dt.accent)),
                        ]),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            minHeight: 7,
                            value: ratio,
                            backgroundColor:
                                Dt.accent.withValues(alpha: 0.12),
                            valueColor:
                                const AlwaysStoppedAnimation<Color>(
                                    Dt.accent),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'finish #${row.finishRank} · speed #${row.speedRank} '
                          '(${entry.tokensPerSec.toStringAsFixed(1)} tok/s) · '
                          'length #${row.lengthRank} (${entry.chars} chars, ${secs}s)',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 11, height: 1.4,
                              color: Theme.of(context).hintColor),
                        ),
                      ]),
                );
              }),
          ]);
        }),
      ]),
    );
  }

  // ── Responses ──

  Widget _responsesHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 4),
      child: Text('RESPONSES',
          style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: Theme.of(context).hintColor)),
    );
  }

  Widget _responseTile(
      BuildContext context, bool isDark, BattleEntry e) {
    return Obx(() {
      // Chat-page parity: render markdown (code blocks get copy/share +
      // HTML live preview via CodeBlockBuilder), think tags stripped.
      final answer = splitThoughtTags(e.text.value).answer.trim();
      final shown = answer.isNotEmpty ? answer : e.text.value;
      return Card(
        child: ExpansionTile(
          title: Text(e.pick.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13, fontWeight: FontWeight.w700)),
          subtitle: Text(
            e.status.value == 'running'
                ? 'writing… ${e.chars} chars'
                : e.status.value,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                color: e.status.value == 'error'
                    ? AppColors.error
                    : Theme.of(context).hintColor),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Read aloud',
                icon: const Icon(LucideIcons.volume2, size: 16),
                onPressed: e.text.value.isEmpty
                    ? null
                    : () => _speak(e.text.value),
              ),
              IconButton(
                tooltip: 'Export .md',
                icon: const Icon(LucideIcons.download, size: 16),
                onPressed: e.text.value.isEmpty
                    ? null
                    : () => PromptExport.shareAsMarkdown(
                        shown, baseName: 'battle'),
              ),
              IconButton(
                tooltip: 'Copy response',
                icon: const Icon(LucideIcons.copy, size: 16),
                onPressed: e.text.value.isEmpty
                    ? null
                    : () => Clipboard.setData(
                        ClipboardData(text: e.text.value)),
              ),
            ],
          ),
          children: [
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1E1E2E)
                    : const Color(0xFFF8F9FA),
                borderRadius: BorderRadius.circular(12),
              ),
              child: shown.isEmpty
                  ? Text('(no output)',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          color: Theme.of(context).hintColor))
                  : MarkdownBody(
                      data: shown,
                      selectable: true,
                      styleSheet: MarkdownStyleSheet.fromTheme(
                              Theme.of(context))
                          .copyWith(
                        p: GoogleFonts.plusJakartaSans(
                            fontSize: 13, height: 1.5),
                      ),
                      builders: {
                        'code': CodeBlockBuilder(context),
                        'pre': CodeBlockBuilder(context),
                      },
                    ),
            ),
          ],
        ),
      );
    });
  }

  void _speak(String text) {
    try {
      if (Get.isRegistered<TtsService>()) {
        Get.find<TtsService>().speak(text);
      }
    } catch (_) {}
  }

  Widget _card(bool isDark, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : Dt.hairline),
      ),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
  }
}
