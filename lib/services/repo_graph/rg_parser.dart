part of '../cubic_repo_graph_service.dart';

/// Regex-based dependency extraction (native Dart reimplementation of the
/// reference resolver, plus Dart imports for Flutter projects).
class RgParser {
  RgParser._();

  static const Set<String> pythonStdlib = {
    'os', 'sys', 'math', 'json', 're', 'io', 'time', 'datetime', 'random',
    'collections', 'itertools', 'functools', 'typing', 'pathlib', 'abc',
    'logging', 'unittest', 'subprocess', 'threading', 'multiprocessing',
    'socket', 'http', 'urllib', 'hashlib', 'base64', 'csv', 'sqlite3',
    'pickle', 'copy', 'string', 'textwrap', 'struct', 'enum', 'dataclasses',
    'contextlib', 'argparse', 'shutil', 'glob', 'tempfile', 'xml', 'html',
  };

  static const List<String> _jsExts = [
    '.ts', '.tsx', '.js', '.jsx', '.mjs', '.cjs', '.vue', '.svelte',
  ];
  static const List<String> _cssExts = ['.css', '.scss', '.less'];

  static final RegExp _esImport = RegExp(
      r'''^import\s+(?:(?:[\w*{}\s,$]+)\s+from\s+)?['"]([^'"]+)['"]''');
  static final RegExp _exportFrom = RegExp(
      r'''^export\s+(?:{[^}]*}|[\w*]+)\s+from\s+['"]([^'"]+)['"]''');
  static final RegExp _requireOrDynamic = RegExp(
      r'''(?:require|import)\s*\(\s*['"]([^'"]+)['"]\s*\)''');

  static final RegExp _htmlSrc = RegExp(
      r'''<(?:script|img|source|video|audio)\s[^>]*src=['"]([^'"]+)['"]''',
      caseSensitive: false);
  static final RegExp _htmlHref = RegExp(
      r'''<link\s[^>]*href=['"]([^'"]+)['"]''',
      caseSensitive: false);
  static final RegExp _cssImport =
      RegExp(r'''^@(?:import|use|forward)\s+['"]([^'"]+)['"]''');
  static final RegExp _cssUrl =
      RegExp(r'''url\(\s*['"]?([^'")]+)['"]?\s*\)''');

  static final RegExp _pyFrom = RegExp(r'^from\s+(\S+)\s+import');
  static final RegExp _pyImport = RegExp(r'^import\s+(\S+)');
  static final RegExp _phpReq = RegExp(
      r'''(?:require_once|require|include_once|include)\s*\(?\s*['"]([^'"]+)['"]\s*\)?''');
  static final RegExp _goLocal = RegExp(r'^\s*"\./([^"]+)"');
  static final RegExp _rsMod = RegExp(r'^(?:pub\s+)?mod\s+(\w+)\s*;');
  static final RegExp _rsUse = RegExp(r'^use\s+crate::(\w+)');
  static final RegExp _dartImport = RegExp(
      r'''^\s*(?:import|export|part)\s+['"]([^'"]+)['"]''');

  static const List<String> resolveExtensions = [
    '', '.ts', '.tsx', '.js', '.jsx', '.mjs', '.css', '.scss', '.json',
    '.vue', '.svelte', '.dart', '.py', '.php', '.rs', '.go',
    '/index.ts', '/index.tsx', '/index.js', '/index.jsx', '/index.dart',
    '/mod.rs',
  ];

  static final RegExp _notePattern =
      RegExp(r'\b(TODO|FIXME|HACK|NOTE|XXX)\b[:\s]*(.+)', caseSensitive: false);

  static List<RgCodeNote> extractNotes(RgFileNode file) {
    final notes = <RgCodeNote>[];
    if (file.isBinary || file.content.isEmpty) return notes;
    final lines = file.content.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final m = _notePattern.firstMatch(lines[i]);
      if (m == null) continue;
      final text = m.group(2)!.trim();
      notes.add(RgCodeNote(
        type: m.group(1)!.toUpperCase(),
        text: text.length > 100 ? text.substring(0, 100) : text,
        file: file.path,
        line: i + 1,
      ));
    }
    return notes;
  }

  /// Parse all dependencies of one file against the project file list.
  static List<RgDependency> parseFileDependencies(
      RgFileNode file, List<RgFileNode> allFiles) {
    if (file.isBinary || file.content.isEmpty) return const [];
    final deps = <RgDependency>[];
    final ext = file.extension.toLowerCase();
    final lines = file.content.split('\n');
    final knownPaths = allFiles.map((f) => f.path).toSet();

    void add(String target, RgDepType type, int lineNum, String raw) {
      deps.add(makeDep(file.path, target, type, lineNum, raw, knownPaths));
    }

    for (var idx = 0; idx < lines.length; idx++) {
      final line = lines[idx];
      final trimmed = line.trim();
      final lineNum = idx + 1;

      if (_jsExts.contains(ext)) {
        final esMatch = _esImport.firstMatch(trimmed);
        if (esMatch != null) {
          add(esMatch.group(1)!, RgDepType.import_, lineNum, trimmed);
        }
        final exportMatch = _exportFrom.firstMatch(trimmed);
        if (exportMatch != null) {
          add(exportMatch.group(1)!, RgDepType.import_, lineNum, trimmed);
        }
        final reqMatch = _requireOrDynamic.firstMatch(trimmed);
        if (reqMatch != null && esMatch == null) {
          add(reqMatch.group(1)!, RgDepType.require_, lineNum, trimmed);
        }
      }

      if (ext == '.html' || ext == '.htm') {
        for (final m in _htmlSrc.allMatches(trimmed)) {
          add(m.group(1)!, RgDepType.html, lineNum, trimmed);
        }
        for (final m in _htmlHref.allMatches(trimmed)) {
          add(m.group(1)!, RgDepType.html, lineNum, trimmed);
        }
      }

      if (_cssExts.contains(ext)) {
        final cssImport = _cssImport.firstMatch(trimmed);
        if (cssImport != null) {
          add(cssImport.group(1)!, RgDepType.css, lineNum, trimmed);
        }
        for (final m in _cssUrl.allMatches(trimmed)) {
          final target = m.group(1)!;
          if (!target.startsWith('data:')) {
            add(target, RgDepType.css, lineNum, trimmed);
          }
        }
      }

      if (ext == '.py') {
        final fromImport = _pyFrom.firstMatch(trimmed);
        if (fromImport != null) {
          final mod = fromImport.group(1)!;
          final top = mod.split('.').first;
          if (!pythonStdlib.contains(top) &&
              (mod.startsWith('.') || !mod.contains('.'))) {
            add(mod, RgDepType.python, lineNum, trimmed);
          }
        }
        final pyImport = _pyImport.firstMatch(trimmed);
        if (pyImport != null && fromImport == null) {
          final mod = pyImport.group(1)!;
          if (!pythonStdlib.contains(mod.split('.').first)) {
            add(mod, RgDepType.python, lineNum, trimmed);
          }
        }
      }

      if (ext == '.php') {
        for (final m in _phpReq.allMatches(trimmed)) {
          add(m.group(1)!, RgDepType.php, lineNum, trimmed);
        }
      }

      if (ext == '.go') {
        final goMatch = _goLocal.firstMatch(trimmed);
        if (goMatch != null) {
          add('./${goMatch.group(1)!}', RgDepType.import_, lineNum, trimmed);
        }
      }

      if (ext == '.rs') {
        final modMatch = _rsMod.firstMatch(trimmed);
        if (modMatch != null) {
          add('./${modMatch.group(1)!}', RgDepType.import_, lineNum, trimmed);
        }
        final useMatch = _rsUse.firstMatch(trimmed);
        if (useMatch != null) {
          add('./${useMatch.group(1)!}', RgDepType.import_, lineNum, trimmed);
        }
      }

      if (ext == '.dart') {
        final dartMatch = _dartImport.firstMatch(trimmed);
        if (dartMatch != null) {
          final target = dartMatch.group(1)!;
          if (target.startsWith('dart:')) continue;
          add(target, RgDepType.import_, lineNum, trimmed);
        }
      }
    }
    return deps;
  }

  static bool _isExternal(String rawTarget) =>
      !rawTarget.startsWith('.') &&
      !rawTarget.startsWith('/') &&
      !rawTarget.startsWith('@/') &&
      !rawTarget.startsWith('~/') &&
      !rawTarget.startsWith('package:');

  static RgDependency makeDep(String source, String rawTarget, RgDepType type,
      int line, String raw, Set<String> knownPaths) {
    final resolvedPath = resolveTarget(source, rawTarget, knownPaths);
    // Bare module names (Python `import helper`, PHP include) count as
    // external unless a matching local file actually exists in the project.
    final external = _isExternal(rawTarget) && resolvedPath == null;
    final targetPath = external ? rawTarget : (resolvedPath ?? rawTarget);
    return RgDependency(
      source: source,
      target: targetPath,
      type: type,
      line: line,
      raw: raw.trim(),
      resolved: external ? false : resolvedPath != null,
      isExternal: external,
    );
  }

  static String? resolveTarget(
      String source, String target, Set<String> knownPaths) {
    final lastSlash = source.lastIndexOf('/');
    final sourceDir = lastSlash >= 0 ? source.substring(0, lastSlash) : '';
    var resolved = target;

    if (target.startsWith('@/') || target.startsWith('~/')) {
      resolved = 'src/${target.substring(2)}';
    } else if (target.startsWith('package:')) {
      // Flutter package-internal imports: package:<pkg>/<path> -> lib/<path>.
      final slash = target.indexOf('/');
      if (slash < 0) return null;
      final pkgPath = target.substring(slash + 1);
      for (final prefix in ['lib/', '']) {
        for (final ext in resolveExtensions) {
          final candidate = '$prefix$pkgPath$ext';
          if (knownPaths.contains(candidate)) return candidate;
        }
      }
      // Fall back to matching by unique suffix (handles unknown package name).
      final suffix = '/$pkgPath';
      for (final ext in resolveExtensions) {
        final wanted = '$suffix$ext';
        final matches = knownPaths.where((p) => p.endsWith(wanted)).toList();
        if (matches.isNotEmpty) return matches.first;
      }
      return null;
    } else if (target.startsWith('.') &&
        !target.startsWith('./') &&
        !target.startsWith('../') &&
        !target.startsWith('.dart_tool')) {
      // Python relative module: '.pkg' -> same dir, '..pkg' -> parent dir.
      var dots = 0;
      while (dots < target.length && target[dots] == '.') {
        dots++;
      }
      final rest = target.substring(dots).replaceAll('.', '/');
      final parts = sourceDir.isEmpty ? <String>[] : sourceDir.split('/');
      for (var up = 0; up < dots - 1; up++) {
        if (parts.isNotEmpty) parts.removeLast();
      }
      if (rest.isNotEmpty) parts.addAll(rest.split('/'));
      resolved = parts.join('/');
    } else if (target.startsWith('/')) {
      // Root-relative web paths (e.g. /src/main.tsx in index.html).
      resolved = target.replaceFirst(RegExp(r'^/+'), '');
    } else if (target.startsWith('./') || target.startsWith('../')) {
      final parts = sourceDir.isEmpty ? <String>[] : sourceDir.split('/');
      for (final part in target.split('/')) {
        if (part == '.') continue;
        if (part == '..') {
          if (parts.isNotEmpty) parts.removeLast();
        } else {
          parts.add(part);
        }
      }
      resolved = parts.join('/');
    }

    for (final ext in resolveExtensions) {
      final candidate = '$resolved$ext';
      if (knownPaths.contains(candidate)) return candidate;
    }
    return null;
  }

  static List<String> detectEntryPoints(List<RgFileNode> files) {
    const entryNames = [
      'index.html', 'index.tsx', 'index.ts', 'index.js', 'index.jsx',
      'main.tsx', 'main.ts', 'main.js', 'App.tsx', 'App.ts', 'App.js',
      'app.py', 'main.py', 'index.php', 'app.php', 'main.dart',
    ];
    final entries = <String>[];
    for (final name in entryNames) {
      for (final f in files) {
        if (f.name == name && !entries.contains(f.path)) {
          entries.add(f.path);
        }
      }
    }
    return entries;
  }

  static List<String> parseGitignore(String content) => content
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty && !l.startsWith('#'))
      .toList();

  static bool matchesGitignore(String relativePath, List<String> patterns) {
    for (final p in patterns) {
      if (p.startsWith('!')) continue;
      final escaped = p
          .replaceAll('*', '.*')
          .replaceAll('/', r'\/');
      try {
        if (RegExp(escaped).hasMatch(relativePath)) return true;
      } catch (_) {}
    }
    return false;
  }

  static List<String> detectTechStack(Map<String, dynamic>? packageJson) {
    if (packageJson == null) return const [];
    final deps = <String, dynamic>{};
    final d = packageJson['dependencies'];
    final dd = packageJson['devDependencies'];
    if (d is Map) deps.addAll({for (final e in d.entries) e.key.toString(): e.value});
    if (dd is Map) deps.addAll({for (final e in dd.entries) e.key.toString(): e.value});
    const detect = <String, String>{
      'react': 'React', 'vue': 'Vue', 'svelte': 'Svelte', 'angular': 'Angular',
      'typescript': 'TypeScript', 'vite': 'Vite', 'webpack': 'Webpack',
      'tailwindcss': 'Tailwind', 'next': 'Next.js', 'nuxt': 'Nuxt',
      'express': 'Express', 'fastify': 'Fastify', 'zustand': 'Zustand',
      'redux': 'Redux', 'react-router': 'React Router',
      'react-router-dom': 'React Router', 'axios': 'Axios',
      'prisma': 'Prisma', 'jest': 'Jest', 'vitest': 'Vitest',
      'eslint': 'ESLint', 'prettier': 'Prettier',
    };
    final stack = <String>[];
    detect.forEach((pkg, label) {
      if (deps.containsKey(pkg)) stack.add(label);
    });
    return stack;
  }
}
