part of '../ai_text_detector_view.dart';

extension _AiTextDetectorHumanized on _AiTextDetectorViewState {
  Widget _humanizedCard(TextDetectionResult after) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Dt.accent.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.sparkles, size: 16, color: Dt.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Humanized result · AI ${after.aiProbability}%',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Export Document (.docx / .txt)',
                icon: const Icon(LucideIcons.download, size: 16, color: Dt.accent),
                onPressed: _exportDocument,
              ),
              IconButton(
                tooltip: 'Copy',
                icon: const Icon(LucideIcons.copy, size: 16),
                onPressed: _copyHumanized,
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (!_showDiff)
            SelectableText(
              _humanized ?? '',
              style: GoogleFonts.plusJakartaSans(fontSize: 12.5, height: 1.5),
            )
          else ...[
            Text(
              'Original vs Humanized Comparison:',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).hintColor,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'BEFORE (Original):',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.redAccent,
                    ),
                  ),
                  const SizedBox(height: 2),
                  SelectableText(
                    _input.text,
                    style: GoogleFonts.plusJakartaSans(fontSize: 11.5, height: 1.4),
                  ),
                  const SizedBox(height: 10),
                  const Divider(),
                  const SizedBox(height: 4),
                  Text(
                    'AFTER (Humanized):',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF34D399),
                    ),
                  ),
                  const SizedBox(height: 2),
                  SelectableText(
                    _humanized ?? '',
                    style: GoogleFonts.plusJakartaSans(fontSize: 11.5, height: 1.4),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: () => _applyState(() => _showDiff = !_showDiff),
                  icon: Icon(_showDiff ? LucideIcons.eyeOff : LucideIcons.eye, size: 14),
                  label: Text(_showDiff ? 'Hide Compare' : 'Compare Original'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    textStyle: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _useHumanized,
                  icon: const Icon(LucideIcons.refreshCw, size: 14),
                  label: const Text('Re-analyze this text'),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    textStyle: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
