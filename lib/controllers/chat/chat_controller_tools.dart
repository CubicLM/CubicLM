part of '../chat_controller.dart';

extension ChatControllerTools on ChatController {
  /// True when raw text contains any <tool_call> tag (even malformed).
  bool _hasToolCallTag(String raw) {
    return raw.toLowerCase().contains('<tool_call');
  }

  /// Remove all <tool_call> blocks so raw tool syntax never shows in chat.
  /// Handles well-formed + malformed tiny-model variants.
  String _stripToolCalls(String text) {
    var s = text.replaceAll(
        RegExp(r'<tool_call\b[^>]*>([\s\S]*?)</tool_call>',
            caseSensitive: false),
        '');
    s = s.replaceAll(
        RegExp(r'<tool_call\b[^>]*?</tool_call>', caseSensitive: false), '');
    s = s.replaceAll(RegExp(r'<tool_call\b[^>]*>', caseSensitive: false), '');
    s = s.replaceAll(RegExp(r'</tool_call>', caseSensitive: false), '');
    return s.trim();
  }

  /// Tolerant tool-call parser: accepts canonical JSON body plus the
  /// malformed shapes tiny local models emit (arg="..." attribute,
  /// plain path/command string). Returns [{name, args}].
  List<Map<String, dynamic>> _parseToolCalls(String raw) {
    final out = <Map<String, dynamic>>[];
    // Well-formed: <tool_call name="x">BODY</tool_call>
    final wellFormed = RegExp(
        r'<tool_call\b([^>]*)>([\s\S]*?)</tool_call>',
        caseSensitive: false);
    // Malformed (missing '>'): <tool_call ... </tool_call>
    final malformed = RegExp(r'<tool_call\b([^>]*?)</tool_call>',
        caseSensitive: false);
    final seen = <String>{};
    for (final m in [...wellFormed.allMatches(raw), ...malformed.allMatches(raw)]) {
      final key = '${m.start}:${m.end}';
      if (!seen.add(key)) continue;
      final attr = m.groupCount >= 1 ? (m.group(1) ?? '') : '';
      String body = '';
      try {
        body = m.groupCount >= 2 ? (m.group(2) ?? '') : '';
      } catch (_) {
        body = '';
      }
      final nameMatch =
          RegExp(r'name\s*=\s*"([^"]+)"').firstMatch(attr) ??
              RegExp(r"name\s*=\s*'([^']+)'").firstMatch(attr);
      var name = nameMatch?.group(1)?.trim() ?? '';
      // Malformed capture may swallow name into one blob —
      // e.g. name="run_shell" arg="/path" — re-extract first token.
      if (name.contains(' ')) {
        name = name.split(RegExp(r'\s+')).first.replaceAll('"', '').trim();
      }
      if (name.isEmpty || name.contains(' ') || name.contains('=')) continue;

      Map<String, dynamic>? args;
      // 1. JSON body: {"path": "..."} / {"command": "..."}
      final trimmedBody = body.trim();
      if (trimmedBody.startsWith('{')) {
        try {
          final decoded = jsonDecode(trimmedBody);
          if (decoded is Map) args = Map<String, dynamic>.from(decoded);
        } catch (_) {}
      }
      // 2. arg="..." / command="..." / path="..." attributes.
      args ??= _argsFromAttributes(attr);
      // 3. Plain string body (a path or shell command).
      if (args == null && trimmedBody.isNotEmpty) {
        args = _argsFromPlainBody(name, trimmedBody);
      }
      args ??= _argsFromAttributes(attr) ?? <String, dynamic>{};
      out.add({'name': name, 'args': args});
    }
    return out;
  }

  Map<String, dynamic>? _argsFromAttributes(String attr) {
    String? pick(String key) {
      return RegExp('$key\\s*=\\s*"([^"]+)"')
              .firstMatch(attr)
              ?.group(1) ??
          RegExp("$key\\s*=\\s*'([^']+)'").firstMatch(attr)?.group(1);
    }

    final path = pick('path');
    final command = pick('command');
    final arg = pick('arg');
    if (path == null && command == null && arg == null) return null;
    final value = (path ?? command ?? arg ?? '').trim();
    if (value.isEmpty) return null;
    // Route generic arg="..." by tool: shell needs `command`, files need `path`.
    return {'path': value, 'command': value};
  }

  Map<String, dynamic> _argsFromPlainBody(String name, String body) {
    var v = body.trim().replaceAll(RegExp(r'^["\x27]+|["\x27]+$'), '').trim();
    // Strip stray attribute tail if model crammed it into the body.
    v = v.split(RegExp(r'\s+arg\s*=')).first.trim();
    return {'path': v, 'command': v};
  }
}
