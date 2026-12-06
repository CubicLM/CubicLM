/// Static-site adapter: Single HTML and HTML + CSS + JS projects.
///
/// No Node, no dev process — preview serves the directory directly.
/// Only this file may change static validation; Node-framework edits
/// must not touch it.
library;

import '../project_detector.dart';
import '../project_validator.dart';
import 'framework.dart';

/// Plain HTML/CSS/JS — static localhost server, no dev process.
class StaticRuntime extends FrameworkRuntime {
  @override
  ProjectKind get kind => ProjectKind.staticSite;

  @override
  String get label => 'Static site';

  @override
  List<String> devArgs(int port) =>
      throw UnsupportedError('Static sites need no dev server.');

  @override
  List<ProjectIssue> validate(Map<String, String> files) {
    final issues = <ProjectIssue>[];
    final entry = lookupFile(files, 'index.html');
    if (entry == null) {
      // Loose .html pages can still preview via direct file open.
      final hasHtml = files.keys.any(
          (k) => k.replaceAll('\\', '/').toLowerCase().endsWith('.html'));
      if (!hasHtml) {
        issues.add(const ProjectIssue('missing-entry',
            'No index.html found. The preview needs an HTML entry file.'));
      }
      return issues;
    }
    if (entry.trim().isEmpty) {
      issues.add(const ProjectIssue(
          'empty-entry', 'index.html is empty.', path: 'index.html'));
    }

    // Referenced local assets must exist — a missing script/style is
    // the classic "works in the editor, dead in preview" bug (404
    // HTML served as JS → MIME-refused console errors). Warning, not
    // blocker: the page still renders, diagnosis card explains.
    final entryPath = files.keys
            .firstWhere(
                (k) =>
                    k.replaceAll('\\', '/').toLowerCase() == 'index.html' ||
                    k.replaceAll('\\', '/').toLowerCase().endsWith('/index.html'),
                orElse: () => 'index.html')
        .replaceAll('\\', '/');
    final entryDir = entryPath.contains('/')
        ? entryPath.substring(0, entryPath.lastIndexOf('/') + 1)
        : '';
    final known = files.keys
        .map((k) => k.replaceAll('\\', '/').toLowerCase())
        .toSet();
    final refRe = RegExp(r'''(?:src|href)\s*=\s*["']([^"']+)["']''');
    final reported = <String>{};
    for (final m in refRe.allMatches(entry)) {
      var ref = (m.group(1) ?? '').trim();
      if (ref.isEmpty ||
          ref.startsWith('http://') ||
          ref.startsWith('https://') ||
          ref.startsWith('//') ||
          ref.startsWith('data:') ||
          ref.startsWith('blob:') ||
          ref.startsWith('#') ||
          ref.startsWith('mailto:')) {
        continue;
      }
      ref = ref.split('?').first.split('#').first;
      if (ref.startsWith('/')) ref = ref.substring(1);
      if (ref.startsWith('./')) ref = ref.substring(2);
      if (ref.isEmpty) continue;
      final resolved = '$entryDir$ref'.toLowerCase();
      if (!known.contains(resolved) && reported.add(resolved)) {
        issues.add(ProjectIssue(
          'missing-asset',
          'index.html references missing file "$ref". Check the path or add the file.',
          path: ref,
          blocksPreview: false,
        ));
      }
    }
    return issues;
  }
}
