part of '../ai_text_detector_view.dart';

extension _AiTextDetectorInput on _AiTextDetectorViewState {
  Widget _engineStrip() {
    try {
      final s = Get.find<SettingsController>();
      return Obx(() {
        final cloud = s.inferenceMode.value == 'cloud';
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(
                cloud ? LucideIcons.cloud : LucideIcons.cpu,
                size: 15,
                color: Dt.accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  cloud
                      ? 'Detection judge: configured cloud model'
                      : 'Detection judge: local model + on-device heuristics',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        );
      });
    } catch (_) {
      return const SizedBox.shrink();
    }
  }

  Widget _inputCard() {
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
          Wrap(
            spacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(LucideIcons.fileText,
                      size: 16, color: Dt.accent),
                  const SizedBox(width: 8),
                  Text(
                    'Text to analyze',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: _busy ? null : _importDocument,
                icon: const Icon(LucideIcons.fileUp, size: 14),
                label: const Text('Import'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  textStyle: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _busy ? null : _paste,
                icon: const Icon(LucideIcons.clipboardPaste, size: 14),
                label: const Text('Paste'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  textStyle: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _busy
                    ? null
                    : () => _applyState(() {
                          _input.clear();
                          _result = null;
                          _afterResult = null;
                          _humanized = null;
                          _error = '';
                        }),
                icon: const Icon(LucideIcons.trash2, size: 14),
                label: const Text('Clear'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  textStyle: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _input,
            minLines: 7,
            maxLines: 16,
            enabled: !_busy,
            onChanged: (_) => _applyState(() {}),
            style: GoogleFonts.plusJakartaSans(fontSize: 13, height: 1.45),
            decoration: InputDecoration(
              hintText:
                  'Paste an essay, report, email or assignment, or tap Import to load PDF/DOCX…',
              hintStyle: GoogleFonts.plusJakartaSans(fontSize: 12),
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
                borderSide: const BorderSide(color: Dt.accent, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${_input.text.trim().isEmpty ? 0 : _input.text.trim().split(RegExp(r'\s+')).length} words · min 25 words for model judge',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 10.5,
              color: theme.hintColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _toneSelector() {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: HumanizeTone.values.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (context, i) {
          final tone = HumanizeTone.values[i];
          final selected = tone == _tone;
          return ChoiceChip(
            label: Text(tone.label),
            selected: selected,
            onSelected: _busy ? null : (_) => _applyState(() => _tone = tone),
            selectedColor: Dt.accent.withValues(alpha: 0.16),
            labelStyle: GoogleFonts.plusJakartaSans(
              fontSize: 11.5,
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
    );
  }

  Widget _actionRow() => Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: _busy ? null : _detect,
              icon: const Icon(LucideIcons.fileSearch, size: 17),
              label: const Text('Detect AI'),
              style: FilledButton.styleFrom(
                backgroundColor: Dt.accent,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(46),
                textStyle: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _humanize,
              icon: const Icon(LucideIcons.wand2, size: 17),
              label: const Text('Humanize'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Dt.accent,
                side: const BorderSide(color: Dt.accent),
                minimumSize: const Size.fromHeight(46),
                textStyle: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      );

}
