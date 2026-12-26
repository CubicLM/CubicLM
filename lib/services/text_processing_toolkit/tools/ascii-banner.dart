part of '../../text_processing_toolkit_service.dart';

/// ASCII Banner — tool implementation (ascii-banner).

const Map<String, List<String>> _advPixelFont = {
  'A': [' ### ', '#   #', '#####', '#   #', '#   #'],
  'B': ['#### ', '#   #', '#### ', '#   #', '#### '],
  'C': [' ####', '#    ', '#    ', '#    ', ' ####'],
  'D': ['###  ', '#  # ', '#   #', '#  # ', '###  '],
  'E': ['#####', '#    ', '#### ', '#    ', '#####'],
  'F': ['#####', '#    ', '#### ', '#    ', '#    '],
  'G': [' ####', '#    ', '#  ##', '#   #', ' ### '],
  'H': ['#   #', '#   #', '#####', '#   #', '#   #'],
  'I': ['###', ' # ', ' # ', ' # ', '###'],
  'J': ['  ###', '    #', '    #', '#   #', ' ### '],
  'K': ['#   #', '#  # ', '###  ', '#  # ', '#   #'],
  'L': ['#    ', '#    ', '#    ', '#    ', '#####'],
  'M': ['#   #', '## ##', '# # #', '#   #', '#   #'],
  'N': ['#   #', '##  #', '# # #', '#  ##', '#   #'],
  'O': [' ### ', '#   #', '#   #', '#   #', ' ### '],
  'P': ['#### ', '#   #', '#### ', '#    ', '#    '],
  'Q': [' ### ', '#   #', '#   #', '#  # ', ' ## #'],
  'R': ['#### ', '#   #', '#### ', '#  # ', '#   #'],
  'S': [' ####', '#    ', ' ### ', '    #', '#### '],
  'T': ['#####', '  #  ', '  #  ', '  #  ', '  #  '],
  'U': ['#   #', '#   #', '#   #', '#   #', ' ### '],
  'V': ['#   #', '#   #', '#   #', ' # # ', '  #  '],
  'W': ['#   #', '#   #', '# # #', '## ##', '#   #'],
  'X': ['#   #', ' # # ', '  #  ', ' # # ', '#   #'],
  'Y': ['#   #', ' # # ', '  #  ', '  #  ', '  #  '],
  'Z': ['#####', '   # ', '  #  ', ' #   ', '#####'],
  '0': [' ### ', '#  ##', '# ####', '##  # ', ' #### '],
  '1': ['  #  ', ' ##  ', '  #  ', '  #  ', ' ### '],
  '2': [' ### ', '#   #', '   # ', '  #  ', '#####'],
  '3': ['#####', '   # ', '  ## ', '   # ', '#####'],
  '4': ['   # ', '  ## ', ' # # ', '#####', '   # '],
  '5': ['#####', '#    ', '#### ', '    #', '#### '],
  '6': [' ### ', '#    ', '#### ', '#   #', ' ### '],
  '7': ['#####', '    #', '   # ', '  #  ', '  #  '],
  '8': [' ### ', '#   #', ' ### ', '#   #', ' ### '],
  '9': [' ### ', '#   #', ' ####', '    #', ' ### '],
  ' ': ['  ', '  ', '  ', '  ', '  '],
  '!': [' # ', ' # ', ' # ', '   ', ' # '],
  '?': [' ### ', '#   #', '   # ', '    ', '  #  '],
  '.': ['  ', '  ', '  ', '  ', '##'],
  ',': ['  ', '  ', '  ', '##', ' #'],
  '-': ['   ', '   ', '###', '   ', '   '],
  '+': ['   ', ' # ', '###', ' # ', '   '],
  '*': [' # ', '###', ' # ', '   ', '   '],
  '/': ['   #', '  # ', ' #  ', '#   ', '#   '],
  ':': ['  ', '##', '  ', '##', '  '],
  '&': ['## ', '# #', ' # ', '# #', '  #'],
  "'": [' # ', ' # ', '   ', '   ', '   '],
  '"': ['# #', '# #', '   ', '   ', '   '],
  '(': ['  #', ' # ', ' # ', ' # ', '  #'],
  ')': ['#  ', ' # ', ' # ', ' # ', '#  '],
};

TptResult _advAsciiBanner(Map<String, dynamic> v) {
  final input = _s(v, 'input', 'TPT').trim();
  final style = _s(v, 'font', 'standard');
  if (input.isEmpty) throw ArgumentError('Enter banner text.');
  if (input.runes.length > 40) throw ArgumentError('Banner text is limited to 40 characters.');
  final upper = input.toUpperCase();
  final rows = <String>[];
  for (var r = 0; r < 5; r++) {
    final sb = StringBuffer();
    for (final ch in upper.split('')) {
      final glyph = _advPixelFont[ch] ?? _advPixelFont['?']!;
      sb.write(glyph[r]);
      sb.write(style == 'small' ? ' ' : '  ');
    }
    var line = sb.toString().trimRight();
    if (style == 'block') {
      line = line.replaceAll('#', '██').replaceAll(' ', '  ');
    } else if (style == 'slant') {
      line = '${' ' * (4 - r)}$line';
    } else if (style == 'small') {
      line = line.split('').join();
    }
    rows.add(line);
  }
  return TptResult(
    output: rows.join('\n'),
    detail: 'ASCII banner "$input" in $style style.',
    meta: {'text': input, 'style': style},
  );
}

// ── Character frequency ──────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsAsciiBanner() => [
        _txt('input', 'Banner text', def: 'TPT'),
        _choice('font', 'Style', 'standard|block|slant|small', def: 'standard'),
      ];
