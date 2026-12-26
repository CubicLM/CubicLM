part of '../../text_processing_toolkit_service.dart';

/// Password Strength — tool implementation (password-strength).

TptResult _secPasswordStrength(Map<String, dynamic> v) {
  final password = _s(v, 'input');
  if (password.isEmpty) throw ArgumentError('Enter a password to check.');
  var pool = 0;
  if (RegExp(r'[a-z]').hasMatch(password)) pool += 26;
  if (RegExp(r'[A-Z]').hasMatch(password)) pool += 26;
  if (RegExp(r'[0-9]').hasMatch(password)) pool += 10;
  if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) pool += 33;
  final length = password.runes.length;
  var entropy = pool == 0 ? 0.0 : length * math.log(pool) / math.ln2;
  final suggestions = <String>[];
  void penalize(double bits, String suggestion) {
    entropy -= bits;
    if (entropy < 0) entropy = 0;
    suggestions.add(suggestion);
  }
  const common = {
    'password', 'letmein', 'admin', 'qwerty', '123456', '12345', '111111',
    'abc123', 'password1', 'iloveyou', 'monkey', 'dragon', 'football',
    'sunshine', 'master', 'shadow', 'superman', 'welcome', 'login', 'princess',
  };
  final lower = password.toLowerCase();
  if (common.any((w) => lower.contains(w))) {
    penalize(12, 'Avoid common passwords and dictionary words.');
  }
  // Repeats / runs.
  final runes = password.runes.toList();
  var run = 1;
  var maxRun = 1;
  for (var i = 1; i < runes.length; i++) {
    if (runes[i] == runes[i - 1]) {
      run++;
      if (run > maxRun) maxRun = run;
    } else {
      run = 1;
    }
  }
  if (maxRun >= 3) penalize((maxRun - 2) * 2.0, 'Avoid repeating the same character.');
  // Sequences.
  var seqRun = 1;
  var maxSeq = 1;
  for (var i = 1; i < runes.length; i++) {
    if (runes[i] == runes[i - 1] + 1 || runes[i] == runes[i - 1] - 1) {
      seqRun++;
      if (seqRun > maxSeq) maxSeq = seqRun;
    } else {
      seqRun = 1;
    }
  }
  if (maxSeq >= 4) penalize((maxSeq - 3) * 2.0, 'Avoid keyboard/number sequences like 1234 or abcd.');
  if (RegExp(r'(19|20)\d{2}').hasMatch(password)) {
    penalize(6, 'Avoid years and dates.');
  }
  if (length < 8) suggestions.add('Use at least 8 characters (12+ is better).');
  if (!RegExp(r'[A-Z]').hasMatch(password)) suggestions.add('Add uppercase letters.');
  if (!RegExp(r'[0-9]').hasMatch(password)) suggestions.add('Add digits.');
  if (!RegExp(r'[^A-Za-z0-9]').hasMatch(password)) suggestions.add('Add a symbol such as !, #, or &.');
  if (entropy < 0) entropy = 0;
  final score = entropy < 28
      ? 0
      : entropy < 36
          ? 1
          : entropy < 60
              ? 2
              : entropy < 90
                  ? 3
                  : 4;
  const labels = ['Very weak', 'Weak', 'Fair', 'Strong', 'Excellent'];
  const guessesPerSecond = 1e10;
  final crackSeconds = entropy >= 127
      ? double.infinity
      : math.pow(2, entropy).toDouble() / guessesPerSecond / 2;
  String crackTime(double s) {
    if (!s.isFinite) return 'Essentially uncrackable';
    if (s < 1) return 'Instantly';
    if (s < 60) return '${s.toStringAsFixed(0)} seconds';
    if (s < 3600) return '${(s / 60).toStringAsFixed(1)} minutes';
    if (s < 86400) return '${(s / 3600).toStringAsFixed(1)} hours';
    if (s < 31557600) return '${(s / 86400).toStringAsFixed(1)} days';
    final years = s / 31557600;
    if (years < 1000) return '${years.toStringAsFixed(1)} years';
    if (years < 1e6) return '${(years / 1000).toStringAsFixed(1)} thousand years';
    return '${(years / 1e6).toStringAsExponential(1)} million years';
  }
  final bar = '█' * (score + 1) + '░' * (4 - score);
  final sb = StringBuffer();
  sb.writeln('PASSWORD STRENGTH — ${labels[score]} ($score/4)');
  sb.writeln('─' * 56);
  sb.writeln('Score:      $bar  ${labels[score]}');
  sb.writeln('Entropy:    ${entropy.toStringAsFixed(1)} bits (estimated)');
  sb.writeln('Length:     $length characters');
  sb.writeln('Character pool: $pool');
  sb.writeln('Est. crack time (offline, 10B guesses/s): ${crackTime(crackSeconds)}');
  if (suggestions.isNotEmpty) {
    sb.writeln('');
    sb.writeln('Suggestions:');
    for (final s in suggestions.toSet()) {
      sb.writeln('  • $s');
    }
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${labels[score]} password — ${entropy.toStringAsFixed(1)} bits of estimated entropy.',
    meta: {'score': score, 'entropy': entropy, 'crackSeconds': crackSeconds.isFinite ? crackSeconds : null},
  );
}

// ── HMAC ─────────────────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsPasswordStrength() => [
        _txt('input', 'Password', def: 'Tr0ub4dor&3'),
        _bool('showPassword', 'Show password', def: true),
      ];
