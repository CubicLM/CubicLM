part of '../../text_processing_toolkit_service.dart';

/// Text to Unicode — tool implementation (text-to-unicode).

TptResult _tptTextToUnicodeTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'text-to-unicode');
  if (mode == 'unicode-to-text') {
    final out = input.replaceAllMapped(
      RegExp(r'&#x([0-9a-fA-F]+);|&#(\d+);', caseSensitive: false),
      (m) {
        final cp = m[1] != null
            ? int.tryParse(m[1]!, radix: 16)
            : int.tryParse(m[2]!);
        return cp == null ? m[0]! : String.fromCharCode(cp);
      },
    );
    return TptResult(
      output: out,
      detail: 'Converted Unicode numeric entities to text.',
    );
  }
  final out = input.runes.map((r) => '&#$r;').join();
  return TptResult(
    output: out,
    detail: 'Converted ${input.runes.length} character${input.runes.length == 1 ? '' : 's'} to Unicode entities.',
  );
}

// ── YAML ↔ TOML / JSON ───────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsTextToUnicode() => [
        _mult('input', 'Input', def: 'Café ☕'),
        _choice('mode', 'Mode', 'text-to-unicode|unicode-to-text',
            def: 'text-to-unicode'),
      ];
