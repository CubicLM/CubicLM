part of '../../text_processing_toolkit_service.dart';

/// Remove Duplicate Lines — tool implementation (remove-duplicate-lines).

TptResult _tptRemoveDuplicateLines(Map<String, dynamic> v) {
  return _tptDuplicateRemover({
    ...v,
    'mode': 'lines',
  });
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsRemoveDuplicateLines() => [
        _mult('input', 'Input', def: 'one\ntwo\nOne\nthree\ntwo'),
        _bool('ci', 'Case insensitive', def: true),
        _bool('trim', 'Trim before comparing', def: true),
        _bool('keepBlank', 'Keep blank lines'),
      ];
