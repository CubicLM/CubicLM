part of '../cubic_repo_graph_service.dart';

/// Extension → language/badge/colour mapping (equivalent coverage to the
/// reference file-icon table, colours expressed as ARGB ints).
class RgFileTypes {
  RgFileTypes._();

  // ext -> (badge, language, argb)
  static const Map<String, (String, String, int)> _table = {
    '.ts': ('TS', 'TypeScript', 0xFF3B82F6),
    '.tsx': ('JSX', 'React TSX', 0xFF38BDF8),
    '.js': ('JS', 'JavaScript', 0xFFEAB308),
    '.jsx': ('JSX', 'React JSX', 0xFF38BDF8),
    '.mjs': ('JS', 'JavaScript', 0xFFEAB308),
    '.cjs': ('JS', 'JavaScript', 0xFFEAB308),
    '.dart': ('DT', 'Dart', 0xFF38BDF8),
    '.html': ('HTM', 'HTML', 0xFFEA580C),
    '.htm': ('HTM', 'HTML', 0xFFEA580C),
    '.css': ('CSS', 'CSS', 0xFF3B82F6),
    '.scss': ('CSS', 'SCSS', 0xFFEC4899),
    '.less': ('CSS', 'LESS', 0xFF3B82F6),
    '.json': ('{ }', 'JSON', 0xFF9CA3AF),
    '.py': ('PY', 'Python', 0xFF22C55E),
    '.php': ('PHP', 'PHP', 0xFF8B5CF6),
    '.vue': ('VUE', 'Vue', 0xFF10B981),
    '.svelte': ('SVT', 'Svelte', 0xFFEA580C),
    '.md': ('MD', 'Markdown', 0xFF9CA3AF),
    '.mdx': ('MD', 'MDX', 0xFF9CA3AF),
    '.svg': ('IMG', 'SVG', 0xFFA855F7),
    '.png': ('IMG', 'PNG', 0xFFA855F7),
    '.jpg': ('IMG', 'JPEG', 0xFFA855F7),
    '.jpeg': ('IMG', 'JPEG', 0xFFA855F7),
    '.gif': ('IMG', 'GIF', 0xFFA855F7),
    '.webp': ('IMG', 'WebP', 0xFFA855F7),
    '.yaml': ('CFG', 'YAML', 0xFF9CA3AF),
    '.yml': ('CFG', 'YAML', 0xFF9CA3AF),
    '.toml': ('CFG', 'TOML', 0xFF9CA3AF),
    '.xml': ('XML', 'XML', 0xFFEA580C),
    '.txt': ('TXT', 'Text', 0xFF9CA3AF),
    '.go': ('GO', 'Go', 0xFF06B6D4),
    '.rs': ('RS', 'Rust', 0xFFF97316),
    '.java': ('JV', 'Java', 0xFFF97316),
    '.kt': ('KT', 'Kotlin', 0xFFA855F7),
    '.swift': ('SW', 'Swift', 0xFFF97316),
    '.c': ('C', 'C', 0xFF64748B),
    '.cpp': ('C+', 'C++', 0xFF64748B),
    '.h': ('H', 'C/C++ Header', 0xFF64748B),
    '.sh': ('SH', 'Shell', 0xFF22C55E),
    '.sql': ('SQL', 'SQL', 0xFF38BDF8),
    '.env': ('ENV', 'Env', 0xFFEAB308),
    '.gitignore': ('GIT', 'Git', 0xFF6B7280),
    '.lock': ('LCK', 'Lock', 0xFF6B7280),
  };

  static const _fallback = ('DOC', 'Other', 0xFF6B7280);
  static const _fallbackBadge = 'DOC';

  static (String, String, int) infoOf(String ext) =>
      _table[ext.toLowerCase()] ?? _fallback;

  static String badgeOf(String ext) => infoOf(ext).$1;
  static String languageOf(String ext) => infoOf(ext).$2;
  static int colorOf(String ext) => infoOf(ext).$3;
  static String get fallbackBadge => _fallbackBadge;

  static String extensionOf(String filename) {
    final parts = filename.split('.');
    if (parts.length <= 1) return '';
    // Dotfiles like `.gitignore` / `.env` are their own extension.
    if (parts.first.isEmpty && parts.length == 2) {
      return '.${parts[1].toLowerCase()}';
    }
    return '.${parts.last.toLowerCase()}';
  }

  static const Set<String> _binaryExts = {
    '.png', '.jpg', '.jpeg', '.gif', '.webp', '.ico', '.bmp', '.tiff',
    '.mp3', '.mp4', '.wav', '.avi', '.mov', '.mkv', '.flac',
    '.zip', '.tar', '.gz', '.rar', '.7z',
    '.exe', '.dll', '.so', '.dylib', '.bin',
    '.ttf', '.otf', '.woff', '.woff2', '.eot',
    '.pdf', '.doc', '.docx', '.xls', '.xlsx', '.ppt', '.pptx',
    '.sqlite', '.db', '.class', '.jar', '.wasm',
  };

  static bool isBinaryExtension(String ext) =>
      _binaryExts.contains(ext.toLowerCase());
}
