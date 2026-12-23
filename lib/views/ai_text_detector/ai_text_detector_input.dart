part of '../ai_text_detector_view.dart';

extension _AiTextDetectorInput on _AiTextDetectorViewState {
  /// Active-model strip with the SAME global switcher sheet as chat
  /// (`showModelSwitcherSheet`). Tapping the name (or Switch model)
  /// opens the Local/Cloud popup, so the judge/humanizer model can be
  /// changed without leaving this screen.
  Widget _engineStrip() {
    try {
      final s = Get.find<SettingsController>();
      return Obx(() {
        final cloud = s.inferenceMode.value == 'cloud';
        String name;
        bool ready;
        if (cloud) {
          ready = Get.isRegistered<CloudService>() &&
              Get.find<CloudService>().isConfigured;
          name = 'Cloud model';
          if (Get.isRegistered<CloudModelController>()) {
            final cm = Get.find<CloudModelController>();
            final m = cm.activeModelFor(cm.activeProvider);
            if (m.isNotEmpty) name = m;
          }
        } else {
          ready = Get.isRegistered<InferenceService>() &&
              Get.find<InferenceService>().isModelLoaded.value;
          name = Get.isRegistered<InferenceService>()
              ? Get.find<InferenceService>().loadedModelName.value
              : '';
          if (name.isEmpty) name = 'Local model';
        }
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
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: ready
                      ? const Color(0xFF34D399)
                      : Colors.orangeAccent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  onTap: () => showModelSwitcherSheet(context),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            ready
                                ? name
                                : (cloud
                                    ? 'Cloud not configured — tap to switch'
                                    : 'No local model loaded — tap to switch'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(LucideIcons.chevronDown,
                            size: 14, color: Theme.of(context).hintColor),
                      ],
                    ),
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: cloud
                      ? Dt.accent.withValues(alpha: 0.14)
                      : Theme.of(context).dividerColor.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(cloud ? 'CLOUD' : 'LOCAL',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color:
                            cloud ? Dt.accent : Theme.of(context).hintColor)),
              ),
              if (!ready) ...[
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => showModelSwitcherSheet(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: Dt.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    textStyle: GoogleFonts.plusJakartaSans(
                        fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                  child: const Text('Switch model'),
                ),
              ],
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
