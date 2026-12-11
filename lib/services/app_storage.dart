import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:path_provider/path_provider.dart';

/// Single source of truth for every CubicLM-owned file path.
///
/// Layout (under the platform app-documents dir):
///   <docs>/CubicLM/
///     CubicWeb Builder/   agent_projects/<id>/        (Builder projects)
///     CubicApp Builder/   cubicapp_projects/…         (CubicApp projects)
///     Slide Maker/        slide_decks/                (decks)
///     Models/             models/                     (local LLMs)
///     Chat/               chats/ (+ auto-backups)
///     CubicData/          vault files
///     Runtime/            toolchains + PRoot rootfs
///     Logs/               app + terminal logs
///     Cache/              temp/cache staging (mirrors getTemporary)
///     Trash/              recycle bin payloads
///     Browser/            browser downloads staging
///     Skills/             downloaded skills
///     Images/             local image assets
///     Support/            support-dir payloads (skills/server)
///     Vault/              encrypted Safe Vault files (.cvlt)
///
/// Public exports stay where users expect them (Download/CubicLM/
/// <Feature>/ via ExportFile) — only app-private working data moves
/// under this root. Migration is lazy & idempotent: the legacy dir
/// is moved (rename, copy+delete fallback) only when the new dir is
/// empty, and a marker file prevents re-runs. Never throws into
/// callers — every helper falls back to the legacy path on failure.
class AppStorage {
  AppStorage._();

  static const rootName = 'CubicLM';

  static bool _migrated = false;
  static Future<void>? _migrateFuture;

  /// <docs>/CubicLM — created on demand.
  static Future<Directory> root() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}${Platform.pathSeparator}$rootName');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Feature dir under [root] (created). [name] is a single segment.
  static Future<Directory> feature(String name) async {
    final clean = name.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
    final dir = Directory(
        '${(await root()).path}${Platform.pathSeparator}${clean.isEmpty ? 'Misc' : clean}');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Synchronous-ish path join for already-resolved roots (tests).
  static String join(String base, String segment) =>
      '$base${Platform.pathSeparator}$segment';

  // ── Feature roots ──────────────────────────────────────────────
  static Future<Directory> cubicWebProjects() => feature('CubicWeb Builder');
  static Future<Directory> cubicAppProjects() => feature('CubicApp Builder');
  static Future<Directory> slideDecks() => feature('Slide Maker');
  static Future<Directory> models() => feature('Models');
  static Future<Directory> chats() => feature('Chat');
  static Future<Directory> cubicData() => feature('CubicData');
  static Future<Directory> runtime() => feature('Runtime');
  static Future<Directory> logs() => feature('Logs');
  static Future<Directory> cache() => feature('Cache');
  static Future<Directory> trash() => feature('Trash');
  static Future<Directory> browser() => feature('Browser');
  static Future<Directory> skills() => feature('Skills');
  static Future<Directory> images() => feature('Images');
  static Future<Directory> support() => feature('Support');

  /// Temp staging under CubicLM/Cache (replaces bare getTemporary
  /// for app-owned staging files; OS temp still used where a public
  /// API hands us the dir, e.g. share staging).
  static Future<Directory> tempSubdir(String name) async {
    final clean = name.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
    final dir = Directory(
        '${(await cache()).path}${Platform.pathSeparator}${clean.isEmpty ? 'tmp' : clean}');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Human display label for a feature dir path (Builder Files tab,
  /// export snackbars): short relative form under CubicLM/.
  static String displayPath(String path) {
    final norm = path.replaceAll('\\', '/');
    final idx = norm.lastIndexOf('/$rootName/');
    if (idx >= 0) return 'CubicLM/${norm.substring(idx + rootName.length + 2)}';
    if (norm.endsWith('/$rootName')) return rootName;
    return path;
  }

  /// Full display path for UI ("…/CubicLM/CubicWeb Builder/<id>").
  /// Falls back to the relative label when the root can't resolve.
  static Future<String> displayPathFor(Directory dir) async {
    try {
      return dir.path;
    } catch (_) {
      return displayPath(dir.path);
    }
  }

  // ── Migration ──────────────────────────────────────────────────

  /// Move legacy locations under [root]. Idempotent (marker file),
  /// best-effort (per-item failures logged nowhere, never fatal),
  /// and safe to call from every root() consumer via [ensureMigrated].
  ///
  /// The marker is only a fast-path: every call ALSO checks each
  /// legacy dir and merges any stragglers, so a previously failed
  /// migration (or a legacy dir recreated by an old build) still
  /// heals instead of being skipped forever.
  static Future<void> ensureMigrated() {
    if (_migrated) return Future.value();
    _migrateFuture ??= _runMigration().then((_) => _migrated = true);
    return _migrateFuture!;
  }

  static Future<void> _runMigration() async {
    if (kIsWeb) return;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final rootDir = await root();
      final marker = File('${rootDir.path}${Platform.pathSeparator}.migrated_v1');
      final alreadyMarked = await marker.exists();

      // Heal folders created by the interim build whose
      // `$Platform.pathSeparator` interpolation (missing braces)
      // produced literal names like
      // `CubicWeb BuilderPlatform.pathSeparatoragent_projects`.
      await _healWrongSeparatorDirs(rootDir);

      Future<void> move(String legacyRel, String featureName,
          {String? targetRel, bool copyOnly = false}) async {
        try {
          final src = Directory('${docs.path}${Platform.pathSeparator}$legacyRel');
          if (!await src.exists()) return;
          final dstBase = await feature(featureName);
          final dst = Directory(
              targetRel == null
                  ? dstBase.path
                  : '${dstBase.path}${Platform.pathSeparator}$targetRel');
          // Merge-copy (never rename onto an existing dir — EEXIST
          // on Android). Existing destination entries win.
          // copyOnly keeps the legacy tree (chat_images: Hive
          // messages store absolute legacy paths, so old images
          // must keep resolving while new ones land in CubicLM).
          await _moveDir(src, dst, deleteSource: !copyOnly);
        } catch (e) {
          debugPrint('[AppStorage] migration move failed '
              '($legacyRel -> $featureName): $e');
        }
      }

      await move('agent_projects', 'CubicWeb Builder', targetRel: 'agent_projects');
      await move('cubicapp_projects', 'CubicApp Builder');
      await move('slide_decks', 'Slide Maker');
      await move('models', 'Models');
      await move('.cubic_trash', 'Trash');
      await move('chat_images', 'Chat', targetRel: 'chat_images', copyOnly: true);
      await move('.cubicvault', 'Vault');
      // Support-dir payloads live under getApplicationSupportDirectory;
      // migrate the known subtrees if present.
      try {
        final support = await getApplicationSupportDirectory();
        for (final name in ['skills']) {
          final src = Directory('${support.path}${Platform.pathSeparator}$name');
          if (await src.exists()) {
            final dst = await feature('Support');
            final target = Directory('${dst.path}${Platform.pathSeparator}$name');
            if (!await target.exists() || await _isEmpty(target)) {
              await _moveDir(src, target);
            }
          }
        }
      } catch (_) {}

      try {
        if (!alreadyMarked) await marker.create(recursive: true);
      } catch (_) {}
    } catch (_) {}
  }

  /// Intended relative path for a wrongly-named segment such as
  /// `CubicWeb BuilderPlatform.pathSeparatoragent_projects`
  /// (literal text from the `$Platform.pathSeparator` bug), or
  /// null when [name] is not a wrongly-named segment.
  static String? healedSegment(String name) {
    const needle = 'Platform.pathSeparator';
    final idx = name.indexOf(needle);
    if (idx <= 0) return null;
    final rest = name.substring(idx + needle.length);
    if (rest.isEmpty) return null;
    return '${name.substring(0, idx)}${Platform.pathSeparator}$rest';
  }

  /// Move any wrongly-named `Platform.pathSeparator` folders
  /// (see [_runMigration]) to their intended location.
  static Future<void> _healWrongSeparatorDirs(Directory rootDir) async {
    try {
      final entries = await rootDir.list(followLinks: false).toList();
      for (final e in entries) {
        if (e is! Directory) continue;
        final name = e.path.split(Platform.pathSeparator).last;
        final healed = healedSegment(name);
        if (healed == null) continue;
        final target = Directory(
            '${rootDir.path}${Platform.pathSeparator}$healed');
        try {
          await _moveDir(e, target);
        } catch (err) {
          debugPrint('[AppStorage] separator heal failed ($name): $err');
        }
      }
    } catch (_) {}
  }

  static Future<bool> _isEmpty(Directory d) async {
    try {
      return await d.list(followLinks: false).isEmpty;
    } catch (_) {
      // On error assume NON-empty: callers delete [d] when this
      // returns true (rename fast-path), so a false "empty" here
      // could wipe a populated destination. Merge-copy is safe.
      return false;
    }
  }

  /// Move [src] to [dst].
  ///
  /// Fast path: `src.rename(dst)` when dst does NOT exist yet — one
  /// syscall, works even for huge trees (device-verified tree had
  /// ~29k checkpoint files; per-file copy never finished and the
  /// background migration was still running when the app read the
  /// new root, recreating an empty legacy folder). Rename onto an
  /// EXISTING dir fails on Android (EEXIST), so the fast path only
  /// runs when dst is absent, or when dst exists but is empty
  /// (delete the empty dst first, then rename).
  ///
  /// Fallback: per-entry merge-copy (existing destination entries
  /// win), deleting src only when every file landed. With
  /// [deleteSource] false the fast path is skipped (rename would
  /// move the tree) and src is always kept — a pure copy.
  static Future<void> _moveDir(Directory src, Directory dst,
      {bool deleteSource = true}) async {
    if (deleteSource) {
      try {
        if (await dst.exists()) {
          if (await _isEmpty(dst)) {
            await dst.delete(recursive: true);
            await src.rename(dst.path);
            return;
          }
          // Merge into a non-empty destination below.
        } else {
          await dst.parent.create(recursive: true);
          await src.rename(dst.path);
          return;
        }
      } catch (_) {
        // Fall through to merge-copy.
      }
    }
    await dst.create(recursive: true);
    // Collect first, then copy: deleting/moving while listing the
    // same tree can abort the stream mid-way on Android.
    final entries = await src
        .list(recursive: true, followLinks: false)
        .toList();
    var copied = 0;
    for (final e in entries) {
      final rel = e.path.substring(src.path.length + 1);
      final targetPath = '${dst.path}${Platform.pathSeparator}$rel';
      try {
        if (e is Directory) {
          final d = Directory(targetPath);
          if (!await d.exists()) await d.create(recursive: true);
        } else if (e is File) {
          final target = File(targetPath);
          // Already at the destination counts as landed, so a
          // re-run after a partial copy can still finish cleanly.
          if (await target.exists()) {
            copied++;
            continue;
          }
          await target.parent.create(recursive: true);
          await e.copy(target.path);
          copied++;
        } else if (e is Link) {
          final target = Link(targetPath);
          if (await target.exists()) {
            copied++;
            continue;
          }
          await target.create(await e.target());
          copied++;
        }
      } catch (_) {
        // One bad entry must not abort the whole migration.
      }
    }
    // Only delete the source when every file actually landed.
    final srcFiles = entries.whereType<File>().length;
    if (deleteSource && copied >= srcFiles) {
      try {
        await src.delete(recursive: true);
      } catch (_) {}
    }
  }
}
