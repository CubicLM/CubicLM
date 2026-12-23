part of '../text_detector_service.dart';

  /// Rewrites text through the configured model. Facts, numbers, names and
  /// markdown structure are explicitly preserved. Long texts are chunked by
  /// paragraph so models do not truncate the document.
  Future<String> _rewriteHumanImpl(
    String input, {
    int pass = 0,
    HumanizeTone tone = HumanizeTone.natural,
    List<String> feedback = const [],
    List<String> flaggedSentences = const [],
    void Function(String stage)? onStage,
  }) async {
    final text = input.trim();
    if (text.isEmpty) throw Exception('Paste some text first.');
    final chunks = _chunkByParagraphs(text, maxWords: 650);
    if (chunks.length == 1) {
      return _rewriteChunk(
        chunks.first,
        pass: pass,
        tone: tone,
        feedback: feedback,
        flaggedSentences: flaggedSentences,
        onStage: onStage,
      );
    }
    final parts = <String>[];
    for (var i = 0; i < chunks.length; i++) {
      onStage?.call(
        'Pass ${pass + 1} · rewriting part ${i + 1}/${chunks.length}…',
      );
      final rewritten = await _rewriteChunk(
        chunks[i],
        pass: pass,
        tone: tone,
        feedback: feedback,
        flaggedSentences: flaggedSentences,
      );
      parts.add(rewritten);
    }
    return parts.join('\n\n');
  }

  Future<String> _rewriteChunk(
    String text, {
    required int pass,
    required HumanizeTone tone,
    required List<String> feedback,
    required List<String> flaggedSentences,
    void Function(String stage)? onStage,
  }) async {
    onStage?.call(
      pass == 0
          ? 'Rewriting (${tone.label})…'
          : 'Polishing pass ${pass + 1} (${tone.label})…',
    );
    final stats = _statsOfImpl(text);
    final maxTokens = (stats.words * 2 + 400).clamp(600, 4096);
    final raw = await _askModel(
      system:
          'You are a careful human editor. Rewrite text so it reads like a '
          'skilled human wrote it, without changing facts, numbers, names, '
          'citations, links, or meaning. Target tone: ${tone.label} — ${tone.instruction} '
          'Vary sentence length dramatically (mix short punchy lines with longer '
          'ones), remove formulaic AI phrasing and generic transitions, prefer '
          'concrete wording, keep markdown structure, and do not add new claims. '
          'Never mention that you rewrote it. Output only the rewritten text.',
      prompt: [
        if (feedback.isNotEmpty)
          'Previous detector feedback to fix: ${feedback.join('; ')}',
        if (flaggedSentences.isNotEmpty)
          'Pay extra attention to making these robotic-sounding sentences natural:\n- ${flaggedSentences.take(5).join('\n- ')}',
        if (pass > 0)
          'This is polish pass ${pass + 1}. Make the rhythm less even and remove any remaining generic phrasing.',
        'TEXT:\n"""\n$text\n"""',
      ].join('\n\n'),
      temperature: 0.85,
      maxTokens: maxTokens,
    );
    if (raw == null) {
      throw Exception('No AI model is available. Load a local model or configure cloud mode.');
    }
    return _stripFences(raw);
  }

  List<String> _chunkByParagraphs(String text, {required int maxWords}) {
    final totalWords = text.split(RegExp(r'\s+')).length;
    if (totalWords <= maxWords) return [text];
    final paras = text.split(RegExp(r'\n\s*\n'));
    final chunks = <String>[];
    final current = <String>[];
    var count = 0;
    for (final p in paras) {
      final trimmed = p.trim();
      if (trimmed.isEmpty) continue;
      final w = trimmed.split(RegExp(r'\s+')).length;
      if (current.isNotEmpty && count + w > maxWords) {
        chunks.add(current.join('\n\n'));
        current.clear();
        count = 0;
      }
      current.add(trimmed);
      count += w;
    }
    if (current.isNotEmpty) chunks.add(current.join('\n\n'));
    return chunks.isEmpty ? [text] : chunks;
  }


  String _stripFences(String s) {
    var out = s.trim();
    if (out.startsWith('```')) {
      out = out.replaceFirst(RegExp(r'^```[a-zA-Z]*\s*'), '');
      if (out.endsWith('```')) out = out.substring(0, out.length - 3);
    }
    return out.trim();
  }
