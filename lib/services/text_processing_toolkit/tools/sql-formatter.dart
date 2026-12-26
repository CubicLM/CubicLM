part of '../../text_processing_toolkit_service.dart';

/// SQL Formatter — tool implementation (sql-formatter).

const Set<String> _tptSqlKeywords = {
  'SELECT', 'FROM', 'WHERE', 'GROUP', 'BY', 'HAVING', 'ORDER', 'LIMIT',
  'OFFSET', 'INSERT', 'INTO', 'VALUES', 'UPDATE', 'SET', 'DELETE', 'JOIN',
  'LEFT', 'RIGHT', 'INNER', 'OUTER', 'FULL', 'CROSS', 'ON', 'AS', 'AND',
  'OR', 'NOT', 'NULL', 'IS', 'IN', 'LIKE', 'ILIKE', 'BETWEEN', 'EXISTS',
  'CASE', 'WHEN', 'THEN', 'ELSE', 'END', 'DISTINCT', 'ALL', 'UNION',
  'INTERSECT', 'EXCEPT', 'ASC', 'DESC', 'WITH', 'RETURNING', 'CREATE',
  'TABLE', 'ALTER', 'DROP', 'INDEX', 'VIEW', 'PRIMARY', 'KEY', 'FOREIGN',
  'REFERENCES', 'DEFAULT', 'CONSTRAINT', 'UNIQUE', 'CHECK', 'USING', 'OVER',
  'PARTITION', 'WINDOW', 'FETCH', 'FIRST', 'NEXT', 'ROWS', 'ONLY', 'TRUE',
  'FALSE', 'CAST', 'COUNT', 'SUM', 'AVG', 'MIN', 'MAX', 'COALESCE',
  'REPLACE', 'TRUNCATE', 'BEGIN', 'COMMIT', 'ROLLBACK', 'GRANT', 'REVOKE',
};

List<String> _tptSqlTokenize(String input) {
  final tokens = <String>[];
  var i = 0;
  while (i < input.length) {
    final c = input[i];
    if (RegExp(r'\s').hasMatch(c)) {
      i++;
      continue;
    }
    if (c == "'" || c == '"' || c == '`') {
      final q = c;
      final sb = StringBuffer(q);
      i++;
      while (i < input.length) {
        final ch = input[i];
        sb.write(ch);
        if (ch == q) {
          if (i + 1 < input.length && input[i + 1] == q) {
            sb.write(input[i + 1]);
            i += 2;
            continue;
          }
          i++;
          break;
        }
        if (ch == '\\' && i + 1 < input.length && q != '`') {
          sb.write(input[i + 1]);
          i += 2;
          continue;
        }
        i++;
      }
      tokens.add(sb.toString());
      continue;
    }
    if (c == '-' && i + 1 < input.length && input[i + 1] == '-') {
      final end = input.indexOf('\n', i);
      tokens.add(input.substring(i, end < 0 ? input.length : end).trimRight());
      i = end < 0 ? input.length : end + 1;
      continue;
    }
    if (c == '/' && i + 1 < input.length && input[i + 1] == '*') {
      final end = input.indexOf('*/', i + 2);
      final stop = end < 0 ? input.length : end + 2;
      tokens.add(input.substring(i, stop));
      i = stop;
      continue;
    }
    if (RegExp(r'[A-Za-z_]').hasMatch(c)) {
      final start = i;
      while (i < input.length && RegExp(r'[A-Za-z0-9_$]').hasMatch(input[i])) {
        i++;
      }
      tokens.add(input.substring(start, i));
      continue;
    }
    if (RegExp(r'[0-9]').hasMatch(c)) {
      final start = i;
      while (i < input.length && RegExp(r'[0-9A-Fa-fxX._]').hasMatch(input[i])) {
        i++;
      }
      tokens.add(input.substring(start, i));
      continue;
    }
    final two = i + 1 < input.length ? input.substring(i, i + 2) : '';
    if (const ['<=', '>=', '<>', '!=', '||', '::', '->', '=>', '&&'].contains(two)) {
      tokens.add(two);
      i += 2;
      continue;
    }
    tokens.add(c);
    i++;
  }
  return tokens;
}

String _tptSqlCase(String word, String keywordCase) {
  if (!_tptSqlKeywords.contains(word.toUpperCase())) return word;
  switch (keywordCase) {
    case 'lower':
      return word.toLowerCase();
    case 'preserve':
      return word;
    default:
      return word.toUpperCase();
  }
}

TptResult _tptSqlFormatter(Map<String, dynamic> v) {
  final input = _s(v, 'input').trim();
  if (input.isEmpty) return const TptResult(output: '', detail: 'Enter a SQL query.');
  final keywordCase = _s(v, 'keywordCase', 'upper');
  final indentStyle = _s(v, 'indentStyle', 'standard');
  final tokens = _tptSqlTokenize(input);
  final lines = <String>[];
  var cur = '';
  var parenDepth = 0;
  String clause = '';
  var itemMode = false;

  void flush() {
    final t = cur.trimRight();
    if (t.trim().isNotEmpty) lines.add(t);
    cur = '';
  }

  String kw(String w) => _tptSqlCase(w, keywordCase);
  String upper(String t) => t.toUpperCase();
  bool isClauseKw(String u) => const {
        'SELECT', 'FROM', 'WHERE', 'HAVING', 'LIMIT', 'OFFSET', 'SET', 'VALUES',
        'RETURNING', 'UNION', 'INTERSECT', 'EXCEPT',
      }.contains(u);
  bool isJoinModifier(String u) => const {'LEFT', 'RIGHT', 'INNER', 'OUTER', 'FULL', 'CROSS'}.contains(u);

  void append(String t, {bool space = true}) {
    if (cur.isEmpty) {
      cur = '  $t';
    } else if (!space) {
      cur = '$cur$t';
    } else {
      cur = '$cur $t';
    }
  }

  for (var i = 0; i < tokens.length; i++) {
    final tok = tokens[i];
    final u = upper(tok);
    final nextU = i + 1 < tokens.length ? upper(tokens[i + 1]) : '';

    if (tok == '(') {
      final prev = cur.trimRight();
      final prevWord = RegExp(r'([A-Za-z_][A-Za-z0-9_]*)$').firstMatch(prev)?.group(1)?.toUpperCase();
      final noSpace = prevWord != null &&
          !const {'IN', 'EXISTS', 'VALUES', 'AND', 'OR', 'NOT', 'ON', 'WHERE', 'SELECT', 'FROM', 'AS', 'CASE', 'WHEN', 'THEN', 'ELSE', 'OVER', 'BY'}.contains(prevWord);
      append('(', space: !noSpace);
      parenDepth++;
      continue;
    }
    if (tok == ')') {
      parenDepth = math.max(0, parenDepth - 1);
      append(')', space: false);
      continue;
    }
    if (parenDepth > 0) {
      if (tok == ',') {
        append(',', space: false);
        append(' ', space: true);
      } else if (tok == '.') {
        append('.', space: false);
      } else {
        append(kw(tok), space: true);
      }
      continue;
    }

    // Multi-word clauses.
    if ((u == 'GROUP' || u == 'ORDER') && nextU == 'BY') {
      flush();
      lines.add('  ${kw(u)} ${kw('BY')}');
      clause = u;
      itemMode = true;
      i++;
      continue;
    }
    if (u == 'JOIN' || (isJoinModifier(u) && _tptNextJoin(tokens, i))) {
      flush();
      // Add JOIN modifiers on one line.
      if (isJoinModifier(u)) {
        final parts = <String>[kw(u)];
        var j = i + 1;
        while (j < tokens.length) {
          final nu = upper(tokens[j]);
          if (isJoinModifier(nu) || nu == 'JOIN') {
            parts.add(kw(nu));
            j++;
            if (nu == 'JOIN') break;
          } else {
            break;
          }
        }
        // If no JOIN follows, treat as clause-like keyword only.
        if (parts.contains('JOIN')) {
          lines.add('${parts.join(' ')} ${_tptSqlRenderInline(tokens.sublist(j, _tptJoinEnd(tokens, j)), keywordCase)}'.trimRight());
          i = _tptJoinEnd(tokens, j) - 1;
          clause = 'JOIN';
          itemMode = false;
          continue;
        }
      }
      if (u == 'JOIN') {
        lines.add(kw('JOIN'));
        clause = 'JOIN';
        itemMode = false;
        continue;
      }
    }
    if (isClauseKw(u)) {
      flush();
      if (u == 'UNION' && (nextU == 'ALL' || nextU == 'DISTINCT')) {
        lines.add('  ${kw(u)} ${kw(nextU)}');
        i++;
      } else {
        lines.add('  ${kw(u)}');
        if (u == 'SELECT' && (nextU == 'DISTINCT' || nextU == 'ALL')) {
          final last = lines.removeLast();
          lines.add('$last ${kw(nextU)}');
          i++;
        }
      }
      clause = u;
      itemMode = const {'SELECT', 'FROM', 'WHERE', 'HAVING', 'LIMIT', 'OFFSET', 'SET', 'VALUES', 'RETURNING', 'GROUP', 'ORDER'}.contains(u);
      continue;
    }
    if ((u == 'AND' || u == 'OR') && (clause == 'WHERE' || clause == 'HAVING')) {
      append(' ');
      flush();
      append(kw(u), space: false);
      continue;
    }
    if (tok == ',') {
      append(',', space: false);
      if (itemMode) {
        flush();
      }
      continue;
    }
    if (tok == '.') {
      append('.', space: false);
      continue;
    }
    if (tok == ';') {
      append(';', space: false);
      flush();
      clause = '';
      itemMode = false;
      continue;
    }
    final isOperator = const ['=', '<', '>', '<=', '>=', '<>', '!=', '+', '-', '*', '/', '%', '||', '::'].contains(tok);
    if (isOperator) {
      append(tok, space: true);
      continue;
    }
    if (tok.startsWith('--') || tok.startsWith('/*')) {
      append(tok);
      flush();
      continue;
    }
    append(kw(tok), space: true);
  }
  flush();

  var outLines = lines;
  if (indentStyle == 'tabularLeft') {
    outLines = [for (final l in lines) l.replaceFirst(RegExp(r'^  '), l.startsWith('  ') ? '  ' : '')];
  } else if (indentStyle == 'tabularRight') {
    outLines = [for (final l in lines) l];
  }
  // Clean spacing around punctuation created by token appends.
  outLines = outLines
      .map((l) => l
          .replaceAll(RegExp(r'\s+,'), ',')
          .replaceAll(RegExp(r'\(\s+'), '(')
          .replaceAll(RegExp(r'\s+\)'), ')')
          .replaceAll(RegExp(r'\.\s+'), '.')
          .replaceAll(RegExp(r'\s+;'), ';')
          .replaceAll(RegExp(r'[ \t]+$'), ''))
      .where((l) => l.trim().isNotEmpty)
      .toList();
  return TptResult(
    output: outLines.join('\n'),
    detail: 'Formatted SQL (${keywordCase == 'preserve' ? 'preserved keyword case' : '$keywordCase keywords'}, $indentStyle indent).',
  );
}

bool _tptNextJoin(List<String> tokens, int i) {
  for (var j = i + 1; j < tokens.length && j <= i + 3; j++) {
    final u = tokens[j].toUpperCase();
    if (u == 'JOIN') return true;
    if (!const {'LEFT', 'RIGHT', 'INNER', 'OUTER', 'FULL', 'CROSS'}.contains(u)) return false;
  }
  return false;
}

int _tptJoinEnd(List<String> tokens, int start) {
  for (var j = start; j < tokens.length; j++) {
    final u = tokens[j].toUpperCase();
    if (const {
      'WHERE', 'GROUP', 'ORDER', 'HAVING', 'LIMIT', 'OFFSET', 'UNION',
      'JOIN', 'LEFT', 'RIGHT', 'INNER', 'OUTER', 'FULL', 'CROSS', 'SET',
      'VALUES', 'RETURNING', 'SELECT', 'FROM',
    }.contains(u)) {
      return j;
    }
    if (tokens[j] == ';') return j;
  }
  return tokens.length;
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsSqlFormatter() => [
        _mult('input', 'SQL query',
            def:
                'SELECT u.id, u.name, COUNT(o.id) AS orders FROM users u LEFT JOIN orders o ON o.user_id = u.id WHERE u.active = 1 AND o.created_at > \'2024-01-01\' GROUP BY u.id, u.name ORDER BY orders DESC LIMIT 10'),
        _choice('dialect', 'Dialect',
            'sql|postgresql|mysql|mariadb|sqlite|transactsql|plsql|bigquery|spark',
            def: 'sql'),
        _choice('keywordCase', 'Keyword case', 'upper|lower|preserve',
            def: 'upper'),
        _choice('indentStyle', 'Indent style',
            'standard|tabularLeft|tabularRight', def: 'standard'),
      ];
