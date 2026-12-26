part of '../cubic_repo_graph_service.dart';

/// Export helpers: JSON graph, Markdown report, SVG drawing.
class RgExport {
  RgExport._();

  static Map<String, dynamic> jsonData(
    RgProjectData project, {
    List<RgSecurityIssue>? issues,
  }) {
    final stats = RgAnalysis.connectionStats(project);
    final complexity = {
      for (final c in RgAnalysis.computeComplexity(project.files)) c.file: c,
    };
    final orphans =
        RgAnalysis.detectOrphans(project.files, project.dependencies, project.entryPoints);
    final tests = RgAnalysis.detectTestFiles(project.files);
    final configs = RgAnalysis.detectConfigFiles(project.files);
    final cycles = RgAnalysis.detectCircularDeps(project.dependencies);
    final notes = [
      for (final f in project.files) ...RgParser.extractNotes(f),
    ];
    return {
      'name': project.name,
      'description': project.description,
      'branch': project.branch,
      'source': project.source == RgProjectSource.github ? 'github' : 'local',
      'stats': {
        'files': project.files.length,
        'textFiles': project.files.where((f) => !f.isBinary).length,
        'lines': project.totalLines,
        'dependencies': project.dependencies.length,
        'resolved': project.dependencies.where((d) => d.resolved).length,
        'external': project.dependencies.where((d) => d.isExternal).length,
        'circularCycles': cycles.length,
        'orphans': orphans.length,
      },
      'entryPoints': project.entryPoints,
      'techStack': project.techStack,
      'repoMeta': project.repoMeta == null
          ? null
          : {
              'owner': project.repoMeta!.owner,
              'fullName': project.repoMeta!.fullName,
              'description': project.repoMeta!.description,
              'stars': project.repoMeta!.stars,
              'forks': project.repoMeta!.forks,
              'watchers': project.repoMeta!.watchers,
              'openIssues': project.repoMeta!.openIssues,
              'license': project.repoMeta!.license,
              'topics': project.repoMeta!.topics,
              'language': project.repoMeta!.language,
              'languages': project.repoMeta!.languages,
              'defaultBranch': project.repoMeta!.defaultBranch,
              'createdAt': project.repoMeta!.createdAt,
              'updatedAt': project.repoMeta!.updatedAt,
              'sizeKb': project.repoMeta!.sizeKb,
              'htmlUrl': project.repoMeta!.htmlUrl,
            },
      'files': [
        for (final f in project.files)
          {
            'path': f.path,
            'name': f.name,
            'extension': f.extension,
            'language': f.language,
            'size': f.size,
            'lineCount': f.lineCount,
            'isBinary': f.isBinary,
            'isEntryPoint': f.isEntryPoint,
            'isOrphan': orphans.contains(f.path),
            'isTest': tests.contains(f.path),
            'isConfig': configs.contains(f.path),
            'order': project.fileOrder[f.path],
            'complexity': complexity[f.path]?.score,
            'complexityLevel': complexity[f.path]?.level,
            'connections': stats.connections[f.path] ?? 0,
            'imports': stats.imports[f.path] ?? 0,
            'usedBy': stats.usedBy[f.path] ?? 0,
          },
      ],
      'dependencies': [
        for (final d in project.dependencies)
          {
            'source': d.source,
            'target': d.target,
            'type': d.type.name.replaceAll('_', ''),
            'line': d.line,
            'raw': d.raw,
            'resolved': d.resolved,
            'isExternal': d.isExternal,
          },
      ],
      'circularDependencies': cycles,
      'orphans': orphans,
      'testFiles': tests,
      'configFiles': configs,
      'codeNotes': [
        for (final n in notes)
          {'type': n.type, 'text': n.text, 'file': n.file, 'line': n.line},
      ],
      'securityIssues': [
        for (final i in (issues ?? const <RgSecurityIssue>[]))
          {
            'file': i.file,
            'line': i.line,
            'secretType': i.secretType,
            'severity': i.severity.label,
            'maskedMatch': i.maskedMatch,
          },
      ],
    };
  }

  static String markdown(RgProjectData project,
      {List<RgSecurityIssue>? issues}) {
    final buf = StringBuffer();
    final stats = RgAnalysis.connectionStats(project);
    final complexity = RgAnalysis.computeComplexity(project.files);
    final orphans = RgAnalysis.detectOrphans(
        project.files, project.dependencies, project.entryPoints);
    final tests = RgAnalysis.detectTestFiles(project.files);
    final configs = RgAnalysis.detectConfigFiles(project.files);
    final cycles = RgAnalysis.detectCircularDeps(project.dependencies);
    final notes = [
      for (final f in project.files) ...RgParser.extractNotes(f),
    ];
    final pipelines = RgAnalysis.detectCiPipelines(project.files);
    final envKeys = RgAnalysis.extractEnvKeys(project.files);
    final duplicates = RgAnalysis.detectDuplicates(project.files);
    final clusters = RgAnalysis.clusters(project);
    final sec = issues ?? RgSecurity.scan(project.files);
    final textFiles = project.files.where((f) => !f.isBinary).length;

    buf.writeln('# ${project.name} — Repository Graph Report');
    buf.writeln();
    if (project.description.isNotEmpty) buf.writeln(project.description);
    buf.writeln();
    buf.writeln('## Overview');
    buf.writeln();
    buf.writeln('| Metric | Value |');
    buf.writeln('| --- | --- |');
    buf.writeln('| Source | ${project.source == RgProjectSource.github ? 'GitHub' : 'Local'} |');
    buf.writeln('| Branch | ${project.branch.isEmpty ? '—' : project.branch} |');
    buf.writeln('| Files | ${project.files.length} ($textFiles text) |');
    buf.writeln('| Lines of code | ${project.totalLines} |');
    buf.writeln('| Dependencies | ${project.dependencies.length} '
        '(${project.dependencies.where((d) => d.resolved).length} resolved, '
        '${project.dependencies.where((d) => d.isExternal).length} external) |');
    buf.writeln('| Entry points | ${project.entryPoints.length} |');
    buf.writeln('| Circular dependency chains | ${cycles.length} |');
    buf.writeln('| Orphan files | ${orphans.length} |');
    buf.writeln('| Test files | ${tests.length} |');
    buf.writeln('| Config files | ${configs.length} |');
    buf.writeln('| Code notes (TODO/FIXME…) | ${notes.length} |');
    buf.writeln('| Security findings | ${sec.length} |');
    buf.writeln();
    if (project.techStack.isNotEmpty) {
      buf.writeln('**Tech stack:** ${project.techStack.join(' · ')}');
      buf.writeln();
    }
    if (project.entryPoints.isNotEmpty) {
      buf.writeln('**Entry points:** ${project.entryPoints.map((p) => '`$p`').join(', ')}');
      buf.writeln();
    }

    buf.writeln('## Architecture');
    buf.writeln();
    buf.writeln('### Circular dependencies');
    if (cycles.isEmpty) {
      buf.writeln('None detected.');
    } else {
      for (final c in cycles) {
        buf.writeln('- `${c.join(' → ')}`');
      }
    }
    buf.writeln();
    buf.writeln('### Orphan files (no imports and never imported)');
    if (orphans.isEmpty) {
      buf.writeln('None detected.');
    } else {
      for (final p in orphans) {
        buf.writeln('- `$p`');
      }
    }
    buf.writeln();
    buf.writeln('### Highest complexity files');
    if (complexity.isEmpty) {
      buf.writeln('No complexity data.');
    } else {
      buf.writeln('| File | Score | Level |');
      buf.writeln('| --- | ---: | --- |');
      for (final c in complexity.take(10)) {
        buf.writeln('| `${c.file}` | ${c.score} | ${c.level} |');
      }
    }
    buf.writeln();
    buf.writeln('### High concentration clusters');
    if (clusters.isEmpty) {
      buf.writeln('No folders.');
    } else {
      for (final c in clusters.take(8)) {
        buf.writeln('- `${c.folder}` — ${c.files} files, ${c.connections} connections');
      }
    }
    buf.writeln();
    final topConnected = stats.connections.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    buf.writeln('### Most connected files');
    if (topConnected.isEmpty) {
      buf.writeln('None.');
    } else {
      for (final e in topConnected.take(8)) {
        buf.writeln('- `${e.key}` — ${e.value} connection${e.value == 1 ? '' : 's'}');
      }
    }
    buf.writeln();
    buf.writeln('### CI/CD pipelines');
    if (pipelines.isEmpty) {
      buf.writeln('No workflows detected.');
    } else {
      for (final p in pipelines) {
        buf.writeln('- **${p.name}** (`${p.file}`) — triggers: ${p.triggers.isEmpty ? '—' : p.triggers.join(', ')}');
      }
    }
    buf.writeln();
    buf.writeln('### Environment variables (keys only)');
    if (envKeys.isEmpty) {
      buf.writeln('No env files found.');
    } else {
      for (final e in envKeys) {
        buf.writeln('- `${e.file}`: ${e.keys.map((k) => '`$k`').join(', ')}');
      }
    }
    buf.writeln();
    buf.writeln('### Duplicate files');
    if (duplicates.isEmpty) {
      buf.writeln('No duplicates detected.');
    } else {
      final seen = <String>{};
      duplicates.forEach((path, others) {
        final key = ([path, ...others]..sort()).join('|');
        if (!seen.add(key)) return;
        buf.writeln('- ${[path, ...others].map((p) => '`$p`').join(' = ')}');
      });
    }
    buf.writeln();
    buf.writeln('### Code notes (TODO / FIXME / HACK / NOTE / XXX)');
    if (notes.isEmpty) {
      buf.writeln('No notes.');
    } else {
      for (final n in notes.take(40)) {
        buf.writeln('- **${n.type}** `@${n.file}:${n.line}` — ${n.text}');
      }
    }
    buf.writeln();

    buf.writeln('## Security scan');
    buf.writeln();
    if (sec.isEmpty) {
      buf.writeln('No security issues detected.');
      buf.writeln();
      buf.writeln('Always keep secrets in environment variables or a secret manager.');
    } else {
      final counts = <String, int>{};
      for (final i in sec) {
        counts[i.severity.label] = (counts[i.severity.label] ?? 0) + 1;
      }
      buf.writeln('Findings by severity: ${counts.entries.map((e) => '${e.key} ${e.value}').join(' · ')}');
      buf.writeln();
      buf.writeln('| Severity | Secret type | File | Line | Masked value |');
      buf.writeln('| --- | --- | --- | ---: | --- |');
      for (final i in sec) {
        buf.writeln('| ${i.severity.label} | ${i.secretType} | `${i.file}` | ${i.line == 0 ? '—' : i.line} | ${i.maskedMatch.isEmpty ? '—' : i.maskedMatch} |');
      }
      buf.writeln();
      buf.writeln('> Matched secrets are masked in this report. Rotate any real credential that was committed.');
    }
    buf.writeln();
    buf.writeln('## General best practices');
    buf.writeln();
    buf.writeln('- Never commit `.env` files — add them to `.gitignore`.');
    buf.writeln('- Use environment variables or a secret manager for all credentials.');
    buf.writeln('- Rotate any key that was ever committed.');
    buf.writeln('- Enable GitHub secret scanning / push protection.');
    buf.writeln('- Consider tools such as GitGuardian, truffleHog or gitleaks in CI.');
    return buf.toString().trimRight();
  }

  static String svg(
    RgProjectData project,
    Map<String, RgPoint> positions, {
    String edgeStyle = 'bezier',
    double edgeOpacity = 0.8,
    double edgeThickness = 2,
    List<RgSecurityIssue>? issues,
    bool dark = true,
  }) {
    // Kept simple; the UI uses CustomPaint for live rendering and captures
    // PNG through the widget boundary. This SVG mirrors the same data.
    final bg = dark ? '#0A0A0A' : '#F9F9F9';
    final fg = dark ? '#FFFFFF' : '#111111';
    const nodeW = 220.0;
    const nodeH = 74.0;
    if (positions.isEmpty) {
      return '<svg xmlns="http://www.w3.org/2000/svg" width="400" height="120"><rect width="100%" height="100%" fill="$bg"/><text x="20" y="60" fill="$fg" font-family="monospace">No files to draw</text></svg>';
    }
    var minX = double.infinity, minY = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity;
    for (final p in positions.values) {
      minX = math.min(minX, p.x);
      minY = math.min(minY, p.y);
      maxX = math.max(maxX, p.x + nodeW);
      maxY = math.max(maxY, p.y + nodeH);
    }
    const pad = 60.0;
    final width = (maxX - minX + pad * 2).clamp(320.0, 12000.0);
    final height = (maxY - minY + pad * 2).clamp(200.0, 12000.0);
    double ox(double x) => x - minX + pad;
    double oy(double y) => y - minY + pad;

    final buf = StringBuffer()
      ..writeln('<svg xmlns="http://www.w3.org/2000/svg" width="${width.toStringAsFixed(0)}" height="${height.toStringAsFixed(0)}" viewBox="0 0 ${width.toStringAsFixed(0)} ${height.toStringAsFixed(0)}">')
      ..writeln('<rect width="100%" height="100%" fill="$bg"/>');
    final idSet = positions.keys.toSet();
    final edgeCount = <String, int>{};
    for (final d in project.dependencies) {
      if (!d.resolved || d.isExternal || !idSet.contains(d.source) || !idSet.contains(d.target)) continue;
      final a = positions[d.source]!, b = positions[d.target]!;
      final x1 = a.x + nodeW / 2, y1 = a.y + nodeH;
      final x2 = b.x + nodeW / 2, y2 = b.y;
      final color = d.type == RgDepType.html
          ? '#F97316'
          : d.type == RgDepType.css
              ? '#3B82F6'
              : '#8B5CF6';
      final opacity = edgeOpacity.clamp(0.05, 1.0);
      buf.writeln('<path d="M ${x1.toStringAsFixed(1)} ${y1.toStringAsFixed(1)} L ${x2.toStringAsFixed(1)} ${y2.toStringAsFixed(1)}" fill="none" stroke="$color" stroke-width="${edgeThickness.toStringAsFixed(1)}" opacity="${opacity.toStringAsFixed(2)}"/>');
      if (edgeStyle == 'animated-dots' || edgeStyle == 'chain') {
        edgeCount[d.source] = (edgeCount[d.source] ?? 0) + 1;
      }
    }
    final issueFiles = <String>{
      for (final i in (issues ?? const <RgSecurityIssue>[])) i.file,
    };
    for (final entry in positions.entries) {
      final node = project.fileByPath(entry.key);
      if (node == null) continue;
      final x = ox(entry.value.x), y = oy(entry.value.y);
      final color = RgFileTypes.colorOf(node.extension);
      final hexColor = '#${(color & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
      final stroke = issueFiles.contains(node.path) ? '#EF4444' : hexColor;
      buf.writeln('<rect x="${x.toStringAsFixed(1)}" y="${y.toStringAsFixed(1)}" width="${nodeW.toStringAsFixed(0)}" height="${nodeH.toStringAsFixed(0)}" rx="8" fill="${dark ? '#141414' : '#FFFFFF'}" stroke="$stroke" stroke-width="1.5"/>');
      buf.writeln('<rect x="${(x + 10).toStringAsFixed(1)}" y="${(y + 12).toStringAsFixed(1)}" width="34" height="34" rx="6" fill="$hexColor" fill-opacity="0.2"/>');
      buf.writeln('<text x="${(x + 27).toStringAsFixed(1)}" y="${(y + 34).toStringAsFixed(1)}" text-anchor="middle" font-family="monospace" font-size="11" font-weight="bold" fill="$hexColor">${_escapeXml(RgFileTypes.badgeOf(node.extension))}</text>');
      buf.writeln('<text x="${(x + 52).toStringAsFixed(1)}" y="${(y + 26).toStringAsFixed(1)}" font-family="sans-serif" font-size="13" font-weight="bold" fill="$fg">${_escapeXml(_truncate(node.name, 24))}</text>');
      buf.writeln('<text x="${(x + 52).toStringAsFixed(1)}" y="${(y + 43).toStringAsFixed(1)}" font-family="monospace" font-size="10" fill="$fg" fill-opacity="0.6">${_escapeXml(_truncate(node.folderPath.isEmpty ? node.language : node.folderPath, 26))}</text>');
      final badge = '${node.lineCount} lines';
      buf.writeln('<text x="${(x + 52).toStringAsFixed(1)}" y="${(y + 58).toStringAsFixed(1)}" font-family="monospace" font-size="10" fill="$fg" fill-opacity="0.5">${_escapeXml(badge)}</text>');
    }
    buf.writeln('</svg>');
    return buf.toString();
  }

  static String _truncate(String s, int max) =>
      s.length <= max ? s : '${s.substring(0, max - 1)}…';

  static String _escapeXml(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');
}
