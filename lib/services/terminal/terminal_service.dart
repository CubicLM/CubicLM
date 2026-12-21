/// CubicLM Terminal — sandboxed shell sessions.
///
/// One session per scope (`default` + one per agent project), each with its
/// own transcript, history, and working directory, persisted across
/// restarts. Commands route through [SandboxManager] (isolated PRoot
/// Ubuntu when the runtime is installed, screened host shell otherwise)
/// after [SandboxService] screening.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';

import 'shell_session.dart';
import 'terminal_emulator.dart';
import 'ansi_parser.dart';
import '../hive_service.dart';
import '../app_log_service.dart';
import '../runtime/runtime_installer.dart';
import '../sandbox/proot_backend.dart';
import '../sandbox/sandbox_manager.dart';
import '../security/sandbox_service.dart';
import '../../utils/preview_guard.dart';
import '../../utils/text_sanitize.dart';

part 'terminal_run.dart';
part 'terminal_sessions.dart';
part 'terminal_shell_service.dart';
part 'terminal_transcript.dart';

/// One terminal output line. Public for the view + tests.
class TerminalLine {
  final String text;

  /// When true, [text] may contain ANSI escape codes — the persistent
  /// session keeps them so the view renders colored output (Termux
  /// parity). One-shot runs stay sanitized.
  final bool isError;
  final bool isCommand;
  final bool keepAnsi;

  const TerminalLine(this.text,
      {this.isError = false, this.isCommand = false, this.keepAnsi = false});

  /// Display text (ANSI stripped for persistence/search).
  String get plainText => keepAnsi ? stripAnsi(text) : text;

  Map<String, dynamic> toMap() =>
      {'t': plainText, 'e': isError, 'c': isCommand};

  static TerminalLine? fromMap(dynamic raw) {
    if (raw is! Map) return null;
    return TerminalLine(
      (raw['t'] ?? '').toString(),
      isError: raw['e'] == true,
      isCommand: raw['c'] == true,
    );
  }
}

/// Result of [TerminalService.submitCommand].
enum SubmitVerdict {
  /// Empty line — nothing sent.
  empty,

  /// Persistent shell is live and the line was delivered.
  sent,

  /// Persistent shell unavailable — caller uses the one-shot runner.
  fallback,

  /// Catastrophic command — refused outright.
  blocked,

  /// High-risk command — deliver after the user confirms.
  needsConfirm,
}

/// Split a command into shell + args for the current platform.
/// Public (pure) for unit tests.
List<String> buildShellParts(String command) {
  if (Platform.isWindows) return ['cmd.exe', '/c', command];
  return ['/bin/sh', '-c', command];
}

/// Compact a working directory for the prompt line (Mobile-Harness
/// parity: the guest root shows as `~`). Empty stays empty (the view
/// shows the default `$` prompt then). Pure for unit tests.
String compactPromptPath(String cwd, {String? home}) {
  if (cwd.isEmpty) return '';
  final h = home ??
      Platform.environment['HOME'] ??
      Platform.environment['USERPROFILE'] ??
      '';
  if (h.isNotEmpty && (cwd == h || cwd.startsWith('$h/'))) {
    return '~${cwd.substring(h.length)}';
  }
  return cwd;
}

/// POSIX single-quote a shell word (Mobile-Harness `shellQuote` parity).
/// Pure for unit tests.
String shellQuote(String value) => "'${value.replaceAll("'", "'\\''")}'";

/// Marker prefix for CWD tracking (random suffix per run, like the
/// reference app's `__POCKETDEV_CWD_<uuid>__`, so command output can
/// never collide with it).
const cwdMarkerPrefix = '__CLM_CWD__';

/// Wrap [command] so the shell reports its real working directory when
/// done: `cd` into [cwd], run, print `<marker><$PWD>`, preserve the exit
/// code. POSIX only — the caller keeps the legacy `cd` parser on
/// Windows. Pure for unit tests.
String wrapWithCwdTracking(String command, String cwd, String marker) {
  // Note: every shell `$` below is Dart-escaped (`\$`) — only
  // ${shellQuote(cwd)} and $marker interpolate.
  return 'cd -- ${shellQuote(cwd)} || exit 1\n'
      '$command\n'
      '__CLM_EXIT=\$?\n'
      "printf '\\n$marker%s\\n' \"\$PWD\"\n"
      'exit \$__CLM_EXIT';
}

/// Split tracked output into display text + reported cwd. Marker lines
/// are dropped from display; the LAST marker wins. Pure for unit tests.
({String clean, String cwd}) parseCwdMarker(String output, String marker) {
  String? cwd;
  final kept = <String>[];
  for (final line in const LineSplitter().convert(output)) {
    if (line.startsWith(marker)) {
      final rest = line.substring(marker.length).trim();
      if (rest.isNotEmpty) cwd = rest;
    } else {
      kept.add(line);
    }
  }
  return (clean: kept.join('\n'), cwd: cwd ?? '');
}

/// Live-output `[Y/n]` prompt sniff (Mobile-Harness `shouldAutoConfirm…`
/// parity): answered once with `y` while package commands run.
bool looksLikeConfirmPrompt(String tail) => RegExp(
      r'\[Y/n\]|Do you want to continue',
      caseSensitive: false,
    ).hasMatch(tail);

/// Make `apt`/`apt-get` non-interactive (Mobile-Harness parity).
///
/// Prepends `DEBIAN_FRONTEND=noninteractive` and injects `-y` plus
/// `--force-confold`/`--force-confdef` dpkg options so package installs
/// never stall on `y/n` or conffile prompts inside the runtime. Commands
/// that already opt out, or that are not package-manager invocations
/// (`install`/`remove`/`update`/… subcommands only), pass through
/// untouched. Pure for unit tests.
String withAutoConfirm(String command) {
  final cmd = command.trim();
  if (cmd.isEmpty || Platform.isWindows) return command;
  var rest = cmd;
  var sudo = '';
  if (rest == 'sudo' || rest.startsWith('sudo ')) {
    sudo = 'sudo ';
    rest = rest.substring(5).trimLeft();
  }
  final match = RegExp(r'^(apt|apt-get)(\s|$)').firstMatch(rest);
  if (match == null) return command;
  final bin = match.group(1)!;
  var tail = rest.substring(bin.length);
  const actionable = {
    'install',
    'remove',
    'purge',
    'update',
    'upgrade',
    'dist-upgrade',
    'full-upgrade',
    'autoremove',
  };
  final sub = tail
      .trimLeft()
      .split(RegExp(r'\s+'))
      .firstWhere((t) => !t.startsWith('-'), orElse: () => '');
  if (!actionable.contains(sub)) return command;
  if (!tail.contains(RegExp(r'(^|\s)(--yes|-y)\b'))) {
    tail = '$tail -y';
  }
  if (!tail.contains('force-confold')) {
    tail = '$tail -o Dpkg::Options::=--force-confdef '
        '-o Dpkg::Options::=--force-confold';
  }
  const env = 'DEBIAN_FRONTEND=noninteractive ';
  if (cmd.startsWith(env)) return command;
  return '$env$sudo$bin$tail';
}

/// Per-session stored state (mirrored into observables for the active one).
class _SessionState {
  final List<TerminalLine> lines = [];
  final List<String> history = [];
  String workingDir = '';
  int? lastExitCode;
}

/// Session-scoped terminal (registered in main deferred init).
class TerminalService extends GetxService {
  static const maxLines = 1000;
  static const maxHistory = 100;
  static const maxPersistedLines = 200;

  /// Live transcript byte cap (Mobile-Harness parity: 200 KB). One huge
  /// `cat` must not grow memory without bound; oldest lines drop first.
  static const maxLiveChars = 200 * 1024;
  static const defaultSessionId = 'default';

  /// Active session observables (the view binds to these).
  final lines = <TerminalLine>[].obs;
  final history = <String>[].obs;
  final isRunning = false.obs;
  final workingDir = ''.obs;
  final lastExitCode = RxnInt();
  final activeSessionId = defaultSessionId.obs;

  /// Ad-hoc sessions created from the drawer ("+ New session"),
  /// persisted as ids; transcripts/history load lazily per session.
  final customSessionIds = <String>[].obs;

  /// Latest loopback URL seen in output (Mobile-Harness parity: dev
  /// servers print `http://localhost:PORT`). Null when none this run.
  final previewUrl = RxnString();

  /// Persistent interactive shell (Termux parity) for the active
  /// session. Null until [enablePersistentShell] succeeds.
  final persistentMode = false.obs;
  final sessionBackendLabel = ''.obs;
  ShellSession? _shell;
  String? _shellSessionId;

  /// The emulator to paint. Kept after the shell exits so the final
  /// screen (and any error) stays visible until a restart.
  TerminalEmulator? _lastEmulator;

  Worker? _titleWorker;

  TerminalEmulator? get emulator => _shell?.emulator ?? _lastEmulator;

  /// True when the current shell owns a real PTY.
  bool get isPty => _shell?.isPty ?? false;

  /// Latest shell-reported window title (OSC 0/2).
  final shellTitle = ''.obs;

  /// Latest auth/printable URL spotted in shell output (CLI login
  /// flows: opencode/claude/gh print a URL the user must open in a
  /// browser). The view shows an "open link" chip for it.
  final authUrl = RxnString();
  Timer? _openUrlPoll;
  String? _openUrlPollPath;
  String? _bashHistoryPath;
  int _pollTicks = 0;

  /// Recent bash commands synced from the guest's ~/.bash_history
  /// (PTY shells don't flow through [history]).
  final bashHistory = <String>[].obs;

  final Map<String, _SessionState> _sessions = {};
  Process? _process;

  /// Set by [kill]; a sandboxed one-shot run has no live handle to
  /// destroy, so the flag discards its late result instead.
  bool _stopRequested = false;

  Future<TerminalService> init() async {
    final rawCustom = _hive?.getSetting<List>('terminal_custom_sessions');
    if (rawCustom != null) {
      customSessionIds.assignAll(
          rawCustom.map((e) => e.toString()).where((e) => e.isNotEmpty));
    }
    _loadSession(defaultSessionId);
    return this;
  }

  @override
  void onClose() {
    _stopOpenUrlPoll();
    _titleWorker?.dispose();
    _titleWorker = null;
    unawaited(_shell?.stop());
    _shell = null;
    _shellSessionId = null;
    _lastEmulator = null;
    super.onClose();
  }

  HiveService? get _hive =>
      Get.isRegistered<HiveService>() ? Get.find<HiveService>() : null;

  // ── Sessions ─────────────────────────────────────────────────────

  _SessionState _stateFor(String id) =>
      _sessions.putIfAbsent(id, () => _SessionState());

}
