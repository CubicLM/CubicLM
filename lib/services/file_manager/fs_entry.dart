/// CubicFiles — file-system entry model + pure helpers.
///
/// Shared by the controller, the view and the unit tests. No Flutter
/// imports here so the sorting/naming logic stays fully testable.
library;

/// Broad type bucket used for icons, category cards and filters.
enum FsKind {
  folder,
  image,
  video,
  audio,
  document,
  archive,
  code,
  apk,
  other,
}

/// One file or directory on disk.
class FsEntry {
  final String name;
  final String path;
  final bool isDir;
  final int sizeBytes;
  final DateTime modified;

  const FsEntry({
    required this.name,
    required this.path,
    required this.isDir,
    required this.sizeBytes,
    required this.modified,
  });

  String get extension {
    if (isDir) return '';
    final i = name.lastIndexOf('.');
    return i < 0 ? '' : name.substring(i + 1).toLowerCase();
  }

  FsKind get kind {
    if (isDir) return FsKind.folder;
    switch (extension) {
      case 'png':
      case 'jpg':
      case 'jpeg':
      case 'webp':
      case 'gif':
      case 'bmp':
      case 'heic':
      case 'svg':
        return FsKind.image;
      case 'mp4':
      case 'mkv':
      case 'avi':
      case 'mov':
      case 'webm':
      case '3gp':
        return FsKind.video;
      case 'mp3':
      case 'm4a':
      case 'wav':
      case 'aac':
      case 'ogg':
      case 'flac':
        return FsKind.audio;
      case 'zip':
      case 'rar':
      case '7z':
      case 'tar':
      case 'gz':
      case 'bz2':
        return FsKind.archive;
      case 'apk':
      case 'aab':
      case 'xapk':
        return FsKind.apk;
      case 'pdf':
      case 'doc':
      case 'docx':
      case 'xls':
      case 'xlsx':
      case 'ppt':
      case 'pptx':
      case 'txt':
      case 'md':
      case 'csv':
      case 'json':
      case 'xml':
      case 'rtf':
      case 'odt':
        return FsKind.document;
      case 'dart':
      case 'js':
      case 'ts':
      case 'py':
      case 'java':
      case 'kt':
      case 'c':
      case 'cpp':
      case 'h':
      case 'cs':
      case 'go':
      case 'rs':
      case 'rb':
      case 'php':
      case 'html':
      case 'css':
      case 'sh':
      case 'yaml':
      case 'yml':
        return FsKind.code;
      default:
        return FsKind.other;
    }
  }

  bool get isHidden => name.startsWith('.');
}

enum FsSortField { name, modified, size, type }

/// Directories first, then the requested field. Name/type sorts ignore case.
List<FsEntry> sortEntries(
  List<FsEntry> input,
  FsSortField field,
  bool descending,
) {
  final out = List<FsEntry>.from(input);
  int compare(FsEntry a, FsEntry b) {
    if (a.isDir != b.isDir) return a.isDir ? -1 : 1;
    switch (field) {
      case FsSortField.name:
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      case FsSortField.modified:
        return a.modified.compareTo(b.modified);
      case FsSortField.size:
        return a.sizeBytes.compareTo(b.sizeBytes);
      case FsSortField.type:
        final byExt = a.extension.compareTo(b.extension);
        return byExt != 0
            ? byExt
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    }
  }

  out.sort((a, b) {
    final dirCmp = a.isDir == b.isDir ? 0 : (a.isDir ? -1 : 1);
    if (dirCmp != 0) return dirCmp;
    final cmp = compare(a, b);
    return descending ? -cmp : cmp;
  });
  return out;
}

/// Pick a non-conflicting name inside a folder: `report.pdf` →
/// `report (1).pdf` → `report (2).pdf` … Pure for tests.
String uniqueNameFor(String desired, Set<String> existingNames) {
  final existing = existingNames.map((n) => n.toLowerCase()).toSet();
  if (!existing.contains(desired.toLowerCase())) return desired;
  final dot = desired.lastIndexOf('.');
  final stem = dot <= 0 ? desired : desired.substring(0, dot);
  final ext = dot <= 0 ? '' : desired.substring(dot);
  for (var i = 1; i < 1000; i++) {
    final candidate = '$stem ($i)$ext';
    if (!existing.contains(candidate.toLowerCase())) return candidate;
  }
  return '${stem}_${DateTime.now().millisecondsSinceEpoch}$ext';
}

/// Zip entries must never escape the extraction folder.
String safeArchiveName(String raw) {
  final norm = raw.replaceAll('\\', '/');
  final parts = norm
      .split('/')
      .where((p) => p.isNotEmpty && p != '.' && p != '..')
      .toList();
  return parts.join('/');
}

String formatBytes(int bytes) {
  if (bytes < 1024) return '${bytes}B';
  const units = ['KB', 'MB', 'GB', 'TB'];
  var value = bytes / 1024.0;
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return '${value.toStringAsFixed(value >= 100 ? 0 : 1)}${units[unit]}';
}

String formatModified(DateTime time) {
  final now = DateTime.now();
  final diff = now.difference(time);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inHours < 1) return '${diff.inMinutes}m ago';
  if (diff.inDays < 1) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  final y = time.year.toString().padLeft(4, '0');
  final m = time.month.toString().padLeft(2, '0');
  final d = time.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

String kindLabel(FsKind kind) {
  switch (kind) {
    case FsKind.folder:
      return 'Folder';
    case FsKind.image:
      return 'Images';
    case FsKind.video:
      return 'Videos';
    case FsKind.audio:
      return 'Audio';
    case FsKind.document:
      return 'Documents';
    case FsKind.archive:
      return 'Archives';
    case FsKind.code:
      return 'Code';
    case FsKind.apk:
      return 'App packages';
    case FsKind.other:
      return 'Other files';
  }
}
