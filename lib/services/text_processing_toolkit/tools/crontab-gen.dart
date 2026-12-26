part of '../../text_processing_toolkit_service.dart';

/// Crontab Generator — tool implementation (crontab-gen).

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

/// Declarative fields for this tool.
List<TptField> _tptFieldsCrontabGen() => [
        _txt('minute', 'Minute', def: '0'),
        _txt('hour', 'Hour', def: '6'),
        _txt('dom', 'Day of month', def: '*'),
        _txt('month', 'Month', def: '*'),
        _txt('dow', 'Day of week', def: '*'),
        _txt('cronInput', 'Describe an existing expression', def: '40 * * * *'),
        _bool('use24h', 'Use 24-hour time', def: true),
      ];
