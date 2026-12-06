/// Lightweight pretty-printer for code files shown in the Files editor.
///
/// AI output and starter templates often arrive as minified single-line
/// blobs. This formatter re-indents HTML/CSS/JS/JSON so files are
/// readable in the editor. It only touches *compressed* sources
/// (few lines, very long lines); already-formatted files pass through
/// untouched, so hand-written code is never reflowed.
///
/// Pure Dart, string-aware (braces/semicolons inside strings and
/// comments are left alone). Not a full parser — a regex literal
/// containing unbalanced braces in minified JS can still confuse it,
/// which is acceptable for a display formatter.
library;

/// Returns [source] pretty-printed when it looks compressed for the
/// language implied by [path]; otherwise returns it unchanged.
String prettyCode(String source, String path) {
  if (source.trim().isEmpty || source.length < 120) return source;
  final lines = source.split('\n');
  var maxLine = 0;
  for (final l in lines) {
    if (l.length > maxLine) maxLine = l.length;
  }
  final avg = source.length / lines.length;
  // Already-formatted files have short lines; compressed/minified
  // sources (including partially-newlined AI output) have huge ones.
  if (maxLine < 400 && (lines.length >= 25 || avg < 140)) return source;

  final lower = path.toLowerCase();
  try {
    if (lower.endsWith('.html') || lower.endsWith('.htm')) {
      return _formatHtml(source);
    }
    if (lower.endsWith('.css')) return _formatBraces(source);
    if (lower.endsWith('.json')) return _formatBraces(source, json: true);
    if (lower.endsWith('.js') ||
        lower.endsWith('.mjs') ||
        lower.endsWith('.ts') ||
        lower.endsWith('.jsx') ||
        lower.endsWith('.tsx')) {
      return _formatBraces(source);
    }
  } catch (_) {
    return source;
  }
  return source;
}

String _indent(int level) => '  ' * level;

/// Brace/semicolon formatter for CSS, JS and JSON-ish sources.
String _formatBraces(String source, {bool json = false}) {
  final out = StringBuffer();
  var level = 0;
  var i = 0;
  final n = source.length;

  void newline() {
    // Trim trailing spaces before breaking the line.
    final text = out.toString();
    final trimmed = text.replaceAll(RegExp(r'[ \t]+$'), '');
    out.clear();
    out.write(trimmed);
    out.write('\n');
    out.write(_indent(level));
  }

  bool isWs(String c) => c == ' ' || c == '\t' || c == '\n' || c == '\r';

  while (i < n) {
    final c = source[i];

    // Strings (single, double, backtick) — copy verbatim.
    if (c == '"' || c == "'" || c == '`') {
      final quote = c;
      out.write(c);
      i++;
      while (i < n) {
        final ch = source[i];
        out.write(ch);
        i++;
        if (ch == '\\' && i < n) {
          out.write(source[i]);
          i++;
        } else if (ch == quote) {
          break;
        }
      }
      continue;
    }

    // Comments — copy verbatim to end of line/block.
    if (!json && c == '/' && i + 1 < n && source[i + 1] == '/') {
      while (i < n && source[i] != '\n') {
        out.write(source[i]);
        i++;
      }
      continue;
    }
    if (!json && c == '/' && i + 1 < n && source[i + 1] == '*') {
      out.write('/*');
      i += 2;
      while (i < n && !(source[i] == '*' && i + 1 < n && source[i + 1] == '/')) {
        out.write(source[i]);
        i++;
      }
      if (i + 1 < n) {
        out.write('*/');
        i += 2;
      }
      continue;
    }

    if (isWs(c)) {
      // Collapse whitespace runs to a single space (when mid-line).
      if (out.isNotEmpty && !out.toString().endsWith('\n') && !out.toString().endsWith(' ')) {
        out.write(' ');
      }
      i++;
      while (i < n && isWs(source[i])) {
        i++;
      }
      continue;
    }

    if (c == '{' || (json && c == '[')) {
      // Empty pair stays inline: {} / []
      var j = i + 1;
      while (j < n && isWs(source[j])) {
        j++;
      }
      final closer = c == '{' ? '}' : ']';
      if (j < n && source[j] == closer) {
        out.write(c);
        out.write(closer);
        i = j + 1;
        continue;
      }
      out.write(' ');
      // Avoid " {"m becoming "  {" after trimming logic: newline()
      // trims trailing space, so write brace then break.
      out.write(c);
      level++;
      newline();
      i++;
      continue;
    }

    if (c == '}' || (json && c == ']')) {
      if (level > 0) level--;
      newline();
      out.write(c);
      i++;
      continue;
    }

    if (c == ';' && !json) {
      out.write(';');
      // Only break lines for statement ends, not empty statements.
      newline();
      i++;
      continue;
    }
    if (c == ',' && json) {
      out.write(',');
      newline();
      i++;
      continue;
    }
    if (c == ':' && json) {
      out.write(': ');
      i++;
      while (i < n && isWs(source[i])) {
        i++;
      }
      continue;
    }

    // No space before closers / punctuation glue.
    if (c == ';' || c == ',' || c == ')' || c == ']') {
      final text = out.toString().replaceAll(RegExp(r'[ \t]+$'), '');
      out.clear();
      out.write(text);
    }
    out.write(c);
    i++;
  }

  // Tidy: drop blank runs created by the scanner.
  var result = out.toString();
  result = result.replaceAll(RegExp(r'\n[ \t]*\n'), '\n');
  final lines = result.split('\n').map((l) => l.trimRight()).toList();
  while (lines.isNotEmpty && lines.first.isEmpty) {
    lines.removeAt(0);
  }
  while (lines.isNotEmpty && lines.last.isEmpty) {
    lines.removeLast();
  }
  return lines.join('\n');
}

const _voidTags = {
  'area', 'base', 'br', 'col', 'embed', 'hr', 'img', 'input', 'link',
  'meta', 'param', 'source', 'track', 'wbr',
};

/// Tag-stack HTML formatter. <script>/<style> bodies are formatted with
/// the brace formatter; <pre>/<textarea> bodies are kept verbatim.
String _formatHtml(String source) {
  final out = StringBuffer();
  var level = 0;
  var i = 0;
  final n = source.length;
  var rawTag = ''; // script/style/pre/textarea while inside

  void line(String text) {
    if (out.isNotEmpty) out.write('\n');
    out.write(_indent(level));
    out.write(text);
  }

  while (i < n) {
    if (rawTag.isNotEmpty) {
      final close = '</$rawTag';
      final idx = source.toLowerCase().indexOf(close, i);
      final inner = idx < 0 ? source.substring(i) : source.substring(i, idx);
      if (rawTag == 'script' || rawTag == 'style') {
        final formatted = _formatBraces(inner.trim());
        if (formatted.trim().isNotEmpty) {
          for (final l in formatted.split('\n')) {
            if (l.trim().isEmpty) continue;
            line(l.trim());
          }
        }
      } else {
        // pre/textarea: verbatim (trim only outer blank lines).
        final kept = inner.trim();
        if (kept.isNotEmpty) line(kept);
      }
      i = idx < 0 ? n : idx;
      rawTag = '';
      continue;
    }

    if (source[i] == '<') {
      // Find tag end, respecting quotes.
      var j = i + 1;
      String? quote;
      while (j < n) {
        final ch = source[j];
        if (quote != null) {
          if (ch == quote) quote = null;
        } else if (ch == '"' || ch == "'") {
          quote = ch;
        } else if (ch == '>') {
          break;
        }
        j++;
      }
      if (j >= n) {
        // Unterminated '<' — treat rest as text.
        final text = source.substring(i).trim();
        if (text.isNotEmpty) line(text);
        break;
      }
      final tagRaw = source.substring(i, j + 1);
      final inner = tagRaw.substring(1, tagRaw.length - 1).trim();
      i = j + 1;

      if (inner.startsWith('!--')) {
        line(tagRaw);
        continue;
      }
      if (inner.startsWith('!')) {
        line(tagRaw);
        continue;
      }
      final isClosing = inner.startsWith('/');
      final selfClosing = inner.endsWith('/');
      final nameMatch = RegExp(r'^/?\s*([a-zA-Z][a-zA-Z0-9-]*)').firstMatch(inner);
      final name = (nameMatch?.group(1) ?? '').toLowerCase();

      if (isClosing) {
        if (level > 0) level--;
        line(tagRaw);
        continue;
      }
      line(tagRaw);
      if (selfClosing || _voidTags.contains(name)) continue;
      level++;
      if (name == 'script' || name == 'style' || name == 'pre' || name == 'textarea') {
        rawTag = name;
      }
      continue;
    }

    // Text between tags.
    var j = source.indexOf('<', i);
    if (j < 0) j = n;
    final text = source.substring(i, j).replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.isNotEmpty) line(text);
    i = j;
  }

  return out.toString();
}
