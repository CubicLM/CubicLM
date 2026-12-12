/// CubicAgent Workspace — project-type detection + universal actions.
///
/// Pure Dart (no Flutter, no IO): given a workspace's relative file
/// paths, classify what kind of project it is and which one-tap
/// actions make sense (build APK, verify, preview, debug loop). The
/// view renders these as action chips; the agent runner injects the
/// detected kind + recommended tools into the system prompt; the
/// build/verify tools share the same classification.
library;

/// What kind of project a workspace contains.
enum WorkspaceKind {
  /// Android/Gradle project (settings.gradle(.kts), app module).
  android,

  /// Flutter/Dart project (pubspec.yaml).
  flutter,

  /// Node project (package.json) — dev server / build scripts.
  webNode,

  /// Python project (.py sources / requirements).
  python,

  /// Plain static website (index.html, no package manager).
  staticWeb,

  /// Document workspace (PDF/Word/Excel/PowerPoint files, no code
  /// project signals) — read, summarize, convert, report.
  documents,

  /// Empty or unrecognized workspace.
  blank,
}

const _ignoredSegments = {
  '.git',
  'node_modules',
  'build',
  '.gradle',
  '.dart_tool',
  'dist',
  '.next',
  '.nuxt',
  '__pycache__',
  'target',
  '.checkpoints',
};

bool _isRealPath(String path) {
  final parts = path.toLowerCase().replaceAll('\\', '/').split('/');
  if (parts.any(_ignoredSegments.contains)) return false;
  return parts.isNotEmpty && parts.last.isNotEmpty;
}

/// Classify a workspace from its relative file paths.
WorkspaceKind detectWorkspaceKind(Iterable<String> paths) {
  var hasPubspec = false;
  var hasAndroid = false;
  var hasPackageJson = false;
  var hasPython = false;
  var hasHtml = false;
  var hasDoc = false;

  for (final raw in paths) {
    if (!_isRealPath(raw)) continue;
    final p = raw.replaceAll('\\', '/').toLowerCase();
    final base = p.split('/').last;
    final depth = p.split('/').length;

    if (base == 'pubspec.yaml') hasPubspec = true;
    if (base == 'package.json') hasPackageJson = true;
    if (base.endsWith('.py') ||
        base == 'requirements.txt' ||
        base == 'pyproject.toml' ||
        base == 'setup.py') {
      hasPython = true;
    }
    if (base == 'index.html') hasHtml = true;
    const docExts = {
      'pdf', 'docx', 'pptx', 'xlsx', 'odt', 'ods', 'odp',
    };
    final dot = base.lastIndexOf('.');
    if (dot >= 0 && docExts.contains(base.substring(dot + 1))) {
      hasDoc = true;
    }
    // Android signals: Gradle settings/build files near the root, an
    // app-module build file, or a manifest under src/main.
    if (depth <= 2 &&
        (base == 'settings.gradle.kts' ||
            base == 'settings.gradle' ||
            base == 'build.gradle.kts' ||
            base == 'build.gradle')) {
      hasAndroid = true;
    }
    if (p.endsWith('/androidmanifest.xml') && p.contains('/src/main/')) {
      hasAndroid = true;
    }
    if (base == 'build.gradle.kts' || base == 'build.gradle') {
      // Any module build file with an Android plugin is a strong signal;
      // root files are already covered above, so treat deeper ones too
      // when a manifest exists nearby-ish (apps are small on-device).
      if (p.contains('/app/')) hasAndroid = true;
    }
  }

  if (hasPubspec) return WorkspaceKind.flutter;
  if (hasAndroid) return WorkspaceKind.android;
  if (hasPackageJson) return WorkspaceKind.webNode;
  if (hasPython) return WorkspaceKind.python;
  if (hasDoc && !hasHtml) return WorkspaceKind.documents;
  if (hasHtml) return WorkspaceKind.staticWeb;
  return WorkspaceKind.blank;
}

/// Short human label for a [WorkspaceKind] (chips + prompts).
String workspaceKindLabel(WorkspaceKind kind) => switch (kind) {
      WorkspaceKind.android => 'Android app',
      WorkspaceKind.flutter => 'Flutter app',
      WorkspaceKind.webNode => 'Node / web app',
      WorkspaceKind.python => 'Python project',
      WorkspaceKind.staticWeb => 'Static website',
      WorkspaceKind.documents => 'Documents',
      WorkspaceKind.blank => 'Workspace',
    };

/// One universal action the workspace UI/agent can offer.
class WorkspaceActionSpec {
  /// Stable id: buildApk | verify | debug | preview | run.
  final String id;
  final String label;

  /// Curated agent prompt for prompt-actions (null for tab actions).
  final String? prompt;

  /// Tab index to switch to (0 Chat, 1 Files, 2 Terminal, 3 Preview)
  /// for navigation actions.
  final int? tabIndex;

  const WorkspaceActionSpec({
    required this.id,
    required this.label,
    this.prompt,
    this.tabIndex,
  });
}

const _verifyActionPrompt =
    'Use the verify_project tool to check this project end-to-end. '
    'Fix every error it reports, then re-run verification until it passes.';

const _debugActionPrompt =
    'Debug this project: run verify_project (build_apk for Android '
    'projects), inspect the first root-cause error, fix the implicated '
    'files, and repeat until the check passes. Briefly explain each '
    'root cause you fixed.';

/// Universal one-tap actions for a project kind, in display order.
List<WorkspaceActionSpec> workspaceActionsFor(WorkspaceKind kind) {
  switch (kind) {
    case WorkspaceKind.android:
      return const [
        WorkspaceActionSpec(
          id: 'buildApk',
          label: 'Build APK',
          prompt:
              'Build the debug APK for this Android project using the '
              'build_apk tool. If the build fails, read the error output, '
              'fix the implicated source files, and build again until it '
              'succeeds. Summarize the APK path when done.',
        ),
        WorkspaceActionSpec(
            id: 'verify', label: 'Verify & fix', prompt: _verifyActionPrompt),
        WorkspaceActionSpec(
            id: 'debug', label: 'Debug with AI', prompt: _debugActionPrompt),
      ];
    case WorkspaceKind.flutter:
      return const [
        WorkspaceActionSpec(
            id: 'verify', label: 'Analyze & fix', prompt: _verifyActionPrompt),
        WorkspaceActionSpec(
            id: 'debug', label: 'Debug with AI', prompt: _debugActionPrompt),
      ];
    case WorkspaceKind.webNode:
      return const [
        WorkspaceActionSpec(id: 'preview', label: 'Preview', tabIndex: 3),
        WorkspaceActionSpec(
            id: 'verify', label: 'Verify & fix', prompt: _verifyActionPrompt),
        WorkspaceActionSpec(
          id: 'run',
          label: 'Run dev server',
          prompt:
              'Install dependencies if node_modules is missing (npm '
              'install), then start the dev server in the background '
              'with run_command and confirm it responds. Tell me the '
              'URL to preview.',
        ),
        WorkspaceActionSpec(
            id: 'debug', label: 'Debug with AI', prompt: _debugActionPrompt),
      ];
    case WorkspaceKind.python:
      return const [
        WorkspaceActionSpec(
            id: 'verify', label: 'Verify & fix', prompt: _verifyActionPrompt),
        WorkspaceActionSpec(
          id: 'run',
          label: 'Run program',
          prompt:
              'Run this Python project with run_command (find the entry '
              'point first — main.py or the module the README names). '
              'Fix any runtime errors you hit and run it again until it '
              'works.',
        ),
        WorkspaceActionSpec(
            id: 'debug', label: 'Debug with AI', prompt: _debugActionPrompt),
      ];
    case WorkspaceKind.staticWeb:
      return const [
        WorkspaceActionSpec(id: 'preview', label: 'Preview', tabIndex: 3),
        WorkspaceActionSpec(
            id: 'verify', label: 'Verify & fix', prompt: _verifyActionPrompt),
        WorkspaceActionSpec(
            id: 'debug', label: 'Debug with AI', prompt: _debugActionPrompt),
      ];
    case WorkspaceKind.documents:
      return const [
        WorkspaceActionSpec(
          id: 'report',
          label: 'Make report',
          prompt:
              'Read the documents in this workspace with read_document '
              '(page through each one fully with start_offset), do the '
              'work the documents ask for, then create a polished '
              'report file with make_document (PDF + DOCX). Give the '
              'report a clear name and summarize it for me.',
        ),
        WorkspaceActionSpec(
          id: 'summarize',
          label: 'Summarize docs',
          prompt:
              'Summarize every document in this workspace: read_document '
              'each file completely (follow the offsets until the end), '
              'then write summary.md with the key points, important '
              'numbers, dates and action items, organized by document.',
        ),
      ];
    case WorkspaceKind.blank:
      return const [
        WorkspaceActionSpec(
            id: 'debug', label: 'Debug with AI', prompt: _debugActionPrompt),
        WorkspaceActionSpec(id: 'preview', label: 'Preview', tabIndex: 3),
      ];
  }
}

/// One-line capability summary injected into the agent system prompt.
String workspaceCapabilitySummary(WorkspaceKind kind) {
  final actions =
      workspaceActionsFor(kind).map((a) => a.label).join(', ');
  return 'Detected project type: ${workspaceKindLabel(kind)}. '
      'Universal actions available to the user: $actions. '
      'Prefer the dedicated tools: detect_project (classify), '
      'build_apk (Android debug APK, long-running), verify_project '
      '(end-to-end check for web/python/flutter), rename_symbol and '
      'move_file (refactors). After any code change, verify the '
      'project and fix errors iteratively instead of stopping at the '
      'first failure. For document work (PDF/Word/Excel inputs or '
      'report deliverables): use read_document to extract text '
      '(paged by offset) and make_document to produce finished '
      'PDF/DOCX files in the workspace.';
}
