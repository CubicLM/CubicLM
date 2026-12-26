part of '../../text_processing_toolkit_service.dart';

// ── Input readers ──────────────────────────────────────────────────────────

String _s(Map<String, dynamic> v, String k, [String def = '']) {
  final x = v[k];
  if (x == null) return def;
  return x.toString();
}

bool _b(Map<String, dynamic> v, String k, [bool def = false]) {
  final x = v[k];
  if (x == null) return def;
  if (x is bool) return x;
  final s = x.toString().toLowerCase();
  return s == 'true' || s == '1' || s == 'yes' || s == 'on';
}

int _i(Map<String, dynamic> v, String k, [int def = 0]) {
  final x = v[k];
  if (x is int) return x;
  if (x is num) return x.round();
  return int.tryParse(x?.toString().trim() ?? '') ?? def;
}

double _d(Map<String, dynamic> v, String k, [double def = 0]) {
  final x = v[k];
  if (x is num) return x.toDouble();
  return double.tryParse(x?.toString().trim() ?? '') ?? def;
}

TptFileData? _fileOf(dynamic x) {
  if (x == null) return null;
  if (x is TptFileData) return x;
  if (x is Uint8List) return TptFileData(name: 'file', bytes: x);
  if (x is List) {
    for (final e in x) {
      final f = _fileOf(e);
      if (f != null) return f;
    }
  }
  return null;
}

TptFileData? _f(Map<String, dynamic> v, String k) => _fileOf(v[k]);

List<TptFileData> _fs(Map<String, dynamic> v, String k) {
  final x = v[k];
  if (x == null) return const [];
  if (x is TptFileData) return [x];
  if (x is List) {
    return x.map(_fileOf).whereType<TptFileData>().toList(growable: false);
  }
  return const [];
}

TptFileData _requireFile(Map<String, dynamic> v, String k,
    {String label = 'file'}) {
  final f = _f(v, k);
  if (f == null || f.bytes.isEmpty) {
    final article = RegExp(r'^[aeiouAEIOU]').hasMatch(label) ? 'an' : 'a';
    throw ArgumentError('Please choose $article $label first.');
  }
  return f;
}

/// Decodes JSON (or lenient JSON5-ish input is handled by callers) and
/// turns parser failures into a single friendly, one-line error.
dynamic _jsonDecodeOrThrow(String input, String label) {
  try {
    return jsonDecode(input);
  } on FormatException catch (e) {
    throw ArgumentError('Invalid $label: ${e.message} (at character ${e.offset}).');
  }
}

/// Parses XML and turns parser failures into a friendly one-line error.
XmlDocument _xmlParseOrThrow(String input) {
  try {
    return XmlDocument.parse(input);
  } catch (e) {
    final firstLine = e.toString().split('\n').first.replaceFirst(
        RegExp(r'^XmlParserException:\s*'), '');
    throw ArgumentError('Invalid XML: $firstLine');
  }
}

// ── Bytes & text helpers ──────────────────────────────────────────────────

String _bytesToHex(List<int> b) =>
    b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

Uint8List _hexToBytes(String hex) {
  var h = hex.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
  if (h.length.isOdd) h = '0$h';
  final out = Uint8List(h.length ~/ 2);
  for (var i = 0; i < out.length; i++) {
    out[i] = int.parse(h.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return out;
}

String _utf8Lossy(List<int> b) => utf8.decode(b, allowMalformed: true);

String _base64UrlDecode(String input) {
  var s = input.trim().replaceAll('-', '+').replaceAll('_', '/');
  while (s.length % 4 != 0) {
    s += '=';
  }
  return utf8.decode(base64.decode(s));
}

List<int> _decodeBase64Any(String input) {
  var s = input.trim().replaceAll(RegExp(r'\s+'), '');
  if (s.startsWith('data:')) {
    final comma = s.indexOf(',');
    if (comma >= 0) s = s.substring(comma + 1);
  }
  s = s.replaceAll('-', '+').replaceAll('_', '/');
  while (s.length % 4 != 0) {
    s += '=';
  }
  return base64.decode(s);
}

const String _b32Alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

Uint8List _base32Decode(String input) {
  final clean = input.toUpperCase().replaceAll(RegExp(r'[^A-Z2-7]'), '');
  final out = <int>[];
  var buffer = 0;
  var bits = 0;
  for (final ch in clean.split('')) {
    final idx = _b32Alphabet.indexOf(ch);
    if (idx < 0) continue;
    buffer = (buffer << 5) | idx;
    bits += 5;
    if (bits >= 8) {
      bits -= 8;
      out.add((buffer >> bits) & 255);
    }
  }
  return Uint8List.fromList(out);
}

final math.Random _secureRandom = math.Random.secure();

Uint8List _randomBytes(int n) =>
    Uint8List.fromList(List.generate(n, (_) => _secureRandom.nextInt(256)));

String _formatNum(num n, {int maxDecimals = 8}) {
  if (n.isNaN) return 'NaN';
  if (n.isInfinite) return n.isNegative ? '-Infinity' : 'Infinity';
  if (n == n.roundToDouble() && n.abs() < 1e15) return n.round().toString();
  var s = n.toStringAsFixed(maxDecimals);
  s = s.replaceFirst(RegExp(r'0+$'), '');
  if (s.endsWith('.')) s = s.substring(0, s.length - 1);
  return s;
}

String _titleCase(String s) => s
    .split(RegExp(r'\s+'))
    .map((w) => w.isEmpty
        ? w
        : '${w.substring(0, 1).toUpperCase()}${w.substring(1).toLowerCase()}')
    .join(' ');

List<String> _splitWords(String s) {
  // Split camelCase / PascalCase, acronyms, separators, and punctuation.
  final withSpaces = s
      .replaceAllMapped(RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}')
      .replaceAllMapped(
          RegExp(r'([A-Z]+)([A-Z][a-z])'), (m) => '${m[1]} ${m[2]}')
      .replaceAll(RegExp(r'[_\-.\\/\s]+'), ' ');
  return withSpaces.split(' ').where((w) => w.isNotEmpty).toList();
}

// ── HTML entities ─────────────────────────────────────────────────────────

const Map<String, String> _namedEntities = {
  'amp': '&', 'lt': '<', 'gt': '>', 'quot': '"', 'apos': "'", 'nbsp': '\u00A0',
  'copy': '©', 'reg': '®', 'trade': '™', 'hellip': '…', 'mdash': '—',
  'ndash': '–', 'lsquo': '‘', 'rsquo': '’', 'ldquo': '“', 'rdquo': '”',
  'laquo': '«', 'raquo': '»', 'bull': '•', 'middot': '·', 'deg': '°',
  'plusmn': '±', 'times': '×', 'divide': '÷', 'frac12': '½', 'frac14': '¼',
  'frac34': '¾', 'sup2': '²', 'sup3': '³', 'micro': 'µ', 'para': '¶',
  'sect': '§', 'euro': '€', 'pound': '£', 'yen': '¥', 'cent': '¢',
  'larr': '←', 'rarr': '→', 'uarr': '↑', 'darr': '↓', 'harr': '↔',
  'infin': '∞', 'ne': '≠', 'le': '≤', 'ge': '≥', 'alpha': 'α', 'beta': 'β',
  'gamma': 'γ', 'delta': 'δ', 'pi': 'π', 'sigma': 'σ', 'omega': 'ω',
  'check': '✓', 'cross': '✗', 'star': '★', 'hearts': '♥', 'spades': '♠',
  'clubs': '♣', 'diams': '♦', 'nbsp;': '\u00A0', 'ensp': '\u2002',
  'emsp': '\u2003', 'thinsp': '\u2009', 'zwj': '\u200D', 'zwnj': '\u200C',
};

String _htmlEscape(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');

String _htmlUnescape(String s) {
  return s.replaceAllMapped(RegExp(r'&(#x[0-9a-fA-F]+|#\d+|[a-zA-Z][a-zA-Z0-9]+);?'), (m) {
    final e = m[1]!;
    if (e.startsWith('#x') || e.startsWith('#X')) {
      final cp = int.tryParse(e.substring(2), radix: 16);
      return cp == null ? m[0]! : String.fromCharCode(cp);
    }
    if (e.startsWith('#')) {
      final cp = int.tryParse(e.substring(1));
      return cp == null ? m[0]! : String.fromCharCode(cp);
    }
    return _namedEntities[e] ?? _namedEntities[e.toLowerCase()] ?? m[0]!;
  });
}

String _stripHtmlTags(String html, {bool keepBreaks = true}) {
  var s = html
      .replaceAll(RegExp(r'<!--[\s\S]*?-->'), '')
      .replaceAll(RegExp(r'<(script|style)[^>]*>[\s\S]*?</\1>', caseSensitive: false), '');
  if (keepBreaks) {
    s = s
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</(p|div|li|h[1-6]|tr)>', caseSensitive: false), '\n');
  }
  s = s.replaceAll(RegExp(r'<[^>]+>'), '');
  s = _htmlUnescape(s);
  if (keepBreaks) {
    s = s.replaceAll(RegExp(r'[ \t]+\n'), '\n').replaceAll(RegExp(r'\n{3,}'), '\n\n');
  }
  return s.trim();
}

// ── Color helpers ─────────────────────────────────────────────────────────

class _Rgb {
  final int r, g, b;
  final double a;
  const _Rgb(this.r, this.g, this.b, [this.a = 1]);
  int get argb => ((a.clamp(0, 1) * 255).round() << 24) |
      (r.clamp(0, 255) << 16) |
      (g.clamp(0, 255) << 8) |
      b.clamp(0, 255);
  double get luminance => 0.2126 * _lin(r / 255) +
      0.7152 * _lin(g / 255) + 0.0722 * _lin(b / 255);
  String hex({bool alpha = false}) =>
      '#${r.toRadixString(16).padLeft(2, '0')}${g.toRadixString(16).padLeft(2, '0')}${b.toRadixString(16).padLeft(2, '0')}${alpha ? (a * 255).round().toRadixString(16).padLeft(2, '0') : ''}';
  img.Color get imgColor => img.ColorRgba8(r, g, b, (a * 255).round());
  @override
  String toString() => hex();
}

double _lin(double c) =>
    c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _unlin(double c) =>
    c <= 0.0031308 ? 12.92 * c : 1.055 * math.pow(c, 1 / 2.4) - 0.055;

const Map<String, String> _basicColorNames = {
  'black': '#000000', 'white': '#ffffff', 'red': '#ff0000',
  'green': '#008000', 'lime': '#00ff00', 'blue': '#0000ff',
  'yellow': '#ffff00', 'cyan': '#00ffff', 'aqua': '#00ffff',
  'magenta': '#ff00ff', 'fuchsia': '#ff00ff', 'gray': '#808080',
  'grey': '#808080', 'silver': '#c0c0c0', 'maroon': '#800000',
  'olive': '#808000', 'purple': '#800080', 'teal': '#008080',
  'navy': '#000080', 'orange': '#ffa500', 'pink': '#ffc0cb',
  'brown': '#a52a2a', 'gold': '#ffd700', 'indigo': '#4b0082',
  'violet': '#ee82ee', 'transparent': '#00000000',
};

_Rgb _parseColor(String input) {
  var s = input.trim().toLowerCase();
  if (s.isEmpty) {
    throw ArgumentError('Enter a colour value (for example #3b82f6 or rgb(59, 130, 246)).');
  }
  if (_basicColorNames.containsKey(s)) s = _basicColorNames[s]!;
  if (s.startsWith('#')) s = s.substring(1);
  if (RegExp(r'^[0-9a-f]{3,8}$').hasMatch(s)) {
    if (s.length == 3 || s.length == 4) {
      s = s.split('').map((c) => '$c$c').join();
    }
    if (s.length == 6) {
      return _Rgb(
        int.parse(s.substring(0, 2), radix: 16),
        int.parse(s.substring(2, 4), radix: 16),
        int.parse(s.substring(4, 6), radix: 16),
      );
    }
    if (s.length == 8) {
      return _Rgb(
        int.parse(s.substring(0, 2), radix: 16),
        int.parse(s.substring(2, 4), radix: 16),
        int.parse(s.substring(4, 6), radix: 16),
        int.parse(s.substring(6, 8), radix: 16) / 255,
      );
    }
  }
  final fn = RegExp(r'^(rgba?|hsla?)\(([^)]+)\)$').firstMatch(s);
  if (fn != null) {
    final kind = fn[1]!;
    final parts = fn[2]!.split(RegExp(r'[,\s/]+')).where((p) => p.isNotEmpty).toList();
    if (kind.startsWith('rgb') && parts.length >= 3) {
      int ch(String p) => p.endsWith('%')
          ? (double.parse(p.substring(0, p.length - 1)) * 2.55).round()
          : double.parse(p).round();
      final a = parts.length >= 4
          ? (parts[3].endsWith('%')
              ? double.parse(parts[3].substring(0, parts[3].length - 1)) / 100
              : double.parse(parts[3]))
          : 1.0;
      return _Rgb(ch(parts[0]), ch(parts[1]), ch(parts[2]), a);
    }
    if (kind.startsWith('hsl') && parts.length >= 3) {
      final h = double.parse(parts[0].replaceAll('deg', ''));
      final sat = double.parse(parts[1].replaceAll('%', '')) / 100;
      final l = double.parse(parts[2].replaceAll('%', '')) / 100;
      final a = parts.length >= 4 ? double.parse(parts[3]) : 1.0;
      return _hslToRgb(h, sat, l, a);
    }
  }
  throw ArgumentError('Invalid color: $input');
}

_Rgb _hslToRgb(double h, double s, double l, [double a = 1]) {
  h = ((h % 360) + 360) % 360;
  s = s.clamp(0, 1).toDouble();
  l = l.clamp(0, 1).toDouble();
  final c = (1 - (2 * l - 1).abs()) * s;
  final x = c * (1 - (((h / 60) % 2) - 1).abs());
  final m = l - c / 2;
  double r = 0, g = 0, b = 0;
  if (h < 60) {
    r = c; g = x;
  } else if (h < 120) {
    r = x; g = c;
  } else if (h < 180) {
    g = c; b = x;
  } else if (h < 240) {
    g = x; b = c;
  } else if (h < 300) {
    r = x; b = c;
  } else {
    r = c; b = x;
  }
  return _Rgb(((r + m) * 255).round(), ((g + m) * 255).round(),
      ((b + m) * 255).round(), a);
}

List<double> _rgbToHsl(_Rgb c) {
  final r = c.r / 255, g = c.g / 255, b = c.b / 255;
  final maxV = math.max(r, math.max(g, b));
  final minV = math.min(r, math.min(g, b));
  final l = (maxV + minV) / 2;
  if (maxV == minV) return [0, 0, l];
  final d = maxV - minV;
  final s = l > 0.5 ? d / (2 - maxV - minV) : d / (maxV + minV);
  late double h;
  if (maxV == r) {
    h = ((g - b) / d + (g < b ? 6 : 0)) * 60;
  } else if (maxV == g) {
    h = ((b - r) / d + 2) * 60;
  } else {
    h = ((r - g) / d + 4) * 60;
  }
  return [h, s, l];
}

List<double> _rgbToHsv(_Rgb c) {
  final r = c.r / 255, g = c.g / 255, b = c.b / 255;
  final maxV = math.max(r, math.max(g, b));
  final minV = math.min(r, math.min(g, b));
  final d = maxV - minV;
  final s = maxV == 0 ? 0.0 : d / maxV;
  double h = 0;
  if (d != 0) {
    if (maxV == r) {
      h = ((g - b) / d + (g < b ? 6 : 0)) * 60;
    } else if (maxV == g) {
      h = ((b - r) / d + 2) * 60;
    } else {
      h = ((r - g) / d + 4) * 60;
    }
  }
  return [h, s, maxV];
}

/// sRGB → OKLab [L, a, b].
List<double> _rgbToOklab(_Rgb c) {
  final r = _lin(c.r / 255), g = _lin(c.g / 255), b = _lin(c.b / 255);
  final l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b;
  final m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b;
  final s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b;
  final l_ = math.pow(l, 1 / 3).toDouble();
  final m_ = math.pow(m, 1 / 3).toDouble();
  final s_ = math.pow(s, 1 / 3).toDouble();
  return [
    0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
    1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
    0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_,
  ];
}

_Rgb _oklabToRgb(double L, double a, double b, [double alpha = 1]) {
  final l_ = L + 0.3963377774 * a + 0.2158037573 * b;
  final m_ = L - 0.1055613458 * a - 0.0638541728 * b;
  final s_ = L - 0.0894841775 * a - 1.2914855480 * b;
  final l = l_ * l_ * l_;
  final m = m_ * m_ * m_;
  final s = s_ * s_ * s_;
  final r = 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s;
  final g = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s;
  final bl = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s;
  int to8(double x) => (_unlin(x.clamp(0, 1)) * 255).round().clamp(0, 255);
  return _Rgb(to8(r), to8(g), to8(bl), alpha);
}

List<double> _rgbToOklch(_Rgb c) {
  final lab = _rgbToOklab(c);
  final C = math.sqrt(lab[1] * lab[1] + lab[2] * lab[2]);
  var H = math.atan2(lab[2], lab[1]) * 180 / math.pi;
  if (H < 0) H += 360;
  return [lab[0], C, H];
}

_Rgb _oklchToRgb(double L, double C, double H, [double alpha = 1]) {
  final rad = H * math.pi / 180;
  return _oklabToRgb(L, C * math.cos(rad), C * math.sin(rad), alpha);
}

// ── Misc helpers ──────────────────────────────────────────────────────────

Uint8List _makeZip(Map<String, Uint8List> files) {
  final archive = Archive();
  for (final e in files.entries) {
    final bytes = e.value;
    archive.addFile(ArchiveFile(e.key, bytes.length, bytes));
  }
  final data = ZipEncoder().encode(archive);
  return Uint8List.fromList(data);
}

Uint8List _textBytes(String s) => Uint8List.fromList(utf8.encode(s));

String _withExtension(String name, String ext) {
  final clean = name.trim().isEmpty ? 'output' : name.trim();
  final base = clean.replaceAll(RegExp(r'\.[A-Za-z0-9]{1,8}$'), '');
  return '$base.$ext';
}

String _fileNameBase(TptFileData f) {
  final n = f.name.replaceAll('\\', '/').split('/').last;
  final dot = n.lastIndexOf('.');
  return dot > 0 ? n.substring(0, dot) : n;
}

/// Tokenizes into words and everything between them (whitespace/punctuation
/// stays attached to the preceding token in a deterministic way).
List<String> _wordTokens(String text) =>
    RegExp(r"[\p{L}\p{N}\p{M}'\u2019]+", unicode: true)
        .allMatches(text)
        .map((m) => m[0]!)
        .toList();

bool _isEmojiCodepoint(int cp) {
  return (cp >= 0x1F000 && cp <= 0x1FAFF) ||
      (cp >= 0x2600 && cp <= 0x27BF) ||
      (cp >= 0x1F1E6 && cp <= 0x1F1FF) ||
      cp == 0xFE0F ||
      cp == 0x20E3;
}

String _escapeRegExp(String s) =>
    s.replaceAllMapped(RegExp(r'[.*+?^${}()|[\]\\]'), (m) => '\\${m[0]}');

