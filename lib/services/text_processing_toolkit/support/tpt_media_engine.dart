part of '../../text_processing_toolkit_service.dart';

/// Images & videos tools: QR/barcode generation, placeholder/SVG graphics,
/// palettes and harmony, image edits/conversions, favicons and related
/// raster helpers. PDF imposition lives in `tpt_pdf_engine.dart`.

Future<TptResult?> _runTptMediaTool(
  String slug,
  Map<String, dynamic> v,
  TptRuntimeData data,
) async {
  final pdf = await _runTptPdfTool(slug, v);
  if (pdf != null) return pdf;
  switch (slug) {
    case 'qr-code-gen':
      return _mediaQrCode(v);
    case 'wifi-qr-gen':
      return _mediaWifiQr(v);
    case 'barcode-genny':
      return _mediaBarcode(v);
    case 'svg-placeholder':
      return _mediaSvgPlaceholder(v);
    case 'palette-genny':
      return _mediaPaletteGenny(v);
    case 'background-remover':
      return _mediaBackgroundRemover(v);
    case 'matte-generator':
      return _mediaMatte(v);
    case 'scroll-generator':
      return _mediaScroll(v);
    case 'social-cropper':
      return _mediaSocialCropper(v);
    case 'watermarker':
      return _mediaWatermarker(v);
    case 'colour-blindness-sim':
      return _mediaColourBlindness(v);
    case 'contrast-checker':
      return _mediaContrast(v);
    case 'gradient-genny':
      return _mediaGradient(v);
    case 'harmony-genny':
      return _mediaHarmony(v);
    case 'palette-extractor':
      return _mediaPaletteExtractor(v);
    case 'artwork-enhancer':
      return _mediaArtworkEnhancer(v);
    case 'tailwind-shades':
      return _mediaTailwindShades(v);
    case 'favicon-genny':
      return _mediaFavicon(v);
    case 'image-clipper':
      return _mediaImageClipper(v);
    case 'image-converter':
      return _mediaImageConverter(v);
    case 'image-splitter':
      return _mediaImageSplitter(v);
    case 'image-tracer':
      return _mediaImageTracer(v);
    case 'paste-image':
      return _mediaPasteImage(v);
    case 'placeholder-genny':
      return _mediaPlaceholderGenny(v);
    case 'svg-optimiser':
      return _mediaSvgOptimiser(v);
    case 'palette-collection':
      return _mediaPaletteCollection(v);
  }
  return null;
}

// ── Shared image helpers ─────────────────────────────────────────────────

img.Image _mediaDecode(TptFileData file, String label) {
  final image = img.decodeImage(file.bytes);
  if (image == null) throw ArgumentError('Could not decode $label as an image.');
  // Pixel-loop tools would take very long on huge photos; fail fast with
  // guidance instead of freezing the workbench.
  final megapixels = image.width * image.height / 1000000;
  if (megapixels > 30) {
    throw ArgumentError(
        'Image is very large (${image.width}×${image.height}, ${megapixels.toStringAsFixed(0)} MP). Please resize it below ~30 megapixels first.');
  }
  return image;
}

Uint8List _mediaEncode(img.Image image, String format, {int quality = 90}) {
  final f = format.toLowerCase();
  switch (f) {
    case 'jpg':
    case 'jpeg':
      return img.encodeJpg(image, quality: quality.clamp(1, 100));
    case 'webp':
      return img.encodeWebP(image);
    case 'gif':
      return img.encodeGif(image);
    case 'bmp':
      return img.encodeBmp(image);
    case 'tiff':
    case 'tif':
      return img.encodeTiff(image);
    case 'ico':
      return img.encodeIco(image);
    case 'tga':
      return img.encodeTga(image);
    case 'png':
    default:
      return img.encodePng(image);
  }
}

String _mediaMime(String format) => switch (format.toLowerCase()) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'bmp' => 'image/bmp',
      'tiff' || 'tif' => 'image/tiff',
      'ico' => 'image/x-icon',
      'tga' => 'image/x-tga',
      'svg' => 'image/svg+xml',
      _ => 'image/png',
    };

String _mediaExt(String format) =>
    format.toLowerCase() == 'jpeg' ? 'jpg' : format.toLowerCase();

TptResult _mediaImageResult(
  String output,
  String detail,
  img.Image image,
  String format, {
  int quality = 90,
  String? name,
}) {
  final bytes = _mediaEncode(image, format, quality: quality);
  final ext = _mediaExt(format);
  return TptResult(
    output: output,
    detail: detail,
    artifacts: [
      TptArtifact(name: name ?? 'output.$ext', bytes: bytes, mime: _mediaMime(format)),
    ],
    preview: TptPreview(kind: 'image', imageBytes: bytes),
    meta: {'size': bytes.length, 'width': image.width, 'height': image.height},
  );
}

String _mediaHex(_Rgb c) => c.hex();

List<_Rgb> _mediaMedianCut(img.Image image, int count) {
  final stepX = math.max(1, image.width ~/ 120);
  final stepY = math.max(1, image.height ~/ 120);
  final samples = <List<int>>[];
  for (var y = 0; y < image.height; y += stepY) {
    for (var x = 0; x < image.width; x += stepX) {
      final p = image.getPixel(x, y);
      if (p.a.toInt() == 0) continue;
      samples.add([p.r.toInt(), p.g.toInt(), p.b.toInt()]);
    }
  }
  if (samples.isEmpty) return [const _Rgb(128, 128, 128)];
  var boxes = <List<List<int>>>[samples];
  while (boxes.length < count) {
    var bestIdx = -1;
    var bestRange = -1;
    var bestChannel = 0;
    for (var i = 0; i < boxes.length; i++) {
      final box = boxes[i];
      if (box.length < 2) continue;
      for (var ch = 0; ch < 3; ch++) {
        var mn = 255, mx = 0;
        for (final px in box) {
          mn = math.min(mn, px[ch]);
          mx = math.max(mx, px[ch]);
        }
        if (mx - mn > bestRange) {
          bestRange = mx - mn;
          bestIdx = i;
          bestChannel = ch;
        }
      }
    }
    if (bestIdx < 0 || bestRange <= 0) break;
    final box = boxes.removeAt(bestIdx)
      ..sort((a, b) => a[bestChannel].compareTo(b[bestChannel]));
    final mid = box.length ~/ 2;
    boxes.add(box.sublist(0, mid));
    boxes.add(box.sublist(mid));
  }
  final colors = <_Rgb>[];
  for (final box in boxes) {
    var r = 0, g = 0, b = 0;
    for (final px in box) {
      r += px[0];
      g += px[1];
      b += px[2];
    }
    colors.add(_Rgb((r / box.length).round(), (g / box.length).round(), (b / box.length).round()));
  }
  colors.sort((a, b) => _rgbToHsl(b)[0].compareTo(_rgbToHsl(a)[0]));
  return colors;
}

TptResult _mediaSwatches(
  String output,
  String detail,
  List<_Rgb> colors, {
  String? artifactText,
  String artifactName = 'palette.txt',
}) {
  final hexes = colors.map(_mediaHex).toList();
  return TptResult(
    output: output,
    detail: detail,
    preview: TptPreview(kind: 'swatches', colors: hexes),
    artifacts: artifactText == null
        ? []
        : [TptArtifact(name: artifactName, bytes: _textBytes(artifactText), mime: 'text/plain')],
    meta: {'colors': hexes},
  );
}

String _mediaPaletteText(List<_Rgb> colors) {
  final sb = StringBuffer();
  for (var i = 0; i < colors.length; i++) {
    final c = colors[i];
    final hsl = _rgbToHsl(c);
    sb.writeln('${i + 1}. ${_mediaHex(c)}  rgb(${c.r}, ${c.g}, ${c.b})  hsl(${hsl[0].round()}, ${(hsl[1] * 100).round()}%, ${(hsl[2] * 100).round()}%)');
  }
  return sb.toString().trimRight();
}

// ── QR & barcode ─────────────────────────────────────────────────────────

img.Image _mediaRenderQr(String data, int ecl, _Rgb fg, _Rgb bg, int size) {
  final code = QrCode.fromData(data: data, errorCorrectLevel: ecl);
  final qrImage = QrImage(code);
  final modules = qrImage.moduleCount;
  const quiet = 4;
  final totalModules = modules + quiet * 2;
  final scale = math.max(1, (size / totalModules).floor());
  final px = totalModules * scale;
  final image = img.Image(width: px, height: px, numChannels: 4);
  img.fill(image, color: bg.imgColor);
  for (var row = 0; row < modules; row++) {
    for (var col = 0; col < modules; col++) {
      if (!qrImage.isDark(row, col)) continue;
      final x0 = (col + quiet) * scale;
      final y0 = (row + quiet) * scale;
      for (var dy = 0; dy < scale; dy++) {
        for (var dx = 0; dx < scale; dx++) {
          image.setPixelRgba(x0 + dx, y0 + dy, fg.r, fg.g, fg.b, 255);
        }
      }
    }
  }
  return image;
}

String _mediaWifiEscape(String s) => s.replaceAllMapped(
      RegExp(r'([\\;,":])'),
      (m) => '\\${m[1]}',
    );

double _mediaBlendChannel(String mode, double base, double over) {
  switch (mode) {
    case 'multiply':
      return base * over / 255;
    case 'screen':
      return 255 - (255 - base) * (255 - over) / 255;
    case 'overlay':
      return base < 128
          ? 2 * base * over / 255
          : 255 - 2 * (255 - base) * (255 - over) / 255;
    default:
      return over;
  }
}
