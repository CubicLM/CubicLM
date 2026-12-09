// Pure string serialization — no Flutter/GetX imports needed.

/// Chat transcript export (Markdown serialization). Pure —
/// unit-tested.
/// Serializes the builder transcript to Markdown (chat export). Pure —
/// unit-tested. Activity entries become a compact step list.
String transcriptToMarkdown(List<Map<String, dynamic>> transcript) {
  final buf = StringBuffer('# CubicWeb Builder conversation\n');
  for (final m in transcript) {
    final role = (m['role'] ?? '').toString();
    final text = (m['text'] ?? '').toString().trim();
    if (role == 'activity') {
      buf.writeln('\n## Activity\n');
      final steps = m['steps'];
      if (steps is List) {
        for (final s in steps.whereType<Map>()) {
          buf.writeln('- ${s['text'] ?? ''}');
        }
      }
      continue;
    }
    if (role == 'screenshot') {
      buf.writeln('\n## 🤖 Assistant\n');
      buf.writeln('![Preview screenshot](browser-automation-screenshot)');
      continue;
    }
    if (text.isEmpty) continue;
    buf.writeln(role == 'user' ? '\n## 🧑 You\n' : '\n## 🤖 Assistant\n');
    buf.writeln(text);
  }
  return buf.toString();
}
