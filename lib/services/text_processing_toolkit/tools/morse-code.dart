part of '../../text_processing_toolkit_service.dart';

/// Morse Code — tool implementation (morse-code).

const Map<String, String> _tptMorseMap = {
  'A': '.-', 'B': '-...', 'C': '-.-.', 'D': '-..', 'E': '.', 'F': '..-.',
  'G': '--.', 'H': '....', 'I': '..', 'J': '.---', 'K': '-.-', 'L': '.-..',
  'M': '--', 'N': '-.', 'O': '---', 'P': '.--.', 'Q': '--.-', 'R': '.-.',
  'S': '...', 'T': '-', 'U': '..-', 'V': '...-', 'W': '.--', 'X': '-..-',
  'Y': '-.--', 'Z': '--..',
  '0': '-----', '1': '.----', '2': '..---', '3': '...--', '4': '....-',
  '5': '.....', '6': '-....', '7': '--...', '8': '---..', '9': '----.',
  '.': '.-.-.-', ',': '--..--', '?': '..--..', '!': '-.-.--', "'": '.----.',
  '"': '.-..-.', '/': '-..-.', '(': '-.--.', ')': '-.--.-', '&': '.-...',
  ':': '---...', ';': '-.-.-.', '=': '-...-', '+': '.-.-.', '-': '-....-',
  '_': '..--.-', r'$': '...-..-', '@': '.--.-.',
};
final Map<String, String> _tptMorseReverse = {
  for (final e in _tptMorseMap.entries) e.value: e.key,
};

String _tptToMorse(String text) {
  return text
      .toUpperCase()
      .split('\n')
      .map((line) => line
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .map((word) => word
              .split('')
              .map((c) => _tptMorseMap[c] ?? '')
              .where((m) => m.isNotEmpty)
              .join(' '))
          .join(' / '))
      .join('\n');
}

String _tptFromMorse(String morse) {
  return morse
      .split('\n')
      .map((line) => line
          .split(RegExp(r'\s*/\s*'))
          .map((word) => word
              .trim()
              .split(RegExp(r'\s+'))
              .where((t) => t.isNotEmpty)
              .map((m) => _tptMorseReverse[m] ?? '')
              .join(''))
          .join(' '))
      .join('\n');
}

TptResult _tptMorseTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'enc');
  final out = mode == 'dec' ? _tptFromMorse(input) : _tptToMorse(input);
  return TptResult(
    output: out,
    detail: mode == 'dec' ? 'Decoded Morse code to text.' : 'Encoded text to Morse code.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsMorseCode() => [
        _mult('input', 'Input', def: 'SOS HELP'),
        _choice('mode', 'Mode', 'enc|dec', def: 'enc'),
      ];
