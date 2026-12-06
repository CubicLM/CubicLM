/// PHP adapter: runs the site on PHP's built-in web server (`php -S`),
/// so PHP websites work without Node at all.
library;

import 'dart:io';

import '../project_detector.dart';
import '../project_validator.dart';
import 'framework.dart';

class PhpRuntime extends FrameworkRuntime {
  @override
  ProjectKind get kind => ProjectKind.phpSite;

  @override
  String get label => 'PHP';

  @override
  String get tool => 'php';

  @override
  List<String> devArgs(int port) => ['-S', '127.0.0.1:$port'];

  @override
  List<String> devArgsFor(String workDir, int port) {
    // Serve `public/` when it exists (Laravel/Symfony convention), else
    // the project root (plain PHP sites).
    final public = Directory('$workDir/public');
    final docroot = public.existsSync() ? public.path : workDir;
    return ['-S', '127.0.0.1:$port', '-t', docroot];
  }

  @override
  String? get staticOutputDir => null;

  @override
  List<ProjectIssue> validate(Map<String, String> files) {
    final issues = <ProjectIssue>[];
    final hasEntry = lookupFile(files, 'index.php') != null ||
        lookupFile(files, 'public/index.php') != null;
    if (!hasEntry) {
      issues.add(const ProjectIssue('missing-index-php',
          'No index.php entry point found.', blocksPreview: false));
    }
    return issues;
  }
}
