part of 'office_io.dart';

  List<OfficeBlock> _readCsv(String src) {
    final rows = <List<String>>[];
    for (final line in src.split(RegExp(r'\r?\n'))) {
      if (line.trim().isEmpty) continue;
      final cells = <String>[];
      final sb = StringBuffer();
      var quoted = false;
      for (var i = 0; i < line.length; i++) {
        final c = line[i];
        if (c == '"') {
          if (quoted && i + 1 < line.length && line[i + 1] == '"') {
            sb.write('"');
            i++;
          } else {
            quoted = !quoted;
          }
        } else if (c == ',' && !quoted) {
          cells.add(sb.toString().trim());
          sb.clear();
        } else {
          sb.write(c);
        }
      }
      cells.add(sb.toString().trim());
      rows.add(cells);
    }
    if (rows.isEmpty) throw const DocException('This CSV is empty.');
    return [OfficeBlock(kind: BlockKind.table, table: rows, label: 'CSV')];
  }

  // ── RTF / HTML (for mislabelled ".doc" files) ───────────────────

  List<OfficeBlock> _readRtf(String src) {
    var s = src;
    // Drop destination groups we never need.
    for (final head in [
      r'{\fonttbl',
      r'{\colortbl',
      r'{\stylesheet',
      r'{\info',
      r'{\pict',
      r'{\themedata',
      r'{\datastore',
      r'{\listtable',
      r'{\listoverridetable',
      r'{\rsidtbl',
      r'{\generator',
    ]) {
      var i = s.indexOf(head);
      while (i >= 0) {
        final end = _matchingBrace(s, i);
        if (end < 0) break;
        s = s.substring(0, i) + s.substring(end + 1);
        i = s.indexOf(head);
      }
    }
    final sb = StringBuffer();
    var i = 0;
    var skipGroup = false;
    var depth = 0;
    while (i < s.length) {
      final c = s[i];
      if (c == '{') {
        depth++;
        skipGroup = i + 1 < s.length &&
            s[i + 1] == '\\' &&
            i + 2 < s.length &&
            s[i + 2] == '*';
        i++;
        continue;
      }
      if (c == '}') {
        depth--;
        if (depth == 0) skipGroup = false;
        i++;
        continue;
      }
      if (c == '\\') {
        final m = RegExp(r"\\([a-zA-Z]+)(-?\d+)? ?|\\'([0-9a-fA-F]{2})|\\(.)")
            .matchAsPrefix(s, i);
        if (m == null) {
          i++;
          continue;
        }
        final word = m.group(1);
        if (m.group(3) != null) {
          if (!skipGroup) sb.writeCharCode(int.parse(m.group(3)!, radix: 16));
        } else if (word != null) {
          if (!skipGroup) {
            if (word == 'par' ||
                word == 'line' ||
                word == 'sect' ||
                word == 'page') {
              sb.write('\n');
            } else if (word == 'tab') {
              sb.write('\t');
            } else if (word == 'u' && m.group(2) != null) {
              final v = int.tryParse(m.group(2)!);
              if (v != null) {
                sb.writeCharCode(v < 0 ? v + 65536 : v);
                // Skip the fallback character after \uN.
                final after = s.substring(m.end);
                if (after.startsWith("'??") ||
                    RegExp(r"^'[0-9a-fA-F]{2}").hasMatch(after)) {
                  i = m.end + 3;
                  continue;
                } else if (after.startsWith('?')) {
                  i = m.end + 1;
                  continue;
                }
              }
            } else if (word == 'emdash') {
              sb.write('\u2014');
            } else if (word == 'endash') {
              sb.write('\u2013');
            } else if (word == 'lquote') {
              sb.write('\u2018');
            } else if (word == 'rquote') {
              sb.write('\u2019');
            } else if (word == 'ldblquote') {
              sb.write('\u201C');
            } else if (word == 'rdblquote') {
              sb.write('\u201D');
            } else if (word == 'bullet') {
              sb.write('\u2022');
            }
          }
        } else if (m.group(4) != null) {
          if (!skipGroup) sb.write(m.group(4));
        }
        i = m.end;
        continue;
      }
      if (c == '\r' || c == '\n') {
        i++;
        continue;
      }
      if (!skipGroup) sb.write(c);
      i++;
    }
    final blocks = <OfficeBlock>[];
    for (final line in sb.toString().split('\n')) {
      final t = line.trim();
      if (t.isNotEmpty) {
        blocks.add(OfficeBlock(kind: BlockKind.paragraph, text: t));
      }
    }
    if (blocks.isEmpty) {
      throw const DocException('No readable text found in this file.');
    }
    return blocks;
  }

  int _matchingBrace(String s, int open) {
    var depth = 0;
    for (var i = open; i < s.length; i++) {
      final c = s[i];
      if (c == '\\') {
        i++;
        continue;
      }
      if (c == '{') {
        depth++;
      } else if (c == '}') {
        depth--;
        if (depth == 0) return i;
      }
    }
    return -1;
  }

  List<OfficeBlock> _readHtml(String src) {
    var s = src;
    s = s.replaceAll(
        RegExp(r'<script[\s\S]*?</script>', caseSensitive: false), '');
    s = s.replaceAll(
        RegExp(r'<style[\s\S]*?</style>', caseSensitive: false), '');
    s = s.replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');
    s = s.replaceAll(RegExp(r'<(h[1-6])[^>]*>', caseSensitive: false), '\n@H@');
    s = s.replaceAll(
        RegExp(r'</(p|div|tr|li|h[1-6]|table|br)[^>]*>', caseSensitive: false),
        '\n');
    s = s.replaceAll(RegExp(r'</t[dh][^>]*>', caseSensitive: false), '\t');
    s = s.replaceAll(RegExp(r'<[^>]+>'), '');
    s = s
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&amp;', '&');
    final blocks = <OfficeBlock>[];
    for (var line in s.split('\n')) {
      final isHeading = line.startsWith('@H@');
      var t = line.replaceAll('@H@', '').trim();
      t = t.replaceAll(RegExp(r'[\t ]+$'), '');
      if (t.isEmpty) continue;
      blocks.add(OfficeBlock(
          kind: isHeading ? BlockKind.heading : BlockKind.paragraph,
          text: t,
          level: 1));
    }
    if (blocks.isEmpty) {
      throw const DocException('No readable text found in this file.');
    }
    return blocks;
  }

  // ── writing ─────────────────────────────────────────────────────


