part of '../../text_processing_toolkit_service.dart';

/// Social Media Cropper — tool implementation (social-cropper).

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

/// Declarative fields for this tool.
List<TptField> _tptFieldsSocialCropper() => [
        _file('image', 'Image', imageOnly: true),
        _choice('platform', 'Platform / ratio',
            'instagram-post|instagram-portrait|instagram-story|twitter|bluesky|threads|linkedin|youtube',
            def: 'instagram-post'),
        _num('offsetX', 'Horizontal offset (-100..100)', def: 0, min: -100, max: 100),
        _num('offsetY', 'Vertical offset (-100..100)', def: 0, min: -100, max: 100),
      ];
