/// Project-kind detection for CubicWeb Builder projects (pure Dart).
///
/// Detection is content-based, never extension-only: package.json
/// dependencies/scripts plus framework config files decide the kind.
/// `files` maps project-relative path → file content.
library;

import 'dart:convert';

/// Kinds the preview/terminal pipeline knows how to route.
enum ProjectKind {
  /// Plain HTML/CSS/JS — served directly by the static localhost server.
  staticSite,

  /// Vite project (React/Vue/Svelte/Vanilla) — needs Node + `npm run dev`.
  vite,

  /// Next.js project — needs Node + `npm run dev`.
  nextjs,

  /// Astro project — needs Node + `npm run dev`.
  astro,

  /// Nuxt 3 project — needs Node + `npm run dev`.
  nuxt,

  /// SvelteKit project — needs Node + `npm run dev`.
  svelteKit,

  /// Angular CLI project — needs Node + `npm start`.
  angular,

  /// PHP site (index.php / composer.json) — runs on `php -S`.
  phpSite,

  /// Python site (app.py / requirements.txt) — Flask or `http.server`.
  pythonSite,

  /// Has package.json but no recognized framework — needs Node.
  nodeGeneric,

  /// Nothing recognizable (empty project, unknown stack).
  unknown,
}

/// Human label for UI status lines.
String projectKindLabel(ProjectKind kind) {
  switch (kind) {
    case ProjectKind.staticSite:
      return 'Static site';
    case ProjectKind.vite:
      return 'Vite project';
    case ProjectKind.nextjs:
      return 'Next.js';
    case ProjectKind.astro:
      return 'Astro';
    case ProjectKind.nuxt:
      return 'Nuxt';
    case ProjectKind.svelteKit:
      return 'SvelteKit';
    case ProjectKind.angular:
      return 'Angular';
    case ProjectKind.phpSite:
      return 'PHP site';
    case ProjectKind.pythonSite:
      return 'Python site';
    case ProjectKind.nodeGeneric:
      return 'Node.js project';
    case ProjectKind.unknown:
      return 'Unknown project';
  }
}

/// True when the kind needs a JS runtime (Node) instead of static serving.
bool projectNeedsNode(ProjectKind kind) =>
    kind == ProjectKind.vite ||
    kind == ProjectKind.nextjs ||
    kind == ProjectKind.astro ||
    kind == ProjectKind.nuxt ||
    kind == ProjectKind.svelteKit ||
    kind == ProjectKind.angular ||
    kind == ProjectKind.nodeGeneric;

/// True when the kind runs through a dev process (Node, PHP or Python)
/// rather than being served directly as static files.
bool projectNeedsDevServer(ProjectKind kind) =>
    projectNeedsNode(kind) ||
    kind == ProjectKind.phpSite ||
    kind == ProjectKind.pythonSite;

/// Lower-cased file lookup that tolerates `./` prefixes.
String? lookupFile(Map<String, String> files, String name) {
  final want = name.toLowerCase();
  for (final e in files.entries) {
    var p = e.key.replaceAll('\\', '/').toLowerCase();
    while (p.startsWith('./') || p.startsWith('/')) {
      p = p.startsWith('./') ? p.substring(2) : p.substring(1);
    }
    if (p == want) return e.value;
  }
  return null;
}

/// Best-effort package.json decode. Returns {} when missing/invalid.
Map<String, dynamic> readPackageJson(Map<String, String> files) {
  final raw = lookupFile(files, 'package.json');
  if (raw == null) return {};
  try {
    final v = jsonDecode(raw);
    if (v is Map) return Map<String, dynamic>.from(v);
  } catch (_) {}
  return {};
}

bool _hasDep(Map<String, dynamic> pkg, String name) {
  for (final section in const ['dependencies', 'devDependencies']) {
    final deps = pkg[section];
    if (deps is Map && deps.containsKey(name)) return true;
  }
  return false;
}

bool _hasAnyFile(Map<String, String> files, List<String> names) {
  for (final n in names) {
    if (lookupFile(files, n) != null) return true;
  }
  return false;
}

/// Detect the project kind from file names + package.json content.
ProjectKind detectProject(Map<String, String> files) {
  if (files.isEmpty) return ProjectKind.unknown;
  final pkg = readPackageJson(files);
  final hasPkg = lookupFile(files, 'package.json') != null;

  String scriptsText() {
    final s = pkg['scripts'];
    if (s is! Map) return '';
    return s.values.map((v) => v.toString().toLowerCase()).join(' ');
  }

  // Next.js wins over Vite when both markers exist (next depends on react).
  if (_hasDep(pkg, 'next') ||
      scriptsText().contains('next dev') ||
      scriptsText().contains('next start') ||
      _hasAnyFile(files, const [
        'next.config.js',
        'next.config.mjs',
        'next.config.ts',
        'app/layout.jsx',
        'app/layout.tsx',
        'app/page.jsx',
        'app/page.tsx',
      ])) {
    return ProjectKind.nextjs;
  }

  // Nuxt / SvelteKit / Astro / Angular before generic Vite: they may
  // share Vite internally, but their dev args and output dirs differ.
  if (_hasDep(pkg, 'nuxt') ||
      _hasAnyFile(files, const ['nuxt.config.js', 'nuxt.config.ts'])) {
    return ProjectKind.nuxt;
  }
  if (_hasDep(pkg, '@sveltejs/kit') ||
      _hasAnyFile(files, const ['svelte.config.js'])) {
    return ProjectKind.svelteKit;
  }
  if (_hasDep(pkg, 'astro') ||
      _hasAnyFile(files, const [
        'astro.config.mjs',
        'astro.config.js',
        'astro.config.ts',
      ])) {
    return ProjectKind.astro;
  }
  if (_hasDep(pkg, '@angular/core') ||
      _hasAnyFile(files, const ['angular.json'])) {
    return ProjectKind.angular;
  }

  final scripts = scriptsText();
  final runsVite = RegExp(r'(^|\s|;)vite(\s|$)').hasMatch(scripts) ||
      scripts.contains('vite build') ||
      scripts.contains('vite dev') ||
      scripts.contains('vite preview');
  if (_hasDep(pkg, 'vite') ||
      runsVite ||
      _hasDep(pkg, '@vitejs/plugin-react') ||
      _hasDep(pkg, '@vitejs/plugin-vue') ||
      _hasDep(pkg, '@sveltejs/vite-plugin-svelte') ||
      _hasAnyFile(files, const [
        'vite.config.js',
        'vite.config.ts',
        'vite.config.mjs',
      ])) {
    return ProjectKind.vite;
  }

  if (hasPkg) return ProjectKind.nodeGeneric;

  // PHP / Python backends (before static): a site can mix index.php or
  // app.py with static assets and still need its interpreter.
  if (_hasAnyFile(files, const ['index.php', 'composer.json'])) {
    return ProjectKind.phpSite;
  }
  for (final e in files.keys) {
    if (e.replaceAll('\\', '/').toLowerCase().endsWith('.php')) {
      return ProjectKind.phpSite;
    }
  }
  if (_hasAnyFile(files, const [
    'app.py',
    'main.py',
    'requirements.txt',
    'pyproject.toml',
  ])) {
    return ProjectKind.pythonSite;
  }
  for (final e in files.keys) {
    if (e.replaceAll('\\', '/').toLowerCase().endsWith('.py')) {
      return ProjectKind.pythonSite;
    }
  }

  // Static: any HTML entry, or loose css/js assets.
  if (_hasAnyFile(files, const ['index.html'])) {
    return ProjectKind.staticSite;
  }
  for (final e in files.keys) {
    final p = e.replaceAll('\\', '/').toLowerCase();
    if (p.endsWith('.html') || p.endsWith('.css') || p.endsWith('.js')) {
      return ProjectKind.staticSite;
    }
  }
  return ProjectKind.unknown;
}
