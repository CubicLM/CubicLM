part of '../../text_processing_toolkit_service.dart';

/// String Obfuscator — tool implementation (string-obfuscator).

String _rot13(String s) {
  final sb = StringBuffer();
  for (final r in s.runes) {
    if (r >= 65 && r <= 90) {
      sb.writeCharCode(((r - 65 + 13) % 26) + 65);
    } else if (r >= 97 && r <= 122) {
      sb.writeCharCode(((r - 97 + 13) % 26) + 97);
    } else {
      sb.writeCharCode(r);
    }
  }
  return sb.toString();
}

TptResult _tptStringObfuscator(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'mask');
  final key = _s(v, 'xorKey', 'key');
  final keepFirst = _i(v, 'keepFirst', 4).clamp(0, 1000);
  final keepLast = _i(v, 'keepLast', 4).clamp(0, 1000);
  final keepSpace = _b(v, 'keepSpace', true);
  final replacement = _s(v, 'replacementChar', '*');
  final repChar = replacement.isEmpty ? '*' : replacement[0];

  switch (mode) {
    case 'base64enc':
      return TptResult(
        output: base64.encode(_textBytes(input)),
        detail: 'Base64 encoded ${input.length} characters.',
      );
    case 'base64dec':
      final decoded = _base64UrlDecode(input);
      return TptResult(output: decoded, detail: 'Base64 decoded ${decoded.length} characters.');
    case 'rot13':
      return TptResult(output: _rot13(input), detail: 'Applied ROT13.');
    case 'reverse':
      return TptResult(
        output: String.fromCharCodes(input.runes.toList().reversed),
        detail: 'Reversed ${input.runes.length} characters.',
      );
    case 'xor':
      final keyBytes = utf8.encode(key.isEmpty ? 'key' : key);
      final data = utf8.encode(input);
      final out = List<int>.generate(
        data.length,
        (i) => data[i] ^ keyBytes[i % keyBytes.length],
      );
      return TptResult(
        output: _bytesToHex(out),
        detail: 'XOR encoded with key "$key" (hex output).',
      );
    case 'hexenc':
      return TptResult(
        output: _bytesToHex(utf8.encode(input)),
        detail: 'Hex encoded ${input.length} characters.',
      );
    case 'hexdec':
      final bytes = _hexToBytes(input);
      return TptResult(
        output: _utf8Lossy(bytes),
        detail: 'Decoded ${bytes.length} hex byte${bytes.length == 1 ? '' : 's'}.',
      );
    default: // mask
      final runes = input.runes.map(String.fromCharCode).toList();
      final visible = <int>{};
      for (var i = 0; i < keepFirst && i < runes.length; i++) {
        visible.add(i);
      }
      for (var i = 0; i < keepLast && runes.length - 1 - i >= 0; i++) {
        visible.add(runes.length - 1 - i);
      }
      final sb = StringBuffer();
      var masked = 0;
      for (var i = 0; i < runes.length; i++) {
        final ch = runes[i];
        final isSpace = RegExp(r'\s').hasMatch(ch);
        if (visible.contains(i) || (keepSpace && isSpace)) {
          sb.write(ch);
        } else {
          sb.write(repChar);
          masked++;
        }
      }
      return TptResult(
        output: sb.toString(),
        detail: 'Masked $masked character${masked == 1 ? '' : 's'}.',
      );
  }
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsStringObfuscator() => [
        _mult('input', 'Input', def: 'Lorem ipsum dolor sit amet', rows: 3),
        _choice('mode', 'Mode',
            'mask|base64enc|base64dec|rot13|reverse|xor|hexenc|hexdec',
            def: 'mask'),
        _txt('xorKey', 'XOR key', def: 'key'),
        _num('keepFirst', 'Keep first chars', def: 4, min: 0),
        _num('keepLast', 'Keep last chars', def: 4, min: 0),
        _bool('keepSpace', 'Keep spaces', def: true),
        _txt('replacementChar', 'Replacement character', def: '*'),
      ];
