import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../controllers/settings_controller.dart';
import '../services/text_detector_service.dart';
import '../theme/design_tokens.dart';
import 'ai_text_meter.dart';

/// CubicAI Text Detector & Humanizer — paste text, measure AI probability on
/// a rainbow analog meter, then rewrite through the user's configured model.
class AiTextDetectorView extends StatefulWidget {
  const AiTextDetectorView({super.key});

  @override
  State<AiTextDetectorView> createState() => _AiTextDetectorViewState();
}

class _AiTextDetectorViewState extends State<AiTextDetectorView> {
  final _input = TextEditingController();
  TextDetectionResult? _result;
  TextDetectionResult? _afterResult;
  String? _humanized;
  String _stage = '';
  String _error = '';
  bool _busy = false;
  int _passes = 0;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _setStage(String s) {
    if (!mounted) return;
    setState(() => _stage = s);
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (text.trim().isEmpty) return;
    setState(() {
      _input.text = text;
      _error = '';
    });
  }

  Future<void> _detect() async {
    final text = _input.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Paste some text first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
      _stage = 'Analyzing style…';
      _humanized = null;
      _afterResult = null;
      _passes = 0;
    });
    try {
      final r = await TextDetectorService.detect(text, onStage: _setStage);
      if (!mounted) return;
      setState(() {
        _result = r;
        _busy = false;
        _stage = '';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _busy = false;
        _stage = '';
      });
    }
  }

  Future<void> _humanize() async {
    final text = _input.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Paste some text first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
      _stage = 'Preparing rewrite…';
      _humanized = null;
      _afterResult = null;
      _passes = 0;
    });
    try {
      var check = _result ?? await TextDetectorService.detect(text, onStage: _setStage);
      var current = text;
      var passes = 0;
      for (var pass = 0; pass < 2; pass++) {
        passes++;
        current = await TextDetectorService.rewriteHuman(
          current,
          pass: pass,
          feedback: check.signals.map((s) => s.label).toList(),
          onStage: _setStage,
        );
        _setStage('Re-checking AI probability…');
        check = await TextDetectorService.detect(current, onStage: _setStage);
        if (check.aiProbability <= 35) break;
      }
      if (!mounted) return;
      setState(() {
        _result ??= TextDetectorService.analyzeHeuristics(text);
        _humanized = current;
        _afterResult = check;
        _passes = passes;
        _busy = false;
        _stage = '';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _busy = false;
        _stage = '';
      });
    }
  }

  Future<void> _copyHumanized() async {
    final text = _humanized;
    if (text == null) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    Get.snackbar('Copied', 'Humanized text copied to clipboard.');
  }

  void _useHumanized() {
    final text = _humanized;
    if (text == null) return;
    setState(() {
      _input.text = text;
      _result = _afterResult;
      _afterResult = null;
      _humanized = null;
      _error = '';
    });
  }

  void _showInfo() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'How this tool works',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                _infoBlock(
                  '1. Detection (0–100 AI)',
                  'The meter blends local stylometric signals with your configured AI model as a second judge. Local signals include sentence-rhythm variation (burstiness), formulaic AI phrases, transition-word density, paragraph uniformity and conversational markers (contractions, first-person voice, questions). The needle points to AI probability; Human = 100 − AI.',
                ),
                _infoBlock(
                  '2. Humanization loop',
                  'The Humanize button rewrites through your selected model (local GGUF or cloud), explicitly preserving facts, numbers, names, citations and markdown. After each rewrite the text is re-detected; the loop stops when AI probability is ≤ 35% or after two passes.',
                ),
                _infoBlock(
                  '3. Why results differ from other detectors',
                  'Every detector is statistical. ZeroGPT, Turnitin and others use different models and thresholds, so no tool can guarantee 0% or 100% everywhere. This tool gives an estimate and shows the signals behind the score instead of a single opaque number.',
                ),
                _infoBlock(
                  '4. Privacy',
                  'Local mode keeps your text on this device. Cloud mode sends the text to your configured cloud provider. Use the privacy toggle in Settings if you need local-only work.',
                ),
                _infoBlock(
                  '5. Fair use',
                  'Use this to improve clarity, tone and originality — not to misrepresent authorship. Follow your school, university or employer’s AI policy.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoBlock(String title, String body) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              body,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                height: 1.45,
                color: Theme.of(context).hintColor,
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = _afterResult ?? _result;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'CubicAI Text Detector & Humanizer',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'How this tool works',
            icon: const Icon(LucideIcons.info, size: 20),
            onPressed: _showInfo,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _engineStrip(),
          const SizedBox(height: 10),
          _inputCard(),
          const SizedBox(height: 12),
          _actionRow(),
          if (_busy) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _stage.isEmpty ? 'Working…' : _stage,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.hintColor,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (_error.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.redAccent.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
              ),
              child: Text(
                _error,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: Colors.redAccent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (active == null && !_busy) ...[
            const SizedBox(height: 18),
            _emptyHint(),
          ],
          if (active != null) ...[
            const SizedBox(height: 14),
            _meterCard(active),
            const SizedBox(height: 12),
            _statsWrap(active),
            if (active.signals.isNotEmpty) ...[
              const SizedBox(height: 12),
              _signalsCard(active),
            ],
            if (active.modelError != null) ...[
              const SizedBox(height: 8),
              Text(
                'Model judge unavailable — using local heuristics only.\n${active.modelError}',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10.5,
                  color: theme.hintColor,
                ),
              ),
            ],
          ],
          if (_humanized != null && _afterResult != null) ...[
            const SizedBox(height: 14),
            _humanizedCard(_afterResult!),
          ],
        ],
      ),
    );
  }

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
          Row(
            children: [
              const Icon(LucideIcons.fileText, size: 16, color: Dt.accent),
              const SizedBox(width: 8),
              Text(
                'Text to analyze',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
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
                    : () => setState(() {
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
            onChanged: (_) => setState(() {}),
            style: GoogleFonts.plusJakartaSans(fontSize: 13, height: 1.45),
            decoration: InputDecoration(
              hintText:
                  'Paste an essay, report, email or assignment here…',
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
            '${_input.text.trim().isEmpty ? 0 : _input.text.trim().split(RegExp(r'\\s+')).length} words · min 25 words for model judge',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 10.5,
              color: theme.hintColor,
            ),
          ),
        ],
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
                        : Colors.greenAccent,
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
                tooltip: 'Copy',
                icon: const Icon(LucideIcons.copy, size: 16),
                onPressed: _copyHumanized,
              ),
            ],
          ),
          const SizedBox(height: 4),
          SelectableText(
            _humanized ?? '',
            style: GoogleFonts.plusJakartaSans(fontSize: 12.5, height: 1.5),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _useHumanized,
                  icon: const Icon(LucideIcons.refreshCw, size: 15),
                  label: const Text('Re-analyze this text'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
