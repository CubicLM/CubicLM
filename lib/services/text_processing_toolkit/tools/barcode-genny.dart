part of '../../text_processing_toolkit_service.dart';

/// Barcode Genny — tool implementation (barcode-genny).

Barcode _mediaBarcodeFor(String type) => switch (type) {
      'aztec' => Barcode.aztec(),
      'pdf417' => Barcode.pdf417(),
      'code128' => Barcode.code128(),
      'code39' => Barcode.code39(),
      'ean13' => Barcode.ean13(),
      'upca' => Barcode.upcA(),
      'qr' => Barcode.qrCode(),
      'codabar' => Barcode.codabar(),
      'itf' => Barcode.itf(),
      _ => Barcode.dataMatrix(),
    };

TptResult _mediaBarcode(Map<String, dynamic> v) {
  final type = _s(v, 'type', 'datamatrix');
  var content = _s(v, 'content', 'Hello World');
  final size = _i(v, 'size', 320).clamp(64, 2048);
  final fg = _parseColor(_s(v, 'foreground', '#000000'));
  final bg = _parseColor(_s(v, 'background', '#ffffff'));
  if (content.isEmpty) throw ArgumentError('Enter barcode content.');
  if (type == 'ean13') {
    content = content.replaceAll(RegExp(r'\D'), '');
    if (content.length == 12) {
      var sum = 0;
      for (var i = 0; i < 12; i++) {
        sum += int.parse(content[i]) * (i.isEven ? 1 : 3);
      }
      content = '$content${(10 - (sum % 10)) % 10}';
    }
  }
  if (type == 'upca') {
    content = content.replaceAll(RegExp(r'\D'), '');
    if (content.length == 11) {
      var sum = 0;
      for (var i = 0; i < 11; i++) {
        sum += int.parse(content[i]) * (i.isEven ? 3 : 1);
      }
      content = '$content${(10 - (sum % 10)) % 10}';
    }
  }
  if (type == 'qr') {
    final image = _mediaRenderQr(
        content, QrErrorCorrectLevel.M, fg, bg, size);
    return _mediaImageResult('QR barcode: $content', 'QR barcode generated.', image, 'png',
        name: 'barcode.png');
  }
  final barcode = _mediaBarcodeFor(type);
  final elements = barcode.make(content, width: size.toDouble(), height: size.toDouble());
  final image = img.Image(width: size, height: size, numChannels: 4);
  img.fill(image, color: bg.imgColor);
  for (final el in elements) {
    if (el is BarcodeBar && el.black) {
      final x0 = el.left.floor().clamp(0, size - 1);
      final y0 = el.top.floor().clamp(0, size - 1);
      final x1 = (el.left + el.width).ceil().clamp(x0 + 1, size);
      final y1 = (el.top + el.height).ceil().clamp(y0 + 1, size);
      for (var y = y0; y < y1; y++) {
        for (var x = x0; x < x1; x++) {
          image.setPixelRgba(x, y, fg.r, fg.g, fg.b, 255);
        }
      }
    }
  }
  final fgInt = (fg.r << 16) | (fg.g << 8) | fg.b;
  final svg = barcode.toSvg(content, width: size.toDouble(), height: size.toDouble(), color: fgInt);
  final png = img.encodePng(image);
  return TptResult(
    output: 'Barcode ($type): $content\nSize: $size×$size px',
    detail: '$type barcode generated for "$content".',
    artifacts: [
      TptArtifact(name: 'barcode.png', bytes: png, mime: 'image/png'),
      TptArtifact(name: 'barcode.svg', bytes: _textBytes(svg), mime: 'image/svg+xml'),
    ],
    preview: TptPreview(kind: 'image', imageBytes: png),
    meta: {'type': type, 'size': size},
  );
}

// ── Placeholders ─────────────────────────────────────────────────────────

img.Image _mediaPlaceholderRaster(int w, int h, _Rgb bg, _Rgb fg, String text, double fontSize) {
  final image = img.Image(width: w, height: h, numChannels: 4);
  img.fill(image, color: bg.imgColor);
  final font = fontSize >= 36 ? img.arial48 : (fontSize >= 20 ? img.arial24 : img.arial14);
  final display = text.isEmpty ? '$w × $h' : text;
  // Approximate text width: bitmap font base units.
  final textWidth = display.length * (font.base ~/ 2 + 2);
  final x = ((w - textWidth) / 2).clamp(0, w).round();
  final y = ((h - font.base) / 2).clamp(0, h).round();
  img.drawString(image, display, font: font, x: x, y: y, color: fg.imgColor);
  return image;
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsBarcodeGenny() => [
        _choice('type', 'Barcode type',
            'datamatrix|aztec|pdf417|code128|code39|ean13|upca|qr|codabar|itf',
            def: 'datamatrix'),
        _txt('content', 'Content', def: 'Hello World'),
        _num('size', 'Size (px)', def: 320, min: 64, max: 2048),
        _col('foreground', 'Foreground', def: '#000000'),
        _col('background', 'Background', def: '#ffffff'),
      ];
