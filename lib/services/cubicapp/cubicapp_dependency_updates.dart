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

  GradleDep({
    required this.filePath,
    required this.group,
    required this.artifact,
    required this.currentVersion,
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
