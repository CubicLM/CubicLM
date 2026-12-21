/// CubicWeb Builder feature file: agent_controller_runtime
part of '../agent_controller.dart';

extension AgentControllerRuntime on AgentController {
  /// Read every project file into a path → content map (shared
  /// workspace: the SAME files the AI wrote, the terminal sees, and
  /// the preview serves — never a separate copy).
  Future<Map<String, String>> _projectContents(String projectId) async {
    final out = <String, String>{};
    for (final path in await _ws.listFiles(projectId)) {
      out[path] = await _ws.readFile(projectId, path) ?? '';
    }
    return out;
  }

  /// Route the project to its preview strategy, then serve.
  ///
  /// Static sites keep the exact previous behavior. Framework projects
  /// get a diagnosis + dev-server pipeline instead of being silently
  /// mis-served as static HTML (JSX never executes statically — that
  /// was the "unstyled HTML" preview bug).
  Future<void> _serve() async {
    final p = project.value;
    if (p == null) return;
    try {
      final dir = await _ws.dirFor(p.id);
      final contents = await _projectContents(p.id);
      final kind = detectProject(contents);
      previewKind.value = kind;
      final issues = validateProject(kind, contents);
      previewIssues.assignAll(issues);
      // Fresh serve = fresh page load: drop stale runtime errors from
      // previous loads (e.g. mid-stream partial writes). Real errors
      // in the new load re-report via onConsoleError.
      consoleError.value = null;

      if (!projectNeedsDevServer(kind)) {
        previewSteps.assignAll([
          PreviewStep('Detect project', 'ok', projectKindLabel(kind)),
          const PreviewStep('Validate', 'ok', 'entry present'),
          const PreviewStep('Preview', 'ok', 'static server'),
        ]);
        previewDecision.value = routePreview(
            kind: kind,
            issues: issues,
            nodeAvailable: true,
            cloudConfigured: cloudRuntime.isConfigured);
        previewUrl.value = await _preview.start(p.id, dir.path);
        devServerUrl.value = null;
        return;
      }

      // Framework path: validate first, then runtime.
      final steps = <PreviewStep>[
        PreviewStep('Detect project', 'ok', projectKindLabel(kind)),
      ];
      final blocking = issues.where((i) => i.blocksPreview).toList();
      if (blocking.isNotEmpty) {
        steps.add(
            PreviewStep('Validate', 'fail', '${blocking.length} blocker(s)'));
        steps.add(const PreviewStep('Preview', 'fail', 'blocked'));
        previewSteps.assignAll(steps);
        previewDecision.value = routePreview(
            kind: kind,
            issues: issues,
            nodeAvailable: false,
            cloudConfigured: cloudRuntime.isConfigured);
        term('✗ preview blocked: ${blocking.map((i) => i.code).join(', ')}');
        _say('assistant',
            'I generated a ${projectKindLabel(kind)} project, but ${blocking.length} structural problem(s) block preview:\n${blocking.map((i) => '• ${i.message}').join('\n')}\nTap “Ask AI to Fix” in the preview pane and I’ll repair them.');
        // Keep the static fallback servable ONLY when a root index.html
        // exists — otherwise the WebView lands on the 404 page and
        // looks broken. Diagnosis card explains the real state.
        final hasRootIndex = contents.keys.any(
            (k) => k.replaceAll('\\', '/').toLowerCase() == 'index.html');
        previewUrl.value =
            hasRootIndex ? await _preview.start(p.id, dir.path) : null;
        devServerUrl.value = null;
        return;
      }
      steps.add(const PreviewStep('Validate', 'ok', 'structure clean'));

      final rt = Get.find<RuntimeManager>();
      final st = await rt.refresh();
      // Android's Node/Python/PHP live inside the PRoot guest, not on the
      // host PATH — that fallback counts as a usable runtime too.
      final adapter = runtimeFor(kind);
      final prootReady = adapter.tool != 'node'
          ? true
          : (st.nodeAvailable || await ProotProcessRunner.isAvailable());
      if (!prootReady) {
        steps.add(const PreviewStep('Runtime', 'fail', 'Node.js missing'));
        steps.add(const PreviewStep('Preview', 'fail', 'needs runtime'));
        previewSteps.assignAll(steps);
        previewDecision.value = routePreview(
            kind: kind,
            issues: issues,
            nodeAvailable: false,
            cloudConfigured: cloudRuntime.isConfigured);
        term('✗ preview needs Node.js — runtime unavailable (${st.platform})');
        try {
          _cw?.log(
            severity: CwSeverity.error,
            category: CwCategory.preview,
            component: 'PREVIEW',
            errorCode: CwCodes.frameworkNeedsRuntime,
            title:
                '${CwCodes.titles[CwCodes.frameworkNeedsRuntime]} (${projectKindLabel(kind)})',
            message:
                'The project is a ${projectKindLabel(kind)} project and needs Node.js (`npm run dev`), which is unavailable on ${st.platform}. The source may be valid — AI code changes cannot fix this.',
            operation: 'preview-serve',
            projectId: p.id,
            traceId: currentTraceId,
            platform: st.platform,
            runtime: st.deviceAbi,
            aiCanFix: false,
            fallbackAvailable: 'USE_CLOUD_RUNTIME',
          );
        } catch (_) {}
        _say(
            'assistant',
            'This is a ${projectKindLabel(kind)} project — it needs Node.js (`npm run dev`), which is not available on this device. '
                'Static serving cannot execute JSX, so the preview would only show unstyled HTML. '
                'Use “Recheck” after installing a runtime, “Cloud” if configured, or export the ZIP and run it where Node exists.');
        final hasRootIndex = contents.keys.any(
            (k) => k.replaceAll('\\', '/').toLowerCase() == 'index.html');
        previewUrl.value =
            hasRootIndex ? await _preview.start(p.id, dir.path) : null;
        devServerUrl.value = null;
        return;
      }
      steps.add(adapter.tool == 'node'
          ? PreviewStep('Runtime', 'ok', 'node ${st.nodeVersion}'.trim())
          : PreviewStep(
              'Runtime', '…', '${adapter.tool} via dev server'));
      previewSteps.assignAll(steps);
      previewDecision.value = routePreview(
          kind: kind,
          issues: issues,
          // nodeAvailable is the "runtime for this kind is present"
          // signal per-tool: only Node kinds can claim it here.
          nodeAvailable: adapter.tool == 'node',
          cloudConfigured: cloudRuntime.isConfigured);
      // Auto-start the dev server and point preview at the REAL url.
      await startDevServer();
    } catch (_) {
      previewUrl.value = null;
    }
  }

  /// Start (or reuse) the dev server and point the preview at it.
  /// Surfaces specific errors — never a generic dead preview.
  Future<void> startDevServer() async {
    final p = project.value;
    if (p == null || devServerStarting.value) return;
    devServerStarting.value = true;
    buildStatus.value = 'Starting dev server…';
    try {
      final dir = await _ws.dirFor(p.id);
      final mgr = Get.find<DevServerManager>();
      final session = await mgr.start(
        projectId: p.id,
        workDir: dir.path,
        kind: previewKind.value,
        onLog: term,
        onUnexpectedExit: (pid, code) => _onDevServerCrashed(pid, code),
      );
      devServerUrl.value = session.url;
      previewUrl.value = session.url;
      _touch();
      // Recovery story (§41): a live server after a blocking runtime
      // issue is worth one INFO event, not silence.
      try {
        _cw?.log(
          severity: CwSeverity.info,
          category: CwCategory.preview,
          component: 'DEV_SERVER',
          title: 'Development server started',
          message:
              '${session.runtime.label} dev server live at ${session.url} (port ${session.port ?? '?'}).',
          operation: 'npm run dev',
          projectId: p.id,
          traceId: currentTraceId,
          platform: _cwPlatform(),
          aiCanFix: true,
          fallbackUsed: 'LOCAL_RUNTIME',
        );
      } catch (_) {}
      final steps = previewSteps.toList()
        ..removeWhere((s) => s.label == 'Preview' || s.label == 'Server');
      steps.add(const PreviewStep('Deps', 'ok', 'node_modules ready'));
      steps.add(PreviewStep('Server', 'ok', session.url));
      steps.add(const PreviewStep('Preview', 'ok', 'live dev server'));
      previewSteps.assignAll(steps);
      term('✓ preview → live dev server ${session.url}');
      _say('assistant',
          'Dev server is live — the preview now shows the real running app.');
    } on DevServerException catch (e) {
      term('✗ dev server: ${e.message}');
      // Structured mapping (§18): dependency-flavored failures return
      // null and stay on the AI path; the rest become System Logs.
      try {
        final code = devServerCodeToCw(e.code, e.message);
        if (code != null) {
          final cls = classifyFailure(
              command: 'npm run dev',
              stderr: e.message,
              platform: _cwPlatform());
          _cw?.log(
            severity: CwSeverity.error,
            category: cls.category,
            component: 'DEV_SERVER',
            errorCode: code,
            title: CwCodes.titleFor(code),
            message: e.message,
            operation: 'npm run dev',
            projectId: p.id,
            traceId: currentTraceId,
            platform: _cwPlatform(),
            aiCanFix: false,
            fallbackAvailable: cls.fallbackAvailable.isEmpty
                ? 'USE_CLOUD_RUNTIME'
                : cls.fallbackAvailable,
          );
          term('■ $code — ${CwCodes.titleFor(code)} (see System Logs)');
        }
      } catch (_) {}
      final steps = previewSteps.toList()
        ..removeWhere((s) => s.label == 'Preview' || s.label == 'Server');
      steps.add(PreviewStep('Server', 'fail', e.code));
      steps.add(const PreviewStep('Preview', 'fail', 'server did not start'));
      previewSteps.assignAll(steps);
      lastError.value = e.message;
      _say('assistant', 'The dev server could not start: ${e.message}');
    } catch (e) {
      term('✗ dev server failed: $e');
      lastError.value = '$e';
    } finally {
      devServerStarting.value = false;
      buildStatus.value = null;
    }
  }

  /// Crash handler (§18 RUNTIME_CRASHED): drop the dead URL, fall
  /// back to static serving, and say so — never leave Preview aimed
  /// at a dead port, and never auto-rewrite files for a dead server.
  void _onDevServerCrashed(String pid, int code) {
    if (project.value?.id != pid) return;
    if (devServerUrl.value == null) return;
    devServerUrl.value = null;
    term('✗ RUNTIME_CRASHED — dev server exited ($code) unexpectedly');
    try {
      _cw?.log(
        severity: CwSeverity.error,
        category: CwCategory.preview,
        component: 'DEV_SERVER',
        errorCode: CwCodes.devServerFailed,
        title: 'Development server stopped unexpectedly',
        message:
            'The dev server process exited with code $code. The environment killed or crashed it — rewriting source files will not help.',
        operation: 'npm run dev',
        projectId: pid,
        traceId: currentTraceId,
        platform: _cwPlatform(),
        aiCanFix: false,
        fallbackAvailable: 'RETRY',
      );
    } catch (_) {}
    _say('assistant',
        'The dev server crashed (exit $code). Preview fell back to static files — tap “Restart dev server” to bring the live app back.');
    unawaited(_fallbackToStatic());
  }

  Future<void> _fallbackToStatic() async {
    final p = project.value;
    if (p == null) return;
    try {
      final dir = await _ws.dirFor(p.id);
      previewUrl.value = await _preview.start(p.id, dir.path);
      final steps = previewSteps.toList()
        ..removeWhere((s) => s.label == 'Preview' || s.label == 'Server');
      steps.add(const PreviewStep('Server', 'fail', 'crashed'));
      steps.add(const PreviewStep('Preview', 'info', 'static fallback'));
      previewSteps.assignAll(steps);
      _touch();
    } catch (_) {}
  }

  /// Stop + start the dev server (the diagnosis "Restart" action).
  /// Unlike [startDevServer] (which reuses a live server), this always
  /// bounces the process.
  Future<void> restartDevServer() async {
    final p = project.value;
    if (p == null || devServerStarting.value) return;
    try {
      await Get.find<DevServerManager>().stop(p.id);
    } catch (_) {}
    devServerUrl.value = null;
    term('■ dev server stopped — restarting…');
    await startDevServer();
  }

  /// Stop this project's dev server (if any). Never throws.
  Future<void> stopDevServer() async {
    final p = project.value;
    try {
      if (p != null) await Get.find<DevServerManager>().stop(p.id);
    } catch (_) {}
    devServerUrl.value = null;
    term('■ dev server stopped');
  }

  /// Re-probe the runtime and re-route preview (UI "Recheck" action).
  Future<void> recheckRuntimeAndServe() async {
    try {
      await Get.find<RuntimeManager>().refresh(force: true);
    } catch (_) {}
    final st = Get.find<RuntimeManager>().status.value;
    term(st.nodeAvailable
        ? '✓ runtime ready — node ${st.nodeVersion}, npm ${st.npmVersion}'
        : '✗ runtime still unavailable — ${st.lastError ?? 'no Node found'}');
    await _serve();
  }

  /// One-tap repair for structural preview blockers: feeds the issues
  /// back into the normal modify flow so the AI fixes them.
  Future<void> fixPreviewIssues() async {
    final blockers = previewIssues.where((i) => i.blocksPreview).toList();
    if (blockers.isEmpty || generating.value || fixing.value || stopping.value) return;
    topic.value =
        'Fix these preview blockers in the "${project.value?.name}" project:\n'
        '${blockers.map((i) => '• [${i.path ?? 'project'}] ${i.message}').join('\n')}\n'
        'Return a files-JSON object with the corrected files (complete new contents).';
    await modifyProject();
  }
}
