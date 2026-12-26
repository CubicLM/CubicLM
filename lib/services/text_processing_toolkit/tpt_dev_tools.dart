part of '../text_processing_toolkit_service.dart';

// ── Dev tools dispatcher ───────────────────────────────────────────────────

Future<TptResult?> _runTptDevToolImpl(
  String slug,
  Map<String, dynamic> v,
) async {
  switch (slug) {
    case 'json-minify':
      final parsed = jsonDecode(_s(v, 'input'));
      return TptResult(
        output: jsonEncode(parsed),
        detail: 'JSON minified.${_tptJsonBytesNote(_s(v, 'input'), jsonEncode(parsed))}',
      );
    case 'json-formatter':
      final parsed = jsonDecode(_s(v, 'input'));
      final mode = _s(v, 'mode', 'pretty');
      final sorted = _b(v, 'sortKeys', true) ? _tptSortJson(parsed) : parsed;
      final indent = _i(v, 'indent', 2).clamp(0, 8);
      final out = mode == 'minify'
          ? jsonEncode(sorted)
          : (indent == 0
              ? const JsonEncoder.withIndent('').convert(sorted)
              : JsonEncoder.withIndent(' ' * indent).convert(sorted));
      return TptResult(
        output: out,
        detail: mode == 'minify' ? 'JSON minified.' : 'JSON formatted with $indent-space indent.',
      );
    case 'docker-run-to-compose':
      return _tptDockerRunToCompose(_s(v, 'input'));
    case 'regex-playground':
      return _tptRegexPlayground(v);
    case 'html-cleaner':
      final out = _stripHtmlTags(_s(v, 'input'), keepBreaks: _b(v, 'keepBreaks', true));
      return TptResult(
        output: out,
        detail: 'Removed HTML tags. ${out.split('\n').length} line(s) remaining.',
      );
    case 'markdown-formatter':
      final input = _s(v, 'input');
      final mode = _s(v, 'mode', 'md2html');
      final out = mode == 'html2md' ? _tptHtmlToMarkdown(input) : _tptMarkdownToHtml(input);
      return TptResult(
        output: out,
        detail: mode == 'html2md' ? 'Converted HTML to Markdown.' : 'Converted Markdown to HTML.',
      );
    case 'slug-generator':
      return _tptSlugGenerator(v);
    case 'keyword-density':
      return _tptKeywordDensity(v);
    case 'base64-encode':
      return _tptBase64Tool(v);
    case 'hash-generator':
      return _tptHashGenerator(v);
    case 'hex-binary':
      return _tptHexBinary(v);
    case 'html-entities':
      return _tptHtmlEntitiesTool(v);
    case 'jwt-decoder':
      return _tptJwtDecoder(v);
    case 'morse-code':
      return _tptMorseTool(v);
    case 'nato-phonetic':
      return TptResult(
        output: _tptNato(_s(v, 'input')),
        detail: 'Converted to NATO phonetic alphabet.',
      );
    case 'shavian-transliterator':
      return _tptShavian(v);
    case 'number-base':
      return _tptNumberBase(v);
    case 'password-generator':
      return _tptPasswordGenerator(v);
    case 'sql-formatter':
      return _tptSqlFormatter(v);
    case 'string-escape':
      return _tptStringEscape(v);
    case 'timestamp-converter':
      return _tptTimestampConverter(v);
    case 'url-encoder':
      return _tptUrlEncoder(v);
    case 'url-parser':
      return _tptUrlParser(v);
    case 'uuid-generator':
      return _tptUuidGenerator(v);
    case 'color-converter':
      return _tptColorConverter(v);
    case 'csv-json':
      return _tptCsvJson(v);
    case 'xml-formatter':
      return _tptXmlFormatter(v);
    case 'yaml-prettify':
      return _tptYamlPrettify(v);
  }
  return null;
}

String _tptJsonBytesNote(String input, String output) =>
    ' ${utf8.encode(input).length} → ${utf8.encode(output).length} bytes.';

dynamic _tptSortJson(dynamic value) {
  if (value is Map) {
    final keys = value.keys.map((k) => k.toString()).toList()..sort();
    return {for (final k in keys) k: _tptSortJson(value[k])};
  }
  if (value is List) return value.map(_tptSortJson).toList();
  return value;
}

// ── Docker run → compose ──────────────────────────────────────────────────

List<String> _tptShellSplit(String input) {
  final tokens = <String>[];
  final sb = StringBuffer();
  String? quote;
  var has = false;
  for (var i = 0; i < input.length; i++) {
    final c = input[i];
    if (quote != null) {
      if (c == '\\' && quote == '"' && i + 1 < input.length) {
        has = true;
        sb.write(input[++i]);
      } else if (c == quote) {
        quote = null;
      } else {
        has = true;
        sb.write(c);
      }
      continue;
    }
    if (c == '"' || c == "'") {
      quote = c;
      has = true;
    } else if (c == '\\' && i + 1 < input.length) {
      has = true;
      sb.write(input[++i]);
    } else if (RegExp(r'\s').hasMatch(c)) {
      if (has) {
        tokens.add(sb.toString());
        sb.clear();
        has = false;
      }
    } else {
      has = true;
      sb.write(c);
    }
  }
  if (has) tokens.add(sb.toString());
  return tokens;
}

TptResult _tptDockerRunToCompose(String input) {
  final raw = input.trim();
  if (raw.isEmpty) throw ArgumentError('Enter a docker run command.');
  var tokens = _tptShellSplit(raw);
  if (tokens.isEmpty) throw ArgumentError('Empty command.');
  if (tokens.first == 'docker') tokens = tokens.sublist(1);
  if (tokens.isEmpty || tokens.first != 'run') {
    throw ArgumentError('Command must start with "docker run".');
  }
  tokens = tokens.sublist(1);

  final ports = <String>[];
  final volumes = <String>[];
  final env = <String>[];
  final envFiles = <String>[];
  final labels = <String>[];
  final logOpts = <String>[];
  final capAdd = <String>[];
  final capDrop = <String>[];
  final devices = <String>[];
  final unsupported = <String>[];
  String? name, restart, hostname, user, workdir, entrypoint, network, image;
  bool privileged = false, rm = false, init = false, readOnly = false;
  String? memory, cpus;
  final command = <String>[];
  var i = 0;

  String needValue(String flag) {
    if (i + 1 >= tokens.length) throw ArgumentError('Missing value for $flag');
    return tokens[++i];
  }

  bool parseBool(String flag, String val) {
    if (val == 'true' || val == '1') return true;
    if (val == 'false' || val == '0') return false;
    throw ArgumentError('Invalid boolean "$val" for $flag');
  }

  const valueFlags = <String, String>{
    '-p': 'port', '--publish': 'port',
    '-v': 'volume', '--volume': 'volume',
    '-e': 'env', '--env': 'env',
    '--env-file': 'envFile',
    '--name': 'name',
    '--restart': 'restart',
    '-h': 'hostname', '--hostname': 'hostname',
    '-u': 'user', '--user': 'user',
    '-w': 'workdir', '--workdir': 'workdir',
    '--entrypoint': 'entrypoint',
    '--network': 'network', '--net': 'network',
    '--label': 'label', '-l': 'label',
    '--log-opt': 'logOpt',
    '--cap-add': 'capAdd',
    '--cap-drop': 'capDrop',
    '--device': 'device',
    '--memory': 'memory', '-m': 'memory',
    '--cpus': 'cpus',
  };
  const boolFlags = <String, String>{
    '-d': 'detach', '--detach': 'detach',
    '--rm': 'rm',
    '--privileged': 'privileged',
    '--init': 'init',
    '--read-only': 'readOnly',
    '-i': 'interactive', '--interactive': 'interactive',
    '-t': 'tty', '--tty': 'tty',
    '--it': 'it', '-it': 'it',
  };

  for (; i < tokens.length; i++) {
    final t = tokens[i];
    if (t == '--') {
      i++;
      while (i < tokens.length) {
        (image == null ? command : command).add(tokens[i]);
        image ??= tokens[i];
        i++;
      }
      break;
    }
    if (t.startsWith('--') && t.contains('=')) {
      final eq = t.indexOf('=');
      final flag = t.substring(0, eq);
      final val = t.substring(eq + 1);
      final kind = valueFlags[flag];
      if (kind != null) {
        switch (kind) {
          case 'port':
            ports.add(val);
          case 'volume':
            volumes.add(val);
          case 'env':
            env.add(val);
          case 'envFile':
            envFiles.add(val);
          case 'name':
            name = val;
          case 'restart':
            restart = val;
          case 'hostname':
            hostname = val;
          case 'user':
            user = val;
          case 'workdir':
            workdir = val;
          case 'entrypoint':
            entrypoint = val;
          case 'network':
            network = val;
          case 'label':
            labels.add(val);
          case 'logOpt':
            logOpts.add(val);
          case 'capAdd':
            capAdd.add(val);
          case 'capDrop':
            capDrop.add(val);
          case 'device':
            devices.add(val);
          case 'memory':
            memory = val;
          case 'cpus':
            cpus = val;
        }
        continue;
      }
      if (flag == '--privileged' || flag == '--rm' || flag == '--init' || flag == '--read-only') {
        final b = parseBool(flag, val);
        if (flag == '--privileged') privileged = b;
        if (flag == '--rm') rm = b;
        if (flag == '--init') init = b;
        if (flag == '--read-only') readOnly = b;
        continue;
      }
      unsupported.add(t);
      continue;
    }
    if (t.startsWith('-') && t.length > 1) {
      // Combined short flags such as -it or -dit.
      if (t.length > 2 && !t.startsWith('--') && !valueFlags.containsKey(t)) {
        var allBool = true;
        for (final ch in t.substring(1).split('')) {
          if (!boolFlags.containsKey('-$ch')) {
            allBool = false;
            break;
          }
        }
        if (allBool) {
          if (t.contains('d')) {
            // detach is implicit in compose
          }
          continue;
        }
      }
      if (valueFlags.containsKey(t)) {
        final val = needValue(t);
        switch (valueFlags[t]!) {
          case 'port':
            ports.add(val);
          case 'volume':
            volumes.add(val);
          case 'env':
            env.add(val);
          case 'envFile':
            envFiles.add(val);
          case 'name':
            name = val;
          case 'restart':
            restart = val;
          case 'hostname':
            hostname = val;
          case 'user':
            user = val;
          case 'workdir':
            workdir = val;
          case 'entrypoint':
            entrypoint = val;
          case 'network':
            network = val;
          case 'label':
            labels.add(val);
          case 'logOpt':
            logOpts.add(val);
          case 'capAdd':
            capAdd.add(val);
          case 'capDrop':
            capDrop.add(val);
          case 'device':
            devices.add(val);
          case 'memory':
            memory = val;
          case 'cpus':
            cpus = val;
        }
        continue;
      }
      if (boolFlags.containsKey(t)) {
        switch (boolFlags[t]!) {
          case 'rm':
            rm = true;
          case 'privileged':
            privileged = true;
          case 'init':
            init = true;
          case 'readOnly':
            readOnly = true;
        }
        continue;
      }
      unsupported.add(t);
      continue;
    }
    if (image == null) {
      image = t;
    } else {
      command.add(t);
    }
  }
  if (image == null) throw ArgumentError('No image specified.');

  String sanitize(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_.-]'), '-');
  final serviceName = sanitize(name ?? image.split('/').last.split(':').first);
  final usedName = serviceName.isEmpty ? 'app' : serviceName;

  String q(String s) {
    if (s.isEmpty) return "''";
    final needs =
        RegExp(r'[:#\[\]{}&*!|>%@`]').hasMatch(s) ||
            s.trim() != s ||
            RegExp(r'^(true|false|null|yes|no|on|off|~|[0-9.\-]+)$', caseSensitive: false).hasMatch(s);
    if (needs) return "'${s.replaceAll("'", "''")}'";
    return s;
  }

  final sb = StringBuffer();
  sb.writeln('services:');
  sb.writeln('  $usedName:');
  sb.writeln('    image: ${q(image)}');
  if (name != null) sb.writeln('    container_name: ${q(name)}');
  if (restart != null) sb.writeln('    restart: ${q(restart)}');
  if (hostname != null) sb.writeln('    hostname: ${q(hostname)}');
  if (user != null) sb.writeln('    user: ${q(user)}');
  if (workdir != null) sb.writeln('    working_dir: ${q(workdir)}');
  if (ports.isNotEmpty) {
    sb.writeln('    ports:');
    for (final p in ports) {
      sb.writeln('      - "${p.replaceAll('"', r'\"')}"');
    }
  }
  if (volumes.isNotEmpty) {
    sb.writeln('    volumes:');
    for (final x in volumes) {
      sb.writeln('      - "${x.replaceAll('"', r'\"')}"');
    }
  }
  if (env.isNotEmpty) {
    sb.writeln('    environment:');
    for (final x in env) {
      sb.writeln('      - ${q(x)}');
    }
  }
  if (envFiles.isNotEmpty) {
    sb.writeln('    env_file:');
    for (final x in envFiles) {
      sb.writeln('      - ${q(x)}');
    }
  }
  if (labels.isNotEmpty) {
    sb.writeln('    labels:');
    for (final x in labels) {
      sb.writeln('      - ${q(x)}');
    }
  }
  if (network != null) {
    sb.writeln('    networks:');
    sb.writeln('      - ${q(network)}');
  }
  if (devices.isNotEmpty) {
    sb.writeln('    devices:');
    for (final x in devices) {
      sb.writeln('      - ${q(x)}');
    }
  }
  if (capAdd.isNotEmpty) {
    sb.writeln('    cap_add:');
    for (final x in capAdd) {
      sb.writeln('      - ${q(x)}');
    }
  }
  if (capDrop.isNotEmpty) {
    sb.writeln('    cap_drop:');
    for (final x in capDrop) {
      sb.writeln('      - ${q(x)}');
    }
  }
  if (privileged) sb.writeln('    privileged: true');
  if (readOnly) sb.writeln('    read_only: true');
  if (init) sb.writeln('    init: true');
  if (rm) sb.writeln('    # --rm: containers are removed automatically on stop in Compose setups');
  if (memory != null) sb.writeln('    mem_limit: ${q(memory)}');
  if (cpus != null) sb.writeln('    cpus: $cpus');
  if (logOpts.isNotEmpty) {
    sb.writeln('    logging:');
    sb.writeln('      driver: json-file');
    sb.writeln('      options:');
    for (final o in logOpts) {
      final eq = o.indexOf('=');
      final k = eq >= 0 ? o.substring(0, eq) : o;
      final val = eq >= 0 ? o.substring(eq + 1) : '';
      sb.writeln('        ${q(k)}: ${q(val)}');
    }
  }
  if (entrypoint != null) sb.writeln('    entrypoint: ${q(entrypoint)}');
  if (command.isNotEmpty) sb.writeln('    command: ${q(command.join(' '))}');

  final notes = <String>[];
  if (unsupported.isNotEmpty) {
    notes.add('Unsupported options (not translated): ${unsupported.join(' ')}');
  }
  final detail = notes.isEmpty
      ? 'Converted docker run command for service "$usedName".'
      : 'Converted (${notes.join('; ')}).';
  return TptResult(
    output: sb.toString().trimRight(),
    detail: detail,
    artifacts: [
      TptArtifact(
        name: 'docker-compose.yml',
        bytes: _textBytes(sb.toString()),
        mime: 'application/yaml',
      ),
    ],
  );
}

// ── Regex playground ───────────────────────────────────────────────────────

TptResult _tptRegexPlayground(Map<String, dynamic> v) {
  final pattern = _s(v, 'pattern');
  final flags = _s(v, 'flags', 'g');
  final text = _s(v, 'text');
  final replacement = _s(v, 'replacement');
  if (pattern.isEmpty) throw ArgumentError('Enter a regular expression.');
  late RegExp re;
  try {
    re = RegExp(
      pattern,
      caseSensitive: !flags.contains('i'),
      multiLine: flags.contains('m'),
      dotAll: flags.contains('s'),
      unicode: flags.contains('u'),
    );
  } on FormatException catch (e) {
    throw ArgumentError('Invalid regular expression: ${e.message}');
  }
  final global = flags.contains('g');
  final matches = <RegExpMatch>[];
  for (final m in re.allMatches(text)) {
    matches.add(m);
    if (!global || matches.length >= 1000) break;
  }
  final sb = StringBuffer();
  sb.writeln('Pattern: /$pattern/${flags.replaceAll('g', '')}');
  sb.writeln('Matches: ${matches.length}${matches.length >= 1000 ? '+' : ''}');
  for (var i = 0; i < matches.length; i++) {
    final m = matches[i];
    sb.writeln('[${i + 1}] ${m.start}..${m.end}  "${_tptVisible(m[0] ?? '')}"');
    for (var g = 1; g <= m.groupCount; g++) {
      final val = m.group(g);
      sb.writeln('    \$$g = ${val == null ? '(unmatched)' : '"${_tptVisible(val)}"'}');
    }
    final names = m.groupNames;
    for (final n in names) {
      final val = m.namedGroup(n);
      sb.writeln('    \$$n = ${val == null ? '(unmatched)' : '"${_tptVisible(val)}"'}');
    }
  }
  if (replacement.isNotEmpty) {
    String replacer(Match m) => replacement.replaceAllMapped(
          RegExp(r'\$(\d+|\{(\w+)\})'),
          (g) {
            if (g[2] != null) return (m as RegExpMatch).namedGroup(g[2]!) ?? '';
            final idx = int.tryParse(g[1] ?? '') ?? 0;
            return m.group(idx) ?? '';
          },
        );
    final replaced = global
        ? text.replaceAllMapped(re, replacer)
        : text.replaceFirstMapped(re, replacer);
    sb.writeln('');
    sb.writeln('Replaced (${global ? 'all' : 'first'}):');
    sb.writeln(replaced);
  }
  if (matches.isEmpty) {
    sb.writeln('');
    sb.writeln('No matches found.');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: matches.isEmpty
        ? 'No matches.'
        : '${matches.length} match${matches.length == 1 ? '' : 'es'} found.',
    meta: {'matches': matches.length},
  );
}

String _tptVisible(String s) => s
    .replaceAll('\n', r'\n')
    .replaceAll('\r', r'\r')
    .replaceAll('\t', r'\t');

// ── Markdown / HTML ────────────────────────────────────────────────────────

String _tptMarkdownToHtml(String md) {
  String esc(String s) => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
  var html = esc(md.replaceAll('\r\n', '\n'));
  // Fenced code blocks first, protecting their content.
  final codeBlocks = <String>[];
  html = html.replaceAllMapped(RegExp(r'```([^\n]*)\n([\s\S]*?)```'), (m) {
    final lang = m[1]!.trim();
    final cls = lang.isEmpty ? '' : ' class="language-${esc(lang)}"';
    codeBlocks.add('<pre><code$cls>${m[2]!}</code></pre>');
    return '\u0000CODE${codeBlocks.length - 1}\u0000';
  });
  html = html
      .replaceAllMapped(RegExp(r'^###### (.*)$', multiLine: true), (m) => '<h6>${m[1]}</h6>')
      .replaceAllMapped(RegExp(r'^##### (.*)$', multiLine: true), (m) => '<h5>${m[1]}</h5>')
      .replaceAllMapped(RegExp(r'^#### (.*)$', multiLine: true), (m) => '<h4>${m[1]}</h4>')
      .replaceAllMapped(RegExp(r'^### (.*)$', multiLine: true), (m) => '<h3>${m[1]}</h3>')
      .replaceAllMapped(RegExp(r'^## (.*)$', multiLine: true), (m) => '<h2>${m[1]}</h2>')
      .replaceAllMapped(RegExp(r'^# (.*)$', multiLine: true), (m) => '<h1>${m[1]}</h1>');
  html = html
      .replaceAllMapped(RegExp(r'`([^`]+)`'), (m) => '<code>${m[1]}</code>')
      .replaceAllMapped(RegExp(r'\*\*([^*]+)\*\*'), (m) => '<strong>${m[1]}</strong>')
      .replaceAllMapped(RegExp(r'__([^_]+)__'), (m) => '<strong>${m[1]}</strong>')
      .replaceAllMapped(RegExp(r'(?<!\*)\*([^*\n]+)\*(?!\*)'), (m) => '<em>${m[1]}</em>')
      .replaceAllMapped(RegExp(r'(?<!_)_([^_\n]+)_(?!_)'), (m) => '<em>${m[1]}</em>')
      .replaceAllMapped(RegExp(r'!\[([^\]]*)\]\(([^)\s]+)\)'), (m) => '<img alt="${m[1]}" src="${m[2]}">')
      .replaceAllMapped(RegExp(r'\[([^\]]+)\]\(([^)\s]+)\)'), (m) => '<a href="${m[2]}">${m[1]}</a>')
      .replaceAllMapped(RegExp(r'^(?:- |\* |\+ )(.*)$', multiLine: true), (m) => '<li>${m[1]}</li>')
      .replaceAllMapped(RegExp(r'^\d+\. (.*)$', multiLine: true), (m) => '<li>${m[1]}</li>');
  html = html.replaceAllMapped(RegExp(r'(?:<li>[\s\S]*?</li>\n?)+'), (m) {
    final body = m[0]!.replaceAll('\n', '');
    return '<ul>$body</ul>\n';
  });
  html = html.replaceAllMapped(RegExp(r'^---$', multiLine: true), (_) => '<hr>');
  // Wrap loose lines in paragraphs.
  final lines = html.split('\n');
  final out = <String>[];
  final buf = <String>[];
  bool isBlock(String l) =>
      RegExp(r'^\s*<(h[1-6]|ul|ol|li|pre|blockquote|hr|table|p|div|img)\b', caseSensitive: false)
          .hasMatch(l) ||
      RegExp(r'^\u0000CODE\d+\u0000$').hasMatch(l);
  void flushParagraph() {
    if (buf.isEmpty) return;
    final text = buf.map((l) => l.trim()).where((l) => l.isNotEmpty).join(' ');
    if (text.isNotEmpty) out.add('<p>$text</p>');
    buf.clear();
  }

  for (final line in lines) {
    if (line.trim().isEmpty) {
      flushParagraph();
      out.add('');
    } else if (isBlock(line)) {
      flushParagraph();
      out.add(line.trim());
    } else if (line.startsWith('> ')) {
      flushParagraph();
      out.add('<blockquote>${line.substring(2)}</blockquote>');
    } else {
      buf.add(line);
    }
  }
  flushParagraph();
  var result = out.join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
  for (var i = 0; i < codeBlocks.length; i++) {
    result = result.replaceAll('\u0000CODE$i\u0000', codeBlocks[i]);
  }
  return result;
}

String _tptHtmlToMarkdown(String html) {
  var s = html.replaceAll('\r\n', '\n');
  s = s
      .replaceAllMapped(RegExp(r'<h1[^>]*>([\s\S]*?)</h1>', caseSensitive: false), (m) => '# ${m[1]}\n')
      .replaceAllMapped(RegExp(r'<h2[^>]*>([\s\S]*?)</h2>', caseSensitive: false), (m) => '## ${m[1]}\n')
      .replaceAllMapped(RegExp(r'<h3[^>]*>([\s\S]*?)</h3>', caseSensitive: false), (m) => '### ${m[1]}\n')
      .replaceAllMapped(RegExp(r'<h4[^>]*>([\s\S]*?)</h4>', caseSensitive: false), (m) => '#### ${m[1]}\n')
      .replaceAllMapped(RegExp(r'<h5[^>]*>([\s\S]*?)</h5>', caseSensitive: false), (m) => '##### ${m[1]}\n')
      .replaceAllMapped(RegExp(r'<h6[^>]*>([\s\S]*?)</h6>', caseSensitive: false), (m) => '###### ${m[1]}\n')
      .replaceAllMapped(RegExp(r'<(?:strong|b)[^>]*>([\s\S]*?)</(?:strong|b)>', caseSensitive: false), (m) => '**${m[1]}**')
      .replaceAllMapped(RegExp(r'<(?:em|i)[^>]*>([\s\S]*?)</(?:em|i)>', caseSensitive: false), (m) => '*${m[1]}*')
      .replaceAllMapped(RegExp(r'<code[^>]*>([\s\S]*?)</code>', caseSensitive: false), (m) => '`${m[1]}`')
      .replaceAllMapped(RegExp(r'<pre[^>]*>([\s\S]*?)</pre>', caseSensitive: false), (m) => '```\n${m[1]}\n```\n')
      .replaceAllMapped(RegExp(r'<img[^>]*alt="([^"]*)"[^>]*src="([^"]*)"[^>]*>', caseSensitive: false), (m) => '![${m[1]}](${m[2]})')
      .replaceAllMapped(RegExp(r'<img[^>]*src="([^"]*)"[^>]*alt="([^"]*)"[^>]*>', caseSensitive: false), (m) => '![${m[2]}](${m[1]})')
      .replaceAllMapped(RegExp(r'<a[^>]*href="([^"]*)"[^>]*>([\s\S]*?)</a>', caseSensitive: false), (m) => '[${m[2]}](${m[1]})')
      .replaceAllMapped(RegExp(r'<li[^>]*>([\s\S]*?)</li>', caseSensitive: false), (m) => '- ${m[1]}\n')
      .replaceAllMapped(RegExp(r'</?(?:ul|ol|p)[^>]*>', caseSensitive: false), (_) => '\n')
      .replaceAllMapped(RegExp(r'<br\s*/?>\s*', caseSensitive: false), (_) => '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '');
  s = _htmlUnescape(s);
  s = s.replaceAll(RegExp(r'[ \t]+\n'), '\n').replaceAll(RegExp(r'\n{3,}'), '\n\n');
  return s.trim();
}

// ── Slug / keyword density ────────────────────────────────────────────────

String _tptFoldAscii(String input) {
  var s = input
      .replaceAll('ß', 'ss')
      .replaceAll('ẞ', 'SS')
      .replaceAll('æ', 'ae')
      .replaceAll('Æ', 'AE')
      .replaceAll('œ', 'oe')
      .replaceAll('Œ', 'OE')
      .replaceAll('ø', 'o')
      .replaceAll('Ø', 'O')
      .replaceAll('ł', 'l')
      .replaceAll('Ł', 'L')
      .replaceAll('đ', 'd')
      .replaceAll('Đ', 'D')
      .replaceAll('ð', 'd')
      .replaceAll('Ð', 'D')
      .replaceAll('þ', 'th')
      .replaceAll('Þ', 'Th');
  s = unorm.nfd(s);
  s = s.replaceAll(RegExp(r'[\u0300-\u036f]'), '');
  return s;
}

TptResult _tptSlugGenerator(Map<String, dynamic> v) {
  final raw = _s(v, 'input');
  final sep = _s(v, 'sep', '-');
  var slug = _tptFoldAscii(raw).toLowerCase();
  slug = slug.replaceAll(RegExp(r'[^a-z0-9]+'), sep);
  if (sep.isNotEmpty) {
    slug = slug.replaceAll(RegExp('^${_escapeRegExp(sep)}+|${_escapeRegExp(sep)}+\$'), '');
  }
  return TptResult(
    output: slug,
    detail: slug.isEmpty ? 'Nothing slugifiable in the input.' : 'Slug generated with "$sep" separator.',
  );
}

const Set<String> _tptStopWords = {
  'a', 'an', 'the', 'and', 'or', 'but', 'if', 'then', 'so', 'of', 'in', 'on',
  'at', 'to', 'from', 'for', 'by', 'with', 'as', 'is', 'are', 'was', 'were',
  'be', 'been', 'being', 'have', 'has', 'had', 'do', 'does', 'did', 'not',
  'no', 'this', 'that', 'these', 'those', 'it', 'its', 'i', 'you', 'he',
  'she', 'we', 'they', 'me', 'him', 'her', 'them', 'my', 'your', 'his',
  'their', 'our',
};

List<String> _tptDensityTokens(String text) {
  final out = <String>[];
  final sb = StringBuffer();
  void flush() {
    if (sb.isNotEmpty) {
      out.add(sb.toString().toLowerCase());
      sb.clear();
    }
  }

  for (final r in text.runes) {
    final ch = String.fromCharCode(r);
    final isWord = RegExp(r'[A-Za-z0-9\u00C0-\u02AF\u0370-\u1FFF\u2C00-\uD7FF]').hasMatch(ch) ||
        r == 0x2019 || r == 0x2018 || r == 0x27 || r == 0x2D;
    if (isWord) {
      sb.write(ch);
    } else {
      flush();
    }
  }
  flush();
  return out
      .map((t) => t.replaceAll(RegExp(r"^['\-]+|['\-]+$"), ''))
      .where((t) => t.isNotEmpty)
      .toList();
}

TptResult _tptKeywordDensity(Map<String, dynamic> v) {
  final text = _s(v, 'input');
  final n = _i(v, 'ngram', 1).clamp(1, 4);
  final stop = _b(v, 'stopwords', true);
  final minCount = _i(v, 'min', 2).clamp(1, 1000);
  final tokens = _tptDensityTokens(text);
  final grams = <String>[];
  for (var i = 0; i + n <= tokens.length; i++) {
    final slice = tokens.sublist(i, i + n);
    if (stop && n == 1 && _tptStopWords.contains(slice.first)) continue;
    grams.add(slice.join(' '));
  }
  final counts = <String, int>{};
  for (final g in grams) {
    counts[g] = (counts[g] ?? 0) + 1;
  }
  final total = grams.length;
  final rows = counts.entries.where((e) => e.value >= minCount).toList()
    ..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
  final sb = StringBuffer();
  sb.writeln('KEYWORD DENSITY ($n-gram${n == 1 ? '' : 's'})');
  sb.writeln('Total tokens: ${tokens.length}   Considered n-grams: $total   Unique: ${counts.length}');
  sb.writeln('');
  if (rows.isEmpty) {
    sb.writeln('No keywords meet the minimum count of $minCount.');
  } else {
    sb.writeln('${'Term'.padRight(28)} ${'Count'.padLeft(6)} ${'Density'.padLeft(9)}');
    sb.writeln('-' * 46);
    for (final e in rows) {
      final density = total == 0 ? 0.0 : e.value / total * 100;
      sb.writeln('${e.key.padRight(28)} ${e.value.toString().padLeft(6)} ${'${density.toStringAsFixed(2)}%'.padLeft(9)}');
    }
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${rows.length} keyword${rows.length == 1 ? '' : 's'} at or above $minCount occurrence${minCount == 1 ? '' : 's'}.',
    meta: {'unique': counts.length, 'ngrams': total},
  );
}

// ── Base64 / hash / hex ────────────────────────────────────────────────────

String _tptBase64UrlSafeEncode(String s) {
  final normal = base64.encode(_textBytes(s));
  return normal.replaceAll('+', '-').replaceAll('/', '_').replaceAll('=', '');
}

TptResult _tptBase64Tool(Map<String, dynamic> v) {
  final text = _s(v, 'textInput');
  final b64 = _s(v, 'base64Input');
  final encUrl = _b(v, 'encodeUrlSafe');
  final decUrl = _b(v, 'decodeUrlSafe');
  final sb = StringBuffer();
  String encoded = '';
  var ok = true;
  if (text.isNotEmpty) {
    encoded = encUrl ? _tptBase64UrlSafeEncode(text) : base64.encode(_textBytes(text));
    sb.writeln('ENCODED');
    sb.writeln(encoded);
  }
  String decoded = '';
  if (b64.trim().isNotEmpty) {
    try {
      var s = b64.trim();
      if (decUrl) {
        s = s.replaceAll('-', '+').replaceAll('_', '/');
      }
      s = s.replaceAll(RegExp(r'\s+'), '');
      while (s.length % 4 != 0) {
        s += '=';
      }
      decoded = utf8.decode(base64.decode(s));
      if (sb.isNotEmpty) sb.writeln('');
      sb.writeln('DECODED');
      sb.writeln(decoded);
    } catch (_) {
      ok = false;
      if (sb.isNotEmpty) sb.writeln('');
      sb.writeln('DECODED');
      sb.writeln('[error] Invalid base64 string');
    }
  }
  if (sb.isEmpty) {
    return const TptResult(output: '', detail: 'Enter text to encode or Base64 to decode.');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: ok ? 'Base64 conversion complete.' : 'Encoded text; decoding failed for the Base64 input.',
    error: ok ? null : 'Invalid base64 string',
  );
}

Uint8List _tptPointyDigest(pc.Digest digest, List<int> data) {
  final input = Uint8List.fromList(data);
  digest.update(input, 0, input.length);
  final out = Uint8List(digest.digestSize);
  digest.doFinal(out, 0);
  return out;
}

TptResult _tptHashGenerator(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final encoding = _s(v, 'encoding', 'Hex');
  final bytes = utf8.encode(input);
  String enc(List<int> b) => encoding == 'Base64'
      ? base64.encode(b)
      : b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  final results = <String, List<int>>{
    'MD5': crypto.md5.convert(bytes).bytes,
    'SHA1': crypto.sha1.convert(bytes).bytes,
    'SHA224': _tptPointyDigest(pc.SHA224Digest(), bytes),
    'SHA256': crypto.sha256.convert(bytes).bytes,
    'SHA384': _tptPointyDigest(pc.SHA384Digest(), bytes),
    'SHA512': _tptPointyDigest(pc.SHA512Digest(), bytes),
    'SHA3': _tptPointyDigest(pc.SHA3Digest(512), bytes),
    'RIPEMD160': _tptPointyDigest(pc.RIPEMD160Digest(), bytes),
  };
  final sb = StringBuffer();
  for (final e in results.entries) {
    sb.writeln('${e.key}:');
    sb.writeln('  ${enc(e.value)}');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '8 hashes generated (${encoding.toLowerCase()} encoding).',
    meta: {for (final e in results.entries) e.key: enc(e.value)},
  );
}

TptResult _tptHexBinary(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'hex-enc');
  String out;
  switch (mode) {
    case 'hex-dec':
      out = _utf8Lossy(_hexToBytes(input));
    case 'bin-enc':
      out = utf8.encode(input).map((b) => b.toRadixString(2).padLeft(8, '0')).join(' ');
    case 'bin-dec':
      final clean = input.replaceAll(RegExp(r'[^01]'), '');
      if (clean.length % 8 != 0) {
        throw ArgumentError('Invalid binary string: length must be a multiple of 8 bits.');
      }
      final bytes = <int>[];
      for (var i = 0; i < clean.length; i += 8) {
        bytes.add(int.parse(clean.substring(i, i + 8), radix: 2));
      }
      out = _utf8Lossy(bytes);
    default:
      out = _bytesToHex(utf8.encode(input));
  }
  return TptResult(
    output: out,
    detail: 'Converted using ${mode.replaceAll('-', ' ')}.',
  );
}

TptResult _tptHtmlEntitiesTool(Map<String, dynamic> v) {
  final enc = _htmlEscape(_s(v, 'inputEnc'));
  final dec = _htmlUnescape(_s(v, 'inputDec'));
  return TptResult(
    output: 'ENCODED\n$enc\n\nDECODED\n$dec',
    detail: 'HTML entities encoded and decoded.',
  );
}

// ── JWT ────────────────────────────────────────────────────────────────────

dynamic _tptJwtDecodePart(String part) {
  final decoded = _base64UrlDecode(part);
  return jsonDecode(decoded);
}

TptResult _tptJwtDecoder(Map<String, dynamic> v) {
  final token = _s(v, 'input').trim();
  final parts = token.split('.');
  if (parts.length < 2) {
    throw ArgumentError('Invalid JWT: expected at least 2 dot-separated segments.');
  }
  final header = _tptJwtDecodePart(parts[0]);
  final payload = _tptJwtDecodePart(parts[1]);
  final signature = parts.length >= 3 ? parts[2] : '';
  final sb = StringBuffer();
  sb.writeln('HEADER');
  sb.writeln(const JsonEncoder.withIndent('  ').convert(header));
  sb.writeln('');
  sb.writeln('PAYLOAD');
  sb.writeln(const JsonEncoder.withIndent('  ').convert(payload));
  sb.writeln('');
  sb.writeln('SIGNATURE');
  sb.writeln(signature.isEmpty ? '(none)' : signature);
  var note = 'JWT decoded (signature not verified).';
  if (payload is Map) {
    final exp = payload['exp'];
    if (exp is num) {
      final dt = DateTime.fromMillisecondsSinceEpoch(exp.round() * 1000, isUtc: true);
      final expired = dt.isBefore(DateTime.now().toUtc());
      sb.writeln('');
      sb.writeln('Expires: ${dt.toIso8601String()} (${expired ? 'expired' : 'valid'})');
      note = 'JWT decoded; token is ${expired ? 'expired' : 'not yet expired'} (signature not verified).';
    }
  }
  return TptResult(output: sb.toString().trimRight(), detail: note);
}

// ── Morse / NATO / Shavian ─────────────────────────────────────────────────

const Map<String, String> _tptMorseMap = {
  'A': '.-', 'B': '-...', 'C': '-.-.', 'D': '-..', 'E': '.', 'F': '..-.',
  'G': '--.', 'H': '....', 'I': '..', 'J': '.---', 'K': '-.-', 'L': '.-..',
  'M': '--', 'N': '-.', 'O': '---', 'P': '.--.', 'Q': '--.-', 'R': '.-.',
  'S': '...', 'T': '-', 'U': '..-', 'V': '...-', 'W': '.--', 'X': '-..-',
  'Y': '-.--', 'Z': '--..',
  '0': '-----', '1': '.----', '2': '..---', '3': '...--', '4': '....-',
  '5': '.....', '6': '-....', '7': '--...', '8': '---..', '9': '----.',
  '.': '.-.-.-', ',': '--..--', '?': '..--..', '!': '-.-.--', "'": '.----.',
  '"': '.-..-.', '/': '-..-.', '(': '-.--.', ')': '-.--.-', '&': '.-...',
  ':': '---...', ';': '-.-.-.', '=': '-...-', '+': '.-.-.', '-': '-....-',
  '_': '..--.-', r'$': '...-..-', '@': '.--.-.',
};
final Map<String, String> _tptMorseReverse = {
  for (final e in _tptMorseMap.entries) e.value: e.key,
};

String _tptToMorse(String text) {
  return text
      .toUpperCase()
      .split('\n')
      .map((line) => line
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .map((word) => word
              .split('')
              .map((c) => _tptMorseMap[c] ?? '')
              .where((m) => m.isNotEmpty)
              .join(' '))
          .join(' / '))
      .join('\n');
}

String _tptFromMorse(String morse) {
  return morse
      .split('\n')
      .map((line) => line
          .split(RegExp(r'\s*/\s*'))
          .map((word) => word
              .trim()
              .split(RegExp(r'\s+'))
              .where((t) => t.isNotEmpty)
              .map((m) => _tptMorseReverse[m] ?? '')
              .join(''))
          .join(' '))
      .join('\n');
}

TptResult _tptMorseTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'enc');
  final out = mode == 'dec' ? _tptFromMorse(input) : _tptToMorse(input);
  return TptResult(
    output: out,
    detail: mode == 'dec' ? 'Decoded Morse code to text.' : 'Encoded text to Morse code.',
  );
}

const Map<String, String> _tptNatoMap = {
  'A': 'Alfa', 'B': 'Bravo', 'C': 'Charlie', 'D': 'Delta', 'E': 'Echo',
  'F': 'Foxtrot', 'G': 'Golf', 'H': 'Hotel', 'I': 'India', 'J': 'Juliett',
  'K': 'Kilo', 'L': 'Lima', 'M': 'Mike', 'N': 'November', 'O': 'Oscar',
  'P': 'Papa', 'Q': 'Quebec', 'R': 'Romeo', 'S': 'Sierra', 'T': 'Tango',
  'U': 'Uniform', 'V': 'Victor', 'W': 'Whiskey', 'X': 'X-ray', 'Y': 'Yankee',
  'Z': 'Zulu', '0': 'Zero', '1': 'One', '2': 'Two', '3': 'Three',
  '4': 'Four', '5': 'Five', '6': 'Six', '7': 'Seven', '8': 'Eight',
  '9': 'Niner',
};

String _tptNato(String input) {
  final outLines = <String>[];
  for (final line in input.toUpperCase().split('\n')) {
    final words = <String>[];
    final buf = <String>[];
    for (final r in line.runes) {
      final c = String.fromCharCode(r);
      final mapped = _tptNatoMap[c];
      if (mapped != null) {
        buf.add(mapped);
      } else if (RegExp(r'\s').hasMatch(c)) {
        if (buf.isNotEmpty) {
          words.add(buf.join(' '));
          buf.clear();
        }
      } else {
        buf.add(c);
      }
    }
    if (buf.isNotEmpty) words.add(buf.join(' '));
    outLines.add(words.join(' / '));
  }
  return outLines.join('\n');
}

const Map<String, String> _tptShavianIpa = {
  '𐑐': 'p', '𐑑': 't', '𐑒': 'k', '𐑓': 'f', '𐑔': 'θ', '𐑕': 's',
  '𐑖': 'ʃ', '𐑗': 'tʃ', '𐑚': 'b', '𐑛': 'd', '𐑜': 'ɡ', '𐑝': 'v',
  '𐑞': 'ð', '𐑟': 'z', '𐑠': 'ʒ', '𐑡': 'dʒ', '𐑘': 'j', '𐑢': 'w',
  '𐑙': 'ŋ', '𐑣': 'h', '𐑥': 'm', '𐑯': 'n', '𐑤': 'l', '𐑮': 'r',
  '𐑨': 'æ', '𐑩': 'ə', '𐑪': 'ɒ', '𐑫': 'ʊ', '𐑦': 'ɪ', '𐑧': 'ɛ',
  '𐑳': 'ʌ', '𐑱': 'eɪ', '𐑰': 'iː', '𐑲': 'aɪ', '𐑴': 'oʊ', '𐑵': 'uː',
  '𐑶': 'ɔɪ', '𐑬': 'aʊ', '𐑷': 'ɔː', '𐑸': 'ɑːr', '𐑹': 'ɔːr',
  '𐑺': 'ɛər', '𐑻': 'ɜːr', '𐑼': 'ɚ', '𐑽': 'ɪər', '𐑾': 'ɪə', '𐑿': 'juː',
};

/// Grapheme-to-phoneme rules for a native, rule-based Shavian transliterator.
const List<List<String>> _tptShavianRules = [
  ['tion', '𐑖𐑩𐑯'], ['sion', '𐑠𐑩𐑯'], ['ture', '𐑗𐑼'],
  ['ough', '𐑴'], ['augh', '𐑷'], ['eigh', '𐑱'], ['ough', '𐑴'],
  ['ight', '𐑲𐑑'], ['ould', '𐑫𐑛'], ['ious', '𐑾𐑕'], ['eous', '𐑾𐑕'],
  ['tch', '𐑗'], ['dge', '𐑡'], ['sch', '𐑕𐑒'], ['scr', '𐑕𐑒𐑮'],
  ['shr', '𐑖𐑮'], ['thr', '𐑔𐑮'], ['str', '𐑕𐑑𐑮'], ['spl', '𐑕𐑐𐑤'],
  ['spr', '𐑕𐑐𐑮'], ['kn', '𐑯'], ['wr', '𐑮'], ['gn', '𐑯'], ['ph', '𐑓'],
  ['wh', '𐑢'], ['gh', ''], ['th', '𐑔'], ['sh', '𐑖'], ['ch', '𐑗'],
  ['ng', '𐑙'], ['nk', '𐑙𐑒'], ['qu', '𐑒𐑢'], ['ck', '𐑒'],
  ['ee', '𐑰'], ['ea', '𐑰'], ['oo', '𐑵'], ['ou', '𐑬'], ['ow', '𐑬'],
  ['oi', '𐑶'], ['oy', '𐑶'], ['ai', '𐑱'], ['ay', '𐑱'], ['ei', '𐑱'],
  ['ey', '𐑱'], ['ie', '𐑰'], ['aw', '𐑷'], ['au', '𐑷'], ['er', '𐑼'],
  ['ir', '𐑻'], ['ur', '𐑻'], ['or', '𐑹'], ['ar', '𐑸'], ['ew', '𐑿'],
  ['a', '𐑨'], ['b', '𐑚'], ['c', '𐑒'], ['d', '𐑛'], ['e', '𐑧'],
  ['f', '𐑓'], ['g', '𐑜'], ['h', '𐑣'], ['i', '𐑦'], ['j', '𐑡'],
  ['k', '𐑒'], ['l', '𐑤'], ['m', '𐑥'], ['n', '𐑯'], ['o', '𐑪'],
  ['p', '𐑐'], ['q', '𐑒'], ['r', '𐑮'], ['s', '𐑕'], ['t', '𐑑'],
  ['u', '𐑳'], ['v', '𐑝'], ['w', '𐑢'], ['x', '𐑒𐑕'], ['y', '𐑘'],
  ['z', '𐑟'],
];

List<String> _tptShavianWord(String word) {
  final lower = word.toLowerCase();
  var effective = lower;
  if (lower.length > 2 &&
      lower.endsWith('e') &&
      !RegExp(r'[aeiouy]').hasMatch(lower[lower.length - 2])) {
    effective = lower.substring(0, lower.length - 1);
  }
  final out = <String>[];
  var i = 0;
  while (i < effective.length) {
    var matched = false;
    for (final rule in _tptShavianRules) {
      final g = rule[0];
      if (effective.startsWith(g, i)) {
        for (final r in rule[1].runes) {
          out.add(String.fromCharCode(r));
        }
        i += g.length;
        matched = true;
        break;
      }
    }
    if (!matched) i++;
  }
  // Preserve a final silent 'e' marker when it changes a consonant + le ending.
  if (effective != lower) {
    // Silent final e is not written in Shavian.
  }
  return out;
}

TptResult _tptShavian(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final showIpa = _b(v, 'showIpa', true);
  final shavianOut = StringBuffer();
  final ipaOut = StringBuffer();
  var words = 0;
  for (final r in input.runes) {
    final c = String.fromCharCode(r);
    if (RegExp(r"[A-Za-z']").hasMatch(c)) {
      shavianOut.write(c);
      ipaOut.write(c);
    } else {
      shavianOut.write(c);
      ipaOut.write(c);
    }
  }
  var resultShavian = shavianOut.toString();
  var resultIpa = ipaOut.toString();
  final sBuf = StringBuffer();
  final iBuf = StringBuffer();
  final buf = StringBuffer();
  void flushWord() {
    final w = buf.toString();
    buf.clear();
    if (w.isEmpty) return;
    if (RegExp(r"[A-Za-z]").hasMatch(w)) {
      words++;
      final phonemes = _tptShavianWord(w);
      for (final p in phonemes) {
        sBuf.write(p);
        iBuf.write(_tptShavianIpa[p] ?? '');
      }
    } else {
      sBuf.write(w);
      iBuf.write(w);
    }
  }

  for (final r in input.runes) {
    final c = String.fromCharCode(r);
    if (RegExp(r"[A-Za-z']").hasMatch(c)) {
      buf.write(c);
    } else if (c == "'" && buf.isNotEmpty) {
      buf.write(c);
    } else {
      flushWord();
      sBuf.write(c);
      iBuf.write(c);
    }
  }
  flushWord();
  resultShavian = sBuf.toString();
  resultIpa = iBuf.toString();
  resultShavian = _tptShavianCapitalize(input, resultShavian);
  final sb = StringBuffer();
  sb.writeln('SHAVIAN');
  sb.writeln(resultShavian);
  if (showIpa) {
    sb.writeln('');
    sb.writeln('IPA');
    sb.writeln('/$resultIpa/');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'Transliterated $words word${words == 1 ? '' : 's'} with rule-based Shavian spelling.',
    meta: {'shavian': resultShavian, 'ipa': resultIpa},
  );
}

String _tptShavianCapitalize(String original, String shavian) {
  // Shavian has no case; add the namer dot (·) after a word when the English
  // source word starts with an uppercase letter.
  final out = StringBuffer();
  final shav = shavian.runes.toList();
  // Align word-start capitals by scanning English words and Shavian words in
  // parallel (rule transliteration preserves all word separators).
  final origWords = RegExp(r"[A-Za-z']+").allMatches(original).toList();
  final shavRunes = shav;
  // Instead of mapping positions exactly, append namer dots after words whose
  // English counterpart started uppercase by walking the Shavian text words.
  final wordTokens = <List<int>>[];
  var i = 0;
  while (i < shavRunes.length) {
    final r = shavRunes[i];
    final isLetter = r >= 0x10450 && r <= 0x1047F;
    if (isLetter) {
      final start = i;
      while (i < shavRunes.length && shavRunes[i] >= 0x10450 && shavRunes[i] <= 0x1047F) {
        i++;
      }
      wordTokens.add([start, i]);
    } else {
      i++;
    }
  }
  final upperFlags = <bool>[];
  for (final m in origWords) {
    final w = m[0]!;
    upperFlags.add(w.isNotEmpty && w[0] == w[0].toUpperCase() && w[0] != w[0].toLowerCase());
  }
  for (var k = 0; k < shavRunes.length; k++) {
    out.writeCharCode(shavRunes[k]);
    for (var wi = 0; wi < wordTokens.length; wi++) {
      if (wordTokens[wi][1] - 1 == k && wi < upperFlags.length && upperFlags[wi]) {
        out.write('\u00B7');
      }
    }
  }
  return out.toString();
}

// ── Number base ────────────────────────────────────────────────────────────

BigInt _tptParseBigInt(String raw, int radix) {
  var s = raw.trim().replaceAll('_', '').replaceAll(' ', '');
  if (s.isEmpty) throw ArgumentError('Empty number');
  if (radix == 16 && (s.startsWith('0x') || s.startsWith('0X'))) s = s.substring(2);
  if (radix == 2 && (s.startsWith('0b') || s.startsWith('0B'))) s = s.substring(2);
  if (s.startsWith('-')) {
    return -BigInt.parse(s.substring(1), radix: radix);
  }
  return BigInt.parse(s, radix: radix);
}

TptResult _tptNumberBase(Map<String, dynamic> v) {
  final input = _s(v, 'input').trim();
  final fromBase = int.tryParse(_s(v, 'fromBase', '10')) ?? 10;
  final toBase = int.tryParse(_s(v, 'toBase', '16')) ?? 16;
  final sb = StringBuffer();
  if (input.isNotEmpty) {
    final value = _tptParseBigInt(input, fromBase);
    String fmt(BigInt n, int radix) {
      final neg = n.isNegative;
      final abs = n.abs().toRadixString(radix).toUpperCase();
      return neg ? '-$abs' : abs;
    }
    final prefix = toBase == 16 ? '0x' : toBase == 2 ? '0b' : toBase == 8 ? '0o' : '';
    sb.writeln('NUMBER CONVERSION');
    sb.writeln('  Input:     $input (base $fromBase) = ${value.toString()} (decimal)');
    sb.writeln('  Decimal:   ${fmt(value, 10)}');
    sb.writeln('  Binary:    ${fmt(value, 2)}');
    sb.writeln('  Octal:     ${fmt(value, 8)}');
    sb.writeln('  Hex:       ${fmt(value, 16)}');
    sb.writeln('  Base $toBase:  $prefix${fmt(value, toBase)}');
    sb.writeln('  Bits:      ${value.abs() == BigInt.zero ? 1 : value.abs().bitLength}');
  }
  final aRaw = _s(v, 'bitwiseA').trim();
  final bRaw = _s(v, 'bitwiseB').trim();
  if (aRaw.isNotEmpty) {
    final a = _tptParseBigInt(aRaw, 10);
    final op = _s(v, 'bitwiseOp', 'AND');
    final shift = _i(v, 'shiftAmount', 1);
    BigInt? res;
    BigInt? b;
    String sym = op;
    switch (op) {
      case 'AND':
        b = _tptParseBigInt(bRaw, 10);
        res = a & b;
        sym = '&';
      case 'OR':
        b = _tptParseBigInt(bRaw, 10);
        res = a | b;
        sym = '|';
      case 'XOR':
        b = _tptParseBigInt(bRaw, 10);
        res = a ^ b;
        sym = '^';
      case 'NOT':
        res = ~a;
        sym = '~';
      case 'SHL':
        res = a << shift;
        sym = '<<';
      case 'SHR':
        res = a >> shift;
        sym = '>>';
    }
    if (res != null) {
      sb.writeln('');
      sb.writeln('BITWISE');
      sb.writeln(op == 'NOT' || op == 'SHL' || op == 'SHR'
          ? '  $a $sym ${op == 'NOT' ? '' : shift} = ${res.toString()}'
          : '  $a $sym $b = ${res.toString()}');
      sb.writeln('  Binary: ${res.toRadixString(2)}');
      sb.writeln('  Hex:    ${res.abs().toRadixString(16).toUpperCase()}');
    }
  }
  if (sb.isEmpty) return const TptResult(output: '', detail: 'Enter a number to convert.');
  return TptResult(output: sb.toString().trimRight(), detail: 'Conversion complete.');
}

// ── Password generator ─────────────────────────────────────────────────────

TptResult _tptPasswordGenerator(Map<String, dynamic> v) {
  final length = _i(v, 'length', 20).clamp(4, 256);
  final count = _i(v, 'count', 5).clamp(1, 100);
  final upper = _b(v, 'upper', true);
  final lower = _b(v, 'lower', true);
  final digits = _b(v, 'digits', true);
  final symbols = _b(v, 'symbols', true);
  final ambiguous = _b(v, 'ambiguous');
  const ambiguousChars = 'Il1O0o|`\'"';
  String filter(String s) => ambiguous ? s : s.split('').where((c) => !ambiguousChars.contains(c)).join();
  final upperSet = filter('ABCDEFGHIJKLMNOPQRSTUVWXYZ');
  final lowerSet = filter('abcdefghijklmnopqrstuvwxyz');
  final digitSet = filter('0123456789');
  final symbolSet = filter('!@#\$%^&*()-_=+[]{};:,.?/');
  final sets = <String>[
    if (upper) upperSet,
    if (lower) lowerSet,
    if (digits) digitSet,
    if (symbols) symbolSet,
  ];
  if (sets.isEmpty) throw ArgumentError('Select at least one character set.');
  final all = sets.join();
  final passwords = <String>[];
  for (var n = 0; n < count; n++) {
    final chars = <String>[];
    for (final set in sets) {
      if (set.isNotEmpty && chars.length < length) {
        chars.add(set[_secureRandom.nextInt(set.length)]);
      }
    }
    while (chars.length < length) {
      chars.add(all[_secureRandom.nextInt(all.length)]);
    }
    chars.shuffle(_secureRandom);
    passwords.add(chars.join());
  }
  final bits = (length * (math.log(all.length) / math.ln2)).round();
  return TptResult(
    output: passwords.join('\n'),
    detail: '$count password${count == 1 ? '' : 's'} of length $length generated (~$bits bits of entropy).',
    meta: {'count': count, 'length': length, 'entropyBits': bits},
  );
}

// ── SQL formatter ──────────────────────────────────────────────────────────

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

String _tptSqlRenderInline(List<String> tokens, String keywordCase) {
  final sb = StringBuffer();
  for (final t in tokens) {
    final s = _tptSqlCase(t, keywordCase);
    if (sb.isEmpty) {
      sb.write(s);
    } else if (t == ',' || t == ')' || t == '.') {
      sb.write(s);
    } else if (t == '(') {
      sb.write('(');
    } else {
      sb.write(' $s');
    }
  }
  return sb.toString();
}

// ── String escape ──────────────────────────────────────────────────────────

String _tptJsonEscapeInner(String s) {
  final encoded = jsonEncode(s);
  return encoded.substring(1, encoded.length - 1);
}

String _tptJsonUnescapeInner(String s) {
  try {
    return jsonDecode('"${s.replaceAll('"', r'\"')}"') as String;
  } catch (_) {
    return jsonDecode('"$s"') as String;
  }
}

String _tptJsEscape(String s) => s
    .replaceAll('\\', r'\\')
    .replaceAll("'", r"\'")
    .replaceAll('"', r'\"')
    .replaceAll('\n', r'\n')
    .replaceAll('\r', r'\r')
    .replaceAll('\t', r'\t')
    .replaceAll('\b', r'\b')
    .replaceAll('\f', r'\f');

String _tptJsUnescape(String s) {
  return s.replaceAllMapped(RegExp(r'\\(x[0-9a-fA-F]{2}|u\{[0-9a-fA-F]+\}|u[0-9a-fA-F]{4}|.)'), (m) {
    final e = m[1]!;
    if (e.startsWith('x')) return String.fromCharCode(int.parse(e.substring(1), radix: 16));
    if (e.startsWith('u{')) return String.fromCharCode(int.parse(e.substring(2, e.length - 1), radix: 16));
    if (e.startsWith('u') && e.length == 5) return String.fromCharCode(int.parse(e.substring(1), radix: 16));
    switch (e) {
      case 'n':
        return '\n';
      case 'r':
        return '\r';
      case 't':
        return '\t';
      case 'b':
        return '\b';
      case 'f':
        return '\f';
      case '0':
        return '\u0000';
      case 'v':
        return '\v';
      default:
        return e;
    }
  });
}

String _tptUnicodeEscape(String s) {
  final sb = StringBuffer();
  for (final r in s.runes) {
    if (r < 128) {
      sb.writeCharCode(r);
    } else if (r <= 0xFFFF) {
      sb.write('\\u${r.toRadixString(16).padLeft(4, '0')}');
    } else {
      sb.write('\\u{${r.toRadixString(16)}}');
    }
  }
  return sb.toString();
}

TptResult _tptStringEscape(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final flavor = _s(v, 'flavor', 'json');
  final mode = _s(v, 'mode', 'enc');
  String out;
  if (flavor == 'json') {
    out = mode == 'enc' ? _tptJsonEscapeInner(input) : _tptJsonUnescapeInner(input);
  } else if (flavor == 'js') {
    out = mode == 'enc' ? _tptJsEscape(input) : _tptJsUnescape(input);
  } else if (flavor == 'sql') {
    out = mode == 'enc' ? input.replaceAll("'", "''") : input.replaceAll("''", "'");
  } else {
    out = mode == 'enc'
        ? _tptUnicodeEscape(input)
        : input.replaceAllMapped(RegExp(r'\\u\{([0-9a-fA-F]+)\}|\\u([0-9a-fA-F]{4})'), (m) {
            final hex = m[1] ?? m[2]!;
            return String.fromCharCode(int.parse(hex, radix: 16));
          });
  }
  return TptResult(
    output: out,
    detail: '${mode == 'enc' ? 'Escaped' : 'Unescaped'} as ${flavor.toUpperCase()}.',
  );
}

// ── Dates & timestamps ─────────────────────────────────────────────────────

const List<String> _tptMonthAbbr = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const List<String> _tptMonthFull = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December',
];
const List<String> _tptWeekdayAbbr = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

DateTime _tptParseRfc7231(String raw) {
  final m = RegExp(
    r'^(?:[A-Za-z]{3},\s*)?(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})\s+(\d{2}):(\d{2}):(\d{2})(?:\s+(?:GMT|UTC))?$',
  ).firstMatch(raw.trim());
  if (m == null) throw ArgumentError('Invalid RFC 7231 date.');
  final mon = _tptMonthAbbr.indexWhere((x) => x.toLowerCase() == m[2]!.toLowerCase());
  if (mon < 0) throw ArgumentError('Invalid month in date.');
  return DateTime.utc(
    int.parse(m[3]!), mon + 1, int.parse(m[1]!),
    int.parse(m[4]!), int.parse(m[5]!), int.parse(m[6]!),
  );
}

DateTime _tptParseDateInput(String raw, String format) {
  final input = raw.trim();
  if (input.isEmpty) return DateTime.now().toUtc();
  if (format == 'unix' || (format == 'auto' && RegExp(r'^-?\d{1,11}$').hasMatch(input))) {
    return DateTime.fromMillisecondsSinceEpoch(int.parse(input) * 1000, isUtc: true);
  }
  if (format == 'ms' || (format == 'auto' && RegExp(r'^-?\d{12,16}$').hasMatch(input))) {
    return DateTime.fromMillisecondsSinceEpoch(int.parse(input), isUtc: true);
  }
  if (format == 'excel') {
    final serial = double.parse(input);
    final epoch = DateTime.utc(1899, 12, 30);
    return epoch.add(Duration(milliseconds: (serial * 86400000).round()));
  }
  if (format == 'rfc7231' || format == 'utc') {
    return _tptParseRfc7231(input);
  }
  if (format == 'iso' || format == 'iso9075' || format == 'rfc3339' || format == 'auto') {
    var candidate = input;
    if (candidate.endsWith(' UTC')) candidate = '${candidate.substring(0, candidate.length - 4)}Z';
    if (candidate.endsWith(' GMT')) candidate = '${candidate.substring(0, candidate.length - 4)}Z';
    final hasZone = RegExp(r'(Z|[+-]\d{2}:?\d{2})$', caseSensitive: false).hasMatch(candidate);
    if (!hasZone && RegExp(r'^\d{4}-\d{2}-\d{2}([ T]\d{2}:\d{2}(:\d{2})?)?$').hasMatch(candidate)) {
      final norm = candidate.contains('T') ? candidate : candidate.replaceFirst(' ', 'T');
      final parts = norm.split(RegExp(r'[-T:]'));
      final y = int.tryParse(parts[0]), mo = int.tryParse(parts[1]), d = int.tryParse(parts[2]);
      if (y == null || mo == null || d == null) {
        throw ArgumentError('Invalid ISO date.');
      }
      return DateTime.utc(
        y, mo, d,
        parts.length > 3 ? int.tryParse(parts[3]) ?? 0 : 0,
        parts.length > 4 ? int.tryParse(parts[4]) ?? 0 : 0,
        parts.length > 5 ? int.tryParse(parts[5]) ?? 0 : 0,
      );
    }
    final dt = DateTime.tryParse(candidate);
    if (dt != null) {
      return hasZone ? dt.toUtc() : DateTime.fromMicrosecondsSinceEpoch(
          dt.microsecondsSinceEpoch, isUtc: true).add(dt.timeZoneOffset);
    }
    if (format != 'auto') throw ArgumentError('Invalid date for format "$format".');
    try {
      return _tptParseRfc7231(input);
    } catch (_) {
      if (RegExp(r'^-?\d+(\.\d+)?$').hasMatch(input)) {
        final n = double.parse(input);
        if (n.abs() > 100000000000) {
          return DateTime.fromMillisecondsSinceEpoch(n.round(), isUtc: true);
        }
        final epoch = DateTime.utc(1899, 12, 30);
        return epoch.add(Duration(milliseconds: (n * 86400000).round()));
      }
      throw ArgumentError('Unsupported date/time format.');
    }
  }
  throw ArgumentError('Unknown format "$format".');
}

String _tptFormatRfc7231(DateTime utc) {
  final wd = _tptWeekdayAbbr[utc.weekday - 1];
  final mon = _tptMonthAbbr[utc.month - 1];
  String two(int n) => n.toString().padLeft(2, '0');
  return '$wd, ${two(utc.day)} $mon ${utc.year} ${two(utc.hour)}:${two(utc.minute)}:${two(utc.second)} GMT';
}

String _tptIsoDateTime(DateTime utc) {
  String two(int n, [int w = 2]) => n.toString().padLeft(w, '0');
  return '${utc.year.toString().padLeft(4, '0')}-${two(utc.month)}-${two(utc.day)}T${two(utc.hour)}:${two(utc.minute)}:${two(utc.second)}Z';
}

TptResult _tptTimestampConverter(Map<String, dynamic> v) {
  final raw = _s(v, 'input');
  final fmt = _s(v, 'format', 'auto');
  final d = _tptParseDateInput(raw, fmt);
  final utc = d.toUtc();
  final epoch = DateTime.utc(1899, 12, 30);
  final excel = (utc.millisecondsSinceEpoch - epoch.millisecondsSinceEpoch) / 86400000.0;
  final unix = utc.millisecondsSinceEpoch / 1000.0;
  final ms = utc.millisecondsSinceEpoch;
  String two(int n) => n.toString().padLeft(2, '0');
  final iso9075 = '${utc.year.toString().padLeft(4, '0')}-${two(utc.month)}-${two(utc.day)} ${two(utc.hour)}:${two(utc.minute)}:${two(utc.second)}';
  final rows = <List<String>>[
    ['ISO 8601', _tptIsoDateTime(utc)],
    ['ISO 9075', iso9075],
    ['RFC 3339', _tptIsoDateTime(utc)],
    ['RFC 7231', _tptFormatRfc7231(utc)],
    ['UTC format', _tptFormatRfc7231(utc)],
    ['Unix timestamp', unix == unix.roundToDouble() ? unix.round().toString() : _formatNum(unix, maxDecimals: 3)],
    ['Timestamp (ms)', '$ms'],
    ['Excel date/time', (excel * 1e9).round() / 1e9 == excel.roundToDouble() ? excel.round().toString() : excel.toStringAsFixed(6)],
    ['Local time', utc.toLocal().toString()],
    ['Human readable', '${_tptWeekdayAbbr[utc.weekday - 1]}, ${utc.day} ${_tptMonthFull[utc.month - 1]} ${utc.year} ${two(utc.hour)}:${two(utc.minute)}:${two(utc.second)} UTC'],
  ];
  final sb = StringBuffer();
  sb.writeln(raw.trim().isEmpty ? 'Current time (UTC)' : 'Input: $raw (${_tptFormatRfc7231(utc)})');
  for (final r in rows) {
    sb.writeln('${r[0].padRight(18)} ${r[1]}');
  }
  final diff = utc.difference(DateTime.now().toUtc());
  final rel = _tptRelativeDuration(diff);
  sb.writeln('Relative to now   ${diff.isNegative ? rel : 'in $rel'}');
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'Timestamp converted to all common formats (UTC).',
    meta: {
      'unix': unix.round(),
      'milliseconds': ms,
      'iso': _tptIsoDateTime(utc),
      'excel': excel,
    },
  );
}

String _tptRelativeDuration(Duration d) {
  final abs = d.abs();
  if (abs.inDays >= 1) return '${abs.inDays} day${abs.inDays == 1 ? '' : 's'}';
  if (abs.inHours >= 1) return '${abs.inHours} hour${abs.inHours == 1 ? '' : 's'}';
  if (abs.inMinutes >= 1) return '${abs.inMinutes} minute${abs.inMinutes == 1 ? '' : 's'}';
  return '${abs.inSeconds} second${abs.inSeconds == 1 ? '' : 's'}';
}

// ── URL tools ──────────────────────────────────────────────────────────────

TptResult _tptUrlEncoder(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'enc');
  if (mode == 'dec') {
    String out;
    try {
      out = Uri.decodeComponent(input);
    } on ArgumentError catch (e) {
      throw ArgumentError('Invalid URL encoding: ${e.message}');
    }
    return TptResult(output: out, detail: 'URL-decoded ${input.length} characters.');
  }
  return TptResult(
    output: Uri.encodeComponent(input),
    detail: 'URL-encoded ${input.length} characters.',
  );
}

TptResult _tptUrlParser(Map<String, dynamic> v) {
  final raw = _s(v, 'input').trim();
  if (raw.isEmpty) throw ArgumentError('Enter a URL.');
  var u = Uri.tryParse(raw);
  if (u == null || !u.hasScheme) {
    final withScheme = Uri.tryParse('https://$raw');
    if (withScheme == null) throw ArgumentError('Invalid URL.');
    u = withScheme;
  }
  final params = u.queryParametersAll;
  final sb = StringBuffer();
  sb.writeln('URL:          $raw');
  sb.writeln('Scheme:       ${u.scheme.isEmpty ? '(none)' : u.scheme}');
  sb.writeln('Protocol:     ${u.scheme.isEmpty ? '(none)' : '${u.scheme}:'}');
  sb.writeln('Host:         ${u.host.isEmpty ? '(none)' : u.host}');
  sb.writeln('Hostname:     ${u.host.isEmpty ? '(none)' : u.host}');
  sb.writeln('Port:         ${u.hasPort ? u.port : '(default)'}');
  if (u.userInfo.isNotEmpty) {
    final parts = u.userInfo.split(':');
    sb.writeln('Username:     ${Uri.decodeComponent(parts.first)}');
    sb.writeln('Password:     ${parts.length > 1 ? Uri.decodeComponent(parts.sublist(1).join(':')) : '(none)'}');
  } else {
    sb.writeln('Username:     (none)');
    sb.writeln('Password:     (none)');
  }
  sb.writeln('Path:         ${u.path.isEmpty ? '/' : u.path}');
  sb.writeln('Path segments: ${u.pathSegments.where((s) => s.isNotEmpty).join(' / ')}');
  sb.writeln('Query:        ${u.hasQuery ? u.query : '(none)'}');
  if (u.hasQuery && params.isNotEmpty) {
    sb.writeln('Query params:');
    for (final e in params.entries) {
      for (final val in e.value) {
        sb.writeln('  ${Uri.decodeQueryComponent(e.key)} = $val');
      }
    }
  }
  sb.writeln('Fragment:     ${u.fragment.isEmpty ? '(none)' : u.fragment}');
  final origin = u.hasScheme && u.host.isNotEmpty
      ? '${u.scheme}://${u.host}${u.hasPort ? ':${u.port}' : ''}'
      : '';
  sb.writeln('Origin:       ${origin.isEmpty ? '(none)' : origin}');
  final defaultPort = (u.scheme == 'http' && u.port == 80) || (u.scheme == 'https' && u.port == 443);
  sb.writeln('Default port is explicit: ${u.hasPort && !defaultPort ? 'yes' : 'no'}');
  return TptResult(output: sb.toString().trimRight(), detail: 'URL parsed.');
}

// ── UUID generator ─────────────────────────────────────────────────────────

const Map<String, String> _tptUuidNamespace = {
  'DNS': '6ba7b810-9dad-11d1-80b4-00c04fd430c8',
  'URL': '6ba7b811-9dad-11d1-80b4-00c04fd430c8',
  'OID': '6ba7b812-9dad-11d1-80b4-00c04fd430c8',
  'X500': '6ba7b814-9dad-11d1-80b4-00c04fd430c8',
};

Uint8List _tptUuidBytes(String uuid) {
  final hex = uuid.replaceAll('-', '');
  return _hexToBytes(hex);
}

String _tptUuidFormat(Uint8List b) {
  final hex = _bytesToHex(b);
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20, 32)}';
}

Uint8List _tptUuidV4() {
  final b = _randomBytes(16);
  b[6] = (b[6] & 0x0F) | 0x40;
  b[8] = (b[8] & 0x3F) | 0x80;
  return b;
}

Uint8List _tptUuidV1() {
  // 100-ns intervals since 1582-10-15.
  final unix100ns = DateTime.now().toUtc().microsecondsSinceEpoch * 10;
  const uuidEpoch = 122192928000000000;
  final ts = BigInt.from(unix100ns) + BigInt.from(uuidEpoch);
  final timeLow = ts & BigInt.from(0xFFFFFFFF);
  final timeMid = (ts >> 32) & BigInt.from(0xFFFF);
  final timeHi = ((ts >> 48) & BigInt.from(0x0FFF)) | BigInt.from(0x1000);
  final clockSeq = _secureRandom.nextInt(0x4000) | 0x8000;
  final node = _randomBytes(6);
  node[0] = (node[0] & 0x01) | 0x01; // multicast bit for random node
  final b = Uint8List(16);
  b[0] = ((timeLow >> 24) & BigInt.from(0xFF)).toInt();
  b[1] = ((timeLow >> 16) & BigInt.from(0xFF)).toInt();
  b[2] = ((timeLow >> 8) & BigInt.from(0xFF)).toInt();
  b[3] = (timeLow & BigInt.from(0xFF)).toInt();
  b[4] = ((timeMid >> 8) & BigInt.from(0xFF)).toInt();
  b[5] = (timeMid & BigInt.from(0xFF)).toInt();
  b[6] = ((timeHi >> 8) & BigInt.from(0xFF)).toInt();
  b[7] = (timeHi & BigInt.from(0xFF)).toInt();
  b[8] = (clockSeq >> 8) & 0xFF;
  b[9] = clockSeq & 0xFF;
  b.setRange(10, 16, node);
  return b;
}

Uint8List _tptUuidV3V5(int version, Uint8List ns, List<int> name) {
  final input = Uint8List(ns.length + name.length)
    ..setRange(0, ns.length, ns)
    ..setRange(ns.length, ns.length + name.length, name);
  final digest = version == 3
      ? crypto.md5.convert(input).bytes
      : crypto.sha1.convert(input).bytes;
  final b = Uint8List(16)..setRange(0, 16, digest.sublist(0, 16));
  b[6] = (b[6] & 0x0F) | (version << 4);
  b[8] = (b[8] & 0x3F) | 0x80;
  return b;
}

TptResult _tptUuidGenerator(Map<String, dynamic> v) {
  final version = _s(v, 'version', 'v4');
  final count = _i(v, 'count', 1).clamp(1, 100);
  final nsName = _s(v, 'namespace', 'URL');
  final name = _s(v, 'name', 'example.com');
  final nsUuid = _tptUuidNamespace[nsName] ?? _tptUuidNamespace['URL']!;
  final out = <String>[];
  for (var i = 0; i < count; i++) {
    if (version == 'NIL') {
      out.add('00000000-0000-0000-0000-000000000000');
    } else if (version == 'v1') {
      out.add(_tptUuidFormat(_tptUuidV1()));
    } else if (version == 'v3' || version == 'v5') {
      out.add(_tptUuidFormat(_tptUuidV3V5(version == 'v3' ? 3 : 5, _tptUuidBytes(nsUuid), utf8.encode(name))));
    } else {
      out.add(_tptUuidFormat(_tptUuidV4()));
    }
  }
  final detail = version == 'v3' || version == 'v5'
      ? '$count ${version.toUpperCase()} UUID${count == 1 ? '' : 's'} (namespace $nsName, name "$name").'
      : '$count ${version.toUpperCase()} UUID${count == 1 ? '' : 's'} generated.';
  return TptResult(output: out.join('\n'), detail: detail);
}

// ── Color converter ────────────────────────────────────────────────────────

TptResult _tptColorConverter(Map<String, dynamic> v) {
  final custom = _s(v, 'custom').trim();
  final picker = _s(v, 'picker', '#1ea54c');
  final source = custom.isNotEmpty ? custom : picker;
  final c = _parseColor(source);
  final r = c.r, g = c.g, b = c.b;
  final hsl = _rgbToHsl(c);
  final hsv = _rgbToHsv(c);
  final oklch = _rgbToOklch(c);
  final maxV = math.max(r, math.max(g, b)) / 255;
  final minV = math.min(r, math.min(g, b)) / 255;
  final k = 1 - maxV;
  final cM = k >= 1 ? 0.0 : (1 - r / 255 - k) / (1 - k);
  final mM = k >= 1 ? 0.0 : (1 - g / 255 - k) / (1 - k);
  final yM = k >= 1 ? 0.0 : (1 - b / 255 - k) / (1 - k);
  final hwbH = hsl[0];
  final hwbW = minV;
  final hwbB = 1 - maxV;
  final hex = c.hex(alpha: c.a < 1);
  String pct(double x) => '${(x * 100).round()}%';
  final out = <String>[
    'HEX:    $hex',
    'RGB:    rgb($r, $g, $b)',
    'RGBA:   rgba($r, $g, $b, ${_formatNum(c.a, maxDecimals: 3)})',
    'HSL:    hsl(${_formatNum(hsl[0], maxDecimals: 1)}, ${pct(hsl[1])}, ${pct(hsl[2])})',
    'HSLA:   hsla(${_formatNum(hsl[0], maxDecimals: 1)}, ${pct(hsl[1])}, ${pct(hsl[2])}, ${_formatNum(c.a, maxDecimals: 3)})',
    'HSV:    hsv(${_formatNum(hsv[0], maxDecimals: 1)}, ${pct(hsv[1])}, ${pct(hsv[2])})',
    'HWB:    hwb(${_formatNum(hwbH, maxDecimals: 1)}, ${pct(hwbW)}, ${pct(hwbB)})',
    'CMYK:   cmyk(${pct(cM)}, ${pct(mM)}, ${pct(yM)}, ${pct(k)})',
    'OKLCH:  oklch(${(oklch[0] * 100).toStringAsFixed(1)}% ${oklch[1].toStringAsFixed(3)} ${oklch[2].toStringAsFixed(1)})',
    'Luminance: ${c.luminance.toStringAsFixed(4)}',
    'CSS:    background-color: $hex;',
  ];
  return TptResult(
    output: out.join('\n'),
    detail: 'Converted $source to ${out.length - 2} color formats.',
    preview: TptPreview(kind: 'swatches', colors: [c.hex()]),
  );
}

// ── CSV ↔ JSON ─────────────────────────────────────────────────────────────

List<List<String>> _tptCsvRows(String csv, String delimiter) {
  final delim = delimiter.isEmpty ? ',' : delimiter;
  final rows = <List<String>>[];
  var cur = <String>[];
  final field = StringBuffer();
  var inQuotes = false;
  var i = 0;
  while (i < csv.length) {
    final c = csv[i];
    if (inQuotes) {
      if (c == '"') {
        if (i + 1 < csv.length && csv[i + 1] == '"') {
          field.write('"');
          i += 2;
          continue;
        }
        inQuotes = false;
        i++;
        continue;
      }
      field.write(c);
      i++;
      continue;
    }
    if (c == '"' && field.isEmpty) {
      inQuotes = true;
      i++;
      continue;
    }
    if (csv.startsWith(delim, i)) {
      cur.add(field.toString());
      field.clear();
      i += delim.length;
      continue;
    }
    if (c == '\r') {
      i++;
      continue;
    }
    if (c == '\n') {
      cur.add(field.toString());
      field.clear();
      rows.add(cur);
      cur = <String>[];
      i++;
      continue;
    }
    field.write(c);
    i++;
  }
  if (field.isNotEmpty || cur.isNotEmpty) {
    cur.add(field.toString());
    rows.add(cur);
  }
  return rows;
}

TptResult _tptCsvJsonTool(String input, String mode, String delimiter) {
  if (mode == 'j2c') {
    final data = jsonDecode(input);
    return TptResult(
      output: _tptJsonToCsv(data, delimiter),
      detail: 'Converted JSON to CSV.',
    );
  }
  final rows = _tptCsvRows(input, delimiter);
  if (rows.isEmpty) {
    return const TptResult(output: '[]', detail: 'Converted CSV to JSON.');
  }
  final headers = rows.first;
  final list = <Map<String, String>>[];
  for (final row in rows.skip(1)) {
    if (row.isEmpty || (row.length == 1 && row.first.trim().isEmpty)) continue;
    final obj = <String, String>{};
    for (var i = 0; i < headers.length; i++) {
      obj[headers[i].trim()] = i < row.length ? row[i] : '';
    }
    list.add(obj);
  }
  return TptResult(
    output: const JsonEncoder.withIndent('  ').convert(list),
    detail: 'Converted ${list.length} CSV row${list.length == 1 ? '' : 's'} to JSON.',
  );
}

String _tptJsonToCsv(dynamic json, String delimiter) {
  final delim = delimiter.isEmpty ? ',' : delimiter;
  if (json is! List || json.isEmpty) return '';
  final headers = <String>[];
  for (final row in json) {
    if (row is Map) {
      for (final k in row.keys) {
        final s = k.toString();
        if (!headers.contains(s)) headers.add(s);
      }
    }
  }
  String esc(dynamic v) {
    final s = v == null
        ? ''
        : v is Map || v is List
            ? jsonEncode(v)
            : v.toString();
    if (s.contains('"') || s.contains(delim) || s.contains('\n') || s.contains('\r')) {
      return '"${s.replaceAll('"', '""')}"';
    }
    return s;
  }

  final lines = <String>[headers.map((h) => esc(h)).join(delim)];
  for (final row in json) {
    final r = row is Map ? row : <String, dynamic>{};
    lines.add(headers.map((h) => esc(r[h])).join(delim));
  }
  return lines.join('\n');
}

TptResult _tptCsvJson(Map<String, dynamic> v) {
  return _tptCsvJsonTool(
    _s(v, 'input'),
    _s(v, 'mode', 'c2j'),
    _s(v, 'delim', ','),
  );
}

// ── XML formatter ──────────────────────────────────────────────────────────

String _tptXmlAttrEscape(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _tptXmlTextEscape(String s) =>
    s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');

String _tptXmlCompactNode(XmlNode node) {
  if (node is XmlElement) {
    final attrs = node.attributes
        .map((a) => ' ${a.name.qualified}="${_tptXmlAttrEscape(a.value)}"')
        .join();
    final children = node.children
        .where((c) => !(c is XmlText && c.value.trim().isEmpty))
        .map(_tptXmlCompactNode)
        .join();
    final tag = node.name.qualified;
    if (children.isEmpty) {
      return node.children.isEmpty ? '<$tag$attrs/>' : '<$tag$attrs></$tag>';
    }
    return '<$tag$attrs>$children</$tag>';
  }
  if (node is XmlText) return _tptXmlTextEscape(node.value);
  if (node is XmlCDATA) return '<![CDATA[${node.value}]]>';
  if (node is XmlComment) return '<!--${node.value}-->';
  if (node is XmlDeclaration) {
    final attrs = node.attributes
        .map((a) => ' ${a.name.qualified}="${_tptXmlAttrEscape(a.value)}"')
        .join();
    return '<?xml$attrs?>';
  }
  if (node is XmlProcessing) {
    return '<?${node.target}${node.value.isEmpty ? '' : ' ${node.value}'}?>';
  }
  if (node is XmlDoctype) return node.toXmlString();
  return node.toXmlString();
}

void _tptXmlWriteNode(
  XmlNode node,
  int level,
  StringBuffer out,
  int indentSize,
  bool collapse,
) {
  final pad = ' ' * (level * indentSize);
  if (node is XmlElement) {
    final tag = node.name.qualified;
    final attrs = node.attributes
        .map((a) => ' ${a.name.qualified}="${_tptXmlAttrEscape(a.value)}"')
        .join();
    final rawChildren = node.children;
    if (rawChildren.isEmpty) {
      out.writeln('$pad<$tag$attrs/>');
      return;
    }
    if (collapse &&
        rawChildren.length == 1 &&
        rawChildren.first is XmlText &&
        !rawChildren.first.toString().contains('\n')) {
      final txt = (rawChildren.first as XmlText).value;
      if (txt.trim().isNotEmpty || txt.isEmpty) {
        out.writeln('$pad<$tag$attrs>${_tptXmlTextEscape(txt)}</$tag>');
        return;
      }
    }
    final hasElement = rawChildren.any((c) => c is XmlElement || c is XmlComment || c is XmlCDATA);
    final meaningful = rawChildren.where((c) => !(c is XmlText && c.value.trim().isEmpty)).toList();
    if (!hasElement) {
      final txt = rawChildren.map((c) => c is XmlText ? c.value : c.toString()).join().trim();
      out.writeln('$pad<$tag$attrs>${_tptXmlTextEscape(txt)}</$tag>');
      return;
    }
    out.writeln('$pad<$tag$attrs>');
    for (final c in meaningful) {
      if (c is XmlText) {
        final t = c.value.trim();
        if (t.isNotEmpty) out.writeln('${' ' * ((level + 1) * indentSize)}${_tptXmlTextEscape(t)}');
      } else {
        _tptXmlWriteNode(c, level + 1, out, indentSize, collapse);
      }
    }
    out.writeln('$pad</$tag>');
    return;
  }
  if (node is XmlText) {
    final t = node.value.trim();
    if (t.isNotEmpty) out.writeln('$pad${_tptXmlTextEscape(t)}');
  } else if (node is XmlComment) {
    out.writeln('$pad<!--${node.value}-->');
  } else if (node is XmlCDATA) {
    out.writeln('$pad<![CDATA[${node.value}]]>');
  } else if (node is XmlDeclaration) {
    out.writeln('$pad${_tptXmlCompactNode(node)}');
  } else if (node is XmlDoctype) {
    out.writeln('$pad${node.toXmlString()}');
  } else {
    out.writeln('$pad${node.toXmlString()}');
  }
}

String _tptFormatXml(String input, int indentSize, bool collapse, {bool minify = false}) {
  final doc = XmlDocument.parse(input);
  if (minify) {
    return doc.children
        .where((c) => !(c is XmlText && c.value.trim().isEmpty))
        .map(_tptXmlCompactNode)
        .join();
  }
  final out = StringBuffer();
  for (final n in doc.children) {
    if (n is XmlText && n.value.trim().isEmpty) continue;
    _tptXmlWriteNode(n, 0, out, indentSize, collapse);
  }
  return out.toString().trimRight();
}

TptResult _tptXmlFormatter(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final indent = _i(v, 'indentSize', 2).clamp(0, 8);
  final collapse = _b(v, 'collapseContent', true);
  final minify = _s(v, 'mode', 'format') == 'minify';
  final out = _tptFormatXml(input, indent, collapse, minify: minify);
  return TptResult(
    output: out,
    detail: minify ? 'XML minified.' : 'XML formatted with $indent-space indent.',
  );
}

TptResult _tptYamlPrettify(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final loaded = loadYaml(input);
  final plain = _tptYamlPlain(loaded);
  final indent = _i(v, 'indentSize', 2).clamp(1, 8);
  final sortKeys = _b(v, 'sortKeys');
  final out = _tptYamlEncode(plain, 0, indent, sortKeys);
  return TptResult(
    output: out,
    detail: 'YAML pretty-printed with $indent-space indent${sortKeys ? ' (sorted keys)' : ''}.',
  );
}
