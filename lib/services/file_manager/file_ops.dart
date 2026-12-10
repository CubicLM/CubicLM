/// CubicFiles — low-level file operations: chunked copy with progress +
/// cancellation, streaming hashes, and isolate-based tree scans used by
/// category browsing and the storage analyser.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';

import 'fs_entry.dart';

const _chunkSize = 256 * 1024;

/// Stable cache file name for a video thumbnail: changes when the file
/// at [entry] is replaced (path + size + mtime), stable otherwise.
String videoThumbFileName(FsEntry entry) {
  final key =
      '${entry.path}|${entry.sizeBytes}|${entry.modified.microsecondsSinceEpoch}';
  return '${md5.convert(utf8.encode(key))}.jpg';
}

/// Copy [src] to [dest] in chunks. Returns false when cancelled (the
/// partial destination is removed). [onBytes] receives copied byte counts
/// so callers can drive an overall progress bar.
Future<bool> copyFileChunked(
  String src,
  String dest, {
  bool Function()? isCancelled,
  void Function(int copiedBytes)? onBytes,
}) async {
  final source = File(src);
  final sink = File(dest).openWrite();
  var copied = 0;
  try {
    await for (final chunk in source.openRead()) {
      if (isCancelled != null && isCancelled()) {
        await sink.close();
        try {
          await File(dest).delete();
        } catch (_) {}
        return false;
      }
      sink.add(chunk);
      copied += chunk.length;
      onBytes?.call(chunk.length);
      if (copied % (_chunkSize * 4) < _chunkSize) await sink.flush();
    }
    await sink.flush();
    await sink.close();
    return true;
  } catch (_) {
    try {
      await sink.close();
    } catch (_) {}
    rethrow;
  }
}

/// Recursively copy a directory tree, reporting per-chunk bytes via
/// [onBytes]. Returns false when cancelled.
Future<bool> copyDirectoryChunked(
  String src,
  String dest, {
  bool Function()? isCancelled,
  void Function(int copiedBytes)? onBytes,
}) async {
  await Directory(dest).create(recursive: true);
  final entities = await Directory(src).list(followLinks: false).toList();
  for (final entity in entities) {
    if (isCancelled != null && isCancelled()) return false;
    final name = fmBasename(entity.path);
    final target = '$dest${Platform.pathSeparator}$name';
    if (entity is Directory) {
      final ok = await copyDirectoryChunked(entity.path, target,
          isCancelled: isCancelled, onBytes: onBytes);
      if (!ok) return false;
    } else if (entity is File) {
      final ok = await copyFileChunked(entity.path, target,
          isCancelled: isCancelled, onBytes: onBytes);
      if (!ok) return false;
    }
  }
  return true;
}

/// Total bytes of regular files under [root] (best-effort, capped).
Future<int> treeSizeBytes(String root, {int maxFiles = 50000}) async {
  var total = 0;
  var seen = 0;
  try {
    await for (final entity
        in Directory(root).list(recursive: true, followLinks: false)) {
      if (entity is File) {
        seen++;
        if (seen > maxFiles) break;
        try {
          total += await entity.length();
        } catch (_) {}
      }
    }
  } catch (_) {}
  return total;
}

class _DigestCompleter implements Sink<Digest> {
  final completer = Completer<Digest>();
  @override
  void add(Digest data) {
    if (!completer.isCompleted) completer.complete(data);
  }

  @override
  void close() {}
}

/// Streaming MD5/SHA-256 of [path] ('md5' or 'sha256') — never loads the
/// whole file into memory.
Future<String> hashFile(String path, {bool useSha256 = false}) async {
  final algorithm = useSha256 ? sha256 : md5;
  final sinkTarget = _DigestCompleter();
  final sink = algorithm.startChunkedConversion(sinkTarget);
  await for (final chunk in File(path).openRead()) {
    sink.add(chunk);
  }
  sink.close();
  final digest = await sinkTarget.completer.future;
  return digest.toString();
}

// ── Isolate scans ────────────────────────────────────────────────────

FsEntry _entryFor(FileSystemEntity entity, FileStat stat) => FsEntry(
      name: fmBasename(entity.path),
      path: entity.path,
      isDir: entity is Directory,
      sizeBytes: entity is File ? stat.size : 0,
      modified: stat.modified,
      created: stat.changed,
      accessed: stat.accessed,
    );

bool _isPrunedDir(String name, String parentName) {
  // Android/data + obb can be huge and permission-noisy; CubicTrash is
  // our own bin; hidden trees are skipped in media scans by default.
  if (name == '.CubicTrash') return true;
  if (parentName == 'Android' && (name == 'data' || name == 'obb')) {
    return true;
  }
  return false;
}

/// Top-level scan: all files under [roots] whose extension is in
/// [extensions]. Args map: {roots, extensions, maxResults, maxVisited}.
Future<List<FsEntry>> _scanKindIsolate(Map<String, Object?> args) async {
  final roots = (args['roots'] as List).cast<String>();
  final extensions = (args['extensions'] as Set).cast<String>();
  final maxResults = args['maxResults'] as int;
  final maxVisited = args['maxVisited'] as int;
  final out = <FsEntry>[];
  var visited = 0;

  Future<void> walk(Directory dir) async {
    if (out.length >= maxResults || visited > maxVisited) return;
    List<FileSystemEntity> entities;
    try {
      entities = await dir.list(followLinks: false).toList();
    } catch (_) {
      return;
    }
    final segments = dir.path
        .replaceAll('\\', '/')
        .split('/')
        .where((p) => p.isNotEmpty)
        .toList();
    final parentName = segments.isEmpty ? '' : segments.last;
    for (final entity in entities) {
      visited++;
      if (out.length >= maxResults || visited > maxVisited) return;
      final name = fmBasename(entity.path);
      if (entity is Directory) {
        if (name.startsWith('.') || _isPrunedDir(name, parentName)) continue;
        await walk(entity);
      } else if (entity is File) {
        final dot = name.lastIndexOf('.');
        final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
        if (!extensions.contains(ext)) continue;
        try {
          out.add(_entryFor(entity, await entity.stat()));
        } catch (_) {}
      }
    }
  }

  for (final root in roots) {
    if (await Directory(root).exists()) await walk(Directory(root));
  }
  out.sort((a, b) => b.modified.compareTo(a.modified));
  return out;
}

/// Scan for files of one kind across [roots] in a background isolate.
Future<List<FsEntry>> scanForExtensions(
  List<String> roots,
  Set<String> extensions, {
  int maxResults = 5000,
  int maxVisited = 60000,
}) {
  return Isolate.run(() => _scanKindIsolate({
        'roots': roots,
        'extensions': extensions,
        'maxResults': maxResults,
        'maxVisited': maxVisited,
      }));
}

/// Result of a storage analysis pass (sent back from the isolate).
class StorageAnalysis {
  final int totalBytes;
  final int fileCount;
  final int dirCount;
  final int visited;
  final bool truncated;
  final Map<String, int> bytesByKind;
  final Map<String, int> countByKind;
  final List<FsEntry> largest;
  final List<FsEntry> duplicateCandidates;

  const StorageAnalysis({
    required this.totalBytes,
    required this.fileCount,
    required this.dirCount,
    required this.visited,
    required this.truncated,
    required this.bytesByKind,
    required this.countByKind,
    required this.largest,
    required this.duplicateCandidates,
  });
}

String _kindKey(FsEntry e) => e.kind.name;

Future<StorageAnalysis> _analyzeIsolate(Map<String, Object?> args) async {
  final root = args['root'] as String;
  final maxVisited = args['maxVisited'] as int;
  var total = 0;
  var files = 0;
  var dirs = 0;
  var visited = 0;
  var truncated = false;
  final bytesByKind = <String, int>{};
  final countByKind = <String, int>{};
  final largest = <FsEntry>[];
  final bySize = <int, List<FsEntry>>{};

  final rootDir = Directory(root);
  if (!await rootDir.exists()) {
    return StorageAnalysis(
      totalBytes: 0,
      fileCount: 0,
      dirCount: 0,
      visited: 0,
      truncated: false,
      bytesByKind: bytesByKind,
      countByKind: countByKind,
      largest: const [],
      duplicateCandidates: const [],
    );
  }

  try {
    await for (final entity in rootDir.list(
      recursive: true,
      followLinks: false,
    )) {
      visited++;
      if (visited > maxVisited) {
        truncated = true;
        break;
      }
      final name = fmBasename(entity.path);
      if (entity is Directory) {
        dirs++;
        continue;
      }
      if (entity is! File || name.startsWith('.')) continue;
      FileStat stat;
      try {
        stat = await entity.stat();
      } catch (_) {
        continue;
      }
      final entry = _entryFor(entity, stat);
      files++;
      total += entry.sizeBytes;
      final key = _kindKey(entry);
      bytesByKind[key] = (bytesByKind[key] ?? 0) + entry.sizeBytes;
      countByKind[key] = (countByKind[key] ?? 0) + 1;
      largest.add(entry);
      if (entry.sizeBytes > 0) {
        bySize.putIfAbsent(entry.sizeBytes, () => []).add(entry);
      }
    }
  } catch (_) {}

  largest.sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
  final duplicateCandidates = <FsEntry>[
    for (final group in bySize.values)
      if (group.length > 1) ...group.take(50),
  ];
  return StorageAnalysis(
    totalBytes: total,
    fileCount: files,
    dirCount: dirs,
    visited: visited,
    truncated: truncated,
    bytesByKind: bytesByKind,
    countByKind: countByKind,
    largest: largest.take(50).toList(),
    duplicateCandidates: duplicateCandidates.take(2000).toList(),
  );
}

/// Analyse [root] in a background isolate (capped traversal).
Future<StorageAnalysis> analyzeStorage(
  String root, {
  int maxVisited = 40000,
}) {
  return Isolate.run(() => _analyzeIsolate({
        'root': root,
        'maxVisited': maxVisited,
      }));
}
