part of '../../text_processing_toolkit_service.dart';

/// Cipher — tool implementation (cipher).

int _advMod(int a, int n) => ((a % n) + n) % n;

String _advShiftLetters(String s, int shift) {
  return s.replaceAllMapped(RegExp(r'[A-Za-z]'), (m) {
    final c = m[0]!;
    final base = c.codeUnitAt(0) >= 97 ? 97 : 65;
    final v = c.codeUnitAt(0) - base;
    return String.fromCharCode(base + _advMod(v + shift, 26));
  });
}

String _advAtbash(String s) => s.replaceAllMapped(RegExp(r'[A-Za-z]'), (m) {
      final c = m[0]!;
      final base = c.codeUnitAt(0) >= 97 ? 97 : 65;
      return String.fromCharCode(base + (25 - (c.codeUnitAt(0) - base)));
    });

String _advVigenere(String s, String key, bool decode) {
  final k = key.toUpperCase().replaceAll(RegExp(r'[^A-Z]'), '');
  if (k.isEmpty) throw ArgumentError('A Vigenère key is required.');
  var ki = 0;
  return s.replaceAllMapped(RegExp(r'[A-Za-z]'), (m) {
    final c = m[0]!;
    final base = c.codeUnitAt(0) >= 97 ? 97 : 65;
    final shift = k.codeUnitAt(ki % k.length) - 65;
    ki++;
    final v = c.codeUnitAt(0) - base;
    return String.fromCharCode(base + _advMod(v + (decode ? -shift : shift), 26));
  });
}

int _advGcd(int a, int b) => b == 0 ? a.abs() : _advGcd(b, a % b);

String _advAffine(String s, int a, int b, bool decode) {
  a = _advMod(a, 26);
  b = _advMod(b, 26);
  if (_advGcd(a, 26) != 1) throw ArgumentError('Affine "a" must be coprime with 26 (one of 1,3,5,7,9,11,15,17,19,21,23,25).');
  int inv = 1;
  for (var i = 1; i < 26; i++) {
    if (_advMod(a * i, 26) == 1) {
      inv = i;
      break;
    }
  }
  return s.replaceAllMapped(RegExp(r'[A-Za-z]'), (m) {
    final c = m[0]!;
    final base = c.codeUnitAt(0) >= 97 ? 97 : 65;
    final v = c.codeUnitAt(0) - base;
    final out = decode ? _advMod(inv * (v - b), 26) : _advMod(a * v + b, 26);
    return String.fromCharCode(base + out);
  });
}

String _advRailFenceEncode(String s, int rails) {
  if (rails < 2) throw ArgumentError('Rail fence needs at least 2 rails.');
  final fence = List.generate(rails, (_) => StringBuffer());
  var rail = 0;
  var down = false;
  for (final ch in s.split('')) {
    fence[rail].write(ch);
    if (rail == 0) {
      down = true;
    } else if (rail == rails - 1) {
      down = false;
    }
    rail += down ? 1 : -1;
  }
  return fence.map((b) => b.toString()).join();
}

String _advRailFenceDecode(String s, int rails) {
  if (rails < 2) throw ArgumentError('Rail fence needs at least 2 rails.');
  final pattern = <int>[];
  var rail = 0;
  var down = false;
  for (var i = 0; i < s.length; i++) {
    pattern.add(rail);
    if (rail == 0) {
      down = true;
    } else if (rail == rails - 1) {
      down = false;
    }
    rail += down ? 1 : -1;
  }
  final counts = List.filled(rails, 0);
  for (final r in pattern) {
    counts[r]++;
  }
  final railsText = List.filled(rails, '');
  var idx = 0;
  for (var r = 0; r < rails; r++) {
    railsText[r] = s.substring(idx, idx + counts[r]);
    idx += counts[r];
  }
  final pos = List.filled(rails, 0);
  final sb = StringBuffer();
  for (final r in pattern) {
    sb.write(railsText[r][pos[r]++]);
  }
  return sb.toString();
}

String _advColumnar(String s, String key, bool decode) {
  final k = key.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  if (k.isEmpty) throw ArgumentError('A columnar transposition key is required.');
  final cols = k.length;
  final order = List.generate(cols, (i) => i)
    ..sort((a, b) {
      final c = k.codeUnitAt(a).compareTo(k.codeUnitAt(b));
      return c != 0 ? c : a.compareTo(b);
    });
  if (!decode) {
    final rows = (s.length / cols).ceil();
    final sb = StringBuffer();
    for (final col in order) {
      for (var r = 0; r < rows; r++) {
        final i = r * cols + col;
        if (i < s.length) sb.write(s[i]);
      }
    }
    return sb.toString();
  }
  final rows = (s.length / cols).ceil();
  final lastRowLen = s.length - (rows - 1) * cols;
  final colLens = List.generate(cols, (c) => c < lastRowLen ? rows : rows - 1);
  final colText = <int, String>{};
  var idx = 0;
  for (final col in order) {
    colText[col] = s.substring(idx, idx + colLens[col]);
    idx += colLens[col];
  }
  final gridPos = List.filled(cols, 0);
  final sb = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final col = i % cols;
    sb.write(colText[col]![gridPos[col]++]);
  }
  return sb.toString();
}

class _AdvPlayfair {
  final List<String> square = [];
  final Map<String, int> pos = {};
  _AdvPlayfair(String key) {
    final seen = <String>{};
    for (final ch in (key.toUpperCase().replaceAll('J', 'I')).split('')) {
      if (RegExp(r'^[A-Z]$').hasMatch(ch) && seen.add(ch)) square.add(ch);
    }
    for (final ch in 'ABCDEFGHIKLMNOPQRSTUVWXYZ'.split('')) {
      if (seen.add(ch)) square.add(ch);
    }
    for (var i = 0; i < square.length; i++) {
      pos[square[i]] = i;
    }
  }
  String _clean(String s) =>
      s.toUpperCase().replaceAll('J', 'I').replaceAll(RegExp(r'[^A-Z]'), '');
  List<String> _prep(String s) {
    final clean = _clean(s);
    final out = <String>[];
    var i = 0;
    while (i < clean.length) {
      final a = clean[i];
      String b;
      if (i + 1 >= clean.length) {
        b = 'X';
        i += 1;
      } else if (clean[i + 1] == a) {
        b = 'X';
        i += 1;
      } else {
        b = clean[i + 1];
        i += 2;
      }
      out.add('$a$b');
    }
    return out;
  }

  String _cryptPair(String pair, bool decode) {
    final a = pair[0], b = pair[1];
    final pa = pos[a]!, pb = pos[b]!;
    final ra = pa ~/ 5, ca = pa % 5, rb = pb ~/ 5, cb = pb % 5;
    String at(int r, int c) => square[_advMod(r, 5) * 5 + _advMod(c, 5)];
    if (ra == rb) {
      final d = decode ? -1 : 1;
      return '${at(ra, ca + d)}${at(rb, cb + d)}';
    }
    if (ca == cb) {
      final d = decode ? -1 : 1;
      return '${at(ra + d, ca)}${at(rb + d, cb)}';
    }
    return '${at(ra, cb)}${at(rb, ca)}';
  }

  String encode(String s) => _prep(s).map((p) => _cryptPair(p, false)).join();
  String decode(String s) {
    final pairs = <String>[];
    final clean = _clean(s);
    for (var i = 0; i + 1 < clean.length; i += 2) {
      pairs.add(clean.substring(i, i + 2));
    }
    var out = pairs.map((p) => _cryptPair(p, true)).join();
    out = out.replaceAllMapped(RegExp(r'([A-Z])X(?=[A-Z])'), (m) => m[1]!);
    if (out.endsWith('X')) out = out.substring(0, out.length - 1);
    return out;
  }
}

const Map<String, String> _advMorse = {
  'A': '.-', 'B': '-...', 'C': '-.-.', 'D': '-..', 'E': '.', 'F': '..-.',
  'G': '--.', 'H': '....', 'I': '..', 'J': '.---', 'K': '-.-', 'L': '.-..',
  'M': '--', 'N': '-.', 'O': '---', 'P': '.--.', 'Q': '--.-', 'R': '.-.',
  'S': '...', 'T': '-', 'U': '..-', 'V': '...-', 'W': '.--', 'X': '-..-',
  'Y': '-.--', 'Z': '--..', '0': '-----', '1': '.----', '2': '..---',
  '3': '...--', '4': '....-', '5': '.....', '6': '-....', '7': '--...',
  '8': '---..', '9': '----.', '.': '.-.-.-', ',': '--..--', '?': '..--..',
  "'": '.----.', '!': '-.-.--', '/': '-..-.', '(': '-.--.', ')': '-.--.-',
  '&': '.-...', ':': '---...', ';': '-.-.-.', '=': '-...-', '+': '.-.-.',
  '-': '-....-', '_': '..--.-', '"': '.-..-.', '\$': '...-..-',
  '@': '.--.-.',
};

String _advMorseEncode(String s) {
  final words = <String>[];
  for (final word in s.toUpperCase().split(RegExp(r'\s+'))) {
    if (word.isEmpty) continue;
    final letters = <String>[];
    for (final ch in word.split('')) {
      final code = _advMorse[ch];
      if (code != null) letters.add(code);
    }
    if (letters.isNotEmpty) words.add(letters.join(' '));
  }
  return words.join('   ');
}

String _advMorseDecode(String s) {
  final rev = <String, String>{};
  _advMorse.forEach((k, v) => rev[v] = k);
  final normalized = s.trim().replaceAll(RegExp(r'\s+'), ' ');
  final words = normalized.split('  ').where((w) => w.isNotEmpty);
  return words.map((word) {
    return word
        .split(' ')
        .map((code) => rev[code] ?? '�')
        .join();
  }).join(' ');
}

double _advEnglishScore(String s) {
  final lower = s.toLowerCase();
  var letters = 0;
  var vowels = 0;
  var spaces = 0;
  var printable = 0;
  for (final cp in s.runes) {
    if (cp >= 32 && cp < 127) printable++;
    if (cp == 32) spaces++;
    if ((cp >= 65 && cp <= 90) || (cp >= 97 && cp <= 122)) {
      letters++;
      if ('aeiouAEIOU'.contains(String.fromCharCode(cp))) vowels++;
    }
  }
  if (printable < s.runes.length * 0.8) return -1000;
  if (letters == 0) return -100;
  final vowelRatio = vowels / letters;
  var score = 0.0;
  if (vowelRatio > 0.25 && vowelRatio < 0.55) score += 10;
  if (s.contains(' ')) score += 5;
  if (spaces > 0 && spaces / letters > 0.08) score += 5;
  const common = ['the', 'and', 'ing', 'ion', 'ent', 'her', 'for', 'tha', 'nth', 'ere'];
  for (final w in common) {
    if (lower.contains(w)) score += 3;
  }
  score += math.min(letters, 30) / 10;
  return score;
}

TptResult _advCipherTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'manual');
  final cipher = _s(v, 'cipher', 'caesar');
  final direction = _s(v, 'direction', 'encode');
  final shift = _i(v, 'shift', 3);
  final key = _s(v, 'key', 'KEY');
  final affineA = _i(v, 'affineA', 5);
  final affineB = _i(v, 'affineB', 8);
  String apply(String s, bool decode) {
    switch (cipher) {
      case 'rot13':
        return _advShiftLetters(s, 13);
      case 'atbash':
        return _advAtbash(s);
      case 'vigenere':
        return _advVigenere(s, key, decode);
      case 'affine':
        return _advAffine(s, affineA, affineB, decode);
      case 'railfence':
        final rails = shift.clamp(2, 20);
        return decode ? _advRailFenceDecode(s, rails) : _advRailFenceEncode(s, rails);
      case 'columnar':
        return _advColumnar(s, key, decode);
      case 'playfair':
        final pf = _AdvPlayfair(key);
        return decode ? pf.decode(s) : pf.encode(s);
      case 'morse':
        return decode ? _advMorseDecode(s) : _advMorseEncode(s);
      case 'base64':
        return decode
            ? utf8.decode(_decodeBase64Any(s), allowMalformed: true)
            : base64.encode(utf8.encode(s));
      case 'hex':
        return decode
            ? utf8.decode(_hexToBytes(s), allowMalformed: true)
            : _bytesToHex(utf8.encode(s));
      case 'binary':
        if (decode) {
          final clean = s.replaceAll(RegExp(r'[^01]'), '');
          if (clean.length % 8 != 0) {
            throw ArgumentError('Invalid binary string: bit count must be a multiple of 8.');
          }
          final sb = StringBuffer();
          for (var i = 0; i < clean.length; i += 8) {
            sb.writeCharCode(int.parse(clean.substring(i, i + 8), radix: 2));
          }
          return sb.toString();
        }
        return utf8.encode(s).map((b) => b.toRadixString(2).padLeft(8, '0')).join(' ');
      case 'caesar':
      default:
        return _advShiftLetters(s, decode ? -shift : shift);
    }
  }

  if (mode == 'auto') {
    final decoded = apply(input, true);
    final encoded = apply(input, false);
    final ds = _advEnglishScore(decoded);
    final es = _advEnglishScore(encoded);
    final useDecode = ds >= es;
    return TptResult(
      output: useDecode ? decoded : encoded,
      detail: 'Auto-detect ($cipher): appears to be ${useDecode ? 'encoded' : 'plain'} text — ${useDecode ? 'decoded' : 'encoded'} it.',
      meta: {'cipher': cipher, 'direction': useDecode ? 'decode' : 'encode', 'auto': true},
    );
  }
  final decode = direction == 'decode';
  final out = apply(input, decode);
  return TptResult(
    output: out,
    detail: '$cipher ${decode ? 'decod' : 'encod'}ed with ${input.runes.length} character${input.runes.length == 1 ? '' : 's'}.',
    meta: {'cipher': cipher, 'direction': direction},
  );
}

// ── Lorem ipsum ──────────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsCipher() => [
        _mult('input', 'Input', def: 'Hello World'),
        _choice('mode', 'Mode', 'auto|manual', def: 'manual'),
        _choice('cipher', 'Cipher',
            'caesar|rot13|atbash|vigenere|affine|railfence|columnar|playfair|morse|base64|hex|binary',
            def: 'caesar'),
        _choice('direction', 'Direction', 'encode|decode', def: 'encode'),
        _num('shift', 'Caesar shift / rails', def: 3, min: 0, max: 25),
        _txt('key', 'Key', def: 'KEY'),
        _num('affineA', 'Affine a', def: 5),
        _num('affineB', 'Affine b', def: 8),
      ];
