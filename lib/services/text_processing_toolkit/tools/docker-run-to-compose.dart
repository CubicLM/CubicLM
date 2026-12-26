part of '../../text_processing_toolkit_service.dart';

/// Docker Run to Compose — tool implementation (docker-run-to-compose).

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

/// Declarative fields for this tool.
List<TptField> _tptFieldsDockerRunToCompose() => [
        _mult('input', 'docker run command',
            def:
                'docker run -p 80:80 -v /var/run/docker.sock:/tmp/docker.sock:ro --restart always --log-opt max-size=1g nginx'),
      ];
