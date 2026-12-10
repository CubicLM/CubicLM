/// CubicFiles — pure media/text helpers (no Flutter, no I/O).
///
/// MIME lookup, duration formatting, LRC lyric parsing and duplicate
/// grouping live here so they stay unit-testable without plugins.
library;

import 'fs_entry.dart';

/// Extensions the internal text viewer/editor can meaningfully open.
const Set<String> textExtensions = {
  'txt',
  'md',
  'markdown',
  'log',
  'json',
  'xml',
  'csv',
  'tsv',
  'html',
  'htm',
  'css',
  'js',
  'ts',
  'dart',
  'py',
  'java',
  'kt',
  'kts',
  'c',
  'h',
  'cpp',
  'hpp',
  'cs',
  'go',
  'rs',
  'rb',
  'php',
  'sh',
  'yaml',
  'yml',
  'toml',
  'ini',
  'cfg',
  'conf',
  'sql',
  'vue',
  'jsx',
  'tsx',
  'scss',
  'less',
};

bool isTextExtension(String ext) => textExtensions.contains(ext.toLowerCase());

/// Extensions internal viewers support (SVG needs an external renderer,
/// archive/Office/APK always go external or to their dedicated sheets).
bool internalViewerSupported(FsEntry e) {
  if (e.isDir) return false;
  switch (e.kind) {
    case FsKind.image:
      return e.extension != 'svg';
    case FsKind.video:
    case FsKind.audio:
      return true;
    case FsKind.document:
      return e.extension == 'pdf' || isTextExtension(e.extension);
    case FsKind.code:
      return isTextExtension(e.extension);
    default:
      return false;
  }
}

String internalViewerName(FsEntry e) {
  switch (e.kind) {
    case FsKind.image:
      return 'CubicFiles Gallery';
    case FsKind.video:
      return 'CubicFiles Video Player';
    case FsKind.audio:
      return 'CubicFiles Music Player';
    case FsKind.document:
      return e.extension == 'pdf' ? 'CubicFiles PDF Viewer' : 'Text Viewer';
    case FsKind.code:
      return 'Text Viewer';
    default:
      return 'CubicFiles Viewer';
  }
}

/// Archive extensions CubicFiles can extract in-process (ZIP/TAR family).
/// RAR/7Z are recognised as archives but need an external app — there is
/// no pure-Dart decoder for them in package:archive.
const Set<String> extractableExtensions = {
  'zip',
  'tar',
  'tgz',
  'gz',
  'bz2',
  'xz',
};

bool isExtractable(String ext) =>
    extractableExtensions.contains(ext.toLowerCase());

const Map<String, String> _mimeByExt = {
  'png': 'image/png',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'webp': 'image/webp',
  'gif': 'image/gif',
  'bmp': 'image/bmp',
  'heic': 'image/heic',
  'svg': 'image/svg+xml',
  'ico': 'image/x-icon',
  'mp4': 'video/mp4',
  'mkv': 'video/x-matroska',
  'avi': 'video/x-msvideo',
  'mov': 'video/quicktime',
  'webm': 'video/webm',
  '3gp': 'video/3gpp',
  'mp3': 'audio/mpeg',
  'm4a': 'audio/mp4',
  'wav': 'audio/wav',
  'aac': 'audio/aac',
  'ogg': 'audio/ogg',
  'flac': 'audio/flac',
  'opus': 'audio/opus',
  'pdf': 'application/pdf',
  'zip': 'application/zip',
  'rar': 'application/x-rar-compressed',
  '7z': 'application/x-7z-compressed',
  'tar': 'application/x-tar',
  'gz': 'application/gzip',
  'bz2': 'application/x-bzip2',
  'apk': 'application/vnd.android.package-archive',
  'doc': 'application/msword',
  'docx':
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'xls': 'application/vnd.ms-excel',
  'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'ppt': 'application/vnd.ms-powerpoint',
  'pptx':
      'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  'txt': 'text/plain',
  'md': 'text/markdown',
  'csv': 'text/csv',
  'json': 'application/json',
  'xml': 'application/xml',
  'html': 'text/html',
  'css': 'text/css',
  'js': 'text/javascript',
  'dart': 'application/dart',
  'py': 'text/x-python',
};

String mimeForExtension(String ext) =>
    _mimeByExt[ext.toLowerCase()] ?? 'application/octet-stream';

/// `1:02:03` / `04:05` style duration for seek bars and badges.
String formatDuration(Duration d) {
  if (d <= Duration.zero) return '0:00';
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

/// One timed LRC lyric line.
class LrcLine {
  final Duration time;
  final String text;
  const LrcLine(this.time, this.text);
}

final _lrcStamp = RegExp(r'\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]');

/// Parse `[mm:ss.xx] lyric` lines (multiple stamps per line supported).
List<LrcLine> parseLrc(String content) {
  final out = <LrcLine>[];
  for (final raw in content.split('\n')) {
    final stamps = _lrcStamp.allMatches(raw).toList();
    if (stamps.isEmpty) continue;
    final text = raw.replaceAll(_lrcStamp, '').trim();
    for (final m in stamps) {
      final mm = int.tryParse(m.group(1) ?? '') ?? 0;
      final ss = int.tryParse(m.group(2) ?? '') ?? 0;
      final fracRaw = m.group(3) ?? '0';
      final frac = int.tryParse(fracRaw.padRight(3, '0').substring(0, 3)) ?? 0;
      out.add(LrcLine(
        Duration(minutes: mm, seconds: ss, milliseconds: frac),
        text,
      ));
    }
  }
  out.sort((a, b) => a.time.compareTo(b.time));
  return out;
}

/// Index of the lyric active at [pos] (last line with time <= pos), or -1.
int lyricIndexAt(List<LrcLine> lines, Duration pos) {
  var idx = -1;
  for (var i = 0; i < lines.length; i++) {
    if (lines[i].time <= pos) {
      idx = i;
    } else {
      break;
    }
  }
  return idx;
}

/// A set of files with identical content (same size + same hash).
class DuplicateGroup {
  final int sizeBytes;
  final String hash;
  final List<FsEntry> files;
  const DuplicateGroup({
    required this.sizeBytes,
    required this.hash,
    required this.files,
  });
  int get wastedBytes => sizeBytes * (files.length - 1);
}

/// Group [files] by (size, hash). Only groups with 2+ files are returned,
/// largest waste first. [hashByPath] supplies precomputed hashes.
List<DuplicateGroup> groupDuplicates(
  List<FsEntry> files,
  Map<String, String> hashByPath,
) {
  final byKey = <String, List<FsEntry>>{};
  for (final f in files) {
    final hash = hashByPath[f.path];
    if (hash == null || f.sizeBytes <= 0) continue;
    byKey.putIfAbsent('${f.sizeBytes}|$hash', () => []).add(f);
  }
  final groups = [
    for (final entry in byKey.entries)
      if (entry.value.length > 1)
        DuplicateGroup(
          sizeBytes: entry.value.first.sizeBytes,
          hash: entry.key.split('|').skip(1).join('|'),
          files: entry.value,
        ),
  ];
  groups.sort((a, b) => b.wastedBytes.compareTo(a.wastedBytes));
  return groups;
}
