part of '../../text_processing_toolkit_service.dart';

/// Image Converter — tool implementation (image-converter).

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

/// Declarative fields for this tool.
List<TptField> _tptFieldsImageConverter() => [
        _file('image', 'Image', imageOnly: true),
        _choice('targetFormat', 'Convert to',
            'webp|png|jpeg|gif|bmp|tiff|ico|tga', def: 'png'),
        _num('quality', 'Quality (JPEG/WebP)', def: 90, min: 1, max: 100),
      ];
