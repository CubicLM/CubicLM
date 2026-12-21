part of '../agent_workspace.dart';

extension AgentWorkspaceFiles on AgentWorkspaceService {
  Future<String?> writeBinaryFile(
      String projectId, String path, Uint8List bytes) async {
    final clean = AgentWorkspaceService.sanitize(path);
    if (clean.isEmpty) return 'Rejected path.';
    if (bytes.length > AgentWorkspaceService.maxBinaryFileBytes) return 'File too large.';
    try {
      final dir = await dirFor(projectId);
      final files = await listFiles(projectId, includeHidden: true);
      var total = 0;
      for (final f in files) {
        if (f == clean) continue;
        total += await _fileLength(dir, f);
      }
      if (total + bytes.length > AgentWorkspaceService.maxProjectBytes) {
        return 'Project too large.';
      }
      final out = await _resolveInside(dir, clean);
      if (out == null) return 'Rejected path.';
      await out.parent.create(recursive: true);
      final tmp = File('${out.path}.tmp');
      await tmp.writeAsBytes(bytes, flush: true);
      if (await out.exists()) await out.delete();
      await tmp.rename(out.path);
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  /// Fast raw copy used by project import: no per-file project scan, so
  /// importing thousands of files stays linear. Returns null on success.
  Future<String?> importFileBytes(
      String projectId, String path, Uint8List bytes) async {
    final clean = AgentWorkspaceService.sanitize(path);
    if (clean.isEmpty) return 'Rejected path.';
    if (bytes.length > AgentWorkspaceService.maxBinaryFileBytes) return 'File too large.';
    try {
      final dir = await dirFor(projectId);
      final out = await _resolveInside(dir, clean);
      if (out == null) return 'Rejected path.';
      await out.parent.create(recursive: true);
      await out.writeAsBytes(bytes, flush: false);
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  /// Write (create/overwrite) one file. Returns error string or null.
  Future<String?> writeFile(
      String projectId, String path, String content) async {
    final clean = AgentWorkspaceService.sanitize(path);
    if (clean.isEmpty) return 'Rejected path.';
    if (content.length > AgentWorkspaceService.maxFileChars) return 'File too large.';
    try {
      final dir = await dirFor(projectId);
      final files = await listFiles(projectId, includeHidden: true);
      var total = 0;
      for (final f in files) {
        if (f == clean) continue;
        total += await _fileLength(dir, f);
      }
      if (total + content.length > AgentWorkspaceService.maxTotalChars) {
        return 'Project too large.';
      }
      final out = await _resolveInside(dir, clean);
      if (out == null) return 'Rejected path.';
      await out.parent.create(recursive: true);
      // Atomic write: crash mid-write must never leave a truncated
      // file behind (same-dir rename is atomic on POSIX, near-atomic
      // on Windows with the delete fallback below).
      final tmp = File(
          '${out.path}.tmp-${DateTime.now().microsecondsSinceEpoch}');
      try {
        await tmp.writeAsString(content, flush: true);
        try {
          await tmp.rename(out.path);
        } catch (_) {
          try {
            if (await out.exists()) await out.delete();
          } catch (_) {}
          await tmp.rename(out.path);
        }
      } finally {
        try {
          if (await tmp.exists()) await tmp.delete();
        } catch (_) {}
      }
      await touch(projectId);
      return null;
    } catch (e) {
      return '$e';
    }
  }

  /// Resolve [clean] (already [AgentWorkspaceService.sanitize]d) to a [File] guaranteed inside
  /// [dir]. Returns null when any existing path prefix is a symlink or
  /// the final target resolves outside the project (Mobile-Harness
  /// canonical-path parity). Works for not-yet-existing files too.
  Future<File?> _resolveInside(Directory dir, String clean) async {
    try {
      final base = await dir.resolveSymbolicLinks();
      // Walk segments: every existing prefix must be a real directory —
      // never a symlink (AgentWorkspaceService.sanitize already removed `..`, so the join
      // cannot escape as long as no prefix is a link).
      var cur = base;
      final segs = clean.split('/');
      for (var i = 0; i < segs.length - 1; i++) {
        cur = '$cur/${segs[i]}';
        final t = await FileSystemEntity.type(cur, followLinks: false);
        if (t == FileSystemEntityType.notFound) break;
        if (t != FileSystemEntityType.directory) return null;
      }
      final f = File('$base/$clean');
      final t = await FileSystemEntity.type(f.path, followLinks: false);
      if (t == FileSystemEntityType.link) return null;
      if (t == FileSystemEntityType.notFound) return f;
      final resolved = await f.resolveSymbolicLinks();
      // Normalize separators (Windows resolves with `\`) and case
      // (Windows + macOS resolve case-insensitively) before comparing.
      String norm(String p) => p.replaceAll('\\', '/');
      var r = norm(resolved);
      var b = norm(base);
      if (Platform.isWindows || Platform.isMacOS) {
        r = r.toLowerCase();
        b = b.toLowerCase();
      }
      if (r != b && !r.startsWith('$b/')) return null;
      return f;
    } catch (_) {
      return null;
    }
  }

  Future<int> _fileLength(Directory dir, String path) async {
    try {
      return await File('${dir.path}/$path').length();
    } catch (_) {
      return 0;
    }
  }

  Future<String?> readFile(String projectId, String path) async {
    final clean = AgentWorkspaceService.sanitize(path);
    if (clean.isEmpty) return null;
    try {
      final dir = await dirFor(projectId);
      final f = await _resolveInside(dir, clean);
      if (f == null || !await f.exists()) return null;
      return await f.readAsString();
    } catch (_) {
      return null;
    }
  }

  /// Truncated read for UI display (Mobile-Harness 512 KB parity).
  ///
  /// Returns a (text, truncated) record; tools/checkpoints keep full
  /// [readFile]. Never throws.
  Future<({String text, bool truncated})> readFilePreview(
    String projectId,
    String path, {
    int maxChars = AgentWorkspaceService.maxPreviewChars,
  }) async {
    try {
      final full = await readFile(projectId, path) ?? '';
      if (full.length <= maxChars) return (text: full, truncated: false);
      return (
        text: '${full.substring(0, maxChars)}\n… [truncated, showing '
            'first ${maxChars ~/ 1024}KB of ${full.length}]',
        truncated: true,
      );
    } catch (_) {
      return (text: '', truncated: false);
    }
  }

  /// Create a real directory inside the project (jailed). Returns
  /// null on success. Empty folders are invisible to [listFiles]
  /// (file-only), so callers drop a `.gitkeep` beside it.
  Future<String?> createDirectory(String projectId, String path) async {
    final clean = AgentWorkspaceService.sanitize(path);
    if (clean.isEmpty || clean == '.') return 'Invalid folder path.';
    try {
      final dir = await dirFor(projectId);
      final target = Directory('${dir.path}/$clean');
      // Jail: must stay inside the project dir.
      final base = await dir.resolveSymbolicLinks();
      final resolved = await target.resolveSymbolicLinks();
      if (!resolved.startsWith(base)) return 'Rejected path.';
      await target.create(recursive: true);
      return null;
    } catch (e) {
      return '$e';
    }
  }

  Future<void> deleteFile(String projectId, String path) async {
    final clean = AgentWorkspaceService.sanitize(path);
    if (clean.isEmpty) return;
    try {
      final dir = await dirFor(projectId);
      final f = await _resolveInside(dir, clean);
      if (f == null || !await f.exists()) return;
      await f.delete();
      await touch(projectId);
    } catch (_) {}
  }

  Future<void> renameFile(
      String projectId, String oldPath, String newPath) async {
    final o = AgentWorkspaceService.sanitize(oldPath);
    final n = AgentWorkspaceService.sanitize(newPath);
    if (o.isEmpty || n.isEmpty || o == n) return;
    try {
      final dir = await dirFor(projectId);
      final src = await _resolveInside(dir, o);
      final dst = await _resolveInside(dir, n);
      if (src == null || dst == null || !await src.exists()) return;
      await dst.parent.create(recursive: true);
      await src.rename(dst.path);
      await touch(projectId);
    } catch (_) {}
  }

  /// Relative file paths, sorted, deepest last. Capped at
  /// [AgentWorkspaceService.maxListEntries] (Mobile-Harness 2000-entry parity); symlinks are
  /// never listed.
  Future<List<String>> listFiles(String projectId,
      {bool includeHidden = false}) async {
    try {
      final dir = await dirFor(projectId);
      if (!await dir.exists()) return [];
      final out = <String>[];
      await for (final e in dir.list(recursive: true, followLinks: false)) {
        if (out.length >= AgentWorkspaceService.maxListEntries) break;
        try {
          if (FileSystemEntity.isLinkSync(e.path)) continue;
        } catch (_) {
          continue;
        }
        final rel = e.path.substring(dir.path.length + 1).replaceAll('\\', '/');
        if (!includeHidden &&
            (rel.startsWith('.') || rel.contains('/.'))) {
          continue;
        }
        // Env/secret files stay out of listings, AI context and
        // exports — a pasted API key must never leak into a prompt.
        final base = rel.split('/').last.toLowerCase();
        if (base == '.env' || base.startsWith('.env.')) continue;
        if (rel.split('/').contains('.env')) continue;
        // Installed dependencies are never project files: listing them
        // floods the Files tab (thousands of entries) and AI context.
        if (rel.split('/').contains('node_modules')) continue;
        // Checkpoint snapshots live in .checkpoints/ inside the
        // project dir — storage, never project files. Listing them
        // breaks checkpoint diffs (Accept never converges: every
        // snapshot looks "added" against its own baseline) and makes
        // snapshots nest recursively.
        if (isCheckpointStoragePath(rel)) continue;
        if (e is File) {
          out.add(rel);
        }
      }
      out.sort();
      return out;
    } catch (_) {
      return [];
    }
  }

  /// Grep file contents (case-insensitive). Returns path → line numbers.
  Future<Map<String, List<int>>> searchCode(
      String projectId, String query) async {
    final out = <String, List<int>>{};
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return {};
    try {
      final dir = await dirFor(projectId);
      for (final path in await listFiles(projectId)) {
        try {
          final text = await File('${dir.path}/$path').readAsString();
          final hits = <int>[];
          final lines = text.split('\n');
          for (var i = 0; i < lines.length && hits.length < 50; i++) {
            if (lines[i].toLowerCase().contains(q)) hits.add(i + 1);
          }
          if (hits.isNotEmpty) out[path] = hits;
        } catch (_) {}
      }
    } catch (_) {}
    return out;
  }

  /// Import generated files wholesale (bulk write, returns first error).
  Future<String?> importFiles(
      String projectId, Map<String, String> files) async {
    for (final e in files.entries.take(AgentWorkspaceService.maxFiles)) {
      final err = await writeFile(projectId, e.key, e.value);
      if (err != null) return '${e.key}: $err';
    }
    return null;
  }

}
