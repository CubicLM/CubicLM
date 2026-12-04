import 'dart:io';

/// Ubuntu focal is usr-merged: `bin`, `sbin`, `lib` and `lib64` are
/// symlinks into `usr/`.
///
/// Overlays (php, cpp, python …) ship real files under `bin/` — focal
/// coreutils decoys like `/bin/cat` and procps `kill`/`ps`/`tar`. Toybox
/// tar cannot extract a `bin/cat` member through a `bin -> usr/bin`
/// symlink, so it replaces the link with a real directory. `/bin/sh`
/// and `/bin/bash` then disappear and every guest ELF fails with
/// `execve("/usr/bin/bash"): No such file or directory` — the same
/// failure a stale non-usrmerged `lib/` produces for the AArch64
/// loader (`/lib/ld-linux-aarch64.so.1`).
///
/// Overlays also ship libraries under `lib/...` (python's
/// libexpat/readline, cpp/php extras), so a stale directory is not
/// disposable: [_mergeTree] moves anything not already present into
/// `usr/<dir>` before the link is recreated.
///
/// [ensureGuestUsrMerge] only acts when the rootfs already carries the
/// AArch64 loader under `usr/lib`, so an unknown/host layout is never
/// touched. Returns true when the loader is reachable afterwards.
Future<bool> ensureGuestUsrMerge(String rootfsPath) async {
  const dirs = ['bin', 'sbin', 'lib', 'lib64'];
  try {
    if (!await File('$rootfsPath/usr/lib/ld-linux-aarch64.so.1').exists()) {
      return false;
    }
    for (final name in dirs) {
      await _mergeUsrMergeLink(rootfsPath, name);
    }
    return await Link('$rootfsPath/lib').exists();
  } catch (_) {
    return false;
  }
}

/// Repair one usrmerge link: merge any stale real directory back into
/// `usr/<name>`, then (re)create the link. Never throws.
Future<void> _mergeUsrMergeLink(String rootfsPath, String name) async {
  final path = '$rootfsPath/$name';
  try {
    final type = await FileSystemEntity.type(path, followLinks: false);
    if (type == FileSystemEntityType.link) {
      var target = '';
      try {
        target = await Link(path).target();
      } catch (_) {}
      final norm = _normalizeLinkTarget(target);
      if (norm == 'usr/$name') return;
      await Link(path).delete();
    } else if (type == FileSystemEntityType.directory) {
      // Stale pre-usrmerge copy, possibly holding overlay files
      // (php's /bin/cat, python's libexpat, cpp/php extras). Merge,
      // then link.
      await _mergeTree(Directory(path), Directory('$rootfsPath/usr/$name'));
      await Directory(path).delete(recursive: true);
    } else if (type == FileSystemEntityType.notFound) {
      return; // Rootfs without this link at all: leave it absent.
    } else {
      await File(path).delete();
    }
    await Link(path).create('usr/$name');
  } catch (_) {}
}

/// Canonical form of a link target: no leading `./`, no trailing `/`.
String _normalizeLinkTarget(String target) => target
    .replaceAll('\\', '/')
    .replaceFirst(RegExp(r'^(\\./)+'), '')
    .replaceFirst(RegExp(r'/+$'), '');

/// Recursively move entries from [src] into [dst], never overwriting an
/// existing destination. Missing parents are created. Never throws.
Future<void> _mergeTree(Directory src, Directory dst) async {
  try {
    await dst.create(recursive: true);
    await for (final e in src.list(followLinks: false)) {
      final segments = e.uri.pathSegments.where((s) => s.isNotEmpty);
      if (segments.isEmpty) continue;
      final target = '${dst.path}/${segments.last}';
      final destType = await FileSystemEntity.type(target, followLinks: false);
      if (e is Directory) {
        await _mergeTree(e, Directory(target));
      } else if (destType == FileSystemEntityType.notFound) {
        try {
          await e.rename(target);
        } catch (_) {
          try {
            if (e is Link) {
              await Link(target).create(await e.target());
            } else if (e is File) {
              await e.copy(target);
            }
          } catch (_) {}
        }
      }
    }
  } catch (_) {}
}
