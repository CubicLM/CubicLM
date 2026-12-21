/// CubicWeb Builder feature file: agent_controller_project_files
part of '../agent_controller.dart';
/// Project file refresh, rename/fork, preview shot, newProject.
extension AgentControllerProjectFiles on AgentController {
  Future<void> refreshFiles() async {
    final p = project.value;
    if (p == null) {
      files.clear();
      projectSizeKb.value = 0.0;
      return;
    }
    final list = await _ws.listFiles(p.id);
    files.assignAll(list);
    
    // Calculate project size
    double totalBytes = 0;
    final dir = await _ws.dirFor(p.id);
    for (final f in list) {
      try {
        final file = File('${dir.path}/$f');
        if (await file.exists()) {
          totalBytes += await file.length();
        }
      } catch (_) {}
    }
    projectSizeKb.value = totalBytes / 1024;
  }

  /// Call after manual file ops (save/rename/add/delete) so the explorer
  /// list AND the preview both refresh. Clears a stale console error —
  /// a hand fix likely resolved it.
  Future<void> notifyFilesChanged() async {
    await refreshFiles();
    consoleError.value = null;
    _touch();
  }

  Future<void> renameProject(String name) async {
    final p = project.value;
    if (p == null || name.trim().isEmpty) return;
    await _ws.renameProject(p.id, name);
    p.name = name.trim();
    project.refresh();
  }

  /// Fork the current project into a copy and open it.
  Future<void> forkProject() async {
    final p = project.value;
    if (p == null || generating.value || fixing.value || stopping.value) return;
    try {
      buildStatus.value = 'Forking project…';
      final np = await _ws.forkProject(p.id);
      if (np == null) return;
      await openProject(np);
      AppSnackbar.showTop('Project forked', np.name, logHistory: false);
    } catch (e) {
      AppSnackbar.showTop('Fork failed', '$e', logHistory: false);
    } finally {
      if (buildStatus.value == 'Forking project…') buildStatus.value = null;
    }
  }

  /// Capture the live preview as PNG and attach it as vision context.
  Future<void> capturePreviewShot() async {
    final w = previewWebController;
    if (w == null || project.value == null) return;
    try {
      final bytes = await w.takeScreenshot();
      if (bytes == null || bytes.isEmpty) return;
      attachedImage.value = base64Encode(bytes);
      term('preview screenshot attached (${(bytes.length / 1024).round()} KB)');
      AppSnackbar.showTop(
        'Screenshot attached',
        'Describe what to change in the screenshot.',
        logHistory: false,
      );
    } catch (e) {
      AppSnackbar.showTop('Capture failed', '$e', logHistory: false);
    }
  }

  Future<String?> readFile(String path) async {
    final p = project.value;
    if (p == null) return null;
    return _ws.readFile(p.id, path);
  }

  Future<void> newProject() async {
    final rawTopic = topic.value.trim();
    if (rawTopic.isEmpty || generating.value) return;
    final t = expandBuilderSlashCommand(rawTopic);
    if (!_hasUsableModel()) {
      lastError.value = _noModelMessage;
      AppSnackbar.showTop('Model needed', _noModelMessage, logHistory: false);
      return;
    }
    // If plan mode is on, generate plan first instead of building directly.
    if (planMode.value) {
      await generatePlan();
      return;
    }
    // Framework guard (CW-PREVIEW-003): a Node framework with no Node
    // runtime produces an unpreviewable project. Offer static instead.
    var buildFramework = framework.value;
    if (frameworkNeedsNode(buildFramework)) {
      var nodeOk = false;
      try {
        nodeOk = (await Get.find<RuntimeManager>().refresh()).nodeAvailable;
      } catch (_) {}
      if (!nodeOk) {
        final choice = await Get.dialog<String>(
          AlertDialog(
            title: const Text('No Node.js on this device'),
            content: Text(
                '"$buildFramework" needs Node.js (`npm run dev`), which is not available here. Build as static single-file HTML instead so preview works?'),
            actions: [
              TextButton(
                onPressed: () => Get.back(result: null),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Get.back(result: 'node'),
                child: Text('Build $buildFramework anyway'),
              ),
              FilledButton(
                onPressed: () => Get.back(result: 'static'),
                child: const Text('Build static HTML'),
              ),
            ],
          ),
          barrierDismissible: false,
        );
        if (choice == null) return;
        if (choice == 'static') buildFramework = 'Single HTML';
      }
    }
    generating.value = true;
    _cancelled = false; stopping.value = false;
    lastError.value = null;
    consoleError.value = null;
    _autoRounds = 0;
    currentTraceId = newTraceId();
    transcript.clear();
    _say('user', rawTopic);
    _say('activity', '');
    buildStatus.value = 'Designing project…';
    term(
        '> build "${t.length > 60 ? '${t.substring(0, 60)}…' : t}" ($buildFramework)');
    _beginSteps();
    step('thinking', 'Planning $buildFramework project…');
    String? createdCp;
    try {
      final name = t.length > 40 ? '${t.substring(0, 40)}…' : t;
      final p = await _ws.createProject(name, buildFramework);
      project.value = p;
      // Persist the prompt NOW (before the long model call): if the
      // app is closed/killed mid-generation, the project exists in
      // Recent with this conversation instead of vanishing.
      _persistTranscript();

      // Preload the framework bones first — the AI modifies this
      // skeleton instead of inventing the project from scratch.
      await initializeSkeleton(p.id, buildFramework, p.name);
      createdCp = await _ws.saveCheckpoint(p.id, label: 'Skeleton ready');
      final skeletonCtx = await _projectContext(p.id, t);
      step('phase',
          'Scaffold ready — building on the $buildFramework skeleton');
      step('thinking',
          'Writing the site on the scaffold — only changed/new files will be returned');

      // AgentMode: tool loop builds on the scaffold file-by-file.
      if (agentMode.value) {
        await _captureAgentBefore(p);
        final ok = await runAgentBuild(
          p: p,
          prompt: 'Build this website with $buildFramework: $t\n\n'
              'A $buildFramework skeleton is already preloaded. Build ON it: '
              'explore with list_files/read_file, modify/extend existing '
              'files with edit_file/write_file, create new files/folders '
              'only where needed. Never write node_modules/ or lockfiles. '
              'Verify with run_command when possible, then summarize.',
          system: webSystemPrompt(
            framework: buildFramework,
            brandIdentity: brandIdentity,
            library: selectedLibrary.value,
            designSystem: selectedDesignSystem.value,
          ),
        );
        if (_cancelled) {
          try {
            await _ws.rollbackToCheckpoint(p.id, createdCp);
            await refreshFiles();
            _touch();
          } catch (_) {}
          term('■ build cancelled by user — rolled back');
          return;
        }
        if (ok) {
          agentBeforeFiles.clear();
          await refreshFiles();
          await _serve();
          _touch();
          step('done', 'Built with agent tools — preview live.');
          _snapshotActivity();
          final summary =
              '${_doneSummary('Built', files.toList())}\nTap a file to edit, or ask for changes below.';
          _say('assistant', summary, model: currentModelDisplayName());
          _markLastAssistantWithBuild();
          term('✓ build done — ${files.length} files, preview live');
          Future.delayed(const Duration(seconds: 1),
              () => captureCheckpointThumbnail());
          return;
        }
        agentBeforeFiles.clear();
        step('phase',
            'Agent produced no files — falling back to classic generation');
      }

      // Classic path: live research first (framed steps, cited
      // sources). Agent mode researches via its own tools instead.
      final research = agentMode.value ? '' : await collectResearch(t);
      if (_cancelled) {
        term('■ build cancelled by user');
        return;
      }
      final raw = await _ask(
        prompt: 'Build this website with $buildFramework: $t\n\n'
            'A $buildFramework skeleton is already preloaded in this project '
            '(entry files, config, README — see CURRENT SKELETON FILES below). '
            'Build ON it: modify and extend the existing files, create new '
            'files/folders only where the site needs them, and return ONLY '
            'files you change or add (complete new contents for each). Keep '
            'the skeleton structure and config intact unless the design '
            'requires changes. Never output node_modules/ or lockfiles — '
            'dependencies install from package.json.\n\n'
            '${research.isEmpty ? '' : '$research\n\n'}'
            'CURRENT SKELETON FILES:\n$skeletonCtx',
        system: webSystemPrompt(
          framework: buildFramework, 
          brandIdentity: brandIdentity,
          library: selectedLibrary.value,
          designSystem: selectedDesignSystem.value,
        ),
        onProgress: (n) => _streamStatus('Writing project', n),
        onPartial: (buf) => unawaited(_flushPartial(buf, p.id)),
      );
      if (_cancelled) {
        // Live partial writes may already be on disk — roll back to
        // the preloaded skeleton so cancel leaves a clean starter.
        // (createdCp is definitely assigned here; the catch block below
        // keeps the null-safe variant.)
        try {
          await _ws.rollbackToCheckpoint(p.id, createdCp);
          await refreshFiles();
          _touch();
        } catch (_) {}
        term('■ build cancelled by user — rolled back');
        return;
      }
      buildStatus.value = 'Saving files…';
      final truncated = <String>[];
      final parsed = _parseChecked(raw, truncated);
      step('thinking',
          'Model replied with ${parsed.length} file(s) — saving them to the project');
      // Non-streaming providers never announce live writes; announce
      // each parsed file here (deduped against streaming announces).
      for (final f in parsed) {
        if (_announcedPaths.add(f.path)) {
          step('file', 'Writing ${f.path}…',
              path: f.path,
              diff: fileDiffBody('', f.content),
              ins: '${f.content.split('\n').length}');
        }
      }
      final err = await _ws
          .importFiles(p.id, {for (final f in parsed) f.path: f.content});
      if (err != null) {
        lastError.value = 'Some files failed: $err';
      }
      await refreshFiles();
      step('phase',
          'Validating ${parsed.length} written file(s) byte-for-byte, then starting the preview server');
      await _serve();
      // Integrity gate (§8): what landed on disk must equal what the
      // model emitted — byte-for-byte — plus hygiene scan.
      final fidelity = await _verifyWriteFidelity(
          p.id, {for (final f in parsed) f.path: f.content});
      _mergeTruncation(fidelity, truncated);
      if (fidelity.isNotEmpty) {
        _mergeIssues(previewIssues, fidelity);
        final blocking = previewIssues.where((i) => i.blocksPreview).toList();
        if (blocking.isNotEmpty) {
          previewDecision.value = routePreview(
              kind: previewKind.value,
              issues: previewIssues.toList(),
              nodeAvailable: true,
              cloudConfigured: cloudRuntime.isConfigured);
          term(
              '✗ source validation failed: ${blocking.map((i) => i.code).join(', ')}');
          _say('assistant',
              'Generated source validation failed — ${blocking.length} problem(s), not previewing blindly:\n${blocking.map((i) => '• ${i.message}').join('\n')}\nTap “Ask AI to Fix” and I’ll regenerate the broken files.');
        }
      }
      _touch();
      buildStatus.value = null;
      final builtPaths = [for (final f in parsed) f.path];
      step('done', 'Built ${builtPaths.length} files — preview live.');
      _snapshotActivity();
      final summary =
          '${_doneSummary('Built', builtPaths)}\nTap a file to edit, or ask for changes below.';
      _say('assistant', summary);
      _markLastAssistantWithBuild();
      term('✓ build done — ${files.length} files, preview live');
      Future.delayed(const Duration(seconds: 1), () => captureCheckpointThumbnail());
    } catch (e) {
      if (_cancelled) {
        term('■ build cancelled by user');
        return;
      }
      // Generation failed mid-stream: live partials may be on disk —
      // restore the empty just-created state (§7: never keep half files).
      final cp = createdCp;
      final p0 = project.value;
      if (cp != null && p0 != null) {
        try {
          await _ws.rollbackToCheckpoint(p0.id, cp);
          await refreshFiles();
          _touch();
          // Keep the project: it holds the scaffold + the saved user
          // prompt (persisted before the model call), so the user can
          // simply retry instead of losing the whole request.
        } catch (_) {}
      }
      lastError.value = '$e';
      term('✗ build failed: $e');
      step('error', 'Build failed — rolled back to the scaffold.');
      _snapshotActivity();
      _say('assistant',
          'That run failed ($e), but your project and prompt are saved with the starter scaffold. Send the same request again (or tap Retry on your message) to try once more.');
      _log('Project build failed', e);
    } finally {
      _clearStreaming();
      generating.value = false;
      buildStatus.value = null;
      _cancelled = false; stopping.value = false;
    }
  }
}
