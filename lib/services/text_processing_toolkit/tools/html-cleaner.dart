part of '../../text_processing_toolkit_service.dart';

/// HTML Cleaner — tool implementation (html-cleaner).

TptResult _tptHtmlCleanerTool(Map<String, dynamic> v) {
  final out = _stripHtmlTags(_s(v, 'input'), keepBreaks: _b(v, 'keepBreaks', true));
  return TptResult(
    output: out,
    detail: 'Removed HTML tags. ${out.split('\n').length} line(s) remaining.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsHtmlCleaner() => [
        _mult('input', 'HTML input',
            def:
                '<p>Hello <strong>world</strong></p><br><div>Line 2</div>'),
        _bool('keepBreaks', 'Keep line breaks', def: true),
      ];
