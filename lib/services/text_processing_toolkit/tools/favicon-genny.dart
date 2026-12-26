part of '../../text_processing_toolkit_service.dart';

/// Favicon Generator — tool implementation (favicon-genny).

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

/// Declarative fields for this tool.
List<TptField> _tptFieldsFaviconGenny() => [
        _file('image', 'Source image', imageOnly: true),
        _col('bgColor', 'Background', def: '#ffffff'),
        _bool('fillBg', 'Fill background'),
        _num('padding', 'Padding (%)', def: 0, min: 0, max: 40),
        _txt('customSizes', 'Custom sizes (comma separated)', def: '16,32,48,180,192,512'),
      ];
