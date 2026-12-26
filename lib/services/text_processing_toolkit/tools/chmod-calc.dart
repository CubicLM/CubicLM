part of '../../text_processing_toolkit_service.dart';

/// Chmod Calculator — tool implementation (chmod-calc).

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

/// Declarative fields for this tool.
List<TptField> _tptFieldsChmodCalc() => [
        _txt('octal', 'Octal mode', def: '755'),
        _txt('symbolic', 'Symbolic mode (optional)', def: 'rwxr-xr-x'),
      ];
