part of '../../text_processing_toolkit_service.dart';

/// Web helpers: meta/OG generators, keycode info, UA parser, HTTP status
/// codes, JSON diff, MIME lookup, SafeLink decoding and device info.

TptResult? _runTptWebTool(String slug, Map<String, dynamic> v) {
  switch (slug) {
    case 'device-info':
      return _tptDeviceInfo();
    case 'open-graph-gen':
      return _tptOpenGraphGen(v);
    case 'meta-tag-genny':
      return _tptMetaTagGenny(v);
    case 'keycode-info':
      return _tptKeycodeInfo(v);
    case 'user-agent-parser':
      return _tptUserAgentParser(v);
    case 'http-status-codes':
      return _tptHttpStatusCodes(v);
    case 'json-diff-viewer':
      return _tptJsonDiffViewer(v);
    case 'mime-types':
      return _tptMimeTypes(v);
    case 'safelink-decoder':
      return _tptSafelinkDecoder(v);
  }
  return null;
}

// ── Device info ──────────────────────────────────────────────────────────
