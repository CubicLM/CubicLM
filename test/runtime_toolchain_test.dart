import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/runtime/runtime_installer.dart';
import 'package:cubiclm/services/runtime/toolchain_catalog.dart';

void main() {
  group('ToolchainCatalog', () {
    test('stacks list core first with six stacks', () {
      final stacks = ToolchainCatalog.stacks();
      expect(stacks.length, 6);
      expect(stacks.first.id, ToolchainId.core);
      expect(stacks.first.needsCore, isFalse);
      for (final s in stacks.skip(1)) {
        expect(s.needsCore, isTrue);
        expect(s.bundles, isNotEmpty);
      }
    });

    test('bundleUrl joins base + file', () {
      final bundle = ToolchainCatalog.stackOf(ToolchainId.core).bundles.first;
      expect(
        ToolchainCatalog.bundleUrl('https://x.test/r/', bundle),
        'https://x.test/r/${bundle.fileName}',
      );
      expect(
        ToolchainCatalog.checksumUrl('https://x.test/r', bundle),
        endsWith('.sha256'),
      );
    });

    test('every published bundle ships an embedded SHA-256', () {
      // Pinned from the runtime-2026.09 release sidecars: verification
      // must work offline instead of relying on a fetched .sha256.
      for (final stack in ToolchainCatalog.stacks()) {
        for (final bundle in stack.bundles) {
          expect(bundle.hasEmbeddedChecksum, isTrue,
              reason: '${bundle.fileName} has no pinned checksum');
          expect(bundle.sha256, matches(RegExp(r'^[0-9a-f]{64}$')));
        }
      }
    });

    test('host probes cover every stack (desktop mode)', () {
      for (final stack in ToolchainCatalog.stacks()) {
        expect(ToolchainCatalog.hostProbes[stack.id], isNotEmpty,
            reason: '${stack.id.name} has no host probe');
      }
      expect(ToolchainCatalog.hostProbes[ToolchainId.node], contains('node'));
      expect(ToolchainCatalog.hostProbes[ToolchainId.php], contains('php'));
    });

    test('safeJoin blocks escapes, allows normal entries', () {
      expect(
          ToolchainCatalog.safeJoin('/r', 'usr/bin/bash'), '/r/usr/bin/bash');
      expect(ToolchainCatalog.safeJoin('/r', './a/./b'), '/r/a/b');
      expect(ToolchainCatalog.safeJoin('/r', '../evil'), isNull);
      expect(ToolchainCatalog.safeJoin('/r', 'a/../../evil'), isNull);
      expect(ToolchainCatalog.safeJoin('/r', '/absolute'), '/r/absolute');
      expect(ToolchainCatalog.safeJoin('/r', ''), isNull);
      expect(ToolchainCatalog.safeJoin('/r', 'C:/win'), isNull);
    });

    test('formatBytes renders human sizes', () {
      expect(ToolchainCatalog.formatBytes(0), '0 B');
      expect(ToolchainCatalog.formatBytes(1536), '1.5 KB');
      expect(ToolchainCatalog.formatBytes(5 * 1024 * 1024), '5.0 MB');
      expect(ToolchainCatalog.formatBytes(-5), '—');
    });

    test('core extracts to root (ubuntu/ + bin/proot), overlays to rootfs', () {
      expect(RuntimeInstaller.extractSubdirFor(ToolchainId.core), '');
      for (final id in [
        ToolchainId.node,
        ToolchainId.python,
        ToolchainId.android,
        ToolchainId.cpp,
        ToolchainId.php,
      ]) {
        expect(RuntimeInstaller.extractSubdirFor(id), 'ubuntu');
      }
    });

    test('detects ubuntu-prefixed overlay archives (android/cpp/php)', () {
      // Packed with the prefix: must extract from the runtime root.
      expect(
          RuntimeInstaller.isUbuntuPrefixedArchive([
            'ubuntu/usr/bin/php7.4',
            'ubuntu/etc/alternatives/php',
          ]),
          isTrue);
      expect(
          RuntimeInstaller.isUbuntuPrefixedArchive(
              ['./ubuntu/opt/android/android.jar']),
          isTrue);
      // Rootfs-relative (node/python): must extract into rootfs/ubuntu.
      expect(
          RuntimeInstaller.isUbuntuPrefixedArchive(
              ['usr/local/bin/node', 'usr/local/bin/npm']),
          isFalse);
      // Mixed / empty archives are not treated as prefixed.
      expect(
          RuntimeInstaller.isUbuntuPrefixedArchive(
              ['ubuntu/usr/bin/php', 'bin/proot']),
          isFalse);
      expect(RuntimeInstaller.isUbuntuPrefixedArchive(const []), isFalse);
      expect(
          RuntimeInstaller.isUbuntuPrefixedArchive(const ['ubuntu/']), isFalse);
    });

    test('detects overlays that ship usrmerge members', () {
      expect(
          RuntimeInstaller.archiveTouchesUsrMerge(
              ['lib/aarch64-linux-gnu/libexpat.so.1'],
              prefixed: false),
          isTrue);
      expect(RuntimeInstaller.archiveTouchesUsrMerge(['lib/'], prefixed: false),
          isTrue);
      expect(
          RuntimeInstaller.archiveTouchesUsrMerge(['bin/cat', 'bin/kill'],
              prefixed: false),
          isTrue);
      expect(
          RuntimeInstaller.archiveTouchesUsrMerge(
              ['ubuntu/bin/cat', 'ubuntu/bin/ps'],
              prefixed: true),
          isTrue);
      expect(
          RuntimeInstaller.archiveTouchesUsrMerge(
              ['ubuntu/lib/aarch64-linux-gnu/libbz2.so.1'],
              prefixed: true),
          isTrue);
      expect(
          RuntimeInstaller.archiveTouchesUsrMerge(
              ['ubuntu/usr/lib/aarch64-linux-gnu/libz.so.1'],
              prefixed: true),
          isFalse);
      expect(
          RuntimeInstaller.archiveTouchesUsrMerge(['ubuntu/usr/bin/php7.4'],
              prefixed: true),
          isFalse);
      // Unprefixed member lists never match when the caller says prefixed.
      expect(
          RuntimeInstaller.archiveTouchesUsrMerge(['bin/cat'], prefixed: true),
          isFalse);
      expect(RuntimeInstaller.archiveTouchesUsrMerge(const [], prefixed: false),
          isFalse);
    });

    test('splitTarMember separates symlink targets', () {
      expect(ToolchainCatalog.splitTarMember('ubuntu/a/b').path, 'ubuntu/a/b');
      expect(ToolchainCatalog.splitTarMember('ubuntu/a/b').target, isNull);
      final link = ToolchainCatalog.splitTarMember('ubuntu/a/b -> ../../c/d');
      expect(link.path, 'ubuntu/a/b');
      expect(link.target, '../../c/d');
    });

    test('resolveInside pops in-root dotdots, rejects escapes', () {
      expect(ToolchainCatalog.resolveInside('/r', 'a/b'), '/r/a/b');
      expect(ToolchainCatalog.resolveInside('/r', 'a/./b'), '/r/a/b');
      expect(ToolchainCatalog.resolveInside('/r', 'a/x/../b'), '/r/a/b');
      expect(ToolchainCatalog.resolveInside('/r', '../evil'), isNull);
      expect(ToolchainCatalog.resolveInside('/r', 'a/../../evil'), isNull);
      // Leading slashes map inside (same as safeJoin; absolute symlink
      // targets resolve against the guest root at runtime).
      expect(ToolchainCatalog.resolveInside('/r', '/absolute'), '/r/absolute');
      expect(ToolchainCatalog.resolveInside('/r', 'C:/win'), isNull);
      expect(ToolchainCatalog.resolveInside('/r', ''), isNull);
    });

    test('unsafeMemberReason allows the real Ubuntu fstab link', () {
      // Exact device failure (Redmi, core install): legit in-root link.
      expect(
          ToolchainCatalog.unsafeMemberReason('/r',
              'ubuntu/usr/share/doc/mount/examples/fstab -> ../../util-linux/examples/fstab'),
          isNull);
      // Distro absolute links resolve inside the guest.
      expect(
          ToolchainCatalog.unsafeMemberReason(
              '/r', 'ubuntu/etc/alternatives/awk -> /usr/bin/mawk'),
          isNull);
      expect(
          ToolchainCatalog.unsafeMemberReason(
              '/r', 'ubuntu/etc/os-release -> ../usr/lib/os-release'),
          isNull);
      // True escapes still blocked.
      expect(ToolchainCatalog.unsafeMemberReason('/r', '../evil'), isNotNull);
      expect(
          ToolchainCatalog.unsafeMemberReason(
              '/r', 'ubuntu/x -> ../../../etc/passwd'),
          isNotNull);
      expect(ToolchainCatalog.unsafeMemberReason('/r', 'ubuntu/../../evil'),
          isNotNull);
      // …but in-root dotdots are fine (lexical containment is enough).
      expect(ToolchainCatalog.unsafeMemberReason('/r', 'ubuntu/a/../../evil'),
          isNull);
    });
  });
}
