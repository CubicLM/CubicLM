part of '../../text_processing_toolkit_service.dart';

/// Camera Recorder — tool implementation (camera-recorder).

TptResult _specialCamera(Map<String, dynamic> v) {
  final file = _f(v, 'image');
  if (file != null && file.bytes.isNotEmpty) {
    final image = img.decodeImage(file.bytes);
    if (image != null) {
      return TptResult(
        output: 'Captured image: ${image.width}×${image.height} px (${file.bytes.length} bytes).',
        detail: 'Camera capture received.',
        artifacts: [
          TptArtifact(name: 'capture.png', bytes: file.bytes, mime: 'image/png'),
        ],
        preview: TptPreview(kind: 'image', imageBytes: file.bytes),
      );
    }
  }
  return const TptResult(
    output:
        'Camera recorder — use the dedicated camera screen to capture a photo. Captures can be saved or shared from there.',
    detail: 'Interactive camera screen.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsCameraRecorder() => [];
