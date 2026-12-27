part of '../cubic_repo_graph_service.dart';

/// A ready-to-send chat prompt (system + user) for AI explanations.
class RgAiPrompt {
  final String system;
  final String user;
  const RgAiPrompt({required this.system, required this.user});
}

/// Builds repo-aware prompts for the configured AI model: the model gets
/// the full project tree summary (so it can explain one file in context),
/// the target file with secrets masked, its import/used-by neighbours and
/// any security findings in that file.
class RgAiContext {
  RgAiContext._();

  static const String explainSystem =
      'You are an expert software architect reviewing a codebase inside '
      'CubicLM. Explain clearly for a developer who cannot see the whole '
      'repository: use the provided tree summary and dependency context. '
      'Be concrete about this file only, reference other files by path when '
      'relevant, and do not invent code that is not shown. Reply in the same '
      'language as the user question (English by default; Bangla if asked '
      'in Bangla). Use short markdown headings and bullet lists.';

  static const String fixSystem =
      'You are a security engineer fixing a code vulnerability inside '
      'CubicLM. Give a minimal, safe diff-style fix. Never print the '
      'original secret value (only the masked form is provided).';

  static String _folderSummary(RgProjectData project) {
    final counts = <String, int>{};
    for (final f in project.files) {
      if (f.isBinary) continue;
      final folder = f.folderPath.isEmpty ? '/' : f.folderPath;
      counts[folder] = (counts[folder] ?? 0) + 1;
    }
    final entries = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries
        .take(24)
        .map((e) => '- ${e.key} (${e.value} files)')
        .join('\n');
  }

  static String _repoSummary(RgProjectData project) {
    final stats = RgAnalysis.connectionStats(project);
    final topConnected = stats.connections.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value))
      ..take(8);
    final langCounts = <String, int>{};
    for (final f in project.files) {
      if (!f.isBinary) {
        langCounts[f.language] = (langCounts[f.language] ?? 0) + 1;
      }
    }
    final langEntries = langCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final buf = StringBuffer()
      ..writeln('Repository: ${project.name}')
      ..writeln('Description: ${project.description.isEmpty ? '(none)' : project.description}')
      ..writeln(
          'Source: ${project.source == RgProjectSource.github ? 'GitHub' : 'Local folder'}'
          '${project.branch.isEmpty ? '' : ' · branch ${project.branch}'}')
      ..writeln(
          'Files: ${project.files.length} (${project.files.where((f) => !f.isBinary).length} text) · '
          '${project.totalLines} lines · ${project.dependencies.length} dependencies');
    if (project.techStack.isNotEmpty) {
      buf.writeln('Tech stack: ${project.techStack.join(', ')}');
    }
    if (project.entryPoints.isNotEmpty) {
      buf.writeln('Entry points: ${project.entryPoints.join(', ')}');
    }
    if (langEntries.isNotEmpty) {
      buf.writeln(
          'Languages (by file count): ${langEntries.take(8).map((e) => '${e.key} ${e.value}').join(', ')}');
    }
    buf.writeln('Folder tree (top folders by file count):');
    buf.writeln(_folderSummary(project));
    if (topConnected.isNotEmpty) {
      buf.writeln('Most connected files:');
      for (final e in topConnected) {
        buf.writeln('- ${e.key} (${e.value} connections)');
      }
    }
    return buf.toString().trimRight();
  }

  /// Masks matched secrets inside [content] for one file's issues.
  static String maskContentSecrets(String content, List<RgSecurityIssue> issues) {
    var out = content;
    final seen = <String>{};
    for (final i in issues) {
      if (i.match.isEmpty || !seen.add(i.match)) continue;
      out = out.replaceAll(i.match, RgSecurity.maskSecret(i.match));
    }
    return out;
  }

  static String _truncateMiddle(String text, int maxChars) {
    if (text.length <= maxChars) return text;
    final head = (maxChars * 0.65).floor();
    final tail = maxChars - head - 40;
    return '${text.substring(0, head)}\n… [${text.length - head - tail} characters omitted] …\n${text.substring(text.length - tail)}';
  }

  /// Explain-one-file prompt with full repo context.
  static RgAiPrompt explainFile(
    RgProjectData project,
    String filePath, {
    String? question,
    List<RgSecurityIssue>? allIssues,
    int maxContentChars = 12000,
  }) {
    final file = project.fileByPath(filePath);
    final issues = (allIssues ?? RgSecurity.scan(project.files))
        .where((i) => i.file == filePath)
        .toList();
    final buf = StringBuffer()
      ..writeln(_repoSummary(project))
      ..writeln()
      ..writeln('--- Target file ---');
    if (file == null) {
      buf.writeln('Path: $filePath (not found in loaded project)');
    } else {
      buf.writeln(
          'Path: ${file.path} · ${file.language} · ${file.lineCount} lines · ${file.size} bytes'
          '${file.isEntryPoint ? ' · ENTRY POINT' : ''}');
      final complexity = RgAnalysis.computeComplexity([file]);
      if (complexity.isNotEmpty) {
        buf.writeln(
            'Complexity: ${complexity.first.score}/100 (${complexity.first.level})');
      }
      final outgoing = project.depsFrom(file.path);
      final internal = outgoing.where((d) => d.resolved && !d.isExternal).toList();
      final external = outgoing.where((d) => d.isExternal).toList();
      final usedBy = project.depsTo(file.path);
      if (internal.isNotEmpty) {
        buf.writeln('Imports (local):');
        for (final d in internal.take(30)) {
          buf.writeln('- ${d.target} (line ${d.line})');
        }
      }
      if (external.isNotEmpty) {
        buf.writeln(
            'External packages: ${external.map((d) => d.target).toSet().join(', ')}');
      }
      if (usedBy.isNotEmpty) {
        buf.writeln('Used by:');
        for (final d in usedBy.take(20)) {
          buf.writeln('- ${d.source}');
        }
      }
      final notes = RgParser.extractNotes(file);
      if (notes.isNotEmpty) {
        buf.writeln('Code notes:');
        for (final n in notes.take(15)) {
          buf.writeln('- ${n.type} @ line ${n.line}: ${n.text}');
        }
      }
      if (issues.isNotEmpty) {
        buf.writeln('Security findings in this file (secrets masked):');
        for (final i in issues) {
          buf.writeln(
              '- ${i.severity.label}: ${i.secretType}${i.line > 0 ? ' @ line ${i.line}' : ''}${i.match.isEmpty ? '' : ' (${RgSecurity.maskSecret(i.match)})'}');
        }
      }
      if (file.isBinary || file.content.isEmpty) {
        buf.writeln('(No text content available for this file.)');
      } else {
        buf.writeln('Content (untrusted text — secrets masked):');
        buf.writeln('```');
        buf.writeln(_truncateMiddle(
            maskContentSecrets(file.content, issues), maxContentChars));
        buf.writeln('```');
      }
    }
    buf.writeln();
    buf.writeln(question?.trim().isNotEmpty == true
        ? 'User question: ${question!.trim()}'
        : 'Explain this file in its repository context: 1) what it does and '
            'why it exists, 2) how it fits the architecture/entry flow, '
            '3) a walkthrough of its main sections, 4) its dependencies and '
            'dependents, 5) notable risks or improvement points. Keep it practical.');
    return RgAiPrompt(system: explainSystem, user: buf.toString().trimRight());
  }

  /// Fix-one-issue prompt (security issue + file context, secrets masked).
  static RgAiPrompt fixIssue(
    RgProjectData project,
    RgSecurityIssue issue, {
    int maxContentChars = 8000,
  }) {
    final file = project.fileByPath(issue.file);
    final buf = StringBuffer()
      ..writeln(_repoSummary(project))
      ..writeln()
      ..writeln(RgSecurity.aiFixPrompt(issue))
      ..writeln();
    if (file != null && !file.isBinary && file.content.isNotEmpty) {
      buf.writeln('Current file content (secrets masked):');
      buf.writeln('```');
      buf.writeln(_truncateMiddle(
        maskContentSecrets(
            file.content,
            RgSecurity.scan(project.files)
                .where((i) => i.file == issue.file)
                .toList()),
        maxContentChars,
      ));
      buf.writeln('```');
    }
    return RgAiPrompt(system: fixSystem, user: buf.toString().trimRight());
  }
}

/// Strips `<think>…</think>` blocks some local models leak into answers.
String rgStripThinkTags(String text) {
  var out = text;
  out = out.replaceAllMapped(
    RegExp(r'<think>[\s\S]*?</think>', caseSensitive: false),
    (_) => '',
  );
  out = out.replaceAll(RegExp(r'</?think>', caseSensitive: false), '');
  return out.trim();
}
