part of '../../text_processing_toolkit_service.dart';

/// Global Text Formatter — tool implementation (global-text-formatter).

const Map<String, int> _scriptUpperExceptions = {
  'B': 0x212C, 'E': 0x2130, 'F': 0x2131, 'H': 0x210B, 'I': 0x2110,
  'L': 0x2112, 'M': 0x2133, 'R': 0x211B, 'e': 0x212F, 'g': 0x210A,
  'o': 0x2134,
};

const Map<String, int> _frakturUpperExceptions = {
  'C': 0x212D, 'H': 0x210C, 'I': 0x2111, 'R': 0x211C, 'Z': 0x2128,
};

const Map<String, int> _doubleStruckExceptions = {
  'C': 0x2102, 'H': 0x210D, 'N': 0x2115, 'P': 0x2119, 'Q': 0x211A,
  'R': 0x211D, 'Z': 0x2124,
};

const Map<String, String> _smallCapsMap = {
  'a': 'ᴀ', 'b': 'ʙ', 'c': 'ᴄ', 'd': 'ᴅ', 'e': 'ᴇ', 'f': 'ꜰ', 'g': 'ɢ',
  'h': 'ʜ', 'i': 'ɪ', 'j': 'ᴊ', 'k': 'ᴋ', 'l': 'ʟ', 'm': 'ᴍ', 'n': 'ɴ',
  'o': 'ᴏ', 'p': 'ᴘ', 'q': 'ǫ', 'r': 'ʀ', 's': 'ꜱ', 't': 'ᴛ', 'u': 'ᴜ',
  'v': 'ᴠ', 'w': 'ᴡ', 'x': 'x', 'y': 'ʏ', 'z': 'ᴢ',
};

String _fancyChar(String ch, String fmt) {
  final cp = ch.codeUnitAt(0);
  final isUpper = cp >= 0x41 && cp <= 0x5A;
  final isLower = cp >= 0x61 && cp <= 0x7A;
  final isDigit = cp >= 0x30 && cp <= 0x39;
  int? mapped;
  switch (fmt) {
    case 'bold':
      if (isUpper) mapped = 0x1D400 + (cp - 0x41);
      if (isLower) mapped = 0x1D41A + (cp - 0x61);
      if (isDigit) mapped = 0x1D7CE + (cp - 0x30);
    case 'italic':
      if (isUpper) mapped = 0x1D434 + (cp - 0x41);
      if (isLower) mapped = ch == 'h' ? 0x210E : 0x1D44E + (cp - 0x61);
    case 'bold-italic':
      if (isUpper) mapped = 0x1D468 + (cp - 0x41);
      if (isLower) mapped = 0x1D482 + (cp - 0x61);
    case 'monospace':
      if (isUpper) mapped = 0x1D670 + (cp - 0x41);
      if (isLower) mapped = 0x1D68A + (cp - 0x61);
      if (isDigit) mapped = 0x1D7F6 + (cp - 0x30);
    case 'sans':
      if (isUpper) mapped = 0x1D5A0 + (cp - 0x41);
      if (isLower) mapped = 0x1D5BA + (cp - 0x61);
      if (isDigit) mapped = 0x1D7E2 + (cp - 0x30);
    case 'script':
      if (_scriptUpperExceptions.containsKey(ch)) {
        mapped = _scriptUpperExceptions[ch];
      } else if (isUpper) {
        mapped = 0x1D49C + (cp - 0x41);
      } else if (isLower) {
        mapped = 0x1D4B6 + (cp - 0x61);
      }
    case 'fraktur':
      if (_frakturUpperExceptions.containsKey(ch)) {
        mapped = _frakturUpperExceptions[ch];
      } else if (isUpper) {
        mapped = 0x1D504 + (cp - 0x41);
      } else if (isLower) {
        mapped = 0x1D51E + (cp - 0x61);
      }
    case 'double-struck':
      if (_doubleStruckExceptions.containsKey(ch)) {
        mapped = _doubleStruckExceptions[ch];
      } else if (isUpper) {
        mapped = 0x1D538 + (cp - 0x41);
      } else if (isLower) {
        mapped = 0x1D552 + (cp - 0x61);
      } else if (isDigit) {
        mapped = 0x1D7D8 + (cp - 0x30);
      }
    case 'small-caps':
      final low = ch.toLowerCase();
      return _smallCapsMap[low] ?? ch;
    case 'underline':
      return ch == ' ' || ch == '\n' ? ch : '$ch\u0332';
    case 'strikethrough':
      return ch == ' ' || ch == '\n' ? ch : '$ch\u0336';
  }
  return mapped == null ? ch : String.fromCharCode(mapped);
}

String _applyFancy(String s, String fmt) {
  switch (fmt) {
    case 'upper':
      return s.toUpperCase();
    case 'lower':
      return s.toLowerCase();
    case 'title':
      return _titleCase(s);
    case 'sentence':
      final t = s.trim().toLowerCase();
      if (t.isEmpty) return t;
      return '${t[0].toUpperCase()}${t.substring(1)}';
  }
  final sb = StringBuffer();
  for (final r in s.runes) {
    final ch = String.fromCharCode(r);
    sb.write(_fancyChar(ch, fmt));
  }
  return sb.toString();
}

TptResult _tptGlobalTextFormatter(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final fmt = _s(v, 'fmt', 'bold');
  final target = _s(v, 'target');
  final matchCase = _b(v, 'matchCase');
  final whole = _b(v, 'whole');

  if (fmt == 'underline' || fmt == 'strikethrough') {
    // handled by _applyFancy
  }
  if (target.isEmpty) {
    return TptResult(
      output: _applyFancy(input, fmt),
      detail: 'Applied ${fmt.replaceAll('-', ' ')} formatting.',
    );
  }
  var pattern = _escapeRegExp(target);
  if (whole) pattern = r'\b$pattern\b';
  final re = RegExp(pattern, caseSensitive: matchCase);
  var count = 0;
  final out = input.replaceAllMapped(re, (m) {
    count++;
    return _applyFancy(m[0]!, fmt);
  });
  return TptResult(
    output: out,
    detail: 'Formatted $count match${count == 1 ? '' : 'es'} of "$target".',
  );
}

// ── Text Utilities ─────────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsGlobalTextFormatter() => [
        _mult('input', 'Input',
            def: 'Style your text globally with one click.'),
        _choice('fmt', 'Format',
            'bold|italic|bold-italic|monospace|script|fraktur|double-struck|sans|small-caps|underline|strikethrough|upper|lower|title|sentence'),
        _txt('target', 'Only target word (optional)'),
        _bool('matchCase', 'Match case'),
        _bool('whole', 'Whole words only'),
      ];
