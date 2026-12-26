part of '../../text_processing_toolkit_service.dart';

/// Text Editor — tool implementation (text-editor).

TptResult _specialTextEditor(String slug, Map<String, dynamic> v) {
  final text = _s(v, 'input');
  final words = text
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .length;
  final lines = text.isEmpty ? 0 : text.split('\n').length;
  final minutes = words / 200;
  final reading = minutes < 1
      ? '< 1 min read'
      : '${minutes.toStringAsFixed(1)} min read';
  final name = slug == 'text-editor' ? 'Text editor' : 'Scratchpad';
  return TptResult(
    output: text,
    detail: '$name — $words words, $lines lines, ${text.runes.length} characters ($reading).',
    meta: {
      'words': words,
      'lines': lines,
      'characters': text.runes.length,
      'slug': slug,
    },
  );
}

TptResult _tptTextEditorTool(Map<String, dynamic> v) =>
    _specialTextEditor('text-editor', v);

/// Declarative fields for this tool.
List<TptField> _tptFieldsTextEditor() => [];
