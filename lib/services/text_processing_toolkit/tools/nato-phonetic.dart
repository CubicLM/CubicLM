part of '../../text_processing_toolkit_service.dart';

/// NATO Phonetic — tool implementation (nato-phonetic).

TptResult _tptNatoTool(Map<String, dynamic> v) {
  return TptResult(
    output: _tptNato(_s(v, 'input')),
    detail: 'Converted to NATO phonetic alphabet.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsNatoPhonetic() => [
        _mult('input', 'Input', def: 'LOVABLE'),
      ];
