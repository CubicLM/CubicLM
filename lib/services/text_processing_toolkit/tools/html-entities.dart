part of '../../text_processing_toolkit_service.dart';

/// HTML Entities — tool implementation (html-entities).

TptResult _tptHtmlEntitiesTool(Map<String, dynamic> v) {
  final enc = _htmlEscape(_s(v, 'inputEnc'));
  final dec = _htmlUnescape(_s(v, 'inputDec'));
  return TptResult(
    output: 'ENCODED\n$enc\n\nDECODED\n$dec',
    detail: 'HTML entities encoded and decoded.',
  );
}

// ── JWT ────────────────────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsHtmlEntities() => [
        _mult('inputEnc', 'Text to encode', def: '<title>IT Tool</title>'),
        _mult('inputDec', 'Entities to decode',
            def: '&lt;title&gt;IT Tool&lt;/title&gt;'),
      ];
