/// Agent Workspace diagnostics — route failures into System Logs.
///
/// Two very different failure classes reach the agent loop:
/// - **Model-fixable**: a wrong path, a syntax error, a failing test. The
///   model can recover on the next turn, so these stay DEBUG (visible when
///   filtering, never an alarming error row).
/// - **Environment / workspace weaknesses**: missing runtime, PRoot or
///   sandbox unavailable, unknown tool schema, permissions, API/quota
///   failures. The model cannot fix these by editing code, so they become
///   ERROR rows in the Agent lane — exactly the signal needed to make the
///   workspace itself better.
library;

import 'package:get/get.dart';

import '../app_log_service.dart';

class AgentDiagnostics {
  /// Lowercase substrings that mark a failure the model cannot repair.
  static const environmentPatterns = <String>[
    'proot',
    'not installed',
    'command not found',
    'is not recognized as an internal or external command',
    'permission denied',
    'read-only file system',
    'no local model loaded',
    'inferenceservice',
    'cloudservice',
    'toolregistry',
    'sandbox',
    'api key',
    'unauthorized',
    '401',
    '403',
    '429',
    'quota',
    'socketexception',
    'connection refused',
    'connection reset',
    'unknown tool',
    'workspace unavailable',
    'outside the workspace',
    'not running',
  ];

  /// True when [text] describes an environment/workspace problem rather
  /// than something the model could fix in the next turn. Pure for tests.
  static bool isEnvironmentIssue(String text) {
    final lower = text.toLowerCase();
    return environmentPatterns.any(lower.contains);
  }

  /// Record a failed tool call. Never throws, never logs prompts or file
  /// contents — only the tool name, a short argument preview and a clipped
  /// output tail.
  static void toolFailed(
    String tool,
    Map<String, dynamic> args,
    String output,
  ) {
    try {
      if (!Get.isRegistered<AppLogService>()) return;
      final log = Get.find<AppLogService>();
      final env = isEnvironmentIssue(output);
      final buffer = StringBuffer();
      final preview = argsPreview(args);
      if (preview.isNotEmpty) buffer.writeln('args: $preview');
      buffer.write(clip(output));
      if (env) {
        log.error(
          'Agent environment issue: $tool',
          details: buffer.toString(),
          category: LogCategory.agent,
        );
      } else {
        log.debug(
          'Agent tool failed: $tool',
          details: buffer.toString(),
          category: LogCategory.agent,
        );
      }
    } catch (_) {}
  }

  /// Record a whole-run failure only when it is environmental; ordinary
  /// model failures already have their own warning row in the controller.
  static void runFailed(String error) {
    try {
      if (!isEnvironmentIssue(error)) return;
      if (!Get.isRegistered<AppLogService>()) return;
      Get.find<AppLogService>().error(
        'Agent run blocked by environment',
        details: clip(error),
        category: LogCategory.agent,
      );
    } catch (_) {}
  }

  /// First display-safe argument (path/command/query), never file contents.
  static String argsPreview(Map<String, dynamic> args) {
    try {
      for (final key in ['path', 'file_path', 'command', 'query', 'url']) {
        final value = args[key];
        if (value is String && value.trim().isNotEmpty) {
          final s = value.trim().replaceAll('\n', ' ');
          return s.length > 120 ? '${s.substring(0, 120)}…' : s;
        }
      }
    } catch (_) {}
    return '';
  }

  /// Keep log rows readable (and small enough for crash persistence).
  static String clip(String text, [int max = 600]) {
    final trimmed = text.trim();
    if (trimmed.length <= max) return trimmed;
    return '${trimmed.substring(0, max)}…';
  }
}
