/// Python adapter: Flask when the project is a Flask app, otherwise the
/// standard-library `http.server` for static/Python-templated sites.
library;

import 'dart:io';

import '../project_detector.dart';
import '../project_validator.dart';
import 'framework.dart';

class PythonRuntime extends FrameworkRuntime {
  @override
  ProjectKind get kind => ProjectKind.pythonSite;

  @override
  String get label => 'Python';

  @override
  String get tool => 'python';

  @override
  List<String> devArgs(int port) =>
      ['-m', 'http.server', '$port', '--bind', '127.0.0.1'];

  @override
  List<String> devArgsFor(String workDir, int port) {
    // Flask projects get the real dev server (templates, routes); plain
    // folders fall back to http.server. Read from disk so validation is
    // never a prerequisite for starting.
    var looksFlask = false;
    try {
      final app = File('$workDir/app.py');
      if (app.existsSync() && app.readAsStringSync().contains('Flask')) {
        looksFlask = true;
      }
      final req = File('$workDir/requirements.txt');
      if (req.existsSync() &&
          req.readAsStringSync().toLowerCase().contains('flask')) {
        looksFlask = true;
      }
    } catch (_) {}
    if (looksFlask) {
      return [
        '-m',
        'flask',
        '--app',
        'app',
        'run',
        '--host',
        '127.0.0.1',
        '--port',
        '$port',
      ];
    }
    return devArgs(port);
  }

  @override
  String? get staticOutputDir => null;

  @override
  List<ProjectIssue> validate(Map<String, String> files) {
    final issues = <ProjectIssue>[];
    final hasEntry = lookupFile(files, 'app.py') != null ||
        lookupFile(files, 'main.py') != null ||
        lookupFile(files, 'index.html') != null;
    if (!hasEntry) {
      issues.add(const ProjectIssue('missing-entry',
          'No app.py / main.py / index.html entry found.',
          blocksPreview: false));
    }
    return issues;
  }
}
