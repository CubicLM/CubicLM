part of '../../text_processing_toolkit_service.dart';

/// Paste Image — tool implementation (paste-image).

TptResult _mediaPasteImage(Map<String, dynamic> v) {
  final file = _f(v, 'image');
  final b64 = _s(v, 'imageBase64').trim();
  Uint8List bytes;
  String name;
  if (file != null && file.bytes.isNotEmpty) {
    bytes = file.bytes;
    name = file.name;
  } else if (b64.isNotEmpty) {
    try {
      bytes = Uint8List.fromList(_decodeBase64Any(b64));
    } catch (_) {
      throw ArgumentError('Invalid Base64 image data.');
    }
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

/// Declarative fields for this tool.
List<TptField> _tptFieldsPasteImage() => [
        _file('image', 'Image', imageOnly: true),
        _mult('imageBase64', '…or paste base64 / data URL',
            hint: 'data:image/png;base64,...', rows: 3),
        _num('cropX', 'Crop X', def: 0, min: 0),
        _num('cropY', 'Crop Y', def: 0, min: 0),
        _num('cropW', 'Crop width (0 = full)', def: 0, min: 0),
        _num('cropH', 'Crop height (0 = full)', def: 0, min: 0),
      ];
