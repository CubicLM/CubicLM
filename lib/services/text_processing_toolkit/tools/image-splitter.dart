part of '../../text_processing_toolkit_service.dart';

/// Image Splitter — tool implementation (image-splitter).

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

/// Declarative fields for this tool.
List<TptField> _tptFieldsImageSplitter() => [
        _file('image', 'Image', imageOnly: true),
        _num('rows', 'Rows', def: 3, min: 1, max: 20),
        _num('cols', 'Columns', def: 3, min: 1, max: 20),
        _choice('outputFormat', 'Output format', 'png|jpeg|webp', def: 'png'),
        _num('quality', 'Quality', def: 90, min: 1, max: 100),
        _txt('prefix', 'Filename prefix', def: 'tile'),
        _col('bgColor', 'Background color', def: '#ffffff'),
        _choice('numbering', 'Numbering', 'row-col|row|col|index', def: 'row-col'),
      ];
