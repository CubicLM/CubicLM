part of '../../text_processing_toolkit_service.dart';

/// Font File Explorer — tool implementation (font-explorer).

TptResult _tptFontExplorer(Map<String, dynamic> v) {
  final file = _f(v, 'font');
  final previewText = _s(v, 'previewText', 'The quick brown fox jumps over the lazy dog');
  final previewSize = _i(v, 'previewSize', 48).clamp(8, 200);
  if (file == null || file.bytes.isEmpty) {
    return TptResult(
      output: 'Choose a TrueType (.ttf) or OpenType (.otf) font file to inspect it.\n\n'
          'Preview text: $previewText\nPreview size: $previewSize px',
      detail: 'No font file selected.',
    );
  }
  final b = file.bytes;
  String kind = 'Unknown';
  if (b.length >= 4) {
    final sig = (b[0] << 24) | (b[1] << 16) | (b[2] << 8) | b[3];
    if (sig == 0x00010000) kind = 'TrueType (TTF)';
    if (sig == 0x4F54544F) kind = 'OpenType (OTF, CFF outlines)';
    if (sig == 0x74727565) kind = 'TrueType (Apple)';
    if (sig == 0x74746366) kind = 'TrueType Collection (TTC)';
    if (sig == 0x774F4646) kind = 'WOFF';
  }
  final hasKern = _indexOfBytes(b, [0x6B, 0x65, 0x72, 0x6E]) >= 0;
  final hasGpos = _indexOfBytes(b, [0x47, 0x50, 0x4F, 0x53]) >= 0;
  final hasFvar = _indexOfBytes(b, [0x66, 0x76, 0x61, 0x72]) >= 0;
  final famGuess = file.name.replaceAll(RegExp(r'\.[^.]+$'), '').replaceAll(RegExp(r'[-_]+'), ' ');
  final out = <String>[
    'Font:       ${file.name}',
    'Format:     $kind',
    'Size:       ${b.length} bytes (${(b.length / 1024).toStringAsFixed(1)} KB)',
    'Family:     ${_titleCase(famGuess)}',
    'Tables:     ${[if (hasKern) 'kern', if (hasGpos) 'GPOS', if (hasFvar) 'fvar (variable font)'].join(', ').ifEmpty('—')}',
    'Preview:    $previewText',
    'Size:       $previewSize px',
  ];
  return TptResult(
    output: out.join('\n'),
    detail: 'Loaded $kind font (${(b.length / 1024).toStringAsFixed(1)} KB).',
  );
}

int _indexOfBytes(Uint8List bytes, List<int> pattern) {
  if (pattern.isEmpty || bytes.length < pattern.length) return -1;
  for (var i = 0; i <= bytes.length - pattern.length; i++) {
    var ok = true;
    for (var j = 0; j < pattern.length; j++) {
      if (bytes[i + j] != pattern[j]) {
        ok = false;
        break;
      }
    }
    if (ok) return i;
  }
  return -1;
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsFontExplorer() => [
        _file('font', 'Font file (.ttf / .otf)'),
        _txt('previewText', 'Preview text',
            def: 'The quick brown fox jumps over the lazy dog'),
        _num('previewSize', 'Preview size', def: 48, min: 8, max: 200),
      ];
