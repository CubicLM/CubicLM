part of '../../text_processing_toolkit_service.dart';

/// QR Code Generator — tool implementation (qr-code-gen).

int _mediaEcl(String level) => switch (level.toUpperCase()) {
      'L' => QrErrorCorrectLevel.L,
      'Q' => QrErrorCorrectLevel.Q,
      'H' => QrErrorCorrectLevel.H,
      _ => QrErrorCorrectLevel.M,
    };

TptResult _mediaQrCode(Map<String, dynamic> v) {
  final text = _s(v, 'text').trim();
  if (text.isEmpty) throw ArgumentError('Enter text or a URL for the QR code.');
  final fg = _parseColor(_s(v, 'foreground', '#000000'));
  final bg = _parseColor(_s(v, 'background', '#ffffff'));
  final eclName = _s(v, 'errorLevel', 'M');
  final size = _i(v, 'size', 512).clamp(64, 2048);
  final image = _mediaRenderQr(text, _mediaEcl(eclName), fg, bg, size);
  return _mediaImageResult(
    'QR code for: $text\nError correction: $eclName · ${image.width}×${image.height} px',
    'QR code generated (${image.width}×${image.height}).',
    image,
    'png',
    name: 'qr-code.png',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsQrCodeGen() => [
        _mult('text', 'Text or URL', def: 'https://tpt-tools.tech', rows: 3),
        _col('foreground', 'Foreground', def: '#000000'),
        _col('background', 'Background', def: '#ffffff'),
        _choice('errorLevel', 'Error correction', 'L|M|Q|H', def: 'M'),
        _num('size', 'Size (px)', def: 512, min: 64, max: 2048),
      ];
