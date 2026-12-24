/// CubicWeb Builder feature file: agent_controller_verify
part of '../agent_controller.dart';

/// Browser Automation: preview screenshot + visual review,
/// project open + suggestions refresh.
extension AgentControllerVerify on AgentController {
  /// Browser Automation: capture the live preview, review the
  /// screenshot with the model, and (once) auto-fix visual issues by
  /// routing them through the normal modify flow. Screenshots land in
  /// the chat transcript as role 'screenshot'.
  Future<String?> _capturePreviewShot() async {
    final web = previewWebController;
    if (web == null) return null;
    try {
      // Let the preview finish rendering before capturing.
      await Future.delayed(const Duration(milliseconds: 900));
      if (_cancelled) return null;
      final bytes = await web.takeScreenshot();
      if (bytes == null || bytes.isEmpty) return null;
      final resized = await compute(_resizeShotJpeg, bytes);
      return base64Encode(resized ?? bytes);
    } catch (_) {
      return null;
    }
  }

  Future<String> _previewDomSnapshot() async {
    final web = previewWebController;
    if (web == null) return '';
    try {
      final r = await web.evaluateJavascript(source: '''
(function(){try{var t=(document.body?document.body.innerText:'').replace(/\\s+/g,' ').slice(0,700);
var broken=0; for(var i=0;i<document.images.length;i++){if(document.images[i].complete&&document.images[i].naturalWidth===0)broken++;}
return JSON.stringify({title:document.title,h1:(document.querySelector('h1')||{}).innerText||'',text:t,images:document.images.length,brokenImages:broken,links:document.links.length});}catch(e){return '{}';}})()
''');
      if (r is String) return r;
      if (r != null) return r.toString();
    } catch (_) {}
    return '';
  }

  // (verdict lives on the controller: lastReview)

  Future<List<String>> _reviewScreenshot(String shotB64,
      [String devicesLabel = 'Desktop']) async {
    final prev = attachedImage.value;
    attachedImage.value = shotB64;
    generating.value = true;
    buildStatus.value = 'Browser Automation reviewing preview…';
    try {
      final dom = await _previewDomSnapshot();
      final consoleErr = consoleError.value ?? '';
      final raw = await _ask(
        system:
            'You are a meticulous visual QA reviewer for a website you just built. '
            'You are given a screenshot of the live preview and a DOM summary. '
            'Judge ONLY what is visible: layout, spacing, alignment, contrast, '
            'broken images, overflow, missing content, unreadable text. '
            'If a control looks unverifiable from the screenshot alone (menu, '
            'tabs, form submit), you may request up to 4 interaction actions '
            'to try it: {"kind":"click","target":"<CSS selector or visible button text>"}, '
            '{"kind":"type","target":"<CSS selector>","text":"..."}, '
            '{"kind":"submit","target":"form"}, {"kind":"scroll","target":"bottom|top|<selector>"}. '
            'Never request navigation, alerts, or destructive actions. '
            'Reply with ONLY a JSON object: {"ok": true, "issues": []} when the '
            'page renders correctly, otherwise {"ok": false, "issues": ["specific visual problem", ...], "actions": [...]}. '
            'Max 5 issues, each very specific and actionable.',
        prompt: 'Review this preview screenshot(s).\n'
            'Devices shown left to right: $devicesLabel. Judge EACH device '
            'size separately (desktop / phone / tablet layouts, overflow, '
            'tap targets, readability) and prefix device-specific issues '
            'with [phone]/[tablet]/[desktop].\n'
            'DOM summary: $dom\n'
            'Console error: ${consoleErr.isEmpty ? 'none' : consoleErr}\n'
            'What the user asked for in this build: ${topic.value}',
        // Vision/reasoning models can trickle chunks indefinitely;
        // bound the review so automation never hangs the builder.
      ).timeout(const Duration(seconds: 150));
      final issues = parseVerifyVerdict(raw);
      lastReview = (
        issues: issues,
        actions: parseBrowserActionsFromRaw(raw),
      );
      return issues;
    } finally {
      attachedImage.value = prev;
      generating.value = false;
      buildStatus.value = null;
    }
  }

  /// Execute planned browser actions on the live preview, one framed
  /// step each (kind + target headline, bounded JS result detail).
  /// Returns how many actions actually ran. Respects pause/stop.
  Future<int> _runBrowserActions(List<BrowserAction> actions) async {
    final web = previewWebController;
    if (web == null || actions.isEmpty) return 0;
    var ran = 0;
    for (final a in actions) {
      if (_cancelled) break;
      await _waitIfPaused();
      if (_cancelled) break;
      if (!browserActionTargetSafe(a.target) ||
          (a.isType && !browserActionTargetSafe(a.text))) {
        step('error', 'Browser action skipped (unsafe): ${a.kind} ${a.target}');
        continue;
      }
      stepWorking('${a.kind} · ${a.target}');
      String result;
      try {
        final r = await web.evaluateJavascript(
            source: buildBrowserActionJs(a));
        result = r?.toString() ?? '{}';
      } catch (e) {
        result = '{"done":false,"detail":"$e"}';
      }
      ran++;
      step(a.kind == 'scroll' ? 'phase' : 'terminal',
          '${a.kind} · ${a.target}',
          detail: result.length > 2000
              ? '${result.substring(0, 2000)}…'
              : result);
      await Future<void>.delayed(const Duration(milliseconds: 700));
    }
    return ran;
  }

  /// Post-build visual verification (Browser Automation setting).
  /// Captures preview screenshots into the chat, asks the model to
  /// review them, and routes any visual issues through one auto-fix
  /// modify round. No-op unless enabled, a project is open, a model is
  /// ready, and the preview is actually serving.
  Future<void> verifyPreviewWithAi() async {
    if (_verifyRunning || !browserAutomation.value) return;
    if (generating.value || fixing.value || stopping.value) return;
    final p = project.value;
    if (p == null || !_hasUsableModel()) return;
    final url = previewUrl.value;
    if (previewWebController == null || url == null || url.isEmpty) return;
    _verifyRunning = true;
    try {
      for (var round = 0; round <= 1; round++) {
        if (_cancelled) break;
        // Multi-device capture (Grid parity): flip the preview
        // emulator through desktop → phone → tablet so the model
        // judges responsive layout at each real viewport size.
        final shots = <String>[];
        final labels = <String>[];
        try {
          _say('assistant',
              'Browser Automation: capturing desktop, phone and tablet previews…');
          for (final d in [0, 2, 1]) {
            if (_cancelled) break;
            previewDevice.value = d;
            await Future.delayed(
                Duration(milliseconds: d == 0 ? 900 : 1900));
            final shot = await _capturePreviewShot();
            if (shot != null) {
              _say('screenshot', shot);
              shots.add(shot);
              labels.add(kPreviewDevices[d].label);
            }
          }
        } finally {
          previewDevice.value = 0;
        }
        if (shots.isEmpty || _cancelled) {
          if (round == 0 && !_cancelled) {
            _say('assistant',
                'Browser Automation could not capture the preview screenshot — is the preview loaded?');
          }
          break;
        }
        final montage =
            await compute(_montageShotsTop, shots) ?? shots.first;
        final issues =
            await _reviewScreenshot(montage, labels.join(' | '));
        if (_cancelled) break;
        // Interaction pass: run the model's planned browser actions
        // (click/type/submit/scroll), then re-capture so round 2
        // judges the interacted state, not just the landing view.
        final planned = lastReview.actions;
        if (planned.isNotEmpty && round == 0 && !_cancelled) {
          _say('assistant',
              'Browser Automation: trying ${planned.length} interaction(s)…');
          final ran = await _runBrowserActions(planned);
          if (ran > 0 && !_cancelled) {
            await Future<void>.delayed(const Duration(milliseconds: 600));
            final after = await _capturePreviewShot();
            if (after != null) {
              _say('screenshot', after);
              _say('assistant',
                  'Interaction done — re-checking the preview…');
              final reIssues = await _reviewScreenshot(
                  after, labels.join(' | '));
              if (reIssues.isEmpty) {
                _say('assistant',
                    '✓ Browser Automation verified the interacted preview — controls respond and the page renders correctly.');
                break;
              }
              _say('assistant',
                  '🔍 After interacting, ${reIssues.length} issue(s) remain:\n${reIssues.map((i) => '• $i').join('\n')}');
              if (round == 1) break;
              topic.value =
                  'Fix these visual issues found after Browser Automation interaction: ${reIssues.join('; ')}';
              await modifyProject();
              continue;
            }
          }
        }
        if (issues.isEmpty) {
          _say(
              'assistant',
              round == 0
                  ? '✓ Browser Automation verified the preview — the page renders correctly.'
                  : '✓ Browser Automation re-checked the preview — the fixes landed correctly.');
          break;
        }
        _say(
            'assistant',
            '🔍 Browser Automation spotted ${issues.length} visual issue(s):\n'
            '${issues.map((i) => '• $i').join('\n')}');
        if (round == 1) break;
        _say('assistant', 'Fixing them now…');
        topic.value =
            'Fix these visual issues found in the preview screenshot: ${issues.join('; ')}';
        await modifyProject();
      }
    } catch (e) {
      _say('assistant', 'Browser Automation check failed: $e');
    } finally {
      _verifyRunning = false;
      generating.value = false;
      buildStatus.value = null;
    }
  }

  Future<void> openProject(AgentProject p) async {
    // Switching projects mid-run: stop the current run first. Its
    // flow unwinds against ITS captured project and discards results
    // (stopping serialization), so nothing leaks into this project —
    // neither the prompt, nor the reply, nor file writes.
    final current = project.value;
    if ((generating.value || fixing.value || stopping.value) &&
        current != null &&
        current.id != p.id) {
      cancelWork();
    }
    project.value = p;
    consoleError.value = null;
    lastError.value = null;
    _autoRounds = 0;
    buildSteps.clear();
    pendingChanges.clear();
    reviewingChanges.value = false;
    // Per-project transcript: restore THIS project's saved chat
    // instead of leaking the previous project's conversation.
    await _loadTranscriptFor(p.id);
    await refreshFiles();
    await _serve();
    _touch();
    updateSuggestions();
  }

  /// Update smart suggestions based on the project state.
  void updateSuggestions() {
    final p = project.value;
    if (p == null) {
      suggestions.assignAll(suggestionChipsFor(
        topic: topic.value,
        projectName: '',
        framework: '',
        fileCount: 0,
        filePaths: const [],
        hasError: false,
        lastUserText: '',
        hasProject: false,
      ));
      return;
    }

    var lastUser = '';
    for (final m in transcript.reversed) {
      if (m['role'] == 'user') {
        lastUser = (m['text'] ?? '').toString();
        break;
      }
    }

    suggestions.assignAll(suggestionChipsFor(
      topic: topic.value,
      projectName: p.name,
      framework: p.framework,
      fileCount: files.length,
      filePaths: files.toList(),
      hasError: (consoleError.value?.isNotEmpty ?? false) ||
          previewIssues.any((i) => i.blocksPreview),
      lastUserText: lastUser,
    ));
  }
  /// Context Management (Mini-RAG): Build a relevant context for the prompt.
  /// Prioritizes files mentioned in the prompt or symbol names.
  Future<String> _projectContext(String projectId, [String? userPrompt]) async {
    final buf = StringBuffer();
    final allFiles = await _ws.listFiles(projectId);
    final sortedFiles = List<String>.from(allFiles);

    // Prioritization logic
    if (userPrompt != null && userPrompt.isNotEmpty) {
      final promptLower = userPrompt.toLowerCase();
      
      // 1. Check for explicit file mentions
      final mentioned = sortedFiles.where((f) => promptLower.contains(f.toLowerCase())).toList();
      
      // 2. Check for symbol mentions (functions, components)
      final symbols = await scanProjectSymbols();
      final mentionedBySymbol = <String>{};
      for (final s in symbols) {
        final name = s['name']?.toString().toLowerCase();
        if (name != null && promptLower.contains(name)) {
          mentionedBySymbol.add(s['file']);
        }
      }

      // Re-sort: Mentioned files first, then by symbol, then others.
      sortedFiles.sort((a, b) {
        final aMentioned = mentioned.contains(a) || mentionedBySymbol.contains(a);
        final bMentioned = mentioned.contains(b) || mentionedBySymbol.contains(b);
        if (aMentioned && !bMentioned) return -1;
        if (!aMentioned && bMentioned) return 1;
        return a.compareTo(b);
      });
    }

    var used = 0;
    for (final path in sortedFiles) {
      final content = await _ws.readFile(projectId, path) ?? '';
      
      // If we're getting close to the limit, start truncating less relevant files
      int maxFileChars = 8000;
      if (used > AgentController.maxContextChars * 0.7) maxFileChars = 2000;

      if (content.length > maxFileChars) {
        buf.writeln('--- $path (first ${maxFileChars ~/ 1024}KB of ${content.length}) ---');
        final head = content.substring(0, maxFileChars);
        if (used + head.length > AgentController.maxContextChars) break;
        buf.writeln(head);
        used += head.length;
      } else {
        if (used + content.length > AgentController.maxContextChars) break;
        buf.writeln('--- $path ---');
        buf.writeln(content);
        used += content.length;
      }
    }
    return buf.toString();
  }
}

/// Decodes + resizes a preview screenshot to 720px JPEG off the UI
/// isolate (compute entry point).
Uint8List? _resizeShotJpeg(Uint8List bytes) {
  try {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    final resized = img.copyResize(decoded, width: 720);
    return Uint8List.fromList(img.encodeJpg(resized, quality: 72));
  } catch (_) {
    return null;
  }
}

/// Stitches per-device screenshots side by side (desktop | phone |
/// tablet) into one image the vision model can judge at once.
/// Runs in a background isolate via compute().
String? _montageShotsTop(List<String> shotsB64) {
  try {
    final imgs = <img.Image>[];
    for (final s in shotsB64) {
      final d = img.decodeImage(base64Decode(s));
      if (d == null) continue;
      imgs.add(img.copyResize(d, height: 560));
    }
    if (imgs.isEmpty) return null;
    if (imgs.length == 1) return shotsB64.first;
    const gap = 12;
    var totalW = gap;
    var maxH = 0;
    for (final i in imgs) {
      totalW += i.width + gap;
      if (i.height > maxH) maxH = i.height;
    }
    final out = img.Image(width: totalW, height: maxH);
    img.fill(out, color: img.ColorRgb8(20, 20, 24));
    var x = gap;
    for (final i in imgs) {
      img.compositeImage(out, i, dstX: x, dstY: 0);
      x += i.width + gap;
    }
    return base64Encode(img.encodeJpg(out, quality: 72));
  } catch (_) {
    return shotsB64.isNotEmpty ? shotsB64.first : null;
  }
}
