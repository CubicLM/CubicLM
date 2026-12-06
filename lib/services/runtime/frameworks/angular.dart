/// Angular CLI adapter: `ng serve` via `npm start`, `dist/<app>` output.
library;

import '../project_detector.dart';
import '../project_validator.dart';
import 'framework.dart';

class AngularRuntime extends FrameworkRuntime {
  @override
  ProjectKind get kind => ProjectKind.angular;

  @override
  String get label => 'Angular';

  @override
  List<String> devArgs(int port) => [
        'start',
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
          'Angular project needs a valid package.json.',
          path: 'package.json'));
      return issues;
    }
    if (lookupFile(files, 'angular.json') == null) {
      issues.add(const ProjectIssue('missing-angular-json',
          'No angular.json — the Angular CLI cannot build this project.',
          blocksPreview: false));
    }
    final hasMain = lookupFile(files, 'src/main.ts') != null;
    if (!hasMain) {
      issues.add(const ProjectIssue('missing-main-ts',
          'No src/main.ts bootstrap found.', blocksPreview: false));
    }
    issues.addAll(checkAllSources(files));
    return issues;
  }
}
