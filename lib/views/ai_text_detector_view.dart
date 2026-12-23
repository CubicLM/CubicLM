import 'dart:async';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../controllers/cloud_model_controller.dart';
import '../controllers/settings_controller.dart';
import '../services/cloud_service.dart';
import '../services/document_extractor_service.dart';
import '../services/inference_service.dart';
import '../widgets/model_switcher_sheet.dart';
import '../services/documents/office_io.dart';
import '../services/text_detector_service.dart';
import '../theme/design_tokens.dart';
import '../utils/export_file.dart';
import 'ai_text_detector/ai_text_meter.dart';

part 'ai_text_detector/ai_text_detector_actions.dart';
part 'ai_text_detector/ai_text_detector_humanized.dart';
part 'ai_text_detector/ai_text_detector_info.dart';
part 'ai_text_detector/ai_text_detector_input.dart';
part 'ai_text_detector/ai_text_detector_results.dart';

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
  bool _showDiff = false;
  HumanizeTone _tone = HumanizeTone.natural;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _setStage(String s) {
    if (!mounted) return;
    setState(() => _stage = s);
  }

  void _applyState(void Function() fn) => setState(fn);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = _afterResult ?? _result;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'AI Detector & Humanizer',
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w800,
            fontSize: 17,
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
          const SizedBox(height: 10),
          _toneSelector(),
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
            if (active.sentences.isNotEmpty) ...[
              const SizedBox(height: 12),
              _sentenceHighlightsCard(active),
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

}
