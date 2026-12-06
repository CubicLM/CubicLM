/// SvelteKit adapter: Vite-powered dev server, `build/` static output
/// when the project uses adapter-static.
library;

import '../project_detector.dart';
import '../project_validator.dart';
import 'framework.dart';

class SvelteKitRuntime extends FrameworkRuntime {
  @override
  ProjectKind get kind => ProjectKind.svelteKit;

  @override
  String get label => 'SvelteKit';

  @override
  List<String> devArgs(int port) => [
        'run',
        'dev',
        '--',
        '--host',
        '127.0.0.1',
        '--port',
        '$port',
        '--strictPort',
      ];

  @override
  String? get staticOutputDir => 'build';

  @override
  List<ProjectIssue> validate(Map<String, String> files) {
    final issues = <ProjectIssue>[];
    final pkg = readPackageJson(files);
    if (pkg.isEmpty) {
      issues.add(const ProjectIssue('bad-package-json',
          'SvelteKit project needs a valid package.json.',
          path: 'package.json'));
      return issues;
    }
    final hasRoute = files.keys.any((k) =>
        k.replaceAll('\\', '/').toLowerCase().contains('src/routes/'));
    if (!hasRoute) {
      issues.add(const ProjectIssue('missing-routes',
          'No src/routes/+page.svelte found — SvelteKit has no page to render.',
          blocksPreview: false));
    }
    issues.addAll(checkAllSources(files));
    return issues;
  }
}
