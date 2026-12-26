part of '../../text_processing_toolkit_service.dart';

/// Base64 File — tool implementation (base64-file).

const Map<String, String> _tptMimeExt = {
  'image/png': 'png',
  'image/jpeg': 'jpg',
  'image/jpg': 'jpg',
  'image/gif': 'gif',
  'image/webp': 'webp',
  'image/bmp': 'bmp',
  'image/svg+xml': 'svg',
  'application/pdf': 'pdf',
  'application/zip': 'zip',
  'application/json': 'json',
  'application/xml': 'xml',
  'text/plain': 'txt',
  'text/html': 'html',
  'text/css': 'css',
  'text/csv': 'csv',
  'text/javascript': 'js',
  'audio/mpeg': 'mp3',
  'audio/wav': 'wav',
  'video/mp4': 'mp4',
};

const Map<String, String> _tptExtMime = {
  'png': 'image/png',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'gif': 'image/gif',
  'webp': 'image/webp',
  'bmp': 'image/bmp',
  'svg': 'image/svg+xml',
  'pdf': 'application/pdf',
  'zip': 'application/zip',
  'json': 'application/json',
  'xml': 'application/xml',
  'txt': 'text/plain',
  'html': 'text/html',
  'htm': 'text/html',
  'css': 'text/css',
  'csv': 'text/csv',
  'js': 'text/javascript',
  'mp3': 'audio/mpeg',
  'wav': 'audio/wav',
  'mp4': 'video/mp4',
  'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'ico': 'image/x-icon',
};

String _tptMimeFromName(String name) {
  final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  return _tptExtMime[ext] ?? 'application/octet-stream';
}

String _tptDetectMimeFromBase64(String input) {
  final m = RegExp(r'^data:([^;,]+)[^,]*;base64,', caseSensitive: false)
      .firstMatch(input.trim());
  if (m != null) return m[1]!.toLowerCase();
  final raw = input.trim();
  if (raw.startsWith('iVBORw0KGgo')) return 'image/png';
  if (raw.startsWith('/9j/')) return 'image/jpeg';
  if (raw.startsWith('R0lGOD')) return 'image/gif';
  if (raw.startsWith('UklGR')) return 'image/webp';
  if (raw.startsWith('JVBERi0')) return 'application/pdf';
  if (raw.startsWith('UEsDB')) return 'application/zip';
  if (raw.startsWith('PHN2Zy') || raw.startsWith('PD94bWwg')) return 'image/svg+xml';
  return 'application/octet-stream';
}

String _tptExtForMime(String mime) {
  if (_tptMimeExt.containsKey(mime)) return _tptMimeExt[mime]!;
  final t = mime.split('/').last;
  return t.isEmpty ? 'bin' : t;
}

String _tptMimeFromMagic(List<int> bytes) {
  bool startsWith(List<int> sig) {
    if (bytes.length < sig.length) return false;
    for (var i = 0; i < sig.length; i++) {
      if (bytes[i] != sig[i]) return false;
    }
    return true;
  }

  if (startsWith(const [0x89, 0x50, 0x4E, 0x47])) return 'image/png';
  if (startsWith(const [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
  if (startsWith(const [0x47, 0x49, 0x46, 0x38])) return 'image/gif';
  if (startsWith(const [0x25, 0x50, 0x44, 0x46])) return 'application/pdf';
  if (startsWith(const [0x50, 0x4B, 0x03, 0x04])) return 'application/zip';
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return 'image/webp';
  }
  return 'application/octet-stream';
}

TptResult _tptBase64FileTool(Map<String, dynamic> v) {
  final mode = _s(v, 'mode', 'file-to-base64');
  if (mode == 'file-to-base64') {
    final f = _f(v, 'file');
    if (f == null || f.bytes.isEmpty) {
      throw ArgumentError('Please choose a file to encode.');
    }
    final mime = _tptMimeFromName(f.name) == 'application/octet-stream'
        ? _tptMimeFromMagic(f.bytes)
        : _tptMimeFromName(f.name);
    final b64 = base64Encode(f.bytes);
    final dataUrl = 'data:$mime;base64,$b64';
    return TptResult(
      output: dataUrl,
      detail:
          'Encoded ${f.name} (${f.bytes.length} bytes) to Base64 ($mime).',
      preview: mime.startsWith('image/')
          ? TptPreview(kind: 'image', imageBytes: f.bytes)
          : null,
      meta: {'mime': mime, 'base64': b64, 'dataUrl': dataUrl},
    );
  }

  var input = _s(v, 'base64Input').trim();
  if (input.isEmpty) {
    final f = _f(v, 'file');
    if (f != null && f.bytes.isNotEmpty) {
      input = utf8.decode(f.bytes, allowMalformed: true).trim();
    }
  }
  if (input.isEmpty) {
    throw ArgumentError('Paste Base64 data to decode.');
  }
  late Uint8List bytes;
  try {
    bytes = Uint8List.fromList(_decodeBase64Any(input));
  } catch (_) {
    throw ArgumentError('Invalid Base64 string.');
  }
  final declaredMime = _tptDetectMimeFromBase64(input);
  final magicMime = _tptMimeFromMagic(bytes);
  final mime = declaredMime != 'application/octet-stream'
      ? declaredMime
      : magicMime;
  final baseName = _s(v, 'fileName', 'file').trim();
  final name = _withExtension(
    baseName.isEmpty ? 'file' : baseName,
    _tptExtForMime(mime),
  );
  return TptResult(
    output:
        'Decoded ${bytes.length} bytes → $name\nMIME type: $mime\n\nPreview (base64):\n${base64Encode(bytes).substring(0, math.min(96, base64Encode(bytes).length))}…',
    detail: 'Decoded Base64 to $name (${bytes.length} bytes, $mime).',
    artifacts: [TptArtifact(name: name, bytes: bytes, mime: mime)],
    preview: mime.startsWith('image/')
        ? TptPreview(kind: 'image', imageBytes: bytes)
        : null,
    meta: {'fileName': name, 'mime': mime, 'size': bytes.length},
  );
}

// ── JSON ↔ XML ───────────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsBase64File() => [
        _choice('mode', 'Mode', 'file-to-base64|base64-to-file'),
        _file('file', 'File'),
        _txt('fileName', 'File name', def: 'file'),
        _mult('base64Input', 'Base64 text',
            hint: 'Paste Base64 to decode it to a downloadable file', rows: 4),
      ];
