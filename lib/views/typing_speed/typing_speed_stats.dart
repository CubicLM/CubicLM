part of '../typing_speed_view.dart';

extension _TypingSpeedStats on _TypingSpeedViewState {
  Widget _statsCard() {
    final a = _analysis;
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.gauge, size: 16, color: Dt.accent),
              const SizedBox(width: 8),
              Text(
                'Live speed & counts',
                style: appFont(fontSize: 13, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _statTile('Live now', _liveWpm.toStringAsFixed(1), 'WPM',
                  Dt.accent),
              _statTile('Net speed', a.effectiveWpm.toStringAsFixed(1), 'WPM',
                  const Color(0xFF60A5FA)),
              _statTile('Raw speed', a.grossWpm.toStringAsFixed(1), 'WPM',
                  theme.hintColor),
              _statTile('Accuracy', '${(a.accuracy * 100).toStringAsFixed(0)}%',
                  'chars', const Color(0xFF34D399)),
              _statTile('Score', a.score.toString(), 'pts',
                  const Color(0xFFFFB020)),
              _statTile('Words', '${a.correctWords}/${a.typedWords}', 'correct',
                  const Color(0xFF60A5FA)),
              _statTile('Sentences', '${a.sentencesTyped}/${a.sentencesTotal}',
                  'typed', const Color(0xFFA78BFA)),
              _statTile('Wrong keywords', a.wrongWords.toString(), 'count',
                  const Color(0xFFFF5A5F)),
              _statTile('Wrong sentences', a.wrongSentences.toString(),
                  'count', const Color(0xFFFF5A5F)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Words per time unit',
            style: appFont(fontSize: 12, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          _rateRow('Per second', a.wordsPerSecond, 'words/s'),
          _rateRow('Per millisecond', a.wordsPerMillisecond, 'words/ms'),
          _rateRow('Per nanosecond', a.wordsPerNanosecond, 'words/ns'),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: a.speedFactor < 1
                  ? const Color(0xFFFF5A5F).withValues(alpha: 0.08)
                  : const Color(0xFF34D399).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(
                  a.speedFactor < 1
                      ? LucideIcons.trendingDown
                      : LucideIcons.checkCircle2,
                  size: 16,
                  color: a.speedFactor < 1
                      ? const Color(0xFFFF5A5F)
                      : const Color(0xFF34D399),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    a.speedFactor < 1
                        ? 'Speed factor ${(a.speedFactor * 100).toStringAsFixed(0)}% — '
                            '${a.wrongWords} wrong keyword(s) and '
                            '${a.wrongSentences} wrong sentence(s) slowed the car '
                            'and cut the score.'
                        : 'Clean run — no speed penalty applied.',
                    style: appFont(fontSize: 11.5, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statTile(String label, String value, String unit, Color color) {
    return Container(
      width: 104,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: appFont(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).hintColor,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: appFont(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
              color: color,
            ),
          ),
          Text(
            unit,
            style: appFont(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).hintColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _rateRow(String label, double value, String unit) {
    final text = value == 0
        ? '0'
        : (value >= 0.001
            ? value.toStringAsFixed(6)
            : value.toStringAsExponential(3));
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: appFont(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).hintColor,
              ),
            ),
          ),
          Expanded(
            child: Text(
              '$text $unit',
              style: appFont(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mistakesCard() {
    final mistakes = _analysis.mistakes;
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.alertTriangle,
                  size: 16, color: Color(0xFFFF5A5F)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Wrong keywords (${mistakes.length})',
                  style: appFont(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (mistakes.isEmpty)
            Text(
              'No wrong keyword yet. Every mistake you make is listed here.',
              style: appFont(fontSize: 11.5, color: theme.hintColor),
            )
          else
            for (final m in mistakes.take(24))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF5A5F).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'S${m.sentenceIndex + 1}',
                        style: appFont(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFFFF5A5F),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        m.isExtra
                            ? 'Extra word typed: "${m.typed}"'
                            : 'Expected "${m.expected}" → typed "${m.typed}"',
                        style: appFont(fontSize: 11.5, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
          if (mistakes.length > 24)
            Text(
              '+${mistakes.length - 24} more',
              style: appFont(fontSize: 11, color: theme.hintColor),
            ),
        ],
      ),
    );
  }

  Widget _recordsCard() {
    final theme = Theme.of(context);
    final rows = <(String, TypingRecord?, Color)>[
      ('Best car', _book.best, const Color(0xFF34D399)),
      ('Lowest car', _book.lowest, const Color(0xFFFF5A5F)),
      ('Past car', _result != null ? _book.previous : _book.latest,
          const Color(0xFF60A5FA)),
    ];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.trophy, size: 16, color: Dt.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Record cars (${_book.records.length} runs)',
                  style: appFont(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
              if (_book.records.isNotEmpty)
                TextButton(
                  onPressed: _clearRecords,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    textStyle:
                        appFont(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                  child: const Text('Clear'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: row.$3,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      row.$1,
                      style:
                          appFont(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    row.$2 == null
                        ? '— no record yet'
                        : '${row.$2!.wpm.toStringAsFixed(1)} WPM · '
                            '${(row.$2!.accuracy * 100).toStringAsFixed(0)}% · '
                            '${row.$2!.preset}',
                    style: appFont(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: row.$2 == null ? theme.hintColor : row.$3,
                    ),
                  ),
                ],
              ),
            ),
          if (_book.records.length > 1) ...[
            const SizedBox(height: 4),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Text(
              'Recent runs',
              style: appFont(fontSize: 11.5, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            for (final r in _book.records.reversed.take(5))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${r.wpm.toStringAsFixed(1)} WPM · '
                        '${(r.accuracy * 100).toStringAsFixed(0)}% · '
                        '${r.mistakes} wrong · ${r.preset}',
                        style: appFont(
                          fontSize: 11,
                          color: theme.hintColor,
                        ),
                      ),
                    ),
                    Text(
                      '${r.at.month}/${r.at.day} '
                      '${r.at.hour.toString().padLeft(2, '0')}:'
                      '${r.at.minute.toString().padLeft(2, '0')}',
                      style: appFont(fontSize: 10, color: theme.hintColor),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
