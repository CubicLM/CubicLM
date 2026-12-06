/// Nuxt 3 adapter: `nuxi dev` with optional `.output/public` static export.
library;

import '../project_detector.dart';
import '../project_validator.dart';
import 'framework.dart';

class NuxtRuntime extends FrameworkRuntime {
  @override
  ProjectKind get kind => ProjectKind.nuxt;

  @override
  String get label => 'Nuxt';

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
  String? get staticOutputDir => '.output/public';

  @override
  List<ProjectIssue> validate(Map<String, String> files) {
    final issues = <ProjectIssue>[];
    final pkg = readPackageJson(files);
    if (pkg.isEmpty) {
      issues.add(const ProjectIssue('bad-package-json',
          'Nuxt project needs a valid package.json.', path: 'package.json'));
      return issues;
    }
    final hasPage = files.keys.any((k) {
      final p = k.replaceAll('\\', '/').toLowerCase();
      return p.startsWith('pages/') ||
          p == 'app.vue' ||
          p == 'src/app.vue';
    });
    if (!hasPage) {
      issues.add(const ProjectIssue('missing-app-vue',
          'No app.vue or pages/ routes found — Nuxt has nothing to render.',
          blocksPreview: false));
    }
    issues.addAll(checkAllSources(files));
    return issues;
  }
}
