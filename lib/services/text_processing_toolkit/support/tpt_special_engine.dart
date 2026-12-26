part of '../../text_processing_toolkit_service.dart';

/// Special-presentation tools. These have dedicated interactive screens;
/// this runner backs them (search, stats, fallbacks) so `run()` works for
/// every slug in the catalog.

Future<TptResult?> _runTptSpecialTool(
  String slug,
  Map<String, dynamic> v,
  TptRuntimeData data,
) async {
  switch (slug) {
    case 'chronometer':
      return _specialChronometer(v);
    case 'camera-recorder':
      return _specialCamera(v);
    case 'text-editor':
      return _tptTextEditorTool(v);
    case 'text-scratchpad':
      return _tptTextScratchpadTool(v);
    case 'html-wysiwyg-editor':
      return _specialHtmlEditor(v);
    case 'pixel-picker':
      return _specialPixelPicker(v);
    case 'emoji-picker':
      return _specialEmojiPicker(v);
    case 'sci-calc':
      return _mathSciCalc(v);
  }
  return null;
}
