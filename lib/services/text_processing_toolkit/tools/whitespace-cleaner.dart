part of '../../text_processing_toolkit_service.dart';

/// Whitespace Cleaner — tool implementation (whitespace-cleaner).

TptResult _tptWhitespaceCleaner(Map<String, dynamic> v) {
  var input = _s(v, 'input');
  if (_b(v, 'removeAllWhitespace')) {
    final out = input.replaceAll(RegExp(r'\s+'), '');
    return TptResult(
      output: out,
      detail: 'Removed all whitespace (${input.length - out.length} characters).',
    );
  }
  final tabs = _i(v, 'tabsToSpaces', 0).clamp(0, 16);
  if (tabs > 0) {
    input = input.replaceAll('\t', ' ' * tabs);
  }
  var lines = input.split('\n');
  if (_b(v, 'trimLines', true)) {
    lines = lines.map((l) => l.trim()).toList();
  }
  if (_b(v, 'collapseSpaces', true)) {
    lines = lines
        .map((l) => l
            .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
            .replaceAll(RegExp(r' +([,.;:!?])'), r'$1'))
        .toList();
  }
  if (_b(v, 'removeEmptyLines')) {
    lines = lines.where((l) => l.trim().isNotEmpty).toList();
  }
  var out = lines.join('\n');
  if (_b(v, 'trimAll', true)) out = out.trim();
  final before = input.length;
  return TptResult(
    output: out,
    detail: 'Cleaned whitespace (${before - out.length} characters removed).',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsWhitespaceCleaner() => [
        _mult('input', 'Input', def: '  Hello   world  \n\n\n  Second\t line  '),
        _bool('trimLines', 'Trim lines', def: true),
        _bool('collapseSpaces', 'Collapse spaces', def: true),
        _bool('removeEmptyLines', 'Remove empty lines'),
        _bool('trimAll', 'Trim whole text', def: true),
        _num('tabsToSpaces', 'Tabs → spaces', def: 0, min: 0, max: 16),
        _bool('removeAllWhitespace', 'Strip all whitespace'),
      ];
