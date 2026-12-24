import 'dart:io';

import 'package:yaml/yaml.dart';

void main() {
  final dir = Directory('.github/ISSUE_TEMPLATE');
  if (!dir.existsSync()) {
    stderr.writeln('Missing .github/ISSUE_TEMPLATE');
    exit(1);
  }
  var failed = false;
  final files = dir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.yml') || f.path.endsWith('.yaml'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  for (final f in files) {
    try {
      final doc = loadYaml(f.readAsStringSync());
      if (doc is! Map) {
        stderr.writeln('${f.path}: top-level YAML is not a map');
        failed = true;
        continue;
      }
      final name = f.uri.pathSegments.last;
      if (name == 'config.yml') {
        if (doc['blank_issues_enabled'] != false) {
          stderr.writeln('${f.path}: blank_issues_enabled must be false');
          failed = true;
        }
        continue;
      }
      if ((doc['name'] ?? '').toString().trim().isEmpty) {
        stderr.writeln('${f.path}: missing name');
        failed = true;
      }
      if ((doc['description'] ?? '').toString().trim().isEmpty) {
        stderr.writeln('${f.path}: missing description');
        failed = true;
      }
      if (doc['body'] is! List || (doc['body'] as List).isEmpty) {
        stderr.writeln('${f.path}: missing body');
        failed = true;
      }
    } catch (e) {
      stderr.writeln('${f.path}: invalid YAML: $e');
      failed = true;
    }
  }
  if (failed) exit(1);
  stdout.writeln('Validated ${files.length} issue-template YAML files.');
}
