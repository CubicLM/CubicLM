/// Agent chat transcript, build steps, and terminal buffer.
///
/// Split from `agent_controller.dart` - behavior is unchanged.
/// Contains: _say(), _snapshotActivity(), _markLastAssistantWithBuild(), step(), _beginSteps()
///   _doneSummary(), term(), clearTerminal(), terminalTail()
part of '../agent_controller.dart';

/// Elapsed label for a step stamp: "128s" / "2m 05s" / "1h 02m".
/// Pure — unit-tested.
String formatElapsedMs(String? ms) {
  final v = int.tryParse((ms ?? '').trim());
  if (v == null) return 'a moment';
  final secs = (DateTime.now().millisecondsSinceEpoch - v) ~/ 1000;
  if (secs < 60) return '${secs < 0 ? 0 : secs}s';
  if (secs < 3600) {
    return '${secs ~/ 60}m ${(secs % 60).toString().padLeft(2, '0')}s';
  }
  return '${secs ~/ 3600}h ${((secs % 3600) ~/ 60).toString().padLeft(2, '0')}m';
}

/// Working-status text for [AgentControllerChat.stepWorking]:
/// concrete current phase + elapsed time, no excuse wording
/// ("waiting on the model" is banned — the user reads it as filler).
/// Pure — unit-tested.
String progressLine({String? phase, required int elapsedSec}) {
  final p = (phase ?? '').trim();
  final clean = p.isEmpty
      ? 'Working'
      : p.replaceAll(RegExp(r'[.…\s]+$'), '').trim();
  return '$clean · ${elapsedSec}s';
}

/// Expands built-in `/` quick commands into clear instructions while
/// preserving any trailing user text. Pure — safe to unit-test.
String expandBuilderSlashCommand(String input) {
  final trimmed = input.trim();
  if (!trimmed.startsWith('/')) return input;
  final spaceIdx = trimmed.indexOf(RegExp(r'\s'));
  final cmd = (spaceIdx < 0 ? trimmed.substring(1) : trimmed.substring(1, spaceIdx))
      .toLowerCase();
  final rest = spaceIdx < 0 ? '' : trimmed.substring(spaceIdx + 1).trim();
  const expansions = <String, String>{
    'darkmode':
        'Add a dark/light mode toggle with persisted localStorage preference and cohesive CSS custom properties across all sections.',
    'responsive':
        'Audit and update layout, typography, spacing, and navigation so the site is fully responsive across mobile (375px), tablet (768px), and desktop (1280px+) with zero horizontal overflow.',
    'refactor':
        'Refactor the codebase to be cleaner and more modular: extract reusable components/functions, remove duplication, and preserve all existing behavior.',
    'fix-errors':
        'Audit all HTML, CSS, JS/TS files for syntax, runtime, broken asset/link, or console errors and fix them cleanly.',
    'animations':
        'Add tasteful, smooth CSS/JS transitions, scroll-reveal animations, and micro-interactions while respecting prefers-reduced-motion.',
    'seo':
        'Improve SEO and accessibility: add semantic landmarks, descriptive title/meta/OpenGraph tags, alt attributes, and proper ARIA labels and contrast.',
  };
  final body = expansions[cmd];
  if (body == null) return input;
  return rest.isEmpty ? body : '$body\n\nAdditional details: $rest';
}

extension AgentControllerChat on AgentController {
  /// Formats a rich, structured markdown task completion summary
  /// explaining what was modified/created, key highlights, and preview guide.
  String buildTaskCompletionSummary({
    required String userPrompt,
    required List<WebFile> files,
    Map<String, Map<String, String>>? diffs,
    String? thinkingText,
  }) {
    final buf = StringBuffer();
    buf.writeln('### ✨ Changes Applied Successfully\n');
    if (userPrompt.trim().isNotEmpty) {
      buf.writeln('Completed request: **"${userPrompt.trim()}"**\n');
    }

    if (files.isNotEmpty) {
      buf.writeln('#### 📁 Modified & Created Files');
      for (final f in files) {
        final path = f.path;
        final isNew = diffs != null && (diffs[path]?['old'] ?? '').isEmpty;
        final status = isNew ? '🆕 **New**' : '✏️ **Updated**';
        final lines = f.content.split('\n').length;

        String desc = '';
        final lower = path.toLowerCase();
        if (lower.endsWith('.html') || lower.endsWith('.htm')) {
          desc = 'Updated HTML page structure & component layout ($lines lines).';
        } else if (lower.endsWith('.css')) {
          desc = 'Styled UI components, layout responsive rules & colors.';
        } else if (lower.endsWith('.js') || lower.endsWith('.ts') || lower.endsWith('.jsx') || lower.endsWith('.tsx')) {
          desc = 'Added application logic, interactive handlers & behavior.';
        } else if (lower.endsWith('.json')) {
          desc = 'Updated configuration and metadata.';
        } else {
          desc = 'Updated code content ($lines lines).';
        }

        buf.writeln('- $status `$path` — $desc');
      }
    }

    if (thinkingText != null && thinkingText.trim().isNotEmpty) {
      final cleaned = thinkingText.trim().replaceAll(RegExp(r'`{3}[\s\S]*?`{3}'), '').trim();
      if (cleaned.length > 40) {
        final snippet = cleaned.length > 350 ? '${cleaned.substring(0, 350)}…' : cleaned;
        buf.writeln('\n#### 💡 Implementation Details');
        buf.writeln(snippet);
      }
    }

    buf.writeln('\n#### 🚀 Quick Actions');
    buf.writeln('- Tap **Preview** to view your live updated website.');
    buf.writeln('- Tap **Code** to inspect or edit the modified source files.');

    return buf.toString();
  }

  /// Rollback a single modified file to its baseline/previous state.
  Future<void> revertSingleFile(String path) async {
    final p = project.value;
    if (p == null) return;
    try {
      final old = pendingChanges[path]?['old'];
      if (old != null) {
        if (old.isEmpty) {
          await _ws.deleteFile(p.id, path);
        } else {
          await _ws.writeFile(p.id, path, old);
        }
        pendingChanges.remove(path);
        lastDiffs.remove(path);
        await refreshFiles();
        _touch();
        step('fix', 'Reverted baseline version of $path');
        _snapshotActivity();
        AppSnackbar.showTop('File reverted', 'Restored baseline version of $path', logHistory: false);
      }
    } catch (e) {
      lastError.value = 'Revert failed: $e';
    }
  }

  void _say(String role, String text,
      {List<Map<String, String>>? activity,
      String? checkpointId,
      String? model}) {
    try {
      transcript.add({
        'role': role,
        'text': text,
        'ts': DateTime.now().millisecondsSinceEpoch,
        if (activity != null) 'activity': activity,
        if (checkpointId != null && checkpointId.isNotEmpty) 'cp': checkpointId,
        if (model != null && model.isNotEmpty) 'model': model,
      });
      while (transcript.length > 100) {
        transcript.removeAt(0);
      }
    } catch (_) {}
    // Persist immediately (fire-and-forget): if the app is killed
    // mid-run, the prompt + progress so far survive in storage and
    // the project/chat reappear on reopen instead of vanishing.
    _persistTranscript();
  }

  /// Attaches a checkpoint id to the latest user turn so Branch / Retry
  /// can optionally restore workspace files to before that turn.
  void setLastUserCheckpoint(String checkpointId) {
    if (checkpointId.isEmpty) return;
    try {
      final idx = transcript.lastIndexWhere((m) => m['role'] == 'user');
      if (idx != -1) {
        transcript[idx] = {
          ...transcript[idx],
          'cp': checkpointId,
        };
        _persistSig = '';
        _persistTranscript();
      }
    } catch (_) {}
  }

  /// Restores project files to [checkpointId] when branching/retrying a turn.
  Future<bool> rollbackToTurnCheckpoint(String checkpointId) async {
    final p = project.value;
    if (p == null || checkpointId.isEmpty) return false;
    try {
      await _ws.rollbackToCheckpoint(p.id, checkpointId);
      pendingChanges.clear();
      lastDiffs.clear();
      await refreshFiles();
      await _serve();
      _touch();
      term('↺ restored checkpoint before branched/retried turn');
      return true;
    } catch (e) {
      lastError.value = 'Rollback failed: $e';
      return false;
    }
  }

  /// Save the CubicWeb transcript into the project's chat storage
  /// (single `builder-chat` record via AgentWorkspaceService.saveChats).
  /// No-op without an open project; never throws; debounced lightly
  /// by skipping when nothing changed since the last save.
  /// (signature field lives on the controller — extensions cannot
  /// declare instance fields)
  void _persistTranscript() {
    try {
      final p = project.value;
      if (p == null || transcript.isEmpty) return;
      final events = <Map<String, dynamic>>[];
      final history = <Map<String, dynamic>>[];
      String? firstUser;
      for (final m in transcript) {
        final role = (m['role'] ?? '').toString();
        if (role == 'screenshot') continue; // base64 payloads stay out
        final text = (m['text'] ?? '').toString();
        firstUser ??= role == 'user' ? text : null;
        final stepsRaw = m['steps'];
        final steps = <Map<String, dynamic>>[];
        if (stepsRaw is List) {
          for (final s in stepsRaw) {
            if (s is! Map) continue;
            steps.add({
              'kind': (s['kind'] ?? '').toString(),
              'text': (s['text'] ?? '').toString(),
              if ((s['detail'] ?? '').toString().isNotEmpty)
                'detail': (s['detail'] ?? '').toString(),
              if ((s['path'] ?? '').toString().isNotEmpty)
                'path': (s['path'] ?? '').toString(),
              if ((s['diff'] ?? '').toString().isNotEmpty)
                'diff': (s['diff'] ?? '').toString(),
              if ((s['ins'] ?? '').toString().isNotEmpty)
                'ins': (s['ins'] ?? '').toString(),
              if ((s['del'] ?? '').toString().isNotEmpty)
                'del': (s['del'] ?? '').toString(),
              'ms': (s['ms'] ?? '').toString(),
            });
          }
        }
        events.add({
          'role': role,
          'text': text.length > 20000 ? text.substring(0, 20000) : text,
          if (m['ts'] is int) 'ts': m['ts'],
          if ((m['cp'] ?? '').toString().isNotEmpty) 'cp': m['cp'],
          if ((m['model'] ?? '').toString().isNotEmpty) 'model': m['model'],
          if (steps.isNotEmpty) 'steps': steps,
          if (m['has_build'] == true) 'has_build': true,
        });
        if (role == 'user' || role == 'assistant') {
          history.add({
            'role': role,
            'content': text.length > 4000 ? text.substring(0, 4000) : text,
          });
        }
      }
      final cappedHistory =
          history.length > 40 ? history.sublist(history.length - 40) : history;
      var stepsTotal = 0;
      for (final e in events) {
        final st = e['steps'];
        if (st is List) stepsTotal += st.length;
      }
      final sig =
          '${p.id}|${activeChatId.value}|${events.length}|$stepsTotal|${events.isEmpty ? '' : events.last['text']}';
      if (sig == _persistSig) return;
      _persistSig = sig;
      final existingTitle = projectChats
          .firstWhereOrNull((c) => c.id == activeChatId.value)
          ?.title
          .trim();
      final autoTitle = AgentChat.autoTitle(firstUser ?? p.name);
      final title = (existingTitle != null &&
              existingTitle.isNotEmpty &&
              existingTitle != 'New chat' &&
              existingTitle != p.name)
          ? existingTitle
          : autoTitle;
      final chat = AgentChat(
        id: activeChatId.value,
        title: title,
        prompt: firstUser ?? '',
        answer: '',
        updatedMs: DateTime.now().millisecondsSinceEpoch,
        events: events,
        history: cappedHistory,
      );
      // Merge with other chats of this project (never clobber).
      unawaited(_ws.loadChats(p.id).then((existing) {
        final others = [
          for (final c in existing)
            if (c.id != chat.id) c,
        ];
        return _ws.saveChats(p.id, [chat, ...others]);
      }));
    } catch (_) {}
  }

  /// Replace the in-memory transcript with the persisted one of
  /// project [projectId] (empty when none saved). Normalizes step
  /// maps to Map<String,String> for the chat renderer. Never throws.
  Future<void> _loadTranscriptFor(String projectId) async {
    try {
      final chats = await _ws.loadChats(projectId);
      projectChats.assignAll(chats);
      AgentChat? found;
      for (final ch in chats) {
        if (ch.id == activeChatId.value) {
          found = ch;
          break;
        }
      }
      // Legacy single-chat projects: adopt 'builder-chat' as active.
      if (found == null) {
        for (final ch in chats) {
          if (ch.id == 'builder-chat') {
            found = ch;
            activeChatId.value = 'builder-chat';
            break;
          }
        }
      }
      found ??= chats.isNotEmpty ? chats.first : null;
      if (found != null) activeChatId.value = found.id;
      final restored = <Map<String, dynamic>>[];
      if (found != null) {
        for (final e in found.events) {
          final role = (e['role'] ?? '').toString();
          if (role.isEmpty) continue;
          restored.add({
            'role': role,
            'text': (e['text'] ?? '').toString(),
            if (e['ts'] is int) 'ts': e['ts'],
            if ((e['cp'] ?? '').toString().isNotEmpty)
              'cp': (e['cp'] ?? '').toString(),
            if ((e['model'] ?? '').toString().isNotEmpty)
              'model': (e['model'] ?? '').toString(),
            if (e['steps'] is List)
              'steps': [
                for (final s in (e['steps'] as List).whereType<Map>())
                  <String, String>{
                    'kind': (s['kind'] ?? '').toString(),
                    'text': (s['text'] ?? '').toString(),
                    if ((s['detail'] ?? '').toString().isNotEmpty)
                      'detail': (s['detail'] ?? '').toString(),
                    if ((s['path'] ?? '').toString().isNotEmpty)
                      'path': (s['path'] ?? '').toString(),
                    if ((s['diff'] ?? '').toString().isNotEmpty)
                      'diff': (s['diff'] ?? '').toString(),
                    if ((s['ins'] ?? '').toString().isNotEmpty)
                      'ins': (s['ins'] ?? '').toString(),
                    if ((s['del'] ?? '').toString().isNotEmpty)
                      'del': (s['del'] ?? '').toString(),
                    'ms': (s['ms'] ?? '').toString(),
                  },
              ],
            if (e['has_build'] == true) 'has_build': true,
          });
        }
      }
      transcript.assignAll(restored.length > 100
          ? restored.sublist(restored.length - 100)
          : restored);
      _persistSig = '';
    } catch (_) {}
  }

  /// Start a fresh chat in the current project (previous chat stays
  /// saved and switchable). Clears the transcript; files untouched.
  Future<void> newChat() async {
    final p = project.value;
    if (p == null) return;
    _persistTranscript();
    activeChatId.value =
        'chat-${DateTime.now().millisecondsSinceEpoch}';
    transcript.clear();
    buildSteps.clear();
    _persistSig = '';
    try {
      projectChats.assignAll(await _ws.loadChats(p.id));
    } catch (_) {}
  }

  /// Switch to a saved chat of the current project.
  Future<void> switchChat(String chatId) async {
    final p = project.value;
    if (p == null || chatId == activeChatId.value) return;
    _persistTranscript();
    activeChatId.value = chatId;
    await _loadTranscriptFor(p.id);
  }

  /// Truncate transcript from [index] onward (inclusive) and persist
  /// immediately so Branch / Retry never lose state on exit.
  void truncateTranscriptFrom(int index) {
    if (index < 0 || index >= transcript.length) return;
    transcript.removeRange(index, transcript.length);
    _persistSig = '';
    _persistTranscript();
  }

  /// Rename a saved chat of the current project.
  Future<void> renameChat(String chatId, String newTitle) async {
    final p = project.value;
    final clean = newTitle.trim();
    if (p == null || clean.isEmpty) return;
    try {
      final chats = await _ws.loadChats(p.id);
      var updated = false;
      for (final ch in chats) {
        if (ch.id == chatId) {
          ch.title = clean;
          updated = true;
          break;
        }
      }
      if (!updated && chatId == activeChatId.value) {
        _persistTranscript();
        final reloaded = await _ws.loadChats(p.id);
        for (final ch in reloaded) {
          if (ch.id == chatId) {
            ch.title = clean;
            updated = true;
            break;
          }
        }
        if (updated) {
          await _ws.saveChats(p.id, reloaded);
          projectChats.assignAll(reloaded);
        }
        return;
      }
      if (updated) {
        await _ws.saveChats(p.id, chats);
        projectChats.assignAll(chats);
        _persistSig = '';
      }
    } catch (_) {}
  }

  /// Delete a saved chat (not the active one).
  Future<void> deleteChat(String chatId) async {
    final p = project.value;
    if (p == null || chatId == activeChatId.value) return;
    try {
      final remaining = [
        for (final ch in await _ws.loadChats(p.id))
          if (ch.id != chatId) ch,
      ];
      await _ws.saveChats(p.id, remaining);
      projectChats.assignAll(remaining);
    } catch (_) {}
  }

  void _snapshotActivity() {
    try {
      final idx = transcript.lastIndexWhere((m) => m['role'] == 'activity');
      if (idx != -1) {
        transcript[idx] = {
          'role': 'activity',
          'steps': buildSteps.toList(),
        };
      }
    } catch (_) {}
    _persistTranscript();
  }

  void _markLastAssistantWithBuild() {
    try {
      final idx = transcript.lastIndexWhere((m) => m['role'] == 'assistant');
      if (idx != -1) {
        final model = currentModelDisplayName();
        transcript[idx] = {
          ...transcript[idx],
          'has_build': true,
          if (model.isNotEmpty && (transcript[idx]['model'] ?? '').toString().isEmpty)
            'model': model,
        };
        _persistSig = '';
        _persistTranscript();
      }
    } catch (_) {}
  }

  /// Live build timeline (v0-style): thinking → files → errors → fixes.
  /// Rendered as an activity card in the chat pane. Cleared per task,
  /// kept across auto-fix rounds of the same task.

  /// Append one timeline step. Kinds: thinking | working | file |
  /// phase | terminal | error | fix | done.
  /// [path] links a file step to its file (tap in Chat opens Files).
  /// [diff] carries a bounded +/- diff body shown framed under it.
  void step(String kind, String text,
      {String? path, String? diff, String? ins, String? del, String? detail}) {
    try {
      final message = text.trim().isEmpty && kind == 'thinking'
          ? 'Analyzing requirements...'
          : text;

      buildSteps.add({
        'kind': kind,
        'text': message.length > 140 ? '${message.substring(0, 140)}…' : message,
        // Full untruncated text for long steps (model thinking, error
        // dumps) — the activity card expands it on tap.
        if (detail != null && detail.isNotEmpty)
          'detail': detail.length > 12000 ? detail.substring(0, 12000) : detail
        else if (message.length > 140)
          'detail': message,
        if (path != null && path.isNotEmpty) 'path': path,
        if (diff != null && diff.isNotEmpty)
          'diff': diff.length > 6000 ? diff.substring(0, 6000) : diff,
        if (ins != null && ins.isNotEmpty) 'ins': ins,
        if (del != null && del.isNotEmpty) 'del': del,
        'ms': DateTime.now().millisecondsSinceEpoch.toString(),
      });
      // Real progress supersedes any heartbeat working line.
      if (kind != 'working') _finishWorkingLine();
      while (buildSteps.length > 100) {
        buildSteps.removeAt(0);
      }
      // Snapshot immediately so the Chat activity card updates LIVE on
      // every step (thinking → file → terminal → fix) instead of only
      // at sparse checkpoints — previously most steps never reached
      // the transcript while the run was in flight.
      _snapshotActivity();
    } catch (_) {}
  }

  /// Update-in-place variant of [step]: replaces the LAST step while
  /// it is still the same kind/thread, instead of appending a new
  /// row. Used for heartbeat/stream-progress so a long run shows ONE
  /// live status line (no more "Still working… 24s/36s/48s…" spam).
  void stepUpsert(String kind, String text, {String? thread}) {
    try {
      final tag = thread ?? kind;
      if (buildSteps.isNotEmpty &&
          buildSteps.last['kind'] == kind &&
          (buildSteps.last['detail'] ?? '').startsWith('$tag|')) {
        final prev = buildSteps.last;
        buildSteps[buildSteps.length - 1] = {
          ...prev,
          'text': text,
          'detail': '$tag|$text',
        };
      } else {
        buildSteps.add({
          'kind': kind,
          'text': text,
          'detail': '$tag|$text',
          'ms': DateTime.now().millisecondsSinceEpoch.toString(),
        });
        while (buildSteps.length > 100) {
          buildSteps.removeAt(0);
        }
      }
      _snapshotActivity();
    } catch (_) {}
  }

  /// A working-status line (heartbeat / stream progress). Uses the
  /// neutral "working" kind so the card can mute or finish it without
  /// it ever reading like thinking or an error.
  void stepWorking(String text) => stepUpsert('working', text, thread: 'work');

  /// Resolve the upserted working line when real progress (or the end
  /// of the run) supersedes it, so a finished card never keeps a
  /// stale "· 132s" row. Called from [step] on phase/file/done and
  /// from [_beginSteps]. Never throws.
  void _finishWorkingLine() {
    try {
      final idx = buildSteps.lastIndexWhere((s) => s['kind'] == 'working');
      if (idx == -1) return;
      buildSteps[idx] = {
        ...buildSteps[idx],
        'kind': 'phase',
        'text': 'Worked for ${formatElapsedMs(buildSteps[idx]['ms'])}',
        'detail': '',
      };
      _snapshotActivity();
    } catch (_) {}
  }

  void _beginSteps() {
    // Close out the previous run's working line before clearing is
    // pointless — a fresh run starts clean; _finishWorkingLine only
    // matters mid-run (real steps). Keep the field tidy anyway.
    try {
      _finishWorkingLine();
    } catch (_) {}
    try {
      buildSteps.clear();
    } catch (_) {}
    _announcedPaths.clear();
    _startHeartbeat();
  }

  /// Periodic "still working" activity steps during long model waits
  /// (non-streaming providers emit nothing for minutes). Skips ticks
  /// when real steps are arriving (streaming file writes etc.), and
  /// stops itself once the run ends. Never throws.
  void _startHeartbeat() {
    try {
      _heartbeat?.cancel();
      _heartbeatStartMs = DateTime.now().millisecondsSinceEpoch;
      _heartbeat = Timer.periodic(const Duration(seconds: 12), (_) {
        try {
          if (!generating.value && !fixing.value) {
            _heartbeat?.cancel();
            _heartbeat = null;
            return;
          }
          final now = DateTime.now().millisecondsSinceEpoch;
          var lastMs = 0;
          if (buildSteps.isNotEmpty) {
            lastMs = int.tryParse(buildSteps.last['ms'] ?? '') ?? 0;
          }
          if (lastMs > 0 && now - lastMs < 10000) return;
          final elapsed = ((now - _heartbeatStartMs) / 1000).round();
          // One upserted status line (never a per-tick spam row) and
          // no excuse text — just the concrete phase + elapsed time.
          stepWorking(progressLine(
              phase: buildStatus.value, elapsedSec: elapsed));
        } catch (_) {}
      });
    } catch (_) {}
  }

  /// Rich completion summary: action line + changed-file list.
  String _doneSummary(String action, List<String> files) {
    final buf = StringBuffer(
        '$action — ${files.length} file${files.length == 1 ? '' : 's'} changed, preview reloaded.');
    for (final f in files.take(6)) {
      buf.write('\n• $f');
    }
    if (files.length > 6) buf.write('\n• …and ${files.length - 6} more');
    return buf.toString();
  }

  void term(String line) {
    try {
      final now = DateTime.now();
      final ts = '${now.hour.toString().padLeft(2, '0')}:'
          '${now.minute.toString().padLeft(2, '0')}:'
          '${now.second.toString().padLeft(2, '0')}';
      // Strip TUI control codes for the log view (colors/cursor/
      // alternate-screen sequences would render as garbage here).
      terminal.add('[$ts] ${stripAnsi(line)}');
      while (terminal.length > 200) {
        terminal.removeAt(0);
      }
    } catch (_) {}
  }

  void clearTerminal() {
    try {
      terminal.clear();
    } catch (_) {}
  }

  /// Last N terminal lines for prompts (AI context).
  String terminalTail([int n = 30]) {
    try {
      final lines = terminal.toList();
      return lines.skip(lines.length > n ? lines.length - n : 0).join('\n');
    } catch (_) {
      return '';
    }
  }
}
