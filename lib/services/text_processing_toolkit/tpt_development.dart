part of '../text_processing_toolkit_service.dart';

TptResult? _runTptDevelopmentTool(String slug, Map<String, dynamic> v) {
  switch (slug) {
    case 'benchmark-builder':
      return _tptBenchmarkBuilder(v);
    case 'git-cheatsheet':
      return _tptCheatsheet(
        title: 'GIT CHEATSHEET',
        query: _s(v, 'search'),
        rows: _tptGitCheatsheet,
      );
    case 'port-generator':
      return _tptPortGenerator(v);
    case 'crontab-gen':
      return _tptCrontabGen(v);
    case 'chmod-calc':
      return _tptChmodCalc(v);
    case 'email-normalizer':
      return _tptEmailNormalizer(v);
    case 'tailwind-cheatsheet':
      return _tptCheatsheet(
        title: 'TAILWIND CSS CHEATSHEET',
        query: _s(v, 'search'),
        rows: _tptTailwindCheatsheet,
      );
  }
  return null;
}

TptResult _tptCheatsheet({
  required String title,
  required String query,
  required List<List<String>> rows,
}) {
  final q = query.trim().toLowerCase();
  final filtered = rows
      .where((r) => q.isEmpty || r[0].toLowerCase().contains(q) || r[1].toLowerCase().contains(q))
      .toList();
  final sb = StringBuffer();
  sb.writeln('$title (${filtered.length} entries)');
  sb.writeln('─' * 60);
  for (final r in filtered) {
    sb.writeln('${r[0].padRight(34)} ${r[1]}');
  }
  if (filtered.isEmpty) {
    sb.writeln('No matching entries.');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${filtered.length} cheatsheet entr${filtered.length == 1 ? 'y' : 'ies'} listed.',
  );
}

TptResult _tptBenchmarkBuilder(Map<String, dynamic> v) {
  final unit = _s(v, 'unit', 'ms');
  final raw = _s(v, 'suites');
  final suites = <Map<String, dynamic>>[];
  for (final line in raw.split('\n')) {
    if (line.trim().isEmpty) continue;
    final idx = line.indexOf(':');
    final title = (idx >= 0 ? line.substring(0, idx) : 'Suite ${suites.length + 1}').trim();
    final dataRaw = idx >= 0 ? line.substring(idx + 1) : line;
    final nums = dataRaw
        .split(RegExp(r'[,\s]+'))
        .where((t) => t.trim().isNotEmpty)
        .map((t) => double.tryParse(t.trim()))
        .whereType<double>()
        .toList();
    if (nums.isEmpty) continue;
    final mean = nums.reduce((a, b) => a + b) / nums.length;
    final variance = nums.map((x) => math.pow(x - mean, 2).toDouble()).reduce((a, b) => a + b) / nums.length;
    suites.add({
      'title': title.isEmpty ? 'Suite ${suites.length + 1}' : title,
      'n': nums.length,
      'mean': mean,
      'variance': variance,
      'stddev': math.sqrt(variance),
      'min': nums.reduce(math.min),
      'max': nums.reduce(math.max),
    });
  }
  if (suites.isEmpty) {
    throw ArgumentError('Add at least one suite like "Suite 1: 5, 10".');
  }
  suites.sort((a, b) => (a['mean'] as double).compareTo(b['mean'] as double));
  final sb = StringBuffer();
  sb.writeln('BENCHMARK RESULTS (unit: $unit)');
  sb.writeln('${'Rank'.padRight(5)}${'Suite'.padRight(18)}${'n'.padLeft(5)}${'Mean'.padLeft(11)}${'Variance'.padLeft(12)}${'Std dev'.padLeft(11)}');
  sb.writeln('─' * 62);
  final fastest = suites.first['mean'] as double;
  final slowest = suites.last['mean'] as double;
  for (var i = 0; i < suites.length; i++) {
    final s = suites[i];
    final rel = fastest > 0 ? (s['mean'] as double) / fastest : 1.0;
    sb.writeln(
      '${'#${i + 1}'.padRight(5)}'
      '${(s['title'] as String).padRight(18)}'
      '${(s['n'] as int).toString().padLeft(5)}'
      '${(s['mean'] as double).toStringAsFixed(3).padLeft(11)}'
      '${(s['variance'] as double).toStringAsFixed(3).padLeft(12)}'
      '${(s['stddev'] as double).toStringAsFixed(3).padLeft(11)}'
      '  ${rel.toStringAsFixed(2)}×',
    );
  }
  sb.writeln('');
  sb.writeln('Fastest: ${suites.first['title']} (${fastest.toStringAsFixed(3)} $unit)');
  sb.writeln('Slowest: ${suites.last['title']} (${slowest.toStringAsFixed(3)} $unit)');
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${suites.length} suite${suites.length == 1 ? '' : 's'} benchmarked; fastest is "${suites.first['title']}".',
  );
}

const List<List<String>> _tptGitCheatsheet = [
  ['git init', 'Create an empty Git repository'],
  ['git clone <url>', 'Clone a repository into a new directory'],
  ['git status', 'Show the working tree status'],
  ['git add <file>', 'Stage a specific file'],
  ['git add .', 'Stage all changes in the current directory'],
  ['git add -p', 'Interactively stage hunks'],
  ['git commit -m "msg"', 'Commit staged changes with a message'],
  ['git commit --amend', 'Modify the last commit (message or staged changes)'],
  ['git log --oneline --graph --all', 'Compact commit history graph for all branches'],
  ['git log -p <file>', 'Show commit history with patches for a file'],
  ['git show <commit>', 'Show a commit and its diff'],
  ['git diff', 'Show unstaged changes'],
  ['git diff --staged', 'Show staged changes'],
  ['git diff main..feature', 'Compare two branches'],
  ['git branch', 'List local branches'],
  ['git branch -a', 'List local and remote branches'],
  ['git branch -d <name>', 'Delete a merged branch'],
  ['git branch -D <name>', 'Force-delete a branch'],
  ['git switch <branch>', 'Switch to a branch'],
  ['git switch -c <branch>', 'Create and switch to a new branch'],
  ['git checkout -- <file>', 'Discard working tree changes to a file'],
  ['git restore <file>', 'Restore a file from the index'],
  ['git restore --staged <file>', 'Unstage a file'],
  ['git reset --soft HEAD~1', 'Undo last commit, keep changes staged'],
  ['git reset --mixed HEAD~1', 'Undo last commit, keep changes unstaged'],
  ['git reset --hard HEAD~1', 'Discard last commit and all changes'],
  ['git revert <commit>', 'Create a new commit that reverts a commit'],
  ['git merge <branch>', 'Merge a branch into the current branch'],
  ['git merge --abort', 'Abort an in-progress merge'],
  ['git rebase <branch>', 'Reapply commits on top of another branch'],
  ['git rebase -i HEAD~n', 'Interactively edit the last n commits'],
  ['git rebase --continue', 'Continue rebase after resolving conflicts'],
  ['git cherry-pick <commit>', 'Apply a commit from another branch'],
  ['git stash', 'Save uncommitted changes on the stash'],
  ['git stash push -m "msg"', 'Stash with a descriptive message'],
  ['git stash list', 'List stash entries'],
  ['git stash pop', 'Apply and drop the latest stash'],
  ['git stash apply', 'Apply the latest stash without dropping it'],
  ['git remote -v', 'List remotes and URLs'],
  ['git remote add origin <url>', 'Add a remote named origin'],
  ['git fetch --all --prune', 'Fetch all remotes and prune deleted refs'],
  ['git pull', 'Fetch and integrate changes from the tracked remote'],
  ['git pull --rebase', 'Fetch and rebase local commits on top'],
  ['git push', 'Push the current branch'],
  ['git push -u origin <branch>', 'Push and set upstream tracking'],
  ['git push --force-with-lease', 'Safely force-push after checking remote state'],
  ['git tag -a v1.0 -m "release"', 'Create an annotated tag'],
  ['git tag -l', 'List tags'],
  ['git push --tags', 'Push all tags'],
  ['git blame <file>', 'Show who last modified each line'],
  ['git shortlog -sn', 'Commit count by author'],
  ['git reflog', 'Show the reference log (recovery)'],
  ['git clean -fd', 'Remove untracked files and directories'],
  ['git bisect start', 'Start a binary search for a bad commit'],
  ['git worktree add ../path branch', 'Check out a branch in a separate worktree'],
  ['git submodule update --init --recursive', 'Initialize and update submodules'],
  ['git config --global user.name "Name"', 'Set global Git author name'],
  ['git config --global user.email "mail"', 'Set global Git author email'],
  ['git ls-files', 'List tracked files'],
  ['git rev-parse --abbrev-ref HEAD', 'Print the current branch name'],
];

TptResult _tptPortGenerator(Map<String, dynamic> v) {
  final count = _i(v, 'count', 5).clamp(1, 100);
  final sort = _b(v, 'sort', true);
  final minPort = _i(v, 'minPort', 1024).clamp(1, 65535);
  final maxPort = _i(v, 'maxPort', 65535).clamp(1, 65535);
  if (minPort > maxPort) throw ArgumentError('Minimum port must not exceed maximum port.');
  final range = maxPort - minPort + 1;
  if (count > range) throw ArgumentError('Range too small: only $range distinct ports available.');
  final chosen = <int>{};
  while (chosen.length < count) {
    chosen.add(minPort + _secureRandom.nextInt(range));
  }
  final ports = chosen.toList();
  if (sort) ports.sort();
  return TptResult(
    output: ports.join('\n'),
    detail: '$count random port${count == 1 ? '' : 's'} generated in range $minPort–$maxPort.',
  );
}

// ── Crontab ─────────────────────────────────────────────────────────────────

String _tptCronMonthName(int m) => const [
      'January', 'February', 'March', 'April', 'May', 'June', 'July',
      'August', 'September', 'October', 'November', 'December',
    ][(m - 1).clamp(0, 11)];

String _tptCronDowName(int d) => const [
      'Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday',
    ][d % 7];

String _tptCronFieldWords(
  String field, {
  required String unit,
  String Function(int)? nameOf,
}) {
  final f = field.trim();
  if (f == '*') return 'every $unit';
  String one(String token) {
    if (token == '*') return 'every $unit';
    if (token.contains('/')) {
      final p = token.split('/');
      final step = p.length > 1 ? p[1] : '1';
      final base = p[0];
      if (base == '*') return 'every $step ${unit}s';
      return 'every $step ${unit}s starting at ${nameOf != null ? _tptCronIntOrName(base, nameOf) : base}';
    }
    if (token.contains('-')) {
      final p = token.split('-');
      if (p.length == 2) {
        final a = p[0], b = p[1];
        final sa = nameOf != null ? _tptCronIntOrName(a, nameOf) : a;
        final sb = nameOf != null ? _tptCronIntOrName(b, nameOf) : b;
        return '$sa through $sb';
      }
    }
    final v = int.tryParse(token);
    return v != null && nameOf != null ? nameOf(v) : token;
  }

  return f.split(',').map((t) => one(t.trim())).join(', ');
}

String _tptCronIntOrName(String token, String Function(int) nameOf) {
  final v = int.tryParse(token);
  return v != null ? nameOf(v) : token;
}

String _tptCronDescribe(String expr, bool use24h) {
  final fields = expr.trim().split(RegExp(r'\s+'));
  if (fields.length != 5) {
    throw ArgumentError('Cron expression must have 5 fields (minute hour day month weekday).');
  }
  for (final f in fields) {
    if (!RegExp(r'^[A-Za-z0-9*,\-/]+$').hasMatch(f)) {
      throw ArgumentError('Invalid cron field: $f');
    }
  }
  final minute = fields[0], hour = fields[1], dom = fields[2], month = fields[3], dow = fields[4];

  String pad2(int n) => n.toString().padLeft(2, '0');
  String formatTime(int h, int m) {
    if (use24h) return '${pad2(h)}:${pad2(m)}';
    final suffix = h < 12 ? 'AM' : 'PM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${pad2(m)} $suffix';
  }

  String timeDesc;
  final mInt = int.tryParse(minute);
  final hInt = int.tryParse(hour);
  if (minute == '*' && hour == '*') {
    timeDesc = 'Every minute';
  } else if (minute == '*' && hInt != null) {
    timeDesc = 'Every minute during hour ${use24h ? hInt : formatTime(hInt, 0).replaceAll(':00', '')}';
  } else if (hour == '*' && mInt != null) {
    timeDesc = 'At minute $mInt of every hour';
  } else if (mInt != null && hInt != null && minute.split(',').length == 1 && hour.split(',').length == 1) {
    timeDesc = 'At ${formatTime(hInt, mInt)}';
  } else if (mInt != null && hInt != null) {
    timeDesc = 'At minute ${minute.replaceAll(',', ', ')} past hour ${hour.replaceAll(',', ', ')}';
  } else if (minute.contains('/') && hour == '*') {
    timeDesc = 'Every ${minute.split('/').last} minutes';
  } else {
    final md = _tptCronFieldWords(minute, unit: 'minute');
    final hd = _tptCronFieldWords(hour, unit: 'hour');
    timeDesc = 'At $md past $hd';
  }

  final extras = <String>[];
  if (dom != '*') {
    extras.add('on day-of-month ${_tptCronFieldWords(dom, unit: 'day')}');
  } else {
    extras.add('every day');
  }
  if (month != '*') {
    extras.add('in ${_tptCronFieldWords(month, unit: 'month', nameOf: _tptCronMonthName)}');
  }
  if (dow != '*') {
    extras.add('on ${_tptCronFieldWords(dow, unit: 'weekday', nameOf: _tptCronDowName)}');
  }
  var result = '$timeDesc ${extras.join(' ')}'.replaceAll(RegExp(r'\s+'), ' ').trim();
  result = '${result[0].toUpperCase()}${result.substring(1)}.';
  return result;
}

TptResult _tptCrontabGen(Map<String, dynamic> v) {
  final fields = [
    _s(v, 'minute', '0').trim(),
    _s(v, 'hour', '6').trim(),
    _s(v, 'dom', '*').trim(),
    _s(v, 'month', '*').trim(),
    _s(v, 'dow', '*').trim(),
  ];
  for (final f in fields) {
    if (f.isEmpty) throw ArgumentError('Cron fields cannot be empty.');
    if (!RegExp(r'^[A-Za-z0-9*,\-/]+$').hasMatch(f)) {
      throw ArgumentError('Invalid cron field: $f');
    }
  }
  final use24h = _b(v, 'use24h', true);
  final expression = fields.join(' ');
  final desc = _tptCronDescribe(expression, use24h);
  final existing = _s(v, 'cronInput').trim();
  final sb = StringBuffer();
  sb.writeln('CRON EXPRESSION');
  sb.writeln(expression);
  sb.writeln('');
  sb.writeln('DESCRIPTION');
  sb.writeln(desc);
  if (existing.isNotEmpty && existing != expression) {
    sb.writeln('');
    sb.writeln('PARSED EXPRESSION');
    sb.writeln(existing);
    sb.writeln(_tptCronDescribe(existing, use24h));
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'Cron expression: $expression',
    meta: {'expression': expression, 'description': desc},
  );
}

// ── chmod ───────────────────────────────────────────────────────────────────

TptResult _tptChmodCalc(Map<String, dynamic> v) {
  final octalRaw = _s(v, 'octal', '755').trim().replaceFirst(RegExp(r'^0+'), '');
  final symRaw = _s(v, 'symbolic').trim();
  if (octalRaw.isEmpty || !RegExp(r'^[0-7]{3,4}$').hasMatch(octalRaw)) {
    throw ArgumentError('Octal mode must contain 3 or 4 digits from 0–7.');
  }
  final octal = octalRaw.padLeft(4, '0');
  final special = int.parse(octal[0]);
  final u = int.parse(octal[1]);
  final g = int.parse(octal[2]);
  final o = int.parse(octal[3]);
  final userStr = '${u & 4 != 0 ? 'r' : '-'}${u & 2 != 0 ? 'w' : '-'}'
      '${special & 4 != 0 ? (u & 1 != 0 ? 's' : 'S') : (u & 1 != 0 ? 'x' : '-')}';
  final groupStr = '${g & 4 != 0 ? 'r' : '-'}${g & 2 != 0 ? 'w' : '-'}'
      '${special & 2 != 0 ? (g & 1 != 0 ? 's' : 'S') : (g & 1 != 0 ? 'x' : '-')}';
  final otherStr = '${o & 4 != 0 ? 'r' : '-'}${o & 2 != 0 ? 'w' : '-'}'
      '${special & 1 != 0 ? (o & 1 != 0 ? 't' : 'T') : (o & 1 != 0 ? 'x' : '-')}';
  final perms = '$userStr$groupStr$otherStr';
  final sb = StringBuffer();
  sb.writeln('OCTAL MODE: $octal');
  sb.writeln('PERMISSIONS: $perms');
  sb.writeln('ls -l style: -$perms');
  sb.writeln('');
  sb.writeln('BREAKDOWN');
  sb.writeln('  Special:  $special  (setuid=${special & 4 != 0 ? 'yes' : 'no'}, '
      'setgid=${special & 2 != 0 ? 'yes' : 'no'}, sticky=${special & 1 != 0 ? 'yes' : 'no'})');
  sb.writeln('  Owner:    $u  ($userStr)');
  sb.writeln('  Group:    $g  ($groupStr)');
  sb.writeln('  Others:   $o  ($otherStr)');
  sb.writeln('');
  sb.writeln('SYMBOLIC / NUMERIC');
  sb.writeln('  chmod $octal <file>  or  chmod $perms <file>');
  // Parse a symbolic rwx string if supplied.
  if (symRaw.isNotEmpty) {
    final clean = symRaw.replaceFirst(RegExp(r'^[dlbcps-]'), '');
    if (!RegExp(r'^[rwxstST-]{9}$').hasMatch(clean)) {
      sb.writeln('  Symbolic input "$symRaw" is not a valid 9-character rwx string.');
    } else {
      int bits(String s, int specialBit) {
        var n = 0;
        if (s[0] == 'r' || s[0] == 'R') n |= 4;
        if (s[1] == 'w' || s[1] == 'W') n |= 2;
        final x = s[2];
        if (x == 'x' || x == 's' || x == 't' || x == 'X' || x == 'S' || x == 'T') n |= 1;
        return n;
      }

      final sp = (clean[2] == 's' || clean[2] == 'S' ? 4 : 0) |
          (clean[5] == 's' || clean[5] == 'S' ? 2 : 0) |
          (clean[8] == 't' || clean[8] == 'T' ? 1 : 0);
      final nU = bits(clean.substring(0, 3), 0);
      final nG = bits(clean.substring(3, 6), 0);
      final nO = bits(clean.substring(6, 9), 0);
      final computed = '$sp$nU$nG$nO';
      sb.writeln('  Parsed symbolic "$symRaw" → octal $computed');
    }
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'Octal $octal = $perms (${octalRaw.padLeft(3, '0')}).',
    meta: {'octal': octal, 'permissions': perms},
  );
}

// ── Email normalizer ────────────────────────────────────────────────────────

TptResult _tptEmailNormalizer(Map<String, dynamic> v) {
  final raw = _s(v, 'input').trim();
  if (raw.isEmpty) throw ArgumentError('Enter an email address.');
  if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(raw)) {
    throw ArgumentError('Invalid email address.');
  }
  final at = raw.lastIndexOf('@');
  final localRaw = raw.substring(0, at);
  final domainRaw = raw.substring(at + 1);
  final local = localRaw.toLowerCase();
  final domain = domainRaw.toLowerCase();
  final notes = <String>[];
  if (localRaw != local) notes.add('lowercased local part');
  if (domainRaw != domain) notes.add('lowercased domain');

  String provider = 'Generic';
  var normLocal = local;
  var normDomain = domain;
  if (domain == 'gmail.com' || domain == 'googlemail.com') {
    provider = 'Gmail';
    normDomain = 'gmail.com';
    if (local.contains('.')) {
      normLocal = normLocal.replaceAll('.', '');
      notes.add('removed dots from Gmail username');
    }
    final plus = normLocal.indexOf('+');
    if (plus >= 0) {
      normLocal = normLocal.substring(0, plus);
      notes.add('removed +tag alias');
    }
    if (domain == 'googlemail.com') notes.add('mapped googlemail.com to gmail.com');
  } else if (const ['outlook.com', 'hotmail.com', 'live.com', 'msn.com'].contains(domain)) {
    provider = 'Microsoft';
    final plus = normLocal.indexOf('+');
    if (plus >= 0) {
      normLocal = normLocal.substring(0, plus);
      notes.add('removed +tag alias');
    }
  } else if (domain == 'yahoo.com') {
    provider = 'Yahoo';
    final dash = normLocal.indexOf('-');
    if (dash >= 0) {
      normLocal = normLocal.substring(0, dash);
      notes.add('removed -tag alias');
    }
  } else if (domain == 'proton.me' || domain == 'protonmail.com') {
    provider = 'Proton Mail';
    final plus = normLocal.indexOf('+');
    if (plus >= 0) {
      normLocal = normLocal.substring(0, plus);
      notes.add('removed +tag alias');
    }
  }
  final normalized = '$local@$domain';
  final canonical = '$normLocal@$normDomain';
  final sb = StringBuffer();
  sb.writeln('Original:   $raw');
  sb.writeln('Normalized: $normalized');
  sb.writeln('Canonical:  $canonical');
  sb.writeln('Local part: $local');
  sb.writeln('Domain:     $domain');
  sb.writeln('Provider:   $provider');
  sb.writeln('Changes:    ${notes.isEmpty ? 'none (already normalized)' : notes.join(', ')}');
  return TptResult(
    output: sb.toString().trimRight(),
    detail: notes.isEmpty ? 'Email was already normalized.' : 'Email normalized (${notes.length} change${notes.length == 1 ? '' : 's'}).',
    meta: {'normalized': normalized, 'canonical': canonical},
  );
}

// ── Tailwind cheatsheet ────────────────────────────────────────────────────

const List<List<String>> _tptTailwindCheatsheet = [
  ['flex', 'display: flex'],
  ['inline-flex', 'display: inline-flex'],
  ['grid', 'display: grid'],
  ['hidden', 'display: none'],
  ['block', 'display: block'],
  ['inline-block', 'display: inline-block'],
  ['items-center', 'align-items: center'],
  ['items-start', 'align-items: flex-start'],
  ['items-end', 'align-items: flex-end'],
  ['items-stretch', 'align-items: stretch'],
  ['justify-center', 'justify-content: center'],
  ['justify-between', 'justify-content: space-between'],
  ['justify-start', 'justify-content: flex-start'],
  ['justify-end', 'justify-content: flex-end'],
  ['flex-col', 'flex-direction: column'],
  ['flex-row', 'flex-direction: row'],
  ['flex-wrap', 'flex-wrap: wrap'],
  ['flex-1', 'flex: 1 1 0%'],
  ['flex-none', 'flex: none'],
  ['grow', 'flex-grow: 1'],
  ['shrink-0', 'flex-shrink: 0'],
  ['gap-4', 'gap: 1rem'],
  ['gap-x-4', 'column-gap: 1rem'],
  ['gap-y-4', 'row-gap: 1rem'],
  ['grid-cols-2', 'grid-template-columns: repeat(2, minmax(0, 1fr))'],
  ['grid-cols-3', 'grid-template-columns: repeat(3, minmax(0, 1fr))'],
  ['grid-cols-12', 'grid-template-columns: repeat(12, minmax(0, 1fr))'],
  ['col-span-2', 'grid-column: span 2 / span 2'],
  ['p-4', 'padding: 1rem'],
  ['px-4', 'padding-left: 1rem; padding-right: 1rem'],
  ['py-4', 'padding-top: 1rem; padding-bottom: 1rem'],
  ['pt-2', 'padding-top: 0.5rem'],
  ['pb-2', 'padding-bottom: 0.5rem'],
  ['pl-2', 'padding-left: 0.5rem'],
  ['pr-2', 'padding-right: 0.5rem'],
  ['m-4', 'margin: 1rem'],
  ['mx-auto', 'margin-left: auto; margin-right: auto'],
  ['my-2', 'margin-top: 0.5rem; margin-bottom: 0.5rem'],
  ['mt-4', 'margin-top: 1rem'],
  ['mb-4', 'margin-bottom: 1rem'],
  ['ml-2', 'margin-left: 0.5rem'],
  ['mr-2', 'margin-right: 0.5rem'],
  ['space-y-4', 'margin-block-start: 1rem for sibling elements'],
  ['w-full', 'width: 100%'],
  ['w-1/2', 'width: 50%'],
  ['w-screen', 'width: 100vw'],
  ['min-w-0', 'min-width: 0px'],
  ['max-w-md', 'max-width: 28rem'],
  ['max-w-lg', 'max-width: 32rem'],
  ['max-w-xl', 'max-width: 36rem'],
  ['max-w-2xl', 'max-width: 42rem'],
  ['h-full', 'height: 100%'],
  ['h-screen', 'height: 100vh'],
  ['min-h-screen', 'min-height: 100vh'],
  ['relative', 'position: relative'],
  ['absolute', 'position: absolute'],
  ['fixed', 'position: fixed'],
  ['sticky', 'position: sticky'],
  ['inset-0', 'inset: 0px'],
  ['top-0', 'top: 0px'],
  ['bottom-0', 'bottom: 0px'],
  ['left-0', 'left: 0px'],
  ['right-0', 'right: 0px'],
  ['z-10', 'z-index: 10'],
  ['z-50', 'z-index: 50'],
  ['overflow-hidden', 'overflow: hidden'],
  ['overflow-auto', 'overflow: auto'],
  ['rounded', 'border-radius: 0.25rem'],
  ['rounded-md', 'border-radius: 0.375rem'],
  ['rounded-lg', 'border-radius: 0.5rem'],
  ['rounded-full', 'border-radius: 9999px'],
  ['border', 'border-width: 1px'],
  ['border-2', 'border-width: 2px'],
  ['border-t', 'border-top-width: 1px'],
  ['border-gray-200', 'border-color: rgb(229 231 235)'],
  ['shadow', 'box-shadow: 0 1px 3px rgb(0 0 0 / 0.1)'],
  ['shadow-md', 'box-shadow: 0 4px 6px -1px rgb(0 0 0 / 0.1)'],
  ['shadow-lg', 'box-shadow: 0 10px 15px -3px rgb(0 0 0 / 0.1)'],
  ['bg-white', 'background-color: rgb(255 255 255)'],
  ['bg-black', 'background-color: rgb(0 0 0)'],
  ['bg-transparent', 'background-color: transparent'],
  ['bg-blue-500', 'background-color: rgb(59 130 246)'],
  ['text-white', 'color: rgb(255 255 255)'],
  ['text-black', 'color: rgb(0 0 0)'],
  ['text-gray-500', 'color: rgb(107 114 128)'],
  ['text-sm', 'font-size: 0.875rem; line-height: 1.25rem'],
  ['text-base', 'font-size: 1rem; line-height: 1.5rem'],
  ['text-lg', 'font-size: 1.125rem; line-height: 1.75rem'],
  ['text-xl', 'font-size: 1.25rem; line-height: 1.75rem'],
  ['text-2xl', 'font-size: 1.5rem; line-height: 2rem'],
  ['font-normal', 'font-weight: 400'],
  ['font-medium', 'font-weight: 500'],
  ['font-semibold', 'font-weight: 600'],
  ['font-bold', 'font-weight: 700'],
  ['italic', 'font-style: italic'],
  ['underline', 'text-decoration-line: underline'],
  ['line-through', 'text-decoration-line: line-through'],
  ['uppercase', 'text-transform: uppercase'],
  ['lowercase', 'text-transform: lowercase'],
  ['capitalize', 'text-transform: capitalize'],
  ['truncate', 'overflow: hidden; text-overflow: ellipsis; white-space: nowrap'],
  ['text-center', 'text-align: center'],
  ['text-left', 'text-align: left'],
  ['text-right', 'text-align: right'],
  ['tracking-tight', 'letter-spacing: -0.025em'],
  ['leading-none', 'line-height: 1'],
  ['leading-relaxed', 'line-height: 1.625'],
  ['opacity-50', 'opacity: 0.5'],
  ['opacity-100', 'opacity: 1'],
  ['transition', 'transition-property: color, background-color, border-color, …; transition-duration: 150ms'],
  ['duration-300', 'transition-duration: 300ms'],
  ['ease-in-out', 'transition-timing-function: cubic-bezier(0.4, 0, 0.2, 1)'],
  ['hover:bg-blue-600', 'background-color: rgb(37 99 235) on :hover'],
  ['focus:outline-none', 'outline: 2px solid transparent; outline-offset: 2px on :focus'],
  ['dark:bg-gray-900', 'background-color: rgb(17 24 39) in dark mode'],
  ['sm:text-lg', 'font-size: 1.125rem at ≥640px'],
  ['md:grid-cols-2', 'grid-template-columns: repeat(2, minmax(0, 1fr)) at ≥768px'],
  ['lg:px-8', 'padding-left/right: 2rem at ≥1024px'],
  ['xl:max-w-6xl', 'max-width: 72rem at ≥1280px'],
  ['2xl:text-3xl', 'font-size: 1.875rem at ≥1536px'],
];
