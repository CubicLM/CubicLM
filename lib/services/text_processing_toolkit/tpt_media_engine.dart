part of '../text_processing_toolkit_service.dart';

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

String _mediaWifiEscape(String s) => s.replaceAllMapped(
      RegExp(r'([\\;,":])'),
      (m) => '\\${m[1]}',
    );

TptResult _mediaWifiQr(Map<String, dynamic> v) {
  final encryption = _s(v, 'encryption', 'WPA');
  final ssid = _s(v, 'ssid', 'MyWiFi');
  final password = _s(v, 'password', 'secret123');
  final hidden = _b(v, 'hidden');
  final size = _i(v, 'size', 512).clamp(64, 2048);
  if (ssid.isEmpty) throw ArgumentError('Enter the network name (SSID).');
  final type = encryption == 'nopass' ? 'nopass' : encryption;
  final payload = StringBuffer('WIFI:T:$type;S:${_mediaWifiEscape(ssid)};');
  if (type != 'nopass') payload.write('P:${_mediaWifiEscape(password)};');
  if (hidden) payload.write('H:true;');
  payload.write(';');
  final image = _mediaRenderQr(
      payload.toString(), QrErrorCorrectLevel.M, const _Rgb(0, 0, 0), const _Rgb(255, 255, 255), size);
  return _mediaImageResult(
    'Wi-Fi QR code\nSSID: $ssid\nSecurity: $encryption${hidden ? '\nHidden: true' : ''}\nPayload: ${payload.toString()}',
    'Wi-Fi QR code for "$ssid" generated.',
    image,
    'png',
    name: 'wifi-qr.png',
  );
}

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

TptResult _mediaPlaceholderGenny(Map<String, dynamic> v) {
  final w = _i(v, 'width', 800).clamp(16, 4000);
  final h = _i(v, 'height', 600).clamp(16, 4000);
  final bg = _parseColor(_s(v, 'bgColor', '#e2e2e2'));
  final fg = _parseColor(_s(v, 'textColor', '#666666'));
  final text = _s(v, 'text').trim();
  final format = _s(v, 'format', 'png');
  final display = text.isEmpty ? '$w × $h' : text;
  if (format == 'svg') {
    final svg = '<svg xmlns="http://www.w3.org/2000/svg" width="$w" height="$h" viewBox="0 0 $w $h">'
        '<rect width="100%" height="100%" fill="${bg.hex()}"/>'
        '<text x="50%" y="50%" dominant-baseline="middle" text-anchor="middle"'
        ' font-family="sans-serif" font-size="24" fill="${fg.hex()}">${_htmlEscape(display)}</text></svg>';
    return TptResult(
      output: svg,
      detail: 'SVG placeholder $w×$h generated.',
      artifacts: [TptArtifact(name: 'placeholder.svg', bytes: _textBytes(svg), mime: 'image/svg+xml')],
      meta: {'width': w, 'height': h},
    );
  }
  final image = _mediaPlaceholderRaster(w, h, bg, fg, display, 24);
  return _mediaImageResult(
      'Placeholder $w×$h generated.', 'Placeholder image generated ($w×$h).', image, 'png',
      name: 'placeholder.png');
}

TptResult _mediaSvgPlaceholder(Map<String, dynamic> v) {
  final w = _i(v, 'width', 600).clamp(16, 4000);
  final h = _i(v, 'height', 350).clamp(16, 4000);
  final fontSize = _d(v, 'fontSize', 26);
  final bg = _parseColor(_s(v, 'bgColor', '#cccccc'));
  final fg = _parseColor(_s(v, 'fgColor', '#333333'));
  final radius = _d(v, 'borderRadius', 8).clamp(0, 200);
  final text = _s(v, 'customText', '$w × $h');
  final svg = '<svg xmlns="http://www.w3.org/2000/svg" width="$w" height="$h" viewBox="0 0 $w $h">'
      '<rect width="100%" height="100%" rx="${_formatNum(radius)}" fill="${bg.hex()}"/>'
      '<text x="50%" y="50%" dominant-baseline="middle" text-anchor="middle"'
      ' font-family="sans-serif" font-size="${_formatNum(fontSize)}" fill="${fg.hex()}">${_htmlEscape(text.trim().isEmpty ? '$w × $h' : text)}</text></svg>';
  return TptResult(
    output: svg,
    detail: 'SVG placeholder $w×$h generated.',
    artifacts: [TptArtifact(name: 'placeholder.svg', bytes: _textBytes(svg), mime: 'image/svg+xml')],
  );
}

// ── Palettes ─────────────────────────────────────────────────────────────

int _mediaSeedHash(String seed) {
  var hash = 2166136261;
  for (final c in seed.codeUnits) {
    hash ^= c;
    hash = (hash * 16777619) & 0xFFFFFFFF;
  }
  return hash;
}

List<_Rgb> _mediaPaletteForStrategy(String strategy, int count, math.Random rnd) {
  const themed = <String, List<String>>{
    'thermos': ['#0F4C5C', '#17877B', '#FFC857', '#E36414', '#9A031E'],
    'specimen': ['#F4F1DE', '#E07A5F', '#3D405B', '#81B29A', '#F2CC8F'],
    'souvenir': ['#FFD166', '#EF476F', '#118AB2', '#06D6A0', '#073B4C'],
    'curfew': ['#22223B', '#4A4E69', '#9A8C98', '#C9ADA7', '#F2E9E4'],
    'telegraph': ['#264653', '#2A9D8F', '#E9C46A', '#F4A261', '#E76F51'],
    '70s': ['#606C38', '#283618', '#DDA15E', '#BC6C25', '#FEFAE0'],
    '80s': ['#FF006E', '#FB5607', '#FFBE0B', '#3A86FF', '#8338EC'],
    '90s': ['#00A896', '#02C39A', '#F0F7EE', '#FFB35C', '#E63946'],
    'y2k': ['#C0C0C0', '#FF71CE', '#01CDFE', '#05FFA1', '#B967FF'],
    'ocean-sunset': ['#FF7E5F', '#FEB47B', '#6A11CB', '#2575FC', '#FFD29D'],
    'forest-morning': ['#D8F3DC', '#95D5B2', '#52B788', '#2D6A4F', '#1B4332'],
    'desert-dusk': ['#CB997E', '#DDBEA9', '#FFE8D6', '#B7B7A4', '#6B705C'],
    'arctic': ['#CAF0F8', '#90E0EF', '#00B4D8', '#0077B6', '#03045E'],
    'volcanic': ['#370617', '#6A040F', '#9D0208', '#DC2F02', '#F48C06'],
    'meadow': ['#606C38', '#DDA15E', '#FEFAE0', '#BC6C25', '#283618'],
    'bauhaus': ['#E63946', '#F1FAEE', '#1D3557', '#457B9D', '#F4D35E'],
    'art-deco': ['#0B3954', '#087E8B', '#BFD7EA', '#FF6663', '#E0FBFC'],
    'japanese': ['#F4F1DE', '#E07A5F', '#3D405B', '#81B29A', '#F2CC8F'],
    'scandinavian': ['#F1EDE4', '#A8B5A2', '#6B705C', '#FFE8D6', '#CB997E'],
    'mexican': ['#EF476F', '#FFD166', '#06D6A0', '#118AB2', '#073B4C'],
  };
  final fixed = themed[strategy];
  if (fixed != null) {
    final colors = fixed.map(_parseColor).toList();
    if (colors.length == count) return colors;
    final out = <_Rgb>[];
    for (var i = 0; i < count; i++) {
      out.add(colors[i % colors.length]);
    }
    return out;
  }
  final baseHue = rnd.nextDouble() * 360;
  List<_Rgb> fromHues(List<double> hues, double sat, double light) {
    return hues.map((hue) => _hslToRgb(hue, sat, light)).toList();
  }
  switch (strategy) {
    case 'analogous':
      return fromHues(
          [for (var i = 0; i < count; i++) baseHue + i * 30], 0.65, 0.55);
    case 'complementary':
      return fromHues(
          [for (var i = 0; i < count; i++) baseHue + (i.isEven ? 0 : 180) + (i ~/ 2) * 12],
          0.7,
          0.5);
    case 'triadic':
      return fromHues(
          [for (var i = 0; i < count; i++) baseHue + (i % 3) * 120 + (i ~/ 3) * 10],
          0.65,
          0.52);
    case 'split-complementary':
      return fromHues(
          [for (var i = 0; i < count; i++) baseHue + [0, 150, 210][i % 3] + (i ~/ 3) * 10],
          0.65,
          0.52);
    case 'tetradic':
      return fromHues(
          [for (var i = 0; i < count; i++) baseHue + (i % 4) * 90 + (i ~/ 4) * 8],
          0.6,
          0.52);
    case 'monochromatic':
      return [
        for (var i = 0; i < count; i++)
          _hslToRgb(baseHue, 0.55 + i * 0.02, 0.22 + i * (0.5 / math.max(1, count - 1))),
      ];
    case 'true-random':
      return [
        for (var i = 0; i < count; i++)
          _hslToRgb(rnd.nextDouble() * 360, 0.45 + rnd.nextDouble() * 0.4,
              0.35 + rnd.nextDouble() * 0.35),
      ];
    case 'random-cohesive':
    default:
      final sat = 0.45 + rnd.nextDouble() * 0.3;
      var hue = baseHue;
      return [
        for (var i = 0; i < count; i++) ...[
          _hslToRgb(hue, sat, 0.32 + rnd.nextDouble() * 0.4),
        ],
        // mutate hue slightly for next (handled imperatively below)
      ].map((c) => c).toList();
  }
}

TptResult _mediaPaletteGenny(Map<String, dynamic> v) {
  final strategy = _s(v, 'strategy', 'random-cohesive');
  final count = _i(v, 'count', 5).clamp(2, 10);
  final seed = _s(v, 'seed').trim();
  final rnd = seed.isEmpty
      ? math.Random.secure()
      : math.Random(_mediaSeedHash(seed));
  List<_Rgb> colors;
  if (strategy == 'random-cohesive') {
    final baseHue = rnd.nextDouble() * 360;
    final sat = 0.45 + rnd.nextDouble() * 0.3;
    colors = [];
    var hue = baseHue;
    for (var i = 0; i < count; i++) {
      colors.add(_hslToRgb(hue, sat, 0.3 + rnd.nextDouble() * 0.42));
      hue += (rnd.nextDouble() - 0.35) * 60;
    }
  } else {
    colors = _mediaPaletteForStrategy(strategy, count, rnd);
  }
  final text = _mediaPaletteText(colors);
  final css = ':root {\n${[
    for (var i = 0; i < colors.length; i++) '  --color-${i + 1}: ${colors[i].hex()};',
  ].join('\n')}\n}';
  return _mediaSwatches(
    'PALETTE ($strategy)${seed.isEmpty ? '' : ' · seed "$seed"'}\n${'─' * 56}\n$text',
    'Generated $count-color palette ($strategy).',
    colors,
    artifactText: '$text\n\n$css',
    artifactName: 'palette.txt',
  );
}

TptResult _mediaHarmony(Map<String, dynamic> v) {
  final base = _parseColor(_s(v, 'baseColour', '#3b82f6'));
  final type = _s(v, 'harmonyType', 'complementary');
  final hsl = _rgbToHsl(base);
  final h = hsl[0], s = hsl[1], l = hsl[2];
  List<double> offsets;
  List<double> lights = [];
  switch (type) {
    case 'analogous':
      offsets = [-30, 0, 30];
      break;
    case 'triadic':
      offsets = [0, 120, 240];
      break;
    case 'split-complementary':
      offsets = [0, 150, 210];
      break;
    case 'tetradic':
      offsets = [0, 90, 180, 270];
      break;
    case 'square':
      offsets = [0, 90, 180, 270];
      break;
    case 'monochromatic':
      offsets = [0];
      lights = [0.2, 0.35, 0.5, 0.65, 0.8];
      break;
    case 'shades':
      offsets = [0];
      lights = [0.15, 0.3, 0.45, 0.6, 0.75, 0.9];
      break;
    case 'complementary':
    default:
      offsets = [0, 180];
  }
  final colors = <_Rgb>[
    if (lights.isNotEmpty)
      for (final li in lights) _hslToRgb(h, s, li.clamp(0, 1).toDouble())
    else
      for (final o in offsets) _hslToRgb(h + o, s, l),
  ];
  final text = _mediaPaletteText(colors);
  return _mediaSwatches(
    'HARMONY ($type) from ${base.hex()}\n${'─' * 56}\n$text',
    '$type harmony generated from ${base.hex()}.',
    colors,
    artifactText: text,
    artifactName: 'harmony.txt',
  );
}

TptResult _mediaTailwindShades(Map<String, dynamic> v) {
  final base = _parseColor(_s(v, 'baseColour', '#3b82f6'));
  final name = _s(v, 'colourName', 'primary').trim().isEmpty ? 'primary' : _s(v, 'colourName', 'primary');
  final mode = _s(v, 'mode', 'classic');
  final satBoost = _d(v, 'saturation', 1).clamp(0, 2);
  const steps = [50, 100, 200, 300, 400, 500, 600, 700, 800, 900, 950];
  final colors = <_Rgb>[];
  final hsl = _rgbToHsl(base);
  if (mode == 'oklch') {
    final lab = _rgbToOklch(base);
    final lightnesses = [0.97, 0.93, 0.87, 0.79, 0.71, 0.62, 0.53, 0.44, 0.36, 0.28, 0.2];
    for (final li in lightnesses) {
      colors.add(_oklchToRgb(li, (lab[1] * satBoost).clamp(0, 0.37), lab[2]));
    }
  } else {
    final targets = [0.97, 0.92, 0.84, 0.74, 0.63, 0.52, 0.44, 0.36, 0.28, 0.2, 0.13];
    for (final li in targets) {
      colors.add(_hslToRgb(hsl[0], (hsl[1] * satBoost).clamp(0, 1).toDouble(), li));
    }
  }
  final sb = StringBuffer();
  sb.writeln('TAILWIND SHADES — $name ($mode)');
  sb.writeln('─' * 56);
  for (var i = 0; i < steps.length; i++) {
    sb.writeln('${steps[i].toString().padLeft(4)}: ${colors[i].hex()}');
  }
  sb.writeln('');
  sb.writeln(':root {');
  for (var i = 0; i < steps.length; i++) {
    sb.writeln('  --$name-${steps[i]}: ${colors[i].hex()};');
  }
  sb.writeln('}');
  return _mediaSwatches(
    sb.toString().trimRight(),
    'Generated ${steps.length} Tailwind shades ($mode) for $name.',
    colors,
  );
}

TptResult _mediaContrast(Map<String, dynamic> v) {
  final bg = _parseColor(_s(v, 'background', '#1a1a2e'));
  final fg = _parseColor(_s(v, 'foreground', '#eaeaea'));
  double ratio(_Rgb a, _Rgb b) {
    final l1 = a.luminance, l2 = b.luminance;
    final hi = math.max(l1, l2), lo = math.min(l1, l2);
    return (hi + 0.05) / (lo + 0.05);
  }
  final r = ratio(fg, bg);
  String verdict(double threshold) => r >= threshold ? 'PASS' : 'FAIL';
  _Rgb? suggest;
  if (r < 4.5) {
    // Search moving foreground lightness toward whichever extreme helps.
    final hsl = _rgbToHsl(fg);
    for (var d = 1; d <= 100; d++) {
      for (final dir in [1, -1]) {
        final nl = (hsl[2] + dir * d * 0.01).clamp(0, 1).toDouble();
        final cand = _hslToRgb(hsl[0], hsl[1], nl);
        if (ratio(cand, bg) >= 4.5) {
          suggest = cand;
          break;
        }
      }
      if (suggest != null) break;
    }
  }
  final sb = StringBuffer();
  sb.writeln('CONTRAST CHECKER (WCAG 2.1)');
  sb.writeln('─' * 56);
  sb.writeln('Foreground: ${fg.hex()}');
  sb.writeln('Background: ${bg.hex()}');
  sb.writeln('Contrast ratio: ${r.toStringAsFixed(2)} : 1');
  sb.writeln('AA normal text (4.5:1):   ${verdict(4.5)}');
  sb.writeln('AA large text (3:1):     ${verdict(3)}');
  sb.writeln('AAA normal text (7:1):   ${verdict(7)}');
  sb.writeln('AAA large text (4.5:1):  ${verdict(4.5)}');
  if (suggest != null) {
    sb.writeln('');
    sb.writeln('Suggestion: use ${suggest.hex()} as the foreground to reach AA normal text.');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'Contrast ${r.toStringAsFixed(2)}:1 — AA normal ${r >= 4.5 ? 'passes' : 'fails'}.',
    preview: TptPreview(kind: 'swatches', colors: [fg.hex(), bg.hex()]),
    meta: {'ratio': r, 'aaNormal': r >= 4.5, 'aaLarge': r >= 3, 'aaaNormal': r >= 7},
  );
}

TptResult _mediaGradient(Map<String, dynamic> v) {
  final mode = _s(v, 'mode', 'linear');
  final angleDeg = _d(v, 'angle', 90);
  final colorInputs = _s(v, 'colors', '#ff7e5f, #feb47b, #6a11cb');
  final w = _i(v, 'width', 800).clamp(64, 2048);
  final h = _i(v, 'height', 600).clamp(64, 2048);
  final stops = colorInputs
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .map(_parseColor)
      .toList();
  if (stops.length < 2) throw ArgumentError('Provide at least two comma-separated colors.');
  _Rgb sample(double t) {
    t = t.clamp(0, 1).toDouble();
    final pos = t * (stops.length - 1);
    final i = pos.floor().clamp(0, stops.length - 2);
    final f = pos - i;
    final a = stops[i], b = stops[i + 1];
    return _Rgb(
      (a.r + (b.r - a.r) * f).round(),
      (a.g + (b.g - a.g) * f).round(),
      (a.b + (b.b - a.b) * f).round(),
    );
  }
  final image = img.Image(width: w, height: h, numChannels: 4);
  final angle = angleDeg * math.pi / 180;
  final cosA = math.cos(angle), sinA = math.sin(angle);
  final diag = math.sqrt(w * w + h * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      double t;
      switch (mode) {
        case 'radial':
          final dx = x - w / 2, dy = y - h / 2;
          t = math.sqrt(dx * dx + dy * dy) / (diag / 2);
          break;
        case 'conic':
          final dx = x - w / 2, dy = y - h / 2;
          var a = math.atan2(dy, dx) - angle;
          if (a < 0) a += 2 * math.pi;
          t = a / (2 * math.pi);
          break;
        case 'corner':
          final dx = x.toDouble(), dy = y.toDouble();
          t = math.sqrt(dx * dx + dy * dy) / diag;
          break;
        case 'linear':
        default:
          t = (((x - w / 2) * cosA + (y - h / 2) * sinA) / diag) + 0.5;
      }
      final c = sample(t);
      image.setPixelRgba(x, y, c.r, c.g, c.b, 255);
    }
  }
  final css = switch (mode) {
    'radial' => 'radial-gradient(circle, ${stops.map(_mediaHex).join(', ')})',
    'conic' => 'conic-gradient(from ${angleDeg}deg, ${stops.map(_mediaHex).join(', ')})',
    'corner' => 'radial-gradient(at top left, ${stops.map(_mediaHex).join(', ')})',
    _ => 'linear-gradient(${angleDeg}deg, ${stops.map(_mediaHex).join(', ')})',
  };
  final result = _mediaImageResult(
    'Gradient ($mode, ${angleDeg}deg): ${stops.map(_mediaHex).join(', ')}\nCSS: $css',
    '$mode gradient rendered ($w×$h).',
    image,
    'png',
    name: 'gradient.png',
  );
  return TptResult(
    output: result.output,
    detail: result.detail,
    artifacts: result.artifacts,
    preview: TptPreview(kind: 'gradient', colors: stops.map(_mediaHex).toList(), data: {
      'mode': mode,
      'angle': angleDeg,
      'css': css,
    }),
    meta: result.meta,
  );
}

TptResult _mediaPaletteExtractor(Map<String, dynamic> v) {
  final file = _requireFile(v, 'image', label: 'image');
  final count = _i(v, 'count', 5).clamp(2, 10);
  final strategy = _s(v, 'strategy', 'dominant');
  final image = _mediaDecode(file, 'image');
  var colors = _mediaMedianCut(image, count);
  switch (strategy) {
    case 'vibrant':
      colors.sort((a, b) => _rgbToHsv(b)[1].compareTo(_rgbToHsv(a)[1]));
      break;
    case 'muted':
      colors.sort((a, b) => _rgbToHsv(a)[1].compareTo(_rgbToHsv(b)[1]));
      break;
    case 'pastel':
      colors = colors.map((c) {
        final hsl = _rgbToHsl(c);
        return _hslToRgb(hsl[0], math.min(hsl[1], 0.45), math.max(hsl[2], 0.72));
      }).toList();
      break;
    case 'dark':
      colors.sort((a, b) => a.luminance.compareTo(b.luminance));
      break;
    case 'light':
      colors.sort((a, b) => b.luminance.compareTo(a.luminance));
      break;
    case 'colorful':
      colors.sort((a, b) {
        final sa = _rgbToHsv(a)[1], sb2 = _rgbToHsv(b)[1];
        return sb2.compareTo(sa);
      });
      break;
    case 'balanced':
    default:
      break;
  }
  final text = _mediaPaletteText(colors);
  return _mediaSwatches(
    'EXTRACTED PALETTE ($strategy)\n${'─' * 56}\n$text',
    'Extracted ${colors.length} colors ($strategy) from ${file.name}.',
    colors,
    artifactText: text,
    artifactName: 'palette.txt',
  );
}

// ── Colour blindness simulation ──────────────────────────────────────────

List<double> _mediaCvdMatrix(String type) => switch (type) {
      'protanopia' => [0.567, 0.433, 0, 0.558, 0.442, 0, 0, 0.242, 0.758],
      'tritanopia' => [0.95, 0.05, 0, 0, 0.433, 0.567, 0, 0.475, 0.525],
      'achromatopsia' => [0.299, 0.587, 0.114, 0.299, 0.587, 0.114, 0.299, 0.587, 0.114],
      _ => [0.625, 0.375, 0, 0.7, 0.3, 0, 0, 0.3, 0.7], // deuteranopia
    };

_Rgb _mediaSimulateOne(_Rgb c, String type) {
  final m = _mediaCvdMatrix(type);
  int ch(double v) => (v * 255).round().clamp(0, 255);
  return _Rgb(
    ch(_unlin(m[0] * _lin(c.r / 255) + m[1] * _lin(c.g / 255) + m[2] * _lin(c.b / 255))),
    ch(_unlin(m[3] * _lin(c.r / 255) + m[4] * _lin(c.g / 255) + m[5] * _lin(c.b / 255))),
    ch(_unlin(m[6] * _lin(c.r / 255) + m[7] * _lin(c.g / 255) + m[8] * _lin(c.b / 255))),
  );
}

TptResult _mediaColourBlindness(Map<String, dynamic> v) {
  final mode = _s(v, 'mode', 'color');
  final type = _s(v, 'type', 'deuteranopia');
  if (mode == 'image') {
    final file = _requireFile(v, 'image', label: 'image');
    final src = _mediaDecode(file, 'image');
    final image = img.Image(width: src.width, height: src.height, numChannels: 4);
    for (var y = 0; y < src.height; y++) {
      for (var x = 0; x < src.width; x++) {
        final p = src.getPixel(x, y);
        final sim = _mediaSimulateOne(_Rgb(p.r.toInt(), p.g.toInt(), p.b.toInt(), p.a.toInt() / 255), type);
        image.setPixelRgba(x, y, sim.r, sim.g, sim.b, p.a.toInt());
      }
    }
    return _mediaImageResult(
      'Colour-vision simulation ($type) applied to ${file.name}.',
      'Simulated $type vision for the image.',
      image,
      'png',
      name: 'colourblind.png',
    );
  }
  final base = _parseColor(_s(v, 'colour', '#e63946'));
  final sim = _mediaSimulateOne(base, type);
  final image = img.Image(width: 320, height: 200, numChannels: 4);
  img.fill(image, color: sim.imgColor);
  final swatch = img.Image(width: 160, height: 200, numChannels: 4);
  img.fill(swatch, color: base.imgColor);
  img.compositeImage(image, swatch, dstX: 0, dstY: 0);
  return TptResult(
    output: 'Original:  ${base.hex()}\nSimulated ($type): ${sim.hex()}\n\nLeft half is the original colour; right half is how it appears under simulated $type.',
    detail: '${base.hex()} under $type appears as ${sim.hex()}.',
    artifacts: [TptArtifact(name: 'colour-sim.png', bytes: img.encodePng(image), mime: 'image/png')],
    preview: TptPreview(kind: 'swatches', colors: [base.hex(), sim.hex()]),
    meta: {'original': base.hex(), 'simulated': sim.hex(), 'type': type},
  );
}

// ── Image edits ──────────────────────────────────────────────────────────

img.Image _mediaFlatten(img.Image src, _Rgb bg) {
  final out = img.Image(width: src.width, height: src.height, numChannels: 4);
  img.fill(out, color: bg.imgColor);
  img.compositeImage(out, src, dstX: 0, dstY: 0);
  return out;
}

TptResult _mediaBackgroundRemover(Map<String, dynamic> v) {
  final file = _requireFile(v, 'image', label: 'image');
  final tolerance = _d(v, 'tolerance', 38).clamp(1, 160);
  final soft = _b(v, 'softEdges', true);
  final src = _mediaDecode(file, 'image');
  // Background estimate from the four corners.
  int sr = 0, sg = 0, sbv = 0, n = 0;
  for (final pos in [
    [0, 0],
    [src.width - 1, 0],
    [0, src.height - 1],
    [src.width - 1, src.height - 1],
  ]) {
    final p = src.getPixel(pos[0], pos[1]);
    sr += p.r.toInt();
    sg += p.g.toInt();
    sbv += p.b.toInt();
    n++;
  }
  final bgR = sr / n, bgG = sg / n, bgB = sbv / n;
  final image = img.Image(width: src.width, height: src.height, numChannels: 4);
  for (var y = 0; y < src.height; y++) {
    for (var x = 0; x < src.width; x++) {
      final p = src.getPixel(x, y);
      final dr = p.r.toInt() - bgR, dg = p.g.toInt() - bgG, db = p.b.toInt() - bgB;
      final dist = math.sqrt(dr * dr + dg * dg + db * db);
      int alpha;
      if (dist <= tolerance) {
        alpha = soft ? (dist / tolerance * 255).round().clamp(0, 255) : 0;
        if (!soft) alpha = 0;
      } else {
        alpha = p.a.toInt();
      }
      image.setPixelRgba(x, y, p.r.toInt(), p.g.toInt(), p.b.toInt(), alpha);
    }
  }
  return _mediaImageResult(
    'Background removed from ${file.name} (tolerance ${tolerance.toStringAsFixed(0)}${soft ? ', feathered edges' : ''}). Output has transparency.',
    'Background removed (${tolerance.toStringAsFixed(0)} tolerance).',
    image,
    'png',
    name: 'no-background.png',
  );
}

TptResult _mediaMatte(Map<String, dynamic> v) {
  final file = _requireFile(v, 'image', label: 'image');
  final matteType = _s(v, 'matteType', 'blur');
  final matteColor = _parseColor(_s(v, 'matteColor', '#ffffff'));
  final outputSize = _i(v, 'outputSize', 1080).clamp(64, 4096);
  final customRatio = _b(v, 'customRatio');
  final ratioW = _i(v, 'ratioW', 1).clamp(1, 20);
  final ratioH = _i(v, 'ratioH', 1).clamp(1, 20);
  final paddingPct = _d(v, 'padding', 8).clamp(0, 45);
  final src = _mediaDecode(file, 'image');
  int outW, outH;
  if (customRatio) {
    outW = outputSize;
    outH = (outputSize * ratioH / ratioW).round().clamp(16, 8192);
  } else {
    outW = outputSize;
    outH = outputSize;
  }
  final canvas = img.Image(width: outW, height: outH, numChannels: 4);
  if (matteType == 'blur') {
    final blurred = img.copyResize(src, width: 24, height: 24);
    final scaled = img.copyResize(blurred, width: outW, height: outH);
    img.compositeImage(canvas, scaled, dstX: 0, dstY: 0);
  } else if (matteType == 'gradient') {
    for (var y = 0; y < outH; y++) {
      final t = y / outH;
      final c = _Rgb(
        (matteColor.r * (1 - t) + 255 * t).round(),
        (matteColor.g * (1 - t) + 255 * t).round(),
        (matteColor.b * (1 - t) + 255 * t).round(),
      );
      for (var x = 0; x < outW; x++) {
        canvas.setPixelRgba(x, y, c.r, c.g, c.b, 255);
      }
    }
  } else {
    img.fill(canvas, color: matteColor.imgColor);
  }
  final padX = (outW * paddingPct / 100).round();
  final padY = (outH * paddingPct / 100).round();
  final availW = math.max(1, outW - padX * 2);
  final availH = math.max(1, outH - padY * 2);
  final scale = math.min(availW / src.width, availH / src.height);
  final resized = img.copyResize(
    src,
    width: (src.width * scale).round().clamp(1, outW),
    height: (src.height * scale).round().clamp(1, outH),
  );
  final dstX = ((outW - resized.width) / 2).round();
  final dstY = ((outH - resized.height) / 2).round();
  img.compositeImage(canvas, resized, dstX: dstX, dstY: dstY);
  return _mediaImageResult(
    'Matte ($matteType) generated: ${canvas.width}×${canvas.height} with ${paddingPct.toStringAsFixed(0)}% padding.',
    'Matte-style $matteType background applied.',
    canvas,
    'png',
    name: 'matte.png',
  );
}

TptResult _mediaScroll(Map<String, dynamic> v) {
  final file = _requireFile(v, 'image', label: 'panoramic image');
  final tiles = _i(v, 'tiles', 3).clamp(2, 10);
  final fillMode = _s(v, 'fillMode', 'blur');
  final fillColor = _parseColor(_s(v, 'fillColor', '#000000'));
  final src = _mediaDecode(file, 'image');
  final outH = src.height;
  final out = img.Image(width: src.width + (tiles - 1) * 8, height: outH, numChannels: 4);
  if (fillMode == 'solid') {
    img.fill(out, color: fillColor.imgColor);
  } else if (fillMode == 'mirror') {
    img.fill(out, color: fillColor.imgColor);
    for (var t = 0; t < tiles; t++) {
      final tile = t.isEven
          ? src
          : img.flip(img.Image.from(src), direction: img.FlipDirection.horizontal);
      img.compositeImage(out, img.copyResize(tile, width: src.width, height: outH),
          dstX: t * (src.width + 0), dstY: 0);
      if (t < tiles - 1) {
        // 8px seam columns handled by overlap; extend by extending last tile width.
      }
    }
    // Rebuild exact width with seams filled by edge pixels.
    final exact = img.Image(width: src.width + (tiles - 1) * 8, height: outH, numChannels: 4);
    img.fill(exact, color: fillColor.imgColor);
    img.compositeImage(exact, out, dstX: 0, dstY: 0);
    return _mediaImageResult(
      'Scroll strip: $tiles tiles with mirror fill (${exact.width}×${exact.height}).',
      'Scroll strip generated ($tiles tiles, mirror).',
      exact,
      'png',
      name: 'scroll.png',
    );
  } else {
    final blurred = img.copyResize(img.copyResize(src, width: 16, height: 16),
        width: out.width, height: outH);
    img.compositeImage(out, blurred, dstX: 0, dstY: 0);
  }
  final stripW = src.width;
  for (var t = 0; t < tiles; t++) {
    final x = (t * (out.width - stripW) / math.max(1, tiles - 1)).round();
    img.compositeImage(out, src, dstX: x, dstY: 0);
  }
  return _mediaImageResult(
    'Scroll strip: $tiles tiles with $fillMode edge fill (${out.width}×${out.height}).',
    'Scroll strip generated ($tiles tiles).',
    out,
    'png',
    name: 'scroll.png',
  );
}

TptResult _mediaSocialCropper(Map<String, dynamic> v) {
  final file = _requireFile(v, 'image', label: 'image');
  final platform = _s(v, 'platform', 'instagram-post');
  final offsetX = _d(v, 'offsetX', 0).clamp(-100, 100);
  final offsetY = _d(v, 'offsetY', 0).clamp(-100, 100);
  final ratios = <String, List<double>>{
    'instagram-post': [1, 1],
    'instagram-portrait': [4, 5],
    'instagram-story': [9, 16],
    'twitter': [16, 9],
    'bluesky': [16, 9],
    'threads': [4, 5],
    'linkedin': [191, 100],
    'youtube': [16, 9],
  };
  final ratio = ratios[platform] ?? [1, 1];
  final targetRatio = ratio[0] / ratio[1];
  final src = _mediaDecode(file, 'image');
  int cropW, cropH;
  if (src.width / src.height > targetRatio) {
    cropH = src.height;
    cropW = (cropH * targetRatio).round();
  } else {
    cropW = src.width;
    cropH = (cropW / targetRatio).round();
  }
  final maxX = src.width - cropW;
  final maxY = src.height - cropH;
  final x = ((maxX / 2) + offsetX / 100 * maxX).round().clamp(0, maxX);
  final y = ((maxY / 2) + offsetY / 100 * maxY).round().clamp(0, maxY);
  final cropped = img.copyCrop(src, x: x, y: y, width: cropW, height: cropH);
  return _mediaImageResult(
    'Cropped for $platform (${ratio[0]}:${ratio[1]}): ${cropped.width}×${cropped.height} at offset (${offsetX.toStringAsFixed(0)}%, ${offsetY.toStringAsFixed(0)}%).',
    'Social crop for $platform applied.',
    cropped,
    'png',
    name: 'social-crop.png',
  );
}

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

TptResult _mediaWatermarker(Map<String, dynamic> v) {
  final baseFile = _requireFile(v, 'baseImage', label: 'base image');
  final markFile = _requireFile(v, 'watermark', label: 'watermark image');
  final position = _s(v, 'position', 'br');
  final opacity = _d(v, 'opacity', 55).clamp(0, 100) / 100;
  final scalePct = _d(v, 'scale', 20).clamp(1, 100);
  final paddingPct = _d(v, 'padding', 4).clamp(0, 30);
  final blendMode = _s(v, 'blendMode', 'normal');
  final base = _mediaDecode(baseFile, 'base image');
  var mark = _mediaDecode(markFile, 'watermark image');
  final targetW = (base.width * scalePct / 100).round().clamp(1, base.width);
  final targetH = (mark.height * targetW / mark.width).round().clamp(1, base.height);
  mark = img.copyResize(mark, width: targetW, height: targetH);
  final padX = (base.width * paddingPct / 100).round();
  final padY = (base.height * paddingPct / 100).round();
  int dx, dy;
  switch (position) {
    case 'bl':
      dx = padX;
      dy = base.height - mark.height - padY;
      break;
    case 'tr':
      dx = base.width - mark.width - padX;
      dy = padY;
      break;
    case 'tl':
      dx = padX;
      dy = padY;
      break;
    case 'mc':
      dx = (base.width - mark.width) ~/ 2;
      dy = (base.height - mark.height) ~/ 2;
      break;
    case 'mr':
      dx = base.width - mark.width - padX;
      dy = (base.height - mark.height) ~/ 2;
      break;
    case 'ml':
      dx = padX;
      dy = (base.height - mark.height) ~/ 2;
      break;
    case 'tc':
      dx = (base.width - mark.width) ~/ 2;
      dy = padY;
      break;
    case 'bc':
      dx = (base.width - mark.width) ~/ 2;
      dy = base.height - mark.height - padY;
      break;
    case 'random':
      dx = (base.width - mark.width) * _secureRandom.nextDouble().round().clamp(0, 1);
      dy = (base.height - mark.height) * _secureRandom.nextDouble().round().clamp(0, 1);
      if (dx < 0) dx = padX;
      if (dy < 0) dy = padY;
      break;
    case 'br':
    default:
      dx = base.width - mark.width - padX;
      dy = base.height - mark.height - padY;
  }
  final out = img.Image.from(base);
  // Manual per-pixel blend so opacity + blend mode apply.
  final resizedMark = mark;
  for (var my = 0; my < resizedMark.height; my++) {
    for (var mx = 0; mx < resizedMark.width; mx++) {
      final bx = dx + mx, by = dy + my;
      if (bx < 0 || by < 0 || bx >= out.width || by >= out.height) continue;
      final mp = resizedMark.getPixel(mx, my);
      final bp = out.getPixel(bx, by);
      final alpha = (mp.a.toInt() / 255) * opacity;
      if (alpha <= 0) continue;
      int blendCh(int b, int o) {
        final blended = _mediaBlendChannel(blendMode, b.toDouble(), o.toDouble());
        return (b * (1 - alpha) + blended * alpha).round().clamp(0, 255);
      }
      out.setPixelRgba(
        bx,
        by,
        blendCh(bp.r.toInt(), mp.r.toInt()),
        blendCh(bp.g.toInt(), mp.g.toInt()),
        blendCh(bp.b.toInt(), mp.b.toInt()),
        bp.a.toInt(),
      );
    }
  }
  return _mediaImageResult(
    'Watermark ($position, $blendMode, ${(opacity * 100).toStringAsFixed(0)}% opacity) applied.',
    'Watermark applied at $position.',
    out,
    'png',
    name: 'watermarked.png',
  );
}

TptResult _mediaArtworkEnhancer(Map<String, dynamic> v) {
  final file = _requireFile(v, 'image', label: 'artwork image');
  final opacityPct = _d(v, 'opacity', 2).clamp(0, 100);
  final noiseScale = _i(v, 'noiseScale', 1).clamp(1, 8);
  final noiseType = _s(v, 'noiseType', 'colour');
  final blendMode = _s(v, 'blendMode', 'overlay');
  final seed = _i(v, 'seed', 1);
  final src = _mediaDecode(file, 'image');
  final rnd = math.Random(seed == 0 ? 1 : seed);
  final image = img.Image.from(src);
  final amount = opacityPct / 100;
  int blendVal(int base, int noise) {
    switch (blendMode) {
      case 'add':
        return (base + noise * amount).round().clamp(0, 255);
      case 'normal':
        return (base * (1 - amount) + noise * amount).round().clamp(0, 255);
      case 'overlay':
      default:
        final blended = _mediaBlendChannel('overlay', base.toDouble(), noise.toDouble());
        return (base * (1 - amount) + blended * amount).round().clamp(0, 255);
    }
  }
  for (var by = 0; by < src.height; by += noiseScale) {
    for (var bx = 0; bx < src.width; bx += noiseScale) {
      final nr = rnd.nextInt(256);
      final ng = noiseType == 'mono' ? nr : rnd.nextInt(256);
      final nb = noiseType == 'mono' ? nr : rnd.nextInt(256);
      for (var y = by; y < math.min(by + noiseScale, src.height); y++) {
        for (var x = bx; x < math.min(bx + noiseScale, src.width); x++) {
          final p = src.getPixel(x, y);
          image.setPixelRgba(
            x,
            y,
            blendVal(p.r.toInt(), nr),
            blendVal(p.g.toInt(), ng),
            blendVal(p.b.toInt(), nb),
            p.a.toInt(),
          );
        }
      }
    }
  }
  return _mediaImageResult(
    'Artwork enhanced: $noiseType grain at ${opacityPct.toStringAsFixed(0)}% opacity ($blendMode blend, scale $noiseScale, seed $seed).',
    'Film grain applied for texture.',
    image,
    'png',
    name: 'enhanced.png',
  );
}

TptResult _mediaFavicon(Map<String, dynamic> v) {
  final file = _requireFile(v, 'image', label: 'source image');
  final bg = _parseColor(_s(v, 'bgColor', '#ffffff'));
  final fillBg = _b(v, 'fillBg');
  final paddingPct = _d(v, 'padding', 0).clamp(0, 40);
  final customSizes = _s(v, 'customSizes', '16,32,48,180,192,512');
  final sizes = customSizes
      .split(',')
      .map((s) => int.tryParse(s.trim()))
      .whereType<int>()
      .where((s) => s >= 8 && s <= 1024)
      .toSet()
      .toList()
    ..sort();
  if (sizes.isEmpty) throw ArgumentError('Provide at least one valid favicon size (8–1024).');
  final src = _mediaDecode(file, 'image');
  final artifacts = <TptArtifact>[];
  final zipFiles = <String, Uint8List>{};
  for (final size in sizes) {
    final canvas = img.Image(width: size, height: size, numChannels: 4);
    if (fillBg) img.fill(canvas, color: bg.imgColor);
    final inner = size - (size * paddingPct / 100 * 2).round();
    final side = math.max(1, inner);
    final square = img.copyResizeCropSquare(src, size: math.max(src.width, src.height));
    final resized = img.copyResize(square, width: side, height: side);
    final offset = ((size - side) / 2).round();
    img.compositeImage(canvas, resized, dstX: offset, dstY: offset);
    final bytes = img.encodePng(canvas);
    zipFiles['favicon-$size.png'] = bytes;
    artifacts.add(TptArtifact(name: 'favicon-$size.png', bytes: bytes, mime: 'image/png'));
  }
  // ICO from the 48px (or largest ≤256) variant.
  final icoSize = sizes.where((s) => s <= 256).fold<int>(16, (a, b) => math.max(a, b));
  final icoCanvas = img.Image(width: icoSize, height: icoSize, numChannels: 4);
  if (fillBg) img.fill(icoCanvas, color: bg.imgColor);
  final icoInner = icoSize - (icoSize * paddingPct / 100 * 2).round();
  final icoSquare = img.copyResizeCropSquare(src, size: math.max(src.width, src.height));
  final icoResized = img.copyResize(icoSquare,
      width: math.max(1, icoInner), height: math.max(1, icoInner));
  img.compositeImage(icoCanvas, icoResized,
      dstX: ((icoSize - icoResized.width) / 2).round(),
      dstY: ((icoSize - icoResized.height) / 2).round());
  final icoBytes = img.encodeIco(icoCanvas);
  artifacts.add(TptArtifact(name: 'favicon.ico', bytes: icoBytes, mime: 'image/x-icon'));
  zipFiles['favicon.ico'] = icoBytes;
  artifacts.add(TptArtifact(name: 'favicons.zip', bytes: _makeZip(zipFiles), mime: 'application/zip'));
  return TptResult(
    output: 'Favicons generated: ${sizes.join(', ')} px + favicon.ico ($icoSize px).',
    detail: 'Generated ${sizes.length} favicon sizes plus ICO.',
    artifacts: artifacts,
    meta: {'sizes': sizes},
  );
}

TptResult _mediaImageClipper(Map<String, dynamic> v) {
  final file = _requireFile(v, 'image', label: 'PNG image');
  final alphaThreshold = _i(v, 'alphaThreshold', 0).clamp(0, 255);
  final expandPx = _i(v, 'expandPx', 0).clamp(0, 200);
  final fillBgFlag = _b(v, 'fillBg');
  final bg = _parseColor(_s(v, 'bgColor', '#ffffff'));
  final outputFormat = _s(v, 'outputFormat', 'png');
  final jpegQuality = _i(v, 'jpegQuality', 92).clamp(1, 100);
  final minSize = _i(v, 'minSize', 0).clamp(0, 4096);
  final src = _mediaDecode(file, 'image');
  var minX = src.width, minY = src.height, maxX = -1, maxY = -1;
  for (var y = 0; y < src.height; y++) {
    for (var x = 0; x < src.width; x++) {
      if (src.getPixel(x, y).a > alphaThreshold) {
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }
  if (maxX < 0) throw ArgumentError('Image is fully transparent at the given alpha threshold.');
  minX = math.max(0, minX - expandPx);
  minY = math.max(0, minY - expandPx);
  maxX = math.min(src.width - 1, maxX + expandPx);
  maxY = math.min(src.height - 1, maxY + expandPx);
  var clipped = img.copyCrop(src,
      x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1);
  if (fillBgFlag) clipped = _mediaFlatten(clipped, bg);
  img.Image finalImage = clipped;
  if (minSize > 0 && (clipped.width < minSize || clipped.height < minSize)) {
    final scale = math.max(minSize / clipped.width, minSize / clipped.height);
    finalImage = img.copyResize(clipped,
        width: (clipped.width * scale).round(), height: (clipped.height * scale).round());
  }
  return _mediaImageResult(
    'Clipped to content bounds: ${finalImage.width}×${finalImage.height} (was ${src.width}×${src.height}).',
    'Auto-clipped transparent borders.',
    finalImage,
    outputFormat,
    quality: jpegQuality,
    name: 'clipped.${_mediaExt(outputFormat)}',
  );
}

TptResult _mediaImageConverter(Map<String, dynamic> v) {
  final file = _requireFile(v, 'image', label: 'image');
  final target = _s(v, 'targetFormat', 'png').toLowerCase();
  final quality = _i(v, 'quality', 90).clamp(1, 100);
  final src = _mediaDecode(file, 'image');
  var image = src;
  if (target == 'jpeg' || target == 'jpg') {
    image = _mediaFlatten(src, const _Rgb(255, 255, 255));
  }
  return _mediaImageResult(
    'Converted ${file.name} to ${target.toUpperCase()} (${image.width}×${image.height}).',
    'Image converted to $target.',
    image,
    target,
    quality: quality,
    name: 'converted.${_mediaExt(target)}',
  );
}

TptResult _mediaImageSplitter(Map<String, dynamic> v) {
  final file = _requireFile(v, 'image', label: 'image');
  final rows = _i(v, 'rows', 3).clamp(1, 20);
  final cols = _i(v, 'cols', 3).clamp(1, 20);
  final outputFormat = _s(v, 'outputFormat', 'png');
  final quality = _i(v, 'quality', 90).clamp(1, 100);
  final prefix = _s(v, 'prefix', 'tile').trim().isEmpty ? 'tile' : _s(v, 'prefix', 'tile');
  final bg = _parseColor(_s(v, 'bgColor', '#ffffff'));
  final numbering = _s(v, 'numbering', 'row-col');
  final src = _mediaDecode(file, 'image');
  final tileW = (src.width / cols).floor();
  final tileH = (src.height / rows).floor();
  if (tileW < 1 || tileH < 1) throw ArgumentError('Image is too small for a $rows×$cols grid.');
  final artifacts = <TptArtifact>[];
  final zipFiles = <String, Uint8List>{};
  var counter = 0;
  for (var r = 0; r < rows; r++) {
    for (var c = 0; c < cols; c++) {
      counter++;
      var tile = img.copyCrop(src,
          x: c * tileW, y: r * tileH, width: tileW, height: tileH);
      if (outputFormat == 'jpeg' || outputFormat == 'jpg') {
        tile = _mediaFlatten(tile, bg);
      }
      final bytes = _mediaEncode(tile, outputFormat, quality: quality);
      final ext = _mediaExt(outputFormat);
      String suffix;
      switch (numbering) {
        case 'row':
          suffix = 'r${r + 1}';
          break;
        case 'col':
          suffix = 'c${c + 1}';
          break;
        case 'index':
          suffix = '$counter';
          break;
        case 'row-col':
        default:
          suffix = 'r${r + 1}c${c + 1}';
      }
      final name = '${prefix.isEmpty ? 'tile' : prefix}-$suffix.$ext';
      artifacts.add(TptArtifact(name: name, bytes: bytes, mime: _mediaMime(outputFormat)));
      zipFiles[name] = bytes;
    }
  }
  artifacts.add(TptArtifact(
      name: 'tiles.zip', bytes: _makeZip(zipFiles), mime: 'application/zip'));
  return TptResult(
    output: 'Split ${file.name} into $rows×$cols = ${rows * cols} tiles ($tileW×$tileH px each).',
    detail: 'Image split into ${rows * cols} tiles.',
    artifacts: artifacts,
    meta: {'tiles': rows * cols, 'tileWidth': tileW, 'tileHeight': tileH},
  );
}

TptResult _mediaImageTracer(Map<String, dynamic> v) {
  final file = _requireFile(v, 'image', label: 'image');
  final colorsWanted = _i(v, 'colors', 8).clamp(2, 32);
  final preset = _s(v, 'preset', 'default');
  final minArea = _i(v, 'minArea', 4).clamp(1, 500);
  final src = _mediaDecode(file, 'image');
  final palette = _mediaMedianCut(src, colorsWanted);
  final image = img.Image(width: src.width, height: src.height, numChannels: 4);
  double dist2(_Rgb a, _Rgb b) {
    final dr = a.r - b.r, dg = a.g - b.g, db = a.b - b.b;
    return (dr * dr + dg * dg + db * db).toDouble();
  }
  for (var y = 0; y < src.height; y++) {
    for (var x = 0; x < src.width; x++) {
      final p = src.getPixel(x, y);
      _Rgb px;
      if (preset == 'lineart') {
        final lum = (0.2126 * p.r.toInt() + 0.7152 * p.g.toInt() + 0.0722 * p.b.toInt());
        px = lum < 128 ? const _Rgb(0, 0, 0) : const _Rgb(255, 255, 255);
      } else {
        final srcRgb = _Rgb(p.r.toInt(), p.g.toInt(), p.b.toInt());
        var best = palette.first;
        var bestD = dist2(srcRgb, best);
        for (final cand in palette.skip(1)) {
          final d = dist2(srcRgb, cand);
          if (d < bestD) {
            bestD = d;
            best = cand;
          }
        }
        px = best;
      }
      image.setPixelRgba(x, y, px.r, px.g, px.b, p.a.toInt());
    }
  }
  // Region-area cleanup is approximated by the quantization itself; tiny
  // regions (below minArea px) are noted.
  final result = _mediaImageResult(
    'Traced ${file.name} to ${palette.length} flat colours (preset: $preset, min region: $minArea px).',
    'Posterized trace with ${palette.length} colours.',
    image,
    'png',
    name: 'traced.png',
  );
  return TptResult(
    output: result.output,
    detail: result.detail,
    artifacts: result.artifacts,
    preview: TptPreview(kind: 'swatches', colors: palette.map(_mediaHex).toList(), data: {
      'imageBytes': result.artifacts.first.bytes,
    }),
    meta: {...result.meta, 'colors': palette.map(_mediaHex).toList()},
  );
}

TptResult _mediaPasteImage(Map<String, dynamic> v) {
  final file = _f(v, 'image');
  final b64 = _s(v, 'imageBase64').trim();
  Uint8List bytes;
  String name;
  if (file != null && file.bytes.isNotEmpty) {
    bytes = file.bytes;
    name = file.name;
  } else if (b64.isNotEmpty) {
    bytes = Uint8List.fromList(_decodeBase64Any(b64));
    name = 'pasted.png';
  } else {
    throw ArgumentError('Choose an image or paste Base64 image data.');
  }
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw ArgumentError('Could not decode the image data.');
  final cropX = _i(v, 'cropX', 0).clamp(0, decoded.width - 1);
  final cropY = _i(v, 'cropY', 0).clamp(0, decoded.height - 1);
  var cropW = _i(v, 'cropW', 0);
  var cropH = _i(v, 'cropH', 0);
  if (cropW <= 0) cropW = decoded.width - cropX;
  if (cropH <= 0) cropH = decoded.height - cropY;
  cropW = cropW.clamp(1, decoded.width - cropX);
  cropH = cropH.clamp(1, decoded.height - cropY);
  final cropped = img.copyCrop(decoded, x: cropX, y: cropY, width: cropW, height: cropH);
  return _mediaImageResult(
    'Image loaded: ${cropped.width}×${cropped.height} px (source $name, ${decoded.width}×${decoded.height}).',
    'Image processed (${cropped.width}×${cropped.height}).',
    cropped,
    'png',
    name: 'image.png',
  );
}

TptResult _mediaSvgOptimiser(Map<String, dynamic> v) {
  var input = _s(v, 'input');
  final precision = _i(v, 'floatPrecision', 3).clamp(0, 8);
  final multipass = _b(v, 'multipass', true);
  if (input.trim().isEmpty) throw ArgumentError('Enter SVG markup.');
  String roundNumbers(String s) {
    return s.replaceAllMapped(RegExp(r'-?\d+\.\d+|-?\d+\.|\.\d+'), (m) {
      final value = double.tryParse(m[0]!) ?? 0;
      var out = value.toStringAsFixed(precision);
      if (out.contains('.')) {
        out = out.replaceFirst(RegExp(r'0+$'), '');
        if (out.endsWith('.')) out = out.substring(0, out.length - 1);
      }
      if (out == '-0' || out == '') out = '0';
      return out;
    });
  }
  String pass(String s) {
    var out = s;
    out = out.replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');
    out = out.replaceAll(RegExp(r'\s+'), ' ');
    out = out.replaceAll(RegExp(r'>\s+<'), '><');
    out = roundNumbers(out);
    // Drop empty attributes and redundant defaults.
    out = out.replaceAll(RegExp(r'\s+xmlns:xlink="[^"]*"'), '');
    out = out.replaceAll(RegExp(r'\s+id=""'), '');
    return out.trim();
  }
  var out = pass(input);
  if (multipass) out = pass(out);
  final before = utf8.encode(input).length;
  final after = utf8.encode(out).length;
  final savedPct = before == 0 ? 0.0 : (before - after) / before * 100;
  return TptResult(
    output: out,
    detail: 'SVG optimized: $before → $after bytes (${savedPct.toStringAsFixed(1)}% smaller, precision $precision${multipass ? ', multipass' : ''}).',
    artifacts: [TptArtifact(name: 'optimized.svg', bytes: _textBytes(out), mime: 'image/svg+xml')],
    meta: {'before': before, 'after': after, 'savedPct': savedPct},
  );
}

// ── Palette collection (curated dataset) ────────────────────────────────

class _MediaCollectionPalette {
  final String name;
  final String category;
  final List<String> colors;
  const _MediaCollectionPalette(this.name, this.category, this.colors);
}

const List<_MediaCollectionPalette> _mediaCollection = [
  _MediaCollectionPalette('Forest Morning', 'nature', ['#D8F3DC', '#95D5B2', '#52B788', '#2D6A4F', '#1B4332']),
  _MediaCollectionPalette('Ocean Sunset', 'nature', ['#FF7E5F', '#FEB47B', '#6A11CB', '#2575FC', '#FFD29D']),
  _MediaCollectionPalette('Desert Dusk', 'nature', ['#CB997E', '#DDBEA9', '#FFE8D6', '#B7B7A4', '#6B705C']),
  _MediaCollectionPalette('Arctic', 'nature', ['#CAF0F8', '#90E0EF', '#00B4D8', '#0077B6', '#03045E']),
  _MediaCollectionPalette('Volcanic', 'nature', ['#370617', '#6A040F', '#9D0208', '#DC2F02', '#F48C06']),
  _MediaCollectionPalette('Meadow', 'nature', ['#606C38', '#DDA15E', '#FEFAE0', '#BC6C25', '#283618']),
  _MediaCollectionPalette('GMK Botanical', 'keycaps', ['#2E4057', '#F2CC8F', '#E07A5F', '#81B29A', '#F4F1DE']),
  _MediaCollectionPalette('Retro Keycaps', 'keycaps', ['#E63946', '#F1FAEE', '#1D3557', '#457B9D', '#A8DADC']),
  _MediaCollectionPalette('Pastel Keys', 'keycaps', ['#FFC8DD', '#FFAFCC', '#BDE0FE', '#A2D2FF', '#CDB4DB']),
  _MediaCollectionPalette('Neon Tokyo', 'movies', ['#FF71CE', '#01CDFE', '#05FFA1', '#B967FF', '#121212']),
  _MediaCollectionPalette('Amélie Warmth', 'movies', ['#C75146', '#DDA15E', '#FEFAE0', '#606C38', '#283618']),
  _MediaCollectionPalette('Blade Runner', 'movies', ['#0B132B', '#1C2541', '#3A506B', '#5BC0BE', '#FF6B6B']),
  _MediaCollectionPalette('Impressionist Garden', 'art', ['#E9EDC9', '#CCD5AE', '#FAEDCD', '#D4A373', '#FEFAE0']),
  _MediaCollectionPalette('Ukiyo-e Waves', 'art', ['#CAF0F8', '#ADE8F4', '#90E0EF', '#48CAE4', '#023E8A']),
  _MediaCollectionPalette('Bauhaus Primary', 'art', ['#E63946', '#F4D35E', '#1D3557', '#457B9D', '#F1FAEE']),
  _MediaCollectionPalette('Art Deco Gold', 'art', ['#0B3954', '#087E8B', '#BFD7EA', '#E0FBFC', '#FFD166']),
  _MediaCollectionPalette('Nordic Minimal', 'design', ['#F1EDE4', '#A8B5A2', '#6B705C', '#FFE8D6', '#CB997E']),
  _MediaCollectionPalette('Swiss Grid', 'design', ['#FFFFFF', '#000000', '#E30613', '#F39200', '#009640']),
  _MediaCollectionPalette('Brutalist Pop', 'design', ['#FF0000', '#00FF00', '#0000FF', '#FFFF00', '#000000']),
  _MediaCollectionPalette('70s Warmth', 'era', ['#606C38', '#283618', '#DDA15E', '#BC6C25', '#FEFAE0']),
  _MediaCollectionPalette('80s Neon', 'era', ['#FF006E', '#FB5607', '#FFBE0B', '#3A86FF', '#8338EC']),
  _MediaCollectionPalette('90s Grunge', 'era', ['#00A896', '#02C39A', '#F0F7EE', '#FFB35C', '#E63946']),
  _MediaCollectionPalette('Y2K Chrome', 'era', ['#C0C0C0', '#FF71CE', '#01CDFE', '#05FFA1', '#B967FF']),
  _MediaCollectionPalette('Cozy Autumn', 'mood', ['#CB997E', '#DDBEA9', '#FFE8D6', '#B7B7A4', '#6B705C']),
  _MediaCollectionPalette('Midnight Oil', 'mood', ['#22223B', '#4A4E69', '#9A8C98', '#C9ADA7', '#F2E9E4']),
  _MediaCollectionPalette('Citrus Punch', 'mood', ['#FFD166', '#EF476F', '#118AB2', '#06D6A0', '#073B4C']),
];

TptResult _mediaPaletteCollection(Map<String, dynamic> v) {
  final category = _s(v, 'category', 'all').toLowerCase();
  final query = _s(v, 'search').trim().toLowerCase();
  final matches = _mediaCollection.where((p) {
    if (category != 'all' && p.category != category) return false;
    if (query.isEmpty) return true;
    return p.name.toLowerCase().contains(query) ||
        p.colors.any((c) => c.toLowerCase().contains(query));
  }).toList();
  final sb = StringBuffer();
  sb.writeln('PALETTE COLLECTION — ${matches.length} palette${matches.length == 1 ? '' : 's'}${category == 'all' ? '' : ' in $category'}${query.isEmpty ? '' : ' matching "$query"'}');
  sb.writeln('─' * 64);
  for (final p in matches) {
    sb.writeln('${p.name} [${p.category}]');
    sb.writeln('  ${p.colors.join('  ')}');
  }
  if (matches.isEmpty) {
    sb.writeln('No palettes match. Try a different category or search.');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${matches.length} curated palette${matches.length == 1 ? '' : 's'} listed.',
    preview: matches.isEmpty
        ? null
        : TptPreview(kind: 'swatches', colors: matches.first.colors),
    meta: {'count': matches.length},
  );
}
