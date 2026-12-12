/// CubicFiles-adjacent: Gradle dependency update checks for CubicApp.
///
/// Parses direct `group:artifact:version` coordinates out of Gradle
/// build files, resolves the latest release from Google Maven /
/// Maven Central metadata, and rewrites versions in place. Pure
/// parsing helpers are unit-testable; network calls never throw.
library;

import 'package:http/http.dart' as http;

class GradleDep {
  final String filePath;
  final String group;
  final String artifact;

  /// Mutable so the UI can reflect an applied update in place.
  String currentVersion;

  /// Version-catalog alias when this dep comes from
  /// `gradle/libs.versions.toml` (null for inline Gradle deps).
  final String? catalogAlias;

  /// `[versions]` key when the catalog entry uses `version.ref`.
  final String? versionRef;

  GradleDep({
    required this.filePath,
    required this.group,
    required this.artifact,
    required this.currentVersion,
    this.catalogAlias,
    this.versionRef,
  });

  String get coordinate => '$group:$artifact';
}

final _depRe = RegExp(
    r'''["']([\w.\-]+):([\w.\-]+):([\w.\-+]+)["']''');

bool _isVersionLike(String v) =>
    v.isNotEmpty &&
    !v.contains(r'$') &&
    RegExp(r'^\d').hasMatch(v);

/// Direct-coordinate dependencies from one Gradle file's text.
/// Version-catalog aliases (`libs.x.y`) and variable versions are
/// skipped — only pinned literals can be updated safely.
List<GradleDep> parseGradleDependencies(String content, String filePath) {
  final out = <GradleDep>[];
  final seen = <String>{};
  for (final m in _depRe.allMatches(content)) {
    final group = m.group(1)!;
    final artifact = m.group(2)!;
    final version = m.group(3)!;
    if (!_isVersionLike(version)) continue;
    // Skip non-dependency strings that merely look like coordinates
    // (plugin ids use dots without a version segment in practice,
    // and URLs contain slashes which the regex excludes).
    if (group.contains('..')) continue;
    final key = '$group:$artifact';
    if (!seen.add(key)) continue;
    out.add(GradleDep(
      filePath: filePath,
      group: group,
      artifact: artifact,
      currentVersion: version,
    ));
  }
  return out;
}

/// Latest *stable* version from a maven-metadata.xml body.
///
/// Google Maven sometimes points `<release>` at an alpha/RC build,
/// so prefer the highest non-prerelease entry from `<versions>`;
/// fall back to `<release>`/`<latest>` when no stable exists.
String? parseLatestFromMetadata(String xml) {
  final versions = RegExp(r'<version>([^<]+)</version>')
      .allMatches(xml)
      .map((m) => m.group(1)!.trim())
      .where(_isStableVersion)
      .toList();
  if (versions.isNotEmpty) {
    versions.sort(_compareVersions);
    return versions.last;
  }
  String? pick(String tag) {
    final m = RegExp('<$tag>([^<]+)</$tag>').firstMatch(xml);
    return m?.group(1)?.trim();
  }

  return pick('release') ?? pick('latest');
}

bool _isStableVersion(String v) {
  // Numeric dotted versions only (2024.02.01 BOM dates count);
  // anything carrying alpha/beta/rc/snapshot qualifiers is not.
  return RegExp(r'^\d+(\.\d+)*$').hasMatch(v);
}

/// Dotted-numeric compare (1.10.0 > 1.9.0); non-numeric segments
/// compare lexically.
int _compareVersions(String a, String b) {
  final pa = a.split('.');
  final pb = b.split('.');
  final n = pa.length > pb.length ? pa.length : pb.length;
  for (var i = 0; i < n; i++) {
    final sa = i < pa.length ? pa[i] : '0';
    final sb = i < pb.length ? pb[i] : '0';
    final ia = int.tryParse(sa);
    final ib = int.tryParse(sb);
    final c = (ia != null && ib != null)
        ? ia.compareTo(ib)
        : sa.compareTo(sb);
    if (c != 0) return c;
  }
  return 0;
}

/// One parsed `[libraries]` entry from a version catalog.
typedef CatalogLibrary = ({
  String group,
  String artifact,
  String? version,
  String? versionRef,
});

/// `[versions]` name → version from a version catalog (TOML).
Map<String, String> parseCatalogVersions(String content) {
  final out = <String, String>{};
  var inVersions = false;
  for (final line in content.split('\n')) {
    final t = line.trim();
    if (t.startsWith('[')) {
      inVersions = t == '[versions]';
      continue;
    }
    if (!inVersions) continue;
    final m =
        RegExp(r'^([A-Za-z0-9_.\-]+)\s*=\s*"([^"]*)"').firstMatch(t);
    if (m != null) out[m.group(1)!] = m.group(2)!;
  }
  return out;
}

/// `[libraries]` alias → coordinates from a version catalog (TOML).
/// Supports inline tables (`{ group, name, version }`,
/// `{ module, version.ref }`) and the `"g:a:v"` shorthand.
Map<String, CatalogLibrary> parseCatalogLibraries(String content) {
  final out = <String, CatalogLibrary>{};
  var inLibs = false;
  for (final line in content.split('\n')) {
    final t = line.trim();
    if (t.startsWith('[')) {
      inLibs = t == '[libraries]';
      continue;
    }
    if (!inLibs || t.isEmpty || t.startsWith('#')) continue;
    final eq = t.indexOf('=');
    if (eq < 0) continue;
    final alias = t.substring(0, eq).trim();
    final rest = t.substring(eq + 1).trim();
    if (alias.isEmpty) continue;
    final sm =
        RegExp(r'^"([\w.\-]+):([\w.\-]+):([\w.\-+]+)"').firstMatch(rest);
    if (sm != null) {
      out[alias] = (
        group: sm.group(1)!,
        artifact: sm.group(2)!,
        version: sm.group(3)!,
        versionRef: null,
      );
      continue;
    }
    if (!rest.startsWith('{')) continue;
    String? val(String key) {
      final m = RegExp(RegExp.escape(key) + r'\s*=\s*"([^"]*)"')
          .firstMatch(rest);
      return m?.group(1);
    }

    var group = val('group');
    var artifact = val('name');
    final module = val('module');
    if (module != null) {
      final parts = module.split(':');
      if (parts.length >= 2) {
        group = parts[0];
        artifact = parts.sublist(1).join(':');
      }
    }
    if (group == null || artifact == null) continue;
    out[alias] = (
      group: group,
      artifact: artifact,
      version: val('version'),
      versionRef: val('version.ref'),
    );
  }
  return out;
}

/// Dependencies declared in a version catalog, versions resolved
/// through `[versions]` refs where needed.
List<GradleDep> parseCatalogDependencies(String content, String filePath) {
  final versions = parseCatalogVersions(content);
  final libs = parseCatalogLibraries(content);
  final out = <GradleDep>[];
  final seen = <String>{};
  libs.forEach((alias, lib) {
    final version =
        lib.version ?? (lib.versionRef != null ? versions[lib.versionRef] : null);
    if (version == null || !_isVersionLike(version)) return;
    final key = '${lib.group}:${lib.artifact}';
    if (!seen.add(key)) return;
    out.add(GradleDep(
      filePath: filePath,
      group: lib.group,
      artifact: lib.artifact,
      currentVersion: version,
      catalogAlias: alias,
      versionRef: lib.versionRef,
    ));
  });
  return out;
}

/// Returns catalog [content] with [dep]'s version replaced —
/// in the `[versions]` entry for `version.ref` deps, else inline
/// on the alias line (coordinate shorthand or version key).
String applyCatalogUpdate(
    String content, GradleDep dep, String newVersion) {
  final alias = dep.catalogAlias;
  if (alias == null) return applyDependencyUpdate(content, dep, newVersion);
  final lines = content.split('\n');
  if (dep.versionRef != null) {
    var inVersions = false;
    final refRe = RegExp(
        r'^(\s*' + RegExp.escape(dep.versionRef!) + r'\s*=\s*")[^"]*(")');
    for (var i = 0; i < lines.length; i++) {
      final t = lines[i].trim();
      if (t.startsWith('[')) {
        inVersions = t == '[versions]';
        continue;
      }
      if (!inVersions) continue;
      if (refRe.hasMatch(lines[i])) {
        lines[i] = lines[i]
            .replaceFirstMapped(refRe, (m) => '${m.group(1)}$newVersion${m.group(2)}');
        break;
      }
    }
    return lines.join('\n');
  }
  var inLibs = false;
  final aliasRe = RegExp(r'^\s*' + RegExp.escape(alias) + r'\s*=');
  for (var i = 0; i < lines.length; i++) {
    final t = lines[i].trim();
    if (t.startsWith('[')) {
      inLibs = t == '[libraries]';
      continue;
    }
    if (!inLibs || !aliasRe.hasMatch(lines[i])) continue;
    final coord = '${dep.coordinate}:${dep.currentVersion}';
    if (lines[i].contains(coord)) {
      lines[i] =
          lines[i].replaceFirst(coord, '${dep.coordinate}:$newVersion');
    } else {
      lines[i] = lines[i].replaceFirstMapped(
          RegExp(r'(version\s*=\s*")[^"]*(")'),
          (m) => '${m.group(1)}$newVersion${m.group(2)}');
    }
    break;
  }
  return lines.join('\n');
}

bool _isGoogleMaven(String group) =>
    group.startsWith('androidx.') ||
    group.startsWith('com.google.android') ||
    group.startsWith('com.android.tools') ||
    group.startsWith('org.jetbrains.kotlin') && group.contains('android');

Uri metadataUri(String group, String artifact) {
  final path = '${group.replaceAll('.', '/')}/$artifact/maven-metadata.xml';
  if (_isGoogleMaven(group)) {
    return Uri.https('dl.google.com', '/dl/android/maven2/$path');
  }
  return Uri.https('repo1.maven.org', '/maven2/$path');
}

/// Latest release version for [dep], or null when unreachable.
Future<String?> fetchLatestVersion(GradleDep dep) async {
  try {
    final resp = await http
        .get(metadataUri(dep.group, dep.artifact), headers: {
      'User-Agent': 'CubicLM/1.0 (CubicApp dependency check)',
    }).timeout(const Duration(seconds: 10));
    if (resp.statusCode != 200) return null;
    return parseLatestFromMetadata(resp.body);
  } catch (_) {
    return null;
  }
}

bool isOutdated(String current, String? latest) =>
    latest != null && latest.isNotEmpty && latest != current;

/// Returns [content] with [dep]'s pinned version replaced.
String applyDependencyUpdate(
    String content, GradleDep dep, String newVersion) {
  final old = '${dep.coordinate}:${dep.currentVersion}';
  final replacement = '${dep.coordinate}:$newVersion';
  return content.replaceAll(old, replacement);
}
