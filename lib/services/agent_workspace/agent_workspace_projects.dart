part of '../agent_workspace.dart';

extension AgentWorkspaceProjects on AgentWorkspaceService {
  Future<AgentProject> createProject(String name, String framework) async {
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    final trimmed = name.trim();
    // Empty name → friendly auto-generated identity (quick-project parity).
    final quick = trimmed.isEmpty;
    final display = quick
        ? generateQuickProjectName(projects.map((p) => p.name).toSet())
        : trimmed;
    final p = AgentProject(
      id: id,
      name: display,
      framework: framework,
      updatedMs: DateTime.now().millisecondsSinceEpoch,
      quick: quick,
    );
    await (await dirFor(id)).create(recursive: true);
    projects.insert(0, p);
    await _save();
    return p;
  }

  /// Create a project pre-populated with starter template files.
  Future<AgentProject> createProjectFromTemplate(String name, String templateType) async {
    final proj = await createProject(name, templateType);
    final pid = proj.id;
    if (templateType == 'React ESM') {
      await writeFile(pid, 'index.html', '''<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <title>${proj.name}</title>
  <script src="https://cdn.tailwindcss.com"></script>
  <script src="https://esm.sh/react@18"></script>
  <script src="https://esm.sh/react-dom@18/client"></script>
</head>
<body class="bg-gray-900 text-white p-6">
  <div id="root"></div>
  <script type="module" src="src/main.jsx"></script>
</body>
</html>''');
      await writeFile(pid, 'src/App.jsx', '''import React from "https://esm.sh/react@18";

export default function App() {
  return (
    <div className="max-w-md mx-auto p-6 bg-gray-800 rounded-xl shadow-md">
      <h1 className="text-2xl font-bold text-indigo-400">${proj.name}</h1>
      <p className="mt-2 text-gray-300">React ESM Starter ready in CubicLM Workspace!</p>
    </div>
  );
}''');
      await writeFile(pid, 'src/main.jsx', '''import React from "https://esm.sh/react@18";
import { createRoot } from "https://esm.sh/react-dom@18/client";
import App from "./App.jsx";

createRoot(document.getElementById("root")).render(<App />);''');
    } else if (templateType == 'Flutter Web') {
      await writeFile(pid, 'lib/main.dart', '''import 'package:flutter/material.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('${proj.name}')),
        body: const Center(child: Text('Hello from CubicAgent Workspace!')),
      ),
    );
  }
}''');
    } else if (templateType == 'Python') {
      await writeFile(pid, 'main.py', '''def main():
    print("Hello from ${proj.name}!")


if __name__ == "__main__":
    main()
''');
      await writeFile(pid, 'README.md',
          '# ${proj.name}\n\nRun with `python3 main.py`.\n');
    } else if (templateType == 'Node') {
      await writeFile(pid, 'index.js',
          'console.log("Hello from ${proj.name}!");\n');
      await writeFile(pid, 'package.json', '''{
  "name": "${proj.name.toLowerCase().replaceAll(' ', '-')}",
  "version": "1.0.0",
  "private": true,
  "main": "index.js",
  "scripts": {
    "start": "node index.js",
    "test": "node --test"
  }
}
''');
    } else if (templateType == 'Android App') {
      // Full Gradle project from the CubicApp template set so the
      // universal build_apk tool (CubicAppBuildService staging) can
      // build it on-device with no extra setup.
      final templates = cubicAppTemplates();
      final blank = templates.firstWhere((t) => t.id == 'blank',
          orElse: () => templates.first);
      var slug = proj.name
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      if (slug.isEmpty) slug = 'app';
      if (RegExp(r'^[0-9]').hasMatch(slug)) slug = 'app_$slug';
      final appId = 'com.cubiclm.$slug';
      final files = buildCubicAppProject(
          template: blank, appId: appId, appName: proj.name);
      for (final e in files.entries) {
        await writeFile(pid, e.key, e.value);
      }
      await writeFile(pid, 'README.md',
          '# ${proj.name}\n\nAndroid app (package `$appId`).\n\nBuild the debug APK with the **Build APK** action above or the `build_apk` agent tool.\n');
    } else if (templateType == 'Blank') {
      await writeFile(pid, 'README.md',
          '# ${proj.name}\n\nBlank CubicAgent workspace. Ask the agent to build anything here — a website, an Android APK, scripts, refactors.\n');
      await writeFile(pid, 'AGENTS.md',
          '# Agent rules\n\n- Keep changes small and verified.\n- Run verify_project after changes and fix what it reports.\n');
    } else {
      await writeFile(pid, 'index.html', '''<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <title>${proj.name}</title>
  <link rel="stylesheet" href="styles.css">
</head>
<body>
  <h1>${proj.name}</h1>
  <script src="app.js"></script>
</body>
</html>''');
      await writeFile(pid, 'styles.css', 'body { font-family: sans-serif; padding: 20px; }');
      await writeFile(pid, 'app.js', 'console.log("${proj.name} loaded");');
    }
    return proj;
  }

  Future<void> touch(String projectId) async {
    final i = projects.indexWhere((p) => p.id == projectId);
    if (i < 0) return;
    projects[i].updatedMs = DateTime.now().millisecondsSinceEpoch;
    projects.sort((a, b) => b.updatedMs.compareTo(a.updatedMs));
    await _save();
  }

  Future<void> deleteProject(String projectId) async {
    projects.removeWhere((p) => p.id == projectId);
    await _save();
    try {
      final dir = await dirFor(projectId);
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {}
  }

  Future<void> renameProject(String projectId, String name) async {
    final i = projects.indexWhere((p) => p.id == projectId);
    if (i < 0 || name.trim().isEmpty) return;
    projects[i].name = name.trim();
    await _save();
  }

  /// Re-label a project's framework (builder stack switch). Files are
  /// untouched — callers decide whether to re-scaffold the bones.
  Future<void> setProjectFramework(String projectId, String framework) async {
    final i = projects.indexWhere((p) => p.id == projectId);
    if (i < 0 || framework.trim().isEmpty) return;
    projects[i].framework = framework.trim();
    projects[i].updatedMs = DateTime.now().millisecondsSinceEpoch;
    await _save();
  }

  // ── Chats (switcher parity) ────────────────────────────────────

  static String _chatsKey(String projectId) => 'agent_chats_$projectId';

  HiveService? get _hive =>
      Get.isRegistered<HiveService>() ? Get.find<HiveService>() : null;

  /// Load saved chats for a project, newest first. Never throws.
  Future<List<AgentChat>> loadChats(String projectId) async {
    try {
      final raw = _hive?.getSetting<List>(_chatsKey(projectId));
      final list = (raw ?? [])
          .whereType<Map>()
          .map(AgentChat.fromMap)
          .where((c) => c.id.isNotEmpty)
          .toList();
      list.sort((a, b) => b.updatedMs.compareTo(a.updatedMs));
      return list;
    } catch (_) {
      return [];
    }
  }

  /// Persist chats (capped at [AgentChat.maxPerProject]). Never throws.
  Future<void> saveChats(String projectId, List<AgentChat> chats) async {
    try {
      final sorted = chats.toList()
        ..sort((a, b) => b.updatedMs.compareTo(a.updatedMs));
      final capped = sorted.take(AgentChat.maxPerProject).toList();
      await _hive?.setSetting(
          _chatsKey(projectId), capped.map((c) => c.toMap()).toList());
    } catch (_) {}
  }

  /// Delete auto-named (quick) projects that have no files and no chats.
  /// Returns the number pruned. Never throws.
  Future<int> pruneEmptyProjects() async {
    var pruned = 0;
    try {
      for (final p in projects.where((p) => p.quick).toList()) {
        final files = await listFiles(p.id);
        if (files.isNotEmpty) continue;
        final chats = await loadChats(p.id);
        if (chats.isNotEmpty) continue;
        projects.removeWhere((q) => q.id == p.id);
        try {
          final dir = await dirFor(p.id);
          if (await dir.exists()) await dir.delete(recursive: true);
        } catch (_) {}
        pruned++;
      }
      if (pruned > 0) await _save();
    } catch (_) {}
    return pruned;
  }

  /// Fork: copy all files (except checkpoints) into a brand-new project.
  /// Returns the fork, or null when the source is gone.
  Future<AgentProject?> forkProject(String projectId) async {
    final i = projects.indexWhere((p) => p.id == projectId);
    if (i < 0) return null;
    final src = projects[i];
    final np = await createProject('${src.name} (fork)', src.framework);
    try {
      final srcDir = await dirFor(projectId);
      for (final f
          in await listFiles(projectId, includeHidden: true)) {
        if (f.startsWith('.checkpoints/')) continue;
        try {
          final bytes = await File('${srcDir.path}/$f').readAsBytes();
          await importFileBytes(np.id, f, bytes);
        } catch (_) {}
      }
      await saveCheckpoint(np.id, label: 'Forked from ${src.name}');
    } catch (_) {}
    return np;
  }

}
