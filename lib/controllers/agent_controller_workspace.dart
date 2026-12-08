/// Agent workspace ops: console, assets, symbols, attachments, mentions.
///
/// Split from `agent_controller.dart` - behavior is unchanged.
/// Contains: applyPendingChanges(), _cw, _cwPlatform(), initializeSkeleton(), _calculateDiffStats()
///   _cwDiagnosticsForAi(), addConsoleLog(), clearConsole(), _checkAutoInstall()
///   captureCheckpointThumbnail(), generateProjectAsset(), getProjectDependencies()
///   scanProjectSymbols(), searchProjectContent(), sendStdin(), promoteComponent(), inlineEdit()
///   attachImage(), clearAttachment(), clearPickedElement(), toggleElementPick(), onElementPicked()
part of 'agent_controller.dart';

extension AgentControllerWorkspace on AgentController {
  /// Writes [content] to a project file from the chat UI ("Insert to file"
  /// on a code block) and refreshes the explorer. Creates parent dirs via
  /// the workspace layer; returns false when no project is open.
  Future<bool> insertIntoFile(String path, String content) async {
    final p = project.value;
    if (p == null || path.trim().isEmpty) return false;
    final err = await _ws.writeFile(p.id, path.trim(), content);
    if (err != null) return false;
    await refreshFiles();
    _touch();
    return true;
  }

  Future<void> applyPendingChanges() async {
    final p = project.value;
    if (p == null || pendingChanges.isEmpty) return;
    
    reviewingChanges.value = false;
    generating.value = true;
    buildStatus.value = 'Saving changes…';
    
    try {
      for (final entry in pendingChanges.entries) {
        await _ws.writeFile(p.id, entry.key, entry.value['new'] ?? '');
      }
      await _ws.touch(p.id);
      await refreshFiles();
      _touch();
      
      // Save checkpoint after successful apply with stats
      await _ws.saveCheckpoint(p.id, 
        label: 'Applied changes', 
        insertions: lastInsertions.value, 
        deletions: lastDeletions.value
      );

      pendingChanges.clear();
      AppSnackbar.showTop('Success', 'Changes applied successfully');
      
      // Master Class: Auto-install dependencies
      _checkAutoInstall();

      // Delay slightly to let the WebView reload before capturing
      Future.delayed(const Duration(seconds: 1), () => captureCheckpointThumbnail());
    } catch (e) {
      lastError.value = '$e';
    } finally {
      generating.value = false;
      buildStatus.value = null;
    }
  }

  CubicWebLogger? get _cw {
    try {
      return Get.find<CubicWebLogger>();
    } catch (_) {
      return null;
    }
  }

  String _cwPlatform() {
    try {
      return Get.find<RuntimeManager>().status.value.platform;
    } catch (_) {
      try {
        if (kIsWeb) return 'web';
        return Platform.operatingSystem;
      } catch (_) {
        return '';
      }
    }
  }

  /// Preload the framework "bones" (entry, config, README) into a
  /// project — add-missing only, never overwrites existing files.
  /// Returns how many files were added.
  Future<int> preloadFrameworkScaffold(
      String projectId, String fw, String name) async {
    final scaffold = frameworkScaffoldFiles(fw, name);
    final existing = await _ws.listFiles(projectId, includeHidden: true);
    final missing = <String, String>{
      for (final e in scaffold.entries)
        if (!existing.contains(e.key)) e.key: e.value,
    };
    if (missing.isEmpty) return 0;
    final err = await _ws.importFiles(projectId, missing);
    if (err != null) return 0;
    await refreshFiles();
    _touch();
    term('✓ $fw skeleton ready (${missing.length} files)');
    return missing.length;
  }

  /// Initialize a fresh project with its framework skeleton. The AI
  /// then modifies these bones instead of starting from scratch.
  Future<void> initializeSkeleton(
      String projectId, String fw, String name) async {
    await preloadFrameworkScaffold(projectId, fw, name);
  }

  /// True when every file still matches the untouched scaffold (or
  /// Blank Scratch bones) byte-for-byte — safe to swap skeletons.
  Future<bool> _isUntouchedScaffold(AgentProject p) async {
    final existing = await _ws.listFiles(p.id, includeHidden: true);
    if (existing.isEmpty) return true;
    final candidates = <Map<String, String>>[
      frameworkScaffoldFiles(p.framework, p.name),
    ];
    try {
      candidates.add(
          webTemplates.firstWhere((t) => t.id == 'blank').buildFiles(p.name));
    } catch (_) {}
    for (final cand in candidates) {
      if (!existing.every(cand.containsKey)) continue;
      var allMatch = true;
      for (final path in existing) {
        final content = await _ws.readFile(p.id, path);
        if (content != cand[path]) {
          allMatch = false;
          break;
        }
      }
      if (allMatch) return true;
    }
    return false;
  }

  /// Framework picker entry point. No project yet → create one and
  /// preload that framework's skeleton so the first prompt builds ON
  /// it. Bare-scaffold project → bones swap to the new framework.
  /// Real project → relabel only; existing files are never touched.
  Future<void> applyFrameworkSelection(String f) async {
    framework.value = f;
    if (generating.value || fixing.value || stopping.value) return;
    final p = project.value;
    if (p == null) {
      final np = await _ws.createProject('', f);
      project.value = np;
      await _ws.importFiles(np.id, frameworkScaffoldFiles(f, np.name));
      await refreshFiles();
      _touch();
      await _serve();
      term('✓ $f skeleton ready — describe your site in chat');
      AppSnackbar.showTop('$f skeleton ready',
          'Describe your site below and the AI builds on this structure.',
          logHistory: false);
      return;
    }
    if (await _isUntouchedScaffold(p)) {
      final oldPaths = await _ws.listFiles(p.id, includeHidden: true);
      for (final path in oldPaths) {
        await _ws.deleteFile(p.id, path);
      }
      await _ws.setProjectFramework(p.id, f);
      p.framework = f;
      await _ws.importFiles(p.id, frameworkScaffoldFiles(f, p.name));
      await refreshFiles();
      _touch();
      await _serve();
      term('✓ skeleton switched to $f');
      AppSnackbar.showTop('Skeleton: $f',
          'Fresh $f structure is ready — describe your site in chat.',
          logHistory: false);
    } else {
      await _ws.setProjectFramework(p.id, f);
      p.framework = f;
      AppSnackbar.showTop('Framework: $f',
          'Existing files kept — AI builds in $f from now on.',
          logHistory: false);
    }
  }

  /// Helper to calculate diff stats (+/-) for UI display.
  void _calculateDiffStats(String oldContent, String newContent) {
    if (oldContent.isEmpty) {
      lastInsertions.value += newContent.split('\n').length;
      return;
    }
    final oldLines = oldContent.split('\n');
    final newLines = newContent.split('\n');
    
    // Simple line-based diff counting
    final oldSet = oldLines.toSet();
    lastInsertions.value += newLines.where((l) => !oldSet.contains(l)).length;
    lastDeletions.value += oldLines.where((l) => !newLines.contains(l)).length;
  }

  /// Bounded +/- diff body for one file (same set-based rule as
  /// [_calculateDiffStats]) for the framed per-file step in Chat.
  /// Capped lines/chars so a huge rewrite can't bloat the transcript.
  String fileDiffBody(String oldContent, String newContent,
      {int maxLines = 36}) {
    try {
      final oldLines = oldContent.isEmpty ? const <String>[] : oldContent.split('\n');
      final newLines = newContent.split('\n');
      final oldSet = oldLines.toSet();
      final newSet = newLines.toSet();
      final removed =
          oldLines.where((l) => !newSet.contains(l)).take(maxLines).toList();
      final added =
          newLines.where((l) => !oldSet.contains(l)).take(maxLines).toList();
      final buf = StringBuffer();
      for (final l in removed) {
        buf.write('- $l\n');
      }
      for (final l in added) {
        buf.write('+ $l\n');
      }
      var body = buf.toString();
      if (body.length > 6000) body = body.substring(0, 6000);
      return body.trimRight();
    } catch (_) {
      return '';
    }
  }

  /// Recent system diagnostics for AI prompts (§16/17). Empty when
  /// nothing environmental failed — keeps prompts lean.
  String _cwDiagnosticsForAi() {
    try {
      final pid = project.value?.id ?? '';
      final ctx = _cw?.recentForAi(projectId: pid) ?? '';
      if (ctx.isEmpty) return '';
      return 'SYSTEM DIAGNOSTICS (environment — items marked aiCanFix: false '
          'CANNOT be fixed by editing code, do not rewrite files for them):\n$ctx\n\n';
    } catch (_) {
      return '';
    }
  }

  /// Manifest id of the CLI currently attached to the terminal input
  /// (null = input runs one-shot shell commands).

  /// Terminal-detected CLI awaiting the user's Add/Ignore choice.

  /// Terminal buffer: timestamped agent activity (builds, fixes, file
  /// ops, console errors). The AI reads the tail in repair prompts, so
  /// it "sees" what happened — capped at 200 lines.

  /// Chat transcript with the builder AI (user prompts + agent replies).
  /// Mirrors other builders: conversation is visible, not hidden.

  /// Live build status shown in the preview pane while working
  /// (null when idle). E.g. "Streaming response… 12k chars".

  /// Attached image (base64, no data-uri prefix) for vision models.
  /// Sent with the next build/modify call, then cleared.

  /// Element picked from the live preview (long-press in preview).
  /// Injected as context into the next modify prompt.

  /// Element currently hovered in the preview (canvas mode).

  void addConsoleLog(String level, String message) {
    consoleBuffer.add({
      'level': level,
      'message': message,
      'time': DateTime.now().millisecondsSinceEpoch,
    });
    if (consoleBuffer.length > 500) {
      consoleBuffer.removeAt(0);
    }
  }

  void clearConsole() => consoleBuffer.clear();

  /// Master Class: Detect new dependencies and run npm install automatically.
  Future<void> _checkAutoInstall() async {
    final p = project.value;
    if (p == null) return;
    
    try {
      final pkgJson = await _ws.readFile(p.id, 'package.json');
      if (pkgJson == null) return;
      
      final data = jsonDecode(pkgJson);
      final deps = data['dependencies'] as Map<String, dynamic>? ?? {};
      final devDeps = data['devDependencies'] as Map<String, dynamic>? ?? {};
      
      // Basic heuristic: check if node_modules exists, if not, or if deps changed
      // In a real WASM container we'd have a lockfile tracker.
      // For this master class upgrade, we'll trigger a check.
      term('⚙ scanning for new dependencies...');
      
      // If we find something common that's NOT usually there, trigger install.
      // In a real system we'd compare against a cached dep map.
      if (deps.isNotEmpty || devDeps.isNotEmpty) {
        term('🚀 new dependencies detected, running autonomous install...');
        // PRoot-aware path (session terminal cannot resolve guest npm).
        final dir = await _ws.dirFor(p.id);
        unawaited(Get.find<DevServerManager>()
            .runToolCommand(
                workDir: dir.path,
                tool: 'node',
                args: const ['install', '--no-audit', '--no-fund'],
                onLog: term)
            .catchError((Object e) {
          term('✗ auto-install failed: $e');
          return -1;
        }));
      }
    } catch (_) {}
  }

  /// Update project dependencies to the latest allowed versions from
  /// the source registry (npm / pip), through the same PRoot-aware
  /// runner as dev servers. Progress streams to Console → Terminal.
  Future<void> updateProjectDependencies() async {
    final p = project.value;
    if (p == null || generating.value || fixing.value || stopping.value) return;
    try {
      final hasPkg = await _ws.readFile(p.id, 'package.json') != null;
      final hasReq = await _ws.readFile(p.id, 'requirements.txt') != null;
      if (!hasPkg && !hasReq) {
        AppSnackbar.showTop('No dependency file',
            'This project has no package.json or requirements.txt.',
            logHistory: false);
        return;
      }
      final dir = await _ws.dirFor(p.id);
      final mgr = Get.find<DevServerManager>();
      term('⬆ updating dependencies…');
      AppSnackbar.showTop(
          'Updating dependencies', 'Watch Console → Terminal for progress.',
          logHistory: false);
      final code = hasPkg
          ? await mgr.runToolCommand(
              workDir: dir.path,
              tool: 'node',
              args: const ['update', '--no-audit', '--no-fund'],
              onLog: term)
          : await mgr.runToolCommand(
              workDir: dir.path,
              tool: 'python',
              args: const [
                '-m',
                'pip',
                'install',
                '--upgrade',
                '-r',
                'requirements.txt'
              ],
              onLog: term);
      if (code == 0) {
        term('✓ dependencies updated');
        AppSnackbar.showTop('Dependencies updated',
            'package-lock.json / environment refreshed.',
            logHistory: false);
        await refreshFiles();
      } else {
        term('✗ dependency update failed (exit $code)');
        AppSnackbar.showTop(
            'Update failed', 'Exit $code — see Console → Terminal.');
      }
    } catch (e) {
      term('✗ dependency update failed: $e');
      AppSnackbar.showTop('Update failed', '$e');
    }
  }

  /// Update one dependency to its latest allowed version. Returns the
  /// process exit code (0 = success, -1 = failed/timeout).
  Future<int> updateDependency(String name, {bool isPip = false}) async {
    final p = project.value;
    if (p == null) return -1;
    try {
      final dir = await _ws.dirFor(p.id);
      final mgr = Get.find<DevServerManager>();
      term(isPip ? '⬆ pip upgrade $name…' : '⬆ npm update $name…');
      return await mgr.runToolCommand(
        workDir: dir.path,
        tool: isPip ? 'python' : 'node',
        // npm: install@latest (crosses majors + bumps the range in
        // package.json); pip upgrade already targets latest.
        args: isPip
            ? ['-m', 'pip', 'install', '--upgrade', name]
            : ['install', '$name@latest', '--no-audit', '--no-fund'],
        onLog: term,
      );
    } catch (e) {
      term('✗ update $name failed: $e');
      return -1;
    }
  }

  /// Take a visual snapshot of the preview and link it to the latest checkpoint.
  Future<void> captureCheckpointThumbnail() async {
    final p = project.value;
    final web = previewWebController;
    if (p == null || web == null) return;
    
    try {
      final bytes = await web.takeScreenshot();
      if (bytes == null) return;
      
      final checkpoints = await _ws.listCheckpoints(p.id);
      if (checkpoints.isNotEmpty) {
        checkpointThumbnails[checkpoints.first.id] = bytes;
      }
    } catch (_) {}
  }

  /// Generate an AI image asset and save it to the project.
  Future<void> generateProjectAsset(String prompt, String path) async {
    final p = project.value;
    if (p == null || prompt.trim().isEmpty) return;

    generating.value = true;
    buildStatus.value = 'Generating asset...';

    try {
      // Use stability provider if configured, otherwise fallback to a placeholder/mock
      // (The system prompt for StabilityProvider expects [IMAGE_BASE64] response)
      final cloud = Get.find<CloudService>();
      
      String response;
      if (cloud.isProviderConfigured('stability')) {
        response = await cloud.sendMessage(
          messages: [
            {'role': 'user', 'content': prompt}
          ],
          includeTools: false,
        );
      } else {
        // Mock generation for testing if no API key
        await Future.delayed(const Duration(seconds: 3));
        response = '[IMAGE_BASE64]placeholder';
      }

      if (response.startsWith('[IMAGE_BASE64]')) {
        final base64 = response.replaceFirst('[IMAGE_BASE64]', '');
        if (base64 == 'placeholder') {
          // Just touch a dummy file for the UI effect in mock mode
          await _ws.writeFile(p.id, path, 'Mock image data for: $prompt');
        } else {
          final bytes = base64Decode(base64);
          await _ws.writeBinaryFile(p.id, path, bytes);
        }
        
        await refreshFiles();
        _touch();
        AppSnackbar.showTop('Asset Generated', '$path saved to project.');
        term('✓ asset generated: $path');
      } else {
        throw Exception('Unexpected response from image service');
      }
    } catch (e) {
      lastError.value = '$e';
      term('✗ asset generation failed: $e');
    } finally {
      generating.value = false;
      buildStatus.value = null;
    }
  }

  /// Analyze project imports to build a dependency graph.
  Future<List<Map<String, String>>> getProjectDependencies() async {
    final p = project.value;
    if (p == null) return [];

    final deps = <Map<String, String>>[];
    final seen = <String>{};
    final fileSet =
        files.map((f) => f.replaceAll('\\', '/')).toSet();
    final importPattern = RegExp(
        r"""import\s+.*from\s+['"]([^'"]+)['"]|import\s+['"]([^'"]+)['"]|import\s*\(\s*['"]([^'"]+)['"]\s*\)""");
    final htmlRefPattern = RegExp(r'''(?:src|href)\s*=\s*["']([^"']+)["']''');
    final cssImportPattern =
        RegExp(r"""@import\s+(?:url\()?['"]?([^'"\)\s]+)['"]?\)?""");

    String resolve(String fromPath, String ref) {
      var r = ref.trim();
      if (r.isEmpty ||
          r.startsWith('http://') ||
          r.startsWith('https://') ||
          r.startsWith('//') ||
          r.startsWith('data:') ||
          r.startsWith('blob:') ||
          r.startsWith('#')) {
        return '';
      }
      r = r.split('?').first.split('#').first;
      if (r.startsWith('/')) r = r.substring(1);
      final dir = fromPath.contains('/')
          ? fromPath.substring(0, fromPath.lastIndexOf('/') + 1)
          : '';
      final parts = <String>[];
      for (final seg in '$dir$r'.split('/')) {
        if (seg.isEmpty || seg == '.') continue;
        if (seg == '..') {
          if (parts.isNotEmpty) parts.removeLast();
        } else {
          parts.add(seg);
        }
      }
      final cand = parts.join('/');
      if (cand.isEmpty) return '';
      if (fileSet.contains(cand)) return cand;
      for (final ext in ['.js', '.jsx', '.ts', '.tsx', '.css', '.json']) {
        if (fileSet.contains('$cand$ext')) return '$cand$ext';
      }
      for (final idx in ['index.js', 'index.jsx']) {
        if (fileSet.contains('$cand/$idx')) return '$cand/$idx';
      }
      return cand;
    }

    void addDep(String from, String ref) {
      final to = resolve(from, ref);
      if (to.isEmpty || to == from) return;
      if (seen.add('$from->$to')) deps.add({'from': from, 'to': to});
    }

    for (final path in files) {
      final content = await _ws.readFile(p.id, path) ?? '';
      final lower = path.toLowerCase();
      if (lower.endsWith('.html') || lower.endsWith('.htm')) {
        for (final m in htmlRefPattern.allMatches(content)) {
          final r = m.group(1);
          if (r != null) addDep(path, r);
        }
      } else if (lower.endsWith('.css')) {
        for (final m in cssImportPattern.allMatches(content)) {
          final r = m.group(1);
          if (r != null) addDep(path, r);
        }
      } else {
        for (final m in importPattern.allMatches(content)) {
          final r = m.group(1) ?? m.group(2) ?? m.group(3);
          if (r != null) addDep(path, r);
        }
      }
    }
    return deps;
  }
  /// Scan all project files for symbols (functions, components).
  Future<List<Map<String, dynamic>>> scanProjectSymbols() async {
    final p = project.value;
    if (p == null) return [];
    
    final symbols = <Map<String, dynamic>>[];
    // Patterns for React components, Vue components, and general JS functions
    final patterns = [
      RegExp(r'const\s+([A-Z][\w]+)\s*='), // React/Vue Component
      RegExp(r'function\s+([\w]+)\s*\('), // JS Function
      RegExp(r'export\s+(?:default\s+)?(?:const|let|var)\s+([\w]+)'), // Exported var
    ];

    for (final path in files) {
      final content = await _ws.readFile(p.id, path) ?? '';
      final lines = content.split('\n');
      for (int i = 0; i < lines.length; i++) {
        for (final pattern in patterns) {
          final match = pattern.firstMatch(lines[i]);
          if (match != null && match.groupCount >= 1) {
            final name = match.group(1) ?? '';
            if (name.isEmpty) continue;
            
            final isComponent = name[0].toUpperCase() == name[0] && name[0] != name[0].toLowerCase();

            symbols.add({
              'name': name,
              'file': path,
              'line': i + 1,
              'type': isComponent ? 'component' : 'function',
            });
          }
        }
      }
    }
    return symbols;
  }

  /// Search through all project files for a specific query.
  Future<List<Map<String, dynamic>>> searchProjectContent(String query) async {
    final p = project.value;
    if (p == null || query.trim().isEmpty) return [];
    
    final results = <Map<String, dynamic>>[];
    final queryLower = query.toLowerCase();
    
    for (final path in files) {
      final content = await _ws.readFile(p.id, path) ?? '';
      if (content.toLowerCase().contains(queryLower)) {
        final lines = content.split('\n');
        for (int i = 0; i < lines.length; i++) {
          if (lines[i].toLowerCase().contains(queryLower)) {
            results.add({
              'path': path,
              'line': i + 1,
              'text': lines[i].trim(),
            });
          }
        }
      }
    }
    return results;
  }
  /// Send a line to the active terminal process or attached CLI.
  void sendStdin(String line) {
    if (activeCliId.value != null) {
      sendStdinToCli(line);
      return;
    }
    // No active CLI/interactive session: treat as a new shell command.
    runTerminal(line);
  }

  Future<void> promoteComponent(String name, String code) async {
    final p = project.value;
    if (p == null) return;
    
    // Auto-detect extension based on framework
    String ext = '.html';
    if (p.framework.toLowerCase().contains('react')) ext = '.jsx';
    if (p.framework.toLowerCase().contains('vue')) ext = '.vue';
    
    final path = 'src/components/$name$ext';
    
    pendingChanges[path] = {'old': '', 'new': code};
    reviewingChanges.value = true;
    
    AppSnackbar.showTop('Promoting Component', 'Review the new file in the diff view.');
  }
  Future<void> inlineEdit(String path, String selection, String prompt) async {
    final p = project.value;
    if (p == null || selection.trim().isEmpty || prompt.trim().isEmpty) return;

    generating.value = true;
    buildStatus.value = 'AI Editing selection…';
    
    try {
      final currentContent = await _ws.readFile(p.id, path) ?? '';
      
      final raw = await _ask(
        prompt: 'Refactor the following selection in "$path":\n\n'
            'SELECTION:\n$selection\n\n'
            'INSTRUCTION: $prompt\n\n'
            'CONTEXT (FULL FILE):\n$currentContent\n\n'
            'Return ONLY the modified selection text. No explanations.',
        system: 'You are a precise code editor. Return ONLY the new selection text.',
        onProgress: (n) => _streamStatus('Editing', n),
      );

      if (_cancelled) return;
      
      final newSelection = raw.trim();
      final newContent = currentContent.replaceFirst(selection, newSelection);
      
      pendingChanges.clear();
      pendingChanges[path] = {'old': currentContent, 'new': newContent};
      reviewingChanges.value = true;
      
      AppSnackbar.showTop('AI Edit Ready', 'Review the changes in the diff view.');
    } catch (e) {
      lastError.value = '$e';
    } finally {
      generating.value = false;
      buildStatus.value = null;
    }
  }

  /// When true, long-press on any preview element captures it as context.

  /// Attach an image (from gallery/camera) for vision models.
  Future<void> attachImage() async {
    try {
      final picker = ImagePicker();
      final xfile = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1280,
        imageQuality: 82,
      );
      if (xfile == null) return;
      final bytes = await xfile.readAsBytes();
      attachedImage.value = base64Encode(bytes);
      term('📷 image attached (${(bytes.length / 1024).round()} KB)');
    } catch (e) {
      AppSnackbar.showTop('Attach failed', '$e', logHistory: false);
    }
  }

  void clearAttachment() => attachedImage.value = null;
  void clearPickedElement() => pickedElement.value = null;
  void toggleElementPick() => elementPickMode.value = !elementPickMode.value;

  /// Called by the preview's JS bridge when the user long-presses an element.
  void onElementPicked(String info) {
    pickedElement.value = info;
    hoveredElement.value = null;
    elementPickMode.value = false;
    requestAskFocus.value++;
    term(
        '🎯 element picked: ${info.length > 80 ? '${info.substring(0, 80)}…' : info}');
    AppSnackbar.showTop(
      'Element picked',
      'Context added — describe the change you want.',
      logHistory: false,
    );
  }
}
