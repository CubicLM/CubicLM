/// Astro adapter: `astro dev` with static `dist/` output after build.
library;

import '../project_detector.dart';
import '../project_validator.dart';
import 'framework.dart';

class AstroRuntime extends FrameworkRuntime {
  @override
  ProjectKind get kind => ProjectKind.astro;

  @override
  String get label => 'Astro';

  @override
  List<String> devArgs(int port) => [
        'run',
        'dev',
        '--',
        '--host',
        '127.0.0.1',
        '--port',
        '$port',
      ];

  @override
  String? get staticOutputDir => 'dist';

  @override
  List<ProjectIssue> validate(Map<String, String> files) {
    final issues = <ProjectIssue>[];
    final pkg = readPackageJson(files);
    if (pkg.isEmpty) {
      issues.add(const ProjectIssue('bad-package-json',
          'Astro project needs a valid package.json.', path: 'package.json'));
      return issues;
    }
    final hasEntry = files.keys.any((k) =>
        k.replaceAll('\\', '/').toLowerCase().startsWith('src/pages/') ||
        k.replaceAll('\\', '/').toLowerCase() == 'src/pages/index.astro');
    if (!hasEntry) {
      issues.add(const ProjectIssue('missing-pages',
          'No src/pages/*.astro routes found — Astro has nothing to render.',
          blocksPreview: false));
    }
    issues.addAll(checkAllSources(files));
    return issues;
  }
}
