part of '../agent_runner_controller.dart';

extension AgentRunnerCommands on AgentRunnerController {
  /// Execute a `/command`. Returns true when [text] was a command (and
  /// must not be sent to the model). Never throws.
  Future<bool> handleSlashCommand(String text) async {
    final raw = text.trim();
    if (!raw.startsWith('/')) return false;
    final space = raw.indexOf(' ');
    final cmd = (space < 0 ? raw : raw.substring(0, space)).toLowerCase();
    final rest = space < 0 ? '' : raw.substring(space + 1).trim();

    switch (cmd) {
      case '/help':
        _systemNote(
          '**Workspace commands**\n\n'
          '${AgentRunnerController.slashCommands.entries.map((e) => '- `${e.key}` — ${e.value}').join('\n')}\n\n'
          'Anything else goes to the agent. Prefix a line with `!` to run it '
          'in the project terminal (e.g. `!npm test`).',
        );
        return true;
      case '/new':
      case '/clear':
        await newChat();
        prompt.value = '';
        return true;
      case '/undo':
        if (checkpointId.value == null && changedFiles.isEmpty) {
          _systemNote('Nothing to undo — no active run changes.');
          return true;
        }
        await undoAll();
        _systemNote('Reverted changed files back to the checkpoint baseline.');
        return true;
      case '/plan':
        if (rest.isEmpty) {
          planMode.value = !planMode.value;
          _systemNote(
            planMode.value
                ? 'Plan mode ON — the next run asks for a numbered plan and your approval before any tool runs.'
                : 'Plan mode OFF — the agent works directly.',
          );
          return true;
        }
        prompt.value = rest;
        planMode.value = true;
        await run();
        return true;
      case '/test':
        final detected = await _detectTestCommand();
        _systemNote('Running `$detected` …');
        await runTermCommand(detected);
        return true;
      case '/commit':
        final message = (rest.isEmpty ? 'chore: agent workspace update' : rest)
            .replaceAll('\n', ' ')
            .replaceAll('"', "'")
            .trim();
        _systemNote('Committing staged + unstaged changes: `$message`');
        await runTermCommand('git add -A && git commit -m "$message"');
        return true;
      case '/lint':
        _systemNote('Running workspace syntax and lint check...');
        await _runWorkspaceLintCheck();
        return true;
      case '/accept':
        await acceptAll();
        _systemNote('Accepted the current files as the new baseline.');
        return true;
      case '/compact':
        await _compactHistory();
        return true;
      case '/rules':
        final body = await _readRulesText();
        _systemNote(body.isEmpty
            ? 'No rules file yet. Run `/init` to create `AGENTS.md`.'
            : '**Project rules in effect**\n\n```\n$body\n```');
        return true;
      case '/init':
        final created = await _writeAgentsFile();
        _systemNote(created);
        return true;
      case '/terminal':
        _systemNote(rest.isEmpty
            ? 'Usage: `/terminal <command>` — or type `!<command>`.'
            : 'Handled by the terminal pane.');
        return rest.isNotEmpty;
      default:
        _systemNote(
          'Unknown command `$cmd`. Try `/help` for the full list.',
        );
        return true;
    }
  }

  /// Workspace-wide syntax check using the same verifier the agent loop
  /// uses after every edit (JSON parse, `node --check`, `python ast.parse`,
  /// `php -l`). Files whose runtime is missing are skipped, not failed.
  Future<void> _runWorkspaceLintCheck() async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) {
      _systemNote('No active project to lint.');
      return;
    }
    try {
      final dir = await ws.dirFor(pid);
      final verifier = EditVerifier(
        maxFiles: 25,
        run: (command, {required workDir, required timeout}) async {
          final result = Get.isRegistered<SandboxManager>()
              ? await Get.find<SandboxManager>()
                  .run(command, workDir: workDir, timeout: timeout)
              : await HostBackend()
                  .run(command, workDir: workDir, timeout: timeout);
          return VerifyRunResult(
            stdout: result.stdout,
            stderr: result.stderr,
            exitCode: result.exitCode,
            timedOut: result.timedOut,
          );
        },
      );
      final files = await ws.listFiles(pid);
      final finding = await verifier.verify(files, dir.path);
      if (finding == null) {
        _systemNote(
          '**Lint passed** — no syntax issues in the checkable files '
          '(JSON / JS / Python / PHP).',
        );
      } else {
        _systemNote('**Lint warnings**\n\n```\n${finding.output}\n```');
      }
    } catch (e) {
      _systemNote('Lint check failed to run: $e');
    }
  }

  /// Best-effort test command for the open project, from its manifests.
  Future<String> _detectTestCommand() async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) return 'npm test';
    Future<String?> read(String path) => ws.readFile(pid, path);

    final pkg = await read('package.json');
    if (pkg != null) {
      try {
        final json = jsonDecode(pkg);
        final scripts = json is Map ? json['scripts'] : null;
        final test = scripts is Map ? (scripts['test']?.toString() ?? '') : '';
        final t = test.toLowerCase();
        if (t.contains('react-scripts')) return 'npm test -- --watchAll=false';
        if (t.contains('vitest')) return 'npm test -- --run';
        if (t.contains('jest')) return 'npm test -- --watchAll=false';
      } catch (_) {}
      return 'npm test';
    }
    if (await read('pubspec.yaml') != null) return 'flutter test';
    if (await read('Cargo.toml') != null) return 'cargo test';
    if (await read('go.mod') != null) return 'go test ./...';
    if (await read('pyproject.toml') != null ||
        await read('pytest.ini') != null ||
        await read('requirements.txt') != null ||
        await read('setup.py') != null) {
      return 'python3 -m pytest -q';
    }
    if (await read('composer.json') != null) return 'composer test';
    final makefile = await read('Makefile');
    if (makefile != null &&
        RegExp(r'^test\s*:', multiLine: true).hasMatch(makefile)) {
      return 'make test';
    }
    return 'npm test';
  }

  /// Append a synthetic assistant card (no model call).
  void _systemNote(String markdown) {
    events.add(AgentEvent.text(markdown));
    answer.value =
        (answer.value.isEmpty ? '' : '${answer.value}\n\n') + markdown;
  }

  Future<String> _readRulesText() async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) return '';
    for (final name in AgentRunnerController.rulesFiles) {
      final text = await ws.readFile(pid, name);
      if (text != null && text.trim().isNotEmpty) {
        return text.length > 8000 ? '${text.substring(0, 8000)}…' : text;
      }
    }
    return '';
  }

  /// `/init` — write a factual AGENTS.md from the file tree (no model
  /// call, so it works offline and never invents files).
  Future<String> _writeAgentsFile() async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) {
      return 'Open a project first.';
    }
    final existing = await ws.readFile(pid, 'AGENTS.md');
    if (existing != null && existing.trim().isNotEmpty) {
      return '`AGENTS.md` already exists — edit it in the Files tab, or '
          'delete it and run `/init` again.';
    }
    final files = await ws.listFiles(pid);
    if (files.isEmpty) return 'This project has no files yet.';

    final exts = <String, int>{};
    for (final f in files) {
      final dot = f.lastIndexOf('.');
      final ext = dot < 0 ? '(none)' : f.substring(dot + 1).toLowerCase();
      exts[ext] = (exts[ext] ?? 0) + 1;
    }
    final langs = exts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final project = _ws?.projects.firstWhereOrNull((p) => p.id == pid);
    final topDirs = <String>{};
    for (final f in files) {
      final slash = f.indexOf('/');
      if (slash > 0) topDirs.add(f.substring(0, slash));
    }

    final buffer = StringBuffer()
      ..writeln('# AGENTS.md')
      ..writeln()
      ..writeln('Instructions for AI coding agents working in this project.')
      ..writeln()
      ..writeln('## Project')
      ..writeln('- Name: ${project?.name ?? 'Untitled'}')
      ..writeln('- Framework: ${project?.framework ?? 'unknown'}')
      ..writeln('- Files: ${files.length}')
      ..writeln('- Languages: '
          '${langs.take(6).map((e) => '.${e.key} (${e.value})').join(', ')}')
      ..writeln('- Top-level: '
          '${topDirs.isEmpty ? '(flat)' : topDirs.take(12).join(', ')}')
      ..writeln()
      ..writeln('## Working agreement')
      ..writeln('- Read a file before editing it; never invent contents.')
      ..writeln('- Prefer `edit_file` over rewriting whole files.')
      ..writeln('- Keep diffs small and focused on the request.')
      ..writeln('- Run the project\'s tests/build after changing code.')
      ..writeln('- Summarize what changed and how to verify it.')
      ..writeln()
      ..writeln('## Key files')
      ..writeln(files.take(30).map((f) => '- `$f`').join('\n'));

    final err = await ws.writeFile(pid, 'AGENTS.md', buffer.toString());
    if (err != null) return 'Could not write AGENTS.md: $err';
    await refreshFiles();
    return 'Created `AGENTS.md` from the project tree '
        '(${files.length} files). The agent now follows it on every run.';
  }

  /// `/compact` — summarize older turns while keeping the newest turns intact.
  Future<void> _compactHistory() async {
    final i = chats.indexWhere((c) => c.id == activeChatId.value);
    if (i < 0) {
      _systemNote('Nothing to compact yet.');
      return;
    }
    final chat = chats[i];
    final before = chat.history.length;
    if (before <= 4) {
      _systemNote('History is already short ($before messages).');
      return;
    }
    final summarized = AgentMemory.summarizeChatHistory(chat.history, keepLast: 4);
    chat.history = AgentChat.capHistory(summarized);
    chats[i] = chat;
    await _saveChats();
    _systemNote(
      'Compacted history: $before → ${chat.history.length} messages '
      '(older turns summarized). The chat transcript is unchanged.',
    );
  }

}
