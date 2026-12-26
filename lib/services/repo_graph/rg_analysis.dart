part of '../cubic_repo_graph_service.dart';

/// Architecture analysis: complexity, orphans, tests, configs, CI
/// pipelines, env keys, duplicates, circular dependencies and BFS order.
class RgAnalysis {
  RgAnalysis._();

  static const List<String> complexityExts = [
    '.ts', '.tsx', '.js', '.jsx', '.py', '.php', '.vue', '.svelte', '.dart',
  ];

  static final RegExp _branchPattern = RegExp(
      r'\b(if|else|switch|case|for|while|do|catch|throw|ternary)\b|\?[^?]*:');
  static final RegExp _ternaryPattern = RegExp(r'\?[^?]*:');
  static final RegExp _callbackPattern = RegExp(r'=>\s*\{');

  /// Complexity scoring, sorted descending (mirrors reference formula).
  static List<RgComplexity> computeComplexity(List<RgFileNode> files) {
    final results = <RgComplexity>[];
    for (final file in files) {
      if (file.isBinary || file.content.isEmpty) continue;
      if (!complexityExts.contains(file.extension.toLowerCase())) continue;
      final content = file.content;
      final branchCount = _branchPattern.allMatches(content).length;
      final ternaryCount = _ternaryPattern.allMatches(content).length;
      final callbackDepth = _callbackPattern.allMatches(content).length;
      final score = math.min(
          100,
          branchCount * 3 +
              ternaryCount * 2 +
              callbackDepth +
              (file.lineCount / 20).floor());
      final level = score >= 80
          ? 'Critical'
          : score >= 50
              ? 'High'
              : score >= 25
                  ? 'Medium'
                  : 'Low';
      results.add(RgComplexity(file: file.path, score: score, level: level));
    }
    results.sort((a, b) => b.score.compareTo(a.score));
    return results;
  }

  static List<String> detectOrphans(List<RgFileNode> files,
      List<RgDependency> deps, List<String> entryPoints) {
    final hasImports = <String>{};
    final isImported = <String>{};
    for (final d in deps) {
      if (d.isExternal) continue;
      hasImports.add(d.source);
      if (d.resolved) isImported.add(d.target);
    }
    return files
        .where((f) =>
            !f.isBinary &&
            !entryPoints.contains(f.path) &&
            !hasImports.contains(f.path) &&
            !isImported.contains(f.path))
        .map((f) => f.path)
        .toList();
  }

  static final RegExp _testFileRe =
      RegExp(r'\.(test|spec)\.(ts|tsx|js|jsx|dart)$');
  static final RegExp _testPyRe = RegExp(r'^test_.*\.py$|_test\.py$');

  static List<String> detectTestFiles(List<RgFileNode> files) => files
      .where((f) =>
          _testFileRe.hasMatch(f.name) ||
          _testPyRe.hasMatch(f.name) ||
          f.path.contains('__tests__/'))
      .map((f) => f.path)
      .toList();

  static final List<RegExp> _configPatterns = [
    RegExp(
        r'^(vite|webpack|rollup|babel|jest|vitest|tailwind|postcss|tsconfig|prettier|eslint)\.config',
        caseSensitive: false),
    RegExp(r'^\.eslintrc'),
    RegExp(r'^\.prettierrc'),
    RegExp(r'^\.babelrc'),
    RegExp(r'^Dockerfile', caseSensitive: false),
    RegExp(r'^docker-compose', caseSensitive: false),
    RegExp(r'^Makefile$', caseSensitive: false),
    RegExp(r'^\.editorconfig$', caseSensitive: false),
  ];

  static List<String> detectConfigFiles(List<RgFileNode> files) => files
      .where((f) => _configPatterns.any((p) => p.hasMatch(f.name)))
      .map((f) => f.path)
      .toList();

  static final RegExp _ciName = RegExp(r'^name:\s*(.+)', multiLine: true);
  static final RegExp _ciOnInline = RegExp(r'^on:\s*(.+)', multiLine: true);
  static final RegExp _ciOnBlock =
      RegExp(r'^on:\s*\n((?:\s+.+\n?)+)', multiLine: true);
  static final RegExp _ciBlockTrigger = RegExp(r'^\s+(\w+):', multiLine: true);

  static List<RgCiPipeline> detectCiPipelines(List<RgFileNode> files) {
    final pipelines = <RgCiPipeline>[];
    for (final file in files) {
      if (!file.path.startsWith('.github/workflows/') ||
          file.content.isEmpty) {
        continue;
      }
      final nameMatch = _ciName.firstMatch(file.content);
      final triggers = <String>[];
      final onMatch = _ciOnInline.firstMatch(file.content);
      if (onMatch != null) {
        triggers.addAll(onMatch
            .group(1)!
            .split(RegExp(r'[,\s]+'))
            .where((t) => t.isNotEmpty));
      }
      final onBlock = _ciOnBlock.firstMatch(file.content);
      if (onBlock != null) {
        for (final m in _ciBlockTrigger.allMatches(onBlock.group(1)!)) {
          triggers.add(m.group(1)!);
        }
      }
      pipelines.add(RgCiPipeline(
        file: file.path,
        name: nameMatch?.group(1)?.trim() ?? file.name,
        triggers: triggers.toSet().toList(),
      ));
    }
    return pipelines;
  }

  /// Env keys only — never values.
  static List<({String file, List<String> keys})> extractEnvKeys(
      List<RgFileNode> files) {
    final results = <({String file, List<String> keys})>[];
    for (final file in files) {
      if (!file.name.startsWith('.env') || file.content.isEmpty) continue;
      final keys = <String>[];
      for (final raw in file.content.split('\n')) {
        final line = raw.trim();
        if (line.isEmpty || line.startsWith('#')) continue;
        final eq = line.indexOf('=');
        final key = (eq >= 0 ? line.substring(0, eq) : line).trim();
        if (key.isNotEmpty) keys.add(key);
      }
      if (keys.isNotEmpty) results.add((file: file.path, keys: keys));
    }
    return results;
  }

  /// Duplicate file detection via content fingerprint (length + head + tail).
  static Map<String, List<String>> detectDuplicates(List<RgFileNode> files) {
    final buckets = <String, List<String>>{};
    for (final file in files) {
      if (file.isBinary || file.content.length < 50) continue;
      final c = file.content;
      final head = c.length > 200 ? c.substring(0, 200) : c;
      final tail = c.length > 200 ? c.substring(c.length - 200) : c;
      final key = '${c.length}:$head:$tail';
      (buckets[key] ??= []).add(file.path);
    }
    final dupes = <String, List<String>>{};
    buckets.values.where((paths) => paths.length > 1).forEach((paths) {
      for (final p in paths) {
        dupes[p] = paths.where((x) => x != p).toList();
      }
    });
    return dupes;
  }

  /// Circular dependency cycles (DFS, like reference).
  static List<List<String>> detectCircularDeps(List<RgDependency> deps) {
    final graph = <String, List<String>>{};
    for (final d in deps) {
      if (d.resolved && !d.isExternal) {
        (graph[d.source] ??= []).add(d.target);
      }
    }
    final cycles = <List<String>>[];
    final visited = <String>{};
    final stack = <String>{};
    final path = <String>[];

    void dfs(String node) {
      if (stack.contains(node)) {
        final start = path.indexOf(node);
        if (start != -1) {
          cycles.add([...path.sublist(start), node]);
        }
        return;
      }
      if (visited.contains(node)) return;
      visited.add(node);
      stack.add(node);
      path.add(node);
      for (final next in graph[node] ?? const <String>[]) {
        dfs(next);
      }
      path.removeLast();
      stack.remove(node);
    }

    for (final node in graph.keys) {
      dfs(node);
    }
    return cycles;
  }

  /// BFS reading order from entry points, remaining files after.
  static Map<String, int> computeFileOrder(List<RgFileNode> files,
      List<RgDependency> deps, List<String> entryPoints) {
    final order = <String, int>{};
    final queue = <String>[];
    var num = 1;
    for (final p in entryPoints) {
      if (!order.containsKey(p)) {
        order[p] = num++;
        queue.add(p);
      }
    }
    var i = 0;
    while (i < queue.length) {
      final current = queue[i++];
      for (final d in deps) {
        if (d.source == current && d.resolved && !d.isExternal &&
            !order.containsKey(d.target)) {
          order[d.target] = num++;
          queue.add(d.target);
        }
      }
    }
    for (final f in files) {
      if (!order.containsKey(f.path)) order[f.path] = num++;
    }
    return order;
  }

  /// Connection counts per path: total edges + imports + used-by (for node
  /// cards and the "High Concentration Clusters" list).
  static ({Map<String, int> connections, Map<String, int> imports, Map<String, int> usedBy})
      connectionStats(RgProjectData project) {
    final connections = <String, int>{};
    final imports = <String, int>{};
    final usedBy = <String, int>{};
    for (final d in project.dependencies) {
      connections[d.source] = (connections[d.source] ?? 0) + 1;
      if (d.resolved && !d.isExternal) {
        connections[d.target] = (connections[d.target] ?? 0) + 1;
      }
      imports[d.source] = (imports[d.source] ?? 0) + 1;
      if (d.resolved && !d.isExternal) {
        usedBy[d.target] = (usedBy[d.target] ?? 0) + 1;
      }
    }
    return (connections: connections, imports: imports, usedBy: usedBy);
  }

  /// Folder-level clusters: directories with the most files/edges.
  static List<({String folder, int files, int connections})> clusters(
      RgProjectData project) {
    final filesByFolder = <String, int>{};
    for (final f in project.files) {
      if (f.isBinary) continue;
      final folder = f.folderPath.isEmpty ? '/' : f.folderPath;
      filesByFolder[folder] = (filesByFolder[folder] ?? 0) + 1;
    }
    final stats = connectionStats(project);
    final rows = filesByFolder.entries
        .map((e) => (
              folder: e.key,
              files: e.value,
              connections: project.files
                  .where((f) => (f.folderPath.isEmpty ? '/' : f.folderPath) == e.key)
                  .fold<int>(0, (sum, f) => sum + (stats.connections[f.path] ?? 0)),
            ))
        .toList()
      ..sort((a, b) => b.connections.compareTo(a.connections));
    return rows;
  }
}
