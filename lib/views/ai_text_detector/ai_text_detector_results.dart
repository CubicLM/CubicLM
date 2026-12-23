part of '../ai_text_detector_view.dart';

extension _AiTextDetectorResults on _AiTextDetectorViewState {
  Widget _emptyHint() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.5)),
        ),
        child: Column(
          children: [
            const Icon(LucideIcons.gauge, size: 34, color: Dt.accent),
            const SizedBox(height: 8),
            Text(
              'Paste text, tap Detect AI, then Humanize if needed.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).hintColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'The rainbow meter shows AI probability on a 0–100 scale; Human is the complement.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                color: Theme.of(context).hintColor,
              ),
            ),
          ],
        ),
      );

  Widget _meterCard(TextDetectionResult r) {
    final before = _result;
    final after = _afterResult;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.5)),
      ),
      child: Column(
        children: [
          if (before != null && after != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                'Original AI ${before.aiProbability}%  →  Humanized AI ${after.aiProbability}%  ($_passes pass${_passes == 1 ? '' : 'es'})',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Dt.accent,
                ),
              ),
            ),
          AiMeterGauge(
            aiPercent: r.aiProbability,
            verdict: r.verdict,
            confidence: r.confidence,
          ),
        ],
      ),
    );
  }

  Widget _statsWrap(TextDetectionResult r) {
    final s = r.stats;
    final items = [
      ('Words', '${s.words}'),
      ('Sentences', '${s.sentences}'),
      ('Avg sentence', '${s.avgSentenceWords.toStringAsFixed(1)} w'),
      ('Burstiness', s.sentenceBurstiness.toStringAsFixed(2)),
      ('Readability', '${s.fleschScore.round()} (${s.readabilityLabel})'),
      ('AI phrases', '${s.aiPhraseHits}'),
      ('Transitions', '${s.transitionHits}'),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final it in items)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHighest
                  .withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(8),
            ),
            child: RichText(
              text: TextSpan(
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10.5,
                  color: Theme.of(context).hintColor,
                ),
                children: [
                  TextSpan(text: '${it.$1}: '),
                  TextSpan(
                    text: it.$2,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Dt.accent,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _signalsCard(TextDetectionResult r) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.activity, size: 15, color: Dt.accent),
              const SizedBox(width: 8),
              Text(
                'Signals behind the score',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final s in r.signals)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    s.impact >= 0
                        ? LucideIcons.trendingUp
                        : LucideIcons.trendingDown,
                    size: 14,
                    color: s.impact >= 0
                        ? Colors.redAccent
                        : (Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFF34D399)
                            : const Color(0xFF059669)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          height: 1.35,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                        children: [
                          TextSpan(
                            text: '${s.label}: ',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          TextSpan(text: s.detail),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _sentenceHighlightsCard(TextDetectionResult r) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.highlighter, size: 15, color: Dt.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Sentence-by-sentence breakdown',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '${r.sentences.where((s) => s.aiScore >= 60).length} flagged',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).hintColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            runSpacing: 6,
            children: [
              for (final s in r.sentences)
                Tooltip(
                  message: s.reasons.isEmpty
                      ? 'AI likelihood ~${s.aiScore}%'
                      : 'AI ~${s.aiScore}% · ${s.reasons.join(', ')}',
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      color: s.aiScore >= 65
                          ? const Color(0xFFFF5A5F)
                              .withValues(alpha: isDark ? 0.24 : 0.16)
                          : s.aiScore >= 45
                              ? const Color(0xFFFFB020)
                                  .withValues(alpha: isDark ? 0.20 : 0.16)
                              : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      s.text,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        height: 1.4,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _legendDot(const Color(0xFFFF5A5F), 'Likely AI (≥65%)'),
              const SizedBox(width: 12),
              _legendDot(const Color(0xFFFFB020), 'Mixed (45–64%)'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).hintColor,
            ),
          ),
        ],
      );

}
