part of 'export_file.dart';

/// Metadata for a saved export file.
class ExportedFile {
  final String name;
  final String path;
  final int sizeBytes;
  final DateTime modified;

  /// Relative path inside the export tree when the platform provides
  /// one (desktop walk / MediaStore RELATIVE_PATH). Null otherwise.
  final String? relPath;

  ExportedFile({
    required this.name,
    required this.path,
    required this.sizeBytes,
    required this.modified,
    this.relPath,
  });

  factory ExportedFile.fromMap(Map<String, dynamic> m) {
    final mod = m['modified'];
    DateTime parsed;
    if (mod is DateTime) {
      parsed = mod;
    } else if (mod is int) {
      parsed = DateTime.fromMillisecondsSinceEpoch(mod);
    } else {
      parsed = DateTime.tryParse(mod?.toString() ?? '') ?? DateTime.now();
    }
    return ExportedFile(
      name: m['name']?.toString() ?? '',
      path: m['uri']?.toString() ?? m['path']?.toString() ?? '',
      sizeBytes: m['size'] is int ? m['size'] : 0,
      modified: parsed,
      relPath: m['relPath']?.toString(),
    );
  }

  /// Lowercase extension without the dot ('' when none).
  String get extension {
    final i = name.lastIndexOf('.');
    return i < 0 ? '' : name.substring(i + 1).toLowerCase();
  }

  /// Broad kind bucket driving the icon/color in the Saved Files tree.
  String get kind {
    switch (extension) {
      case 'pdf':
        return 'pdf';
      case 'png':
      case 'jpg':
      case 'jpeg':
      case 'webp':
      case 'gif':
      case 'heic':
      case 'bmp':
      case 'svg':
        return 'image';
      case 'mp4':
      case 'mov':
      case 'avi':
      case 'mkv':
      case 'webm':
        return 'video';
      case 'mp3':
      case 'm4a':
      case 'wav':
      case 'aac':
      case 'ogg':
      case 'flac':
        return 'audio';
      case 'zip':
      case 'tar':
      case 'gz':
      case '7z':
      case 'rar':
        return 'archive';
      case 'pptx':
      case 'ppt':
        return 'slides';
      case 'docx':
      case 'doc':
        return 'docs';
      case 'json':
      case 'yaml':
      case 'yml':
      case 'xml':
      case 'csv':
        return 'data';
      case 'dart':
      case 'js':
      case 'ts':
      case 'py':
      case 'kt':
      case 'java':
      case 'html':
      case 'css':
      case 'php':
      case 'c':
      case 'cpp':
      case 'h':
      case 'go':
      case 'rs':
      case 'rb':
      case 'sh':
        return 'code';
      case 'txt':
      case 'log':
      case 'md':
      case 'markdown':
        return 'text';
      default:
        return 'other';
    }
  }

  /// Folder this file lives in, relative to the export root (e.g.
  /// 'System Logs'). Best effort from [relPath] or the plain path.
  String get folderLabel {
    final rel = relPath;
    if (rel != null && rel.isNotEmpty) {
      final parts = rel.split('/');
      return parts.length > 1
          ? parts.sublist(0, parts.length - 1).join('/')
          : '';
    }
    if (!path.startsWith('content://')) {
      final norm = path.replaceAll('\\', '/');
      final marker = ExportFile.appSubfolder();
      final i = norm.indexOf('$marker/');
      if (i >= 0) {
        final tail = norm.substring(i + marker.length + 1);
        final parts = tail.split('/');
        return parts.length > 1
            ? parts.sublist(0, parts.length - 1).join('/')
            : '';
      }
    }
    return '';
  }

  /// Real parent directory on disk for plain paths (cache/temp files);
  /// content URIs and export-relative paths fall back to [folderLabel].
  String get parentPath {
    final norm = path.replaceAll('\\', '/');
    if (norm.startsWith('content://')) return folderLabel;
    final i = norm.lastIndexOf('/');
    return i > 0 ? norm.substring(0, i) : norm;
  }

  String get sizeLabel {
    if (sizeBytes < 1024) return '${sizeBytes}B';
    if (sizeBytes < 1024 * 1024) return '${(sizeBytes / 1024).toStringAsFixed(1)}KB';
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)}MB';
  }

  String get dateLabel {
    final now = DateTime.now();
    final diff = now.difference(modified);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    return '${modified.month.toString().padLeft(2, '0')}-${modified.day.toString().padLeft(2, '0')} ${modified.hour.toString().padLeft(2, '0')}:${modified.minute.toString().padLeft(2, '0')}';
  }
}
