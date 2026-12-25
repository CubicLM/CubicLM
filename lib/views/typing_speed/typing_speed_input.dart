part of '../typing_speed_view.dart';

extension _TypingSpeedInput on _TypingSpeedViewState {
  Widget _presetSelector() {
    final locked = _engine.isWarming || _engine.isRunning;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Game preset',
          style: appFont(fontSize: 12.5, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: TypingPreset.values.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (context, i) {
              final p = TypingPreset.values[i];
              final selected = p == _preset;
              return ChoiceChip(
                avatar: Icon(
                  p.icon,
                  size: 15,
                  color: selected ? Dt.accent : Theme.of(context).hintColor,
                ),
                label: Text(p.label),
                selected: selected,
                onSelected: locked ? null : (_) => _selectPreset(p),
                selectedColor: Dt.accent.withValues(alpha: 0.16),
                labelStyle: appFont(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? Dt.accent : Theme.of(context).hintColor,
                ),
                side: BorderSide(
                  color: selected
                      ? Dt.accent.withValues(alpha: 0.65)
                      : Theme.of(context).dividerColor.withValues(alpha: 0.5),
                ),
                visualDensity: VisualDensity.compact,
              );
            },
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _preset.blurb,
          style: appFont(
            fontSize: 11,
            height: 1.4,
            color: Theme.of(context).hintColor,
          ),
        ),
      ],
    );
  }

  /// Preset changes are blocked while the engine is active; otherwise the
  /// switch starts from a clean idle engine so no stale run/overlay stays.
  void _selectPreset(TypingPreset p) {
    if (p == _preset || _engine.isWarming || _engine.isRunning) return;
    applyState(() => _preset = p);
    _restart();
  }

  Widget _previewCard() {
    final warming = _engine.isWarming;
    final running = _engine.isRunning;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.5)),
      ),
      child: Column(
        children: [
          if (_preset.hasTrack)
            TypingTrackView(
              preset: _preset,
              racers: _racers,
              warming: warming,
              running: running,
              overlay: _overlay,
              stageProgress: _engine.stageProgress(DateTime.now()),
              hint: _hint,
            )
          else
            Stack(
              alignment: Alignment.center,
              children: [
                TypingSpeedMeter(
                  wpm: _liveWpm,
                  preset: _preset,
                  live: running,
                  caption: _hint,
                ),
                if (_overlay.isNotEmpty)
                  Positioned(
                    top: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _overlay,
                        style: appFont(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 8),
          _legendRow(),
        ],
      ),
    );
  }

  Widget _legendRow() {
    return Wrap(
      spacing: 10,
      runSpacing: 4,
      children: [
        for (final r in _racers)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: r.color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                '${r.shortLabel} ${r.wpm.toStringAsFixed(0)} WPM',
                style: appFont(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).hintColor,
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _passageCard() {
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
              Icon(LucideIcons.fileText, size: 16, color: Dt.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Passage — ${_passage.title}',
                  style: appFont(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
              TextButton.icon(
                onPressed: _engine.isRunning ? null : _pickPassage,
                icon: const Icon(LucideIcons.shuffle, size: 14),
                label: const Text('Change'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  textStyle:
                      appFont(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          RichText(
            text: TextSpan(
              style: appFont(
                fontSize: 14,
                height: 1.55,
                color: theme.colorScheme.onSurface,
              ),
              children: _passageSpans(theme),
            ),
          ),
        ],
      ),
    );
  }

  /// Original passage text with each word coloured by its judged state, so
  /// punctuation and spacing stay exactly as written.
  List<TextSpan> _passageSpans(ThemeData theme) {
    final text = _passage.text;
    final spans = TypingSpeedService.wordSpans(text);
    final judged = _analysis.judgedWords;
    final current = _engine.isRunning ? typedWordCount() - 1 : -1;
    final out = <TextSpan>[];
    var cursor = 0;
    for (var i = 0; i < spans.length; i++) {
      final s = spans[i];
      if (s.start > cursor) {
        out.add(TextSpan(text: text.substring(cursor, s.start)));
      }
      final wrong = _isWordWrong(i);
      out.add(TextSpan(
        text: text.substring(s.start, s.end),
        style: TextStyle(
          color: i < judged
              ? (wrong
                  ? const Color(0xFFFF5A5F)
                  : const Color(0xFF34D399))
              : (i == current ? Dt.accent : null),
          fontWeight: i < judged ? FontWeight.w700 : null,
          backgroundColor:
              i == current ? Dt.accent.withValues(alpha: 0.14) : null,
        ),
      ));
      cursor = s.end;
    }
    if (cursor < text.length) {
      out.add(TextSpan(text: text.substring(cursor)));
    }
    return out;
  }

  int typedWordCount() => _input.text
      .split(RegExp(r'\s+'))
      .where((t) => t.trim().isNotEmpty)
      .length;

  bool _isWordWrong(int index) =>
      _analysis.mistakes.any((m) => m.wordIndex == index);

  Future<void> _pickPassage() async {
    final all = TypingSpeedService.passages();
    final picked = await showModalBottomSheet<TypingPassage>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text(
              'Choose a passage',
              style: appFont(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            for (final p in all)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                title: Text(
                  p.title,
                  style: appFont(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  p.text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: appFont(fontSize: 11.5),
                ),
                trailing: Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: Theme.of(ctx).hintColor,
                ),
                onTap: () => Navigator.pop(ctx, p),
              ),
            const Divider(height: 20),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: Icon(LucideIcons.pencil, size: 18, color: Dt.accent),
              title: Text(
                'Custom passage…',
                style: appFont(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'Type or paste your own text (12+ words).',
                style: appFont(fontSize: 11.5),
              ),
              onTap: () => Navigator.pop(ctx, _customSentinel),
            ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    if (identical(picked, _customSentinel)) {
      await _customPassageDialog();
      return;
    }
    _restart(passage: picked);
  }

  Future<void> _customPassageDialog() async {
    final ctrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Custom passage'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: ctrl,
              autofocus: true,
              minLines: 4,
              maxLines: 8,
              style: appFont(fontSize: 13.5, height: 1.45),
              decoration: InputDecoration(
                hintText: 'Paste or write the text you want to type…',
                hintStyle: appFont(fontSize: 12),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '12–1200 characters. Multi-sentence text gives the wrong-sentence '
              'penalty something to work with.',
              style: appFont(fontSize: 10.5),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            style: FilledButton.styleFrom(backgroundColor: Dt.accent),
            child: const Text('Use text'),
          ),
        ],
      ),
    );
    final text = (result ?? '').trim();
    ctrl.dispose();
    if (text.isEmpty) return;
    final error = TypingSpeedService.validatePassage(text);
    if (error != null) {
      if (mounted) applyState(() => _notice = error);
      return;
    }
    _restart(
      passage: TypingPassage(id: 'custom', title: 'Custom passage', text: text),
    );
  }

  Widget _typingBox() {
    final theme = Theme.of(context);
    final enabled = !_engine.isFinished;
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
              Icon(LucideIcons.keyboard, size: 16, color: Dt.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _engine.isRunning
                      ? 'Typing — race is live'
                      : (_engine.isWarming
                          ? 'Engine warm-up — keep typing'
                          : 'Type here to start the engine'),
                  style: appFont(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                _formatDuration(_elapsed),
                style: appFont(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Dt.accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _input,
            focusNode: _focus,
            enabled: enabled,
            onChanged: _onChanged,
            maxLines: 6,
            minLines: 4,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.none,
            keyboardType: TextInputType.multiline,
            style: appFont(fontSize: 14, height: 1.5),
            decoration: InputDecoration(
              hintText: _engine.isWarming
                  ? 'Keep typing… READY → 1 → 2 → 3 → GO!'
                  : 'Start typing here. The engine needs continuous typing '
                      'through READY, 1, 2, 3 before the race starts.',
              hintStyle: appFont(fontSize: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: theme.dividerColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: theme.dividerColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Dt.accent, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _engine.isWarming
                ? 'Warm-up typing is discarded at GO — the passage starts clean. '
                    '${_analysis.typedWords} / ${_analysis.referenceWords} words'
                : '${_analysis.typedWords} / ${_analysis.referenceWords} words · '
                    '${_analysis.sentencesTyped} / ${_analysis.sentencesTotal} sentences',
            style: appFont(fontSize: 10.5, color: theme.hintColor),
          ),
        ],
      ),
    );
  }

  Widget _actionRow() {
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: _engine.isRunning ? _finish : null,
            icon: const Icon(LucideIcons.flag, size: 17),
            label: const Text('Finish run'),
            style: FilledButton.styleFrom(
              backgroundColor: Dt.accent,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(46),
              textStyle: appFont(fontSize: 13, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _restart(),
            icon: const Icon(LucideIcons.rotateCcw, size: 17),
            label: const Text('New race'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Dt.accent,
              side: BorderSide(color: Dt.accent),
              minimumSize: const Size.fromHeight(46),
              textStyle: appFont(fontSize: 13, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final t = (d.inMilliseconds.remainder(1000) ~/ 100).toString();
    return '$m:$s.$t';
  }
}
