part of '../../text_processing_toolkit_service.dart';

/// MIME Types — tool implementation (mime-types).

class _TptMimeEntry {
  final String ext;
  final String mime;
  final String description;
  const _TptMimeEntry(this.ext, this.mime, this.description);
}

const List<_TptMimeEntry> _tptMimeTable = [
  _TptMimeEntry('txt', 'text/plain', 'Plain text'),
  _TptMimeEntry('html', 'text/html', 'HTML document'),
  _TptMimeEntry('htm', 'text/html', 'HTML document'),
  _TptMimeEntry('css', 'text/css', 'Cascading Style Sheets'),
  _TptMimeEntry('csv', 'text/csv', 'Comma-separated values'),
  _TptMimeEntry('md', 'text/markdown', 'Markdown document'),
  _TptMimeEntry('js', 'text/javascript', 'JavaScript'),
  _TptMimeEntry('mjs', 'text/javascript', 'JavaScript module'),
  _TptMimeEntry('json', 'application/json', 'JSON data'),
  _TptMimeEntry('xml', 'application/xml', 'XML document'),
  _TptMimeEntry('xhtml', 'application/xhtml+xml', 'XHTML document'),
  _TptMimeEntry('pdf', 'application/pdf', 'PDF document'),
  _TptMimeEntry('zip', 'application/zip', 'ZIP archive'),
  _TptMimeEntry('gz', 'application/gzip', 'Gzip archive'),
  _TptMimeEntry('tar', 'application/x-tar', 'TAR archive'),
  _TptMimeEntry('rar', 'application/vnd.rar', 'RAR archive'),
  _TptMimeEntry('7z', 'application/x-7z-compressed', '7-Zip archive'),
  _TptMimeEntry('doc', 'application/msword', 'Microsoft Word document'),
  _TptMimeEntry('docx', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', 'Microsoft Word OOXML document'),
  _TptMimeEntry('xls', 'application/vnd.ms-excel', 'Microsoft Excel spreadsheet'),
  _TptMimeEntry('xlsx', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'Microsoft Excel OOXML spreadsheet'),
  _TptMimeEntry('ppt', 'application/vnd.ms-powerpoint', 'Microsoft PowerPoint presentation'),
  _TptMimeEntry('pptx', 'application/vnd.openxmlformats-officedocument.presentationml.presentation', 'Microsoft PowerPoint OOXML presentation'),
  _TptMimeEntry('odt', 'application/vnd.oasis.opendocument.text', 'OpenDocument text'),
  _TptMimeEntry('ods', 'application/vnd.oasis.opendocument.spreadsheet', 'OpenDocument spreadsheet'),
  _TptMimeEntry('epub', 'application/epub+zip', 'EPUB eBook'),
  _TptMimeEntry('rtf', 'application/rtf', 'Rich Text Format'),
  _TptMimeEntry('wasm', 'application/wasm', 'WebAssembly binary'),
  _TptMimeEntry('bin', 'application/octet-stream', 'Arbitrary binary data'),
  _TptMimeEntry('exe', 'application/vnd.microsoft.portable-executable', 'Windows executable'),
  _TptMimeEntry('apk', 'application/vnd.android.package-archive', 'Android package'),
  _TptMimeEntry('deb', 'application/vnd.debian.binary-package', 'Debian package'),
  _TptMimeEntry('dmg', 'application/x-apple-diskimage', 'Apple disk image'),
  _TptMimeEntry('png', 'image/png', 'PNG image'),
  _TptMimeEntry('jpg', 'image/jpeg', 'JPEG image'),
  _TptMimeEntry('jpeg', 'image/jpeg', 'JPEG image'),
  _TptMimeEntry('gif', 'image/gif', 'GIF image'),
  _TptMimeEntry('webp', 'image/webp', 'WebP image'),
  _TptMimeEntry('avif', 'image/avif', 'AVIF image'),
  _TptMimeEntry('svg', 'image/svg+xml', 'SVG vector image'),
  _TptMimeEntry('ico', 'image/x-icon', 'Icon'),
  _TptMimeEntry('bmp', 'image/bmp', 'Bitmap image'),
  _TptMimeEntry('tif', 'image/tiff', 'TIFF image'),
  _TptMimeEntry('tiff', 'image/tiff', 'TIFF image'),
  _TptMimeEntry('heic', 'image/heic', 'HEIC image'),
  _TptMimeEntry('mp3', 'audio/mpeg', 'MP3 audio'),
  _TptMimeEntry('wav', 'audio/wav', 'WAV audio'),
  _TptMimeEntry('ogg', 'audio/ogg', 'OGG audio'),
  _TptMimeEntry('oga', 'audio/ogg', 'OGG audio'),
  _TptMimeEntry('aac', 'audio/aac', 'AAC audio'),
  _TptMimeEntry('flac', 'audio/flac', 'FLAC audio'),
  _TptMimeEntry('m4a', 'audio/mp4', 'MPEG-4 audio'),
  _TptMimeEntry('opus', 'audio/opus', 'Opus audio'),
  _TptMimeEntry('midi', 'audio/midi', 'MIDI'),
  _TptMimeEntry('mp4', 'video/mp4', 'MP4 video'),
  _TptMimeEntry('m4v', 'video/mp4', 'MP4 video'),
  _TptMimeEntry('webm', 'video/webm', 'WebM video'),
  _TptMimeEntry('ogv', 'video/ogg', 'OGG video'),
  _TptMimeEntry('mov', 'video/quicktime', 'QuickTime video'),
  _TptMimeEntry('avi', 'video/x-msvideo', 'AVI video'),
  _TptMimeEntry('mpeg', 'video/mpeg', 'MPEG video'),
  _TptMimeEntry('mkv', 'video/x-matroska', 'Matroska video'),
  _TptMimeEntry('woff', 'font/woff', 'Web Open Font Format'),
  _TptMimeEntry('woff2', 'font/woff2', 'Web Open Font Format 2'),
  _TptMimeEntry('ttf', 'font/ttf', 'TrueType font'),
  _TptMimeEntry('otf', 'font/otf', 'OpenType font'),
  _TptMimeEntry('eot', 'application/vnd.ms-fontobject', 'Embedded OpenType font'),
  _TptMimeEntry('ics', 'text/calendar', 'iCalendar'),
  _TptMimeEntry('vcf', 'text/vcard', 'vCard'),
  _TptMimeEntry('eml', 'message/rfc822', 'Email message'),
  _TptMimeEntry('sql', 'application/sql', 'SQL statements'),
  _TptMimeEntry('yaml', 'application/yaml', 'YAML data'),
  _TptMimeEntry('yml', 'application/yaml', 'YAML data'),
  _TptMimeEntry('map', 'application/json', 'Source map'),
];

TptResult _tptMimeTypes(Map<String, dynamic> v) {
  final raw = _s(v, 'query').trim();
  final q = raw.toLowerCase();
  final sb = StringBuffer();
  List<_TptMimeEntry> matches;
  if (q.isEmpty) {
    matches = _tptMimeTable;
    sb.writeln('MIME TYPES (${matches.length} entries)');
    sb.writeln('─' * 64);
  } else if (q.contains('/')) {
    final exact = _tptMimeTable.where((e) => e.mime == q).toList();
    matches = exact.isNotEmpty
        ? exact
        : _tptMimeTable.where((e) => e.mime.contains(q)).toList();
    sb.writeln('MIME LOOKUP: $raw');
    sb.writeln('─' * 64);
    if (matches.isEmpty) {
      sb.writeln('No MIME type matches "$raw". Try a type like image/png or text/*.');
    } else {
      for (final e in matches) {
        sb.writeln('${e.mime}  →  .${e.ext}  (${e.description})');
      }
    }
  } else {
    final ext = q.startsWith('.') ? q.substring(1) : q;
    final exact = _tptMimeTable.where((e) => e.ext == ext).toList();
    if (exact.isNotEmpty) {
      matches = exact;
    } else {
      matches = _tptMimeTable
          .where((e) =>
              e.ext.contains(ext) ||
              e.mime.contains(ext) ||
              e.description.toLowerCase().contains(ext))
          .toList();
    }
    sb.writeln('MIME LOOKUP: $raw');
    sb.writeln('─' * 64);
    if (matches.isEmpty) {
      sb.writeln('No file type matches "$raw". Try an extension like json, png, pdf.');
    } else {
      for (final e in matches.take(80)) {
        sb.writeln('${e.ext.padRight(6)} →  ${e.mime}  (${e.description})');
      }
      if (matches.length > 80) {
        sb.writeln('…and ${matches.length - 80} more.');
      }
    }
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${matches.length} MIME type${matches.length == 1 ? '' : 's'} matched${q.isEmpty ? '' : ' "$raw"'}.',
    meta: {
      'query': raw,
      'count': matches.length,
      if (matches.length == 1) 'mime': matches.first.mime,
      if (matches.length == 1) 'extension': matches.first.ext,
    },
  );
}

// ── Outlook SafeLink decoder ─────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsMimeTypes() => [
        _txt('query', 'Extension or MIME type', def: 'json'),
      ];
