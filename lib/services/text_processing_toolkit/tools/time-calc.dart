part of '../../text_processing_toolkit_service.dart';

/// Time Calculator — tool implementation (time-calc).

TptResult _mathTimeCalc(Map<String, dynamic> v) {
  final raw = _s(v, 'input').trim();
  final offsetHours = _d(v, 'timezoneOffset', 0);
  final addAmount = _d(v, 'addAmount', 1);
  final addUnit = _s(v, 'addUnit', 'days');
  late DateTime base;
  if (raw.isEmpty) {
    base = DateTime.now();
  } else {
    final asNum = double.tryParse(raw);
    if (asNum != null && RegExp(r'^-?\d+(\.\d+)?$').hasMatch(raw)) {
      final absVal = asNum.abs();
      if (absVal >= 1e12) {
        // Milliseconds (or beyond) — treat as milliseconds.
        base = DateTime.fromMillisecondsSinceEpoch(asNum.round(), isUtc: true);
      } else if (absVal >= 1e9) {
        base = DateTime.fromMillisecondsSinceEpoch((asNum * 1000).round(), isUtc: true);
      } else {
        base = DateTime.fromMillisecondsSinceEpoch((asNum * 1000).round(), isUtc: true);
      }
    } else {
      final parsed = DateTime.tryParse(raw) ??
          DateTime.tryParse(raw.replaceAll(' ', 'T'));
      if (parsed == null) {
        throw ArgumentError('Could not parse date/time: "$raw". Use Unix seconds/ms or ISO-8601.');
      }
      base = parsed;
    }
  }
  final shifted = base.add(Duration(milliseconds: (offsetHours * 3600000).round()));
  DateTime added;
  switch (addUnit) {
    case 'minutes':
      added = shifted.add(Duration(minutes: addAmount.round()));
      break;
    case 'hours':
      added = shifted.add(Duration(hours: addAmount.round()));
      break;
    case 'weeks':
      added = shifted.add(Duration(days: (addAmount * 7).round()));
      break;
    case 'months':
      added = DateTime(shifted.year, shifted.month + addAmount.round(), shifted.day,
          shifted.hour, shifted.minute, shifted.second);
      break;
    case 'years':
      added = DateTime(shifted.year + addAmount.round(), shifted.month, shifted.day,
          shifted.hour, shifted.minute, shifted.second);
      break;
    case 'days':
    default:
      added = shifted.add(Duration(days: addAmount.round()));
  }
  final sb = StringBuffer();
  sb.writeln('DATE / TIME');
  sb.writeln('─' * 56);
  sb.writeln('Input (UTC):        ${_mathFormatDate(base.toUtc())} UTC');
  sb.writeln('Shifted (UTC${offsetHours >= 0 ? '+' : ''}${_mathFormat(offsetHours)}h): ${_mathFormatDate(shifted)}');
  sb.writeln('Unix seconds:       ${shifted.millisecondsSinceEpoch ~/ 1000}');
  sb.writeln('Unix milliseconds:  ${shifted.millisecondsSinceEpoch}');
  sb.writeln('');
  sb.writeln('After ${_mathFormat(addAmount)} $addUnit from the shifted time:');
  sb.writeln('  ${_mathFormatDate(added)}');
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'Shifted time ${_mathFormatDate(shifted)}; plus ${_mathFormat(addAmount)} $addUnit = ${_mathFormatDate(added)}.',
    meta: {
      'utc': base.toUtc().toIso8601String(),
      'shifted': shifted.toIso8601String(),
      'added': added.toIso8601String(),
      'unixSeconds': shifted.millisecondsSinceEpoch ~/ 1000,
    },
  );
}

// ── Unit converter ───────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsTimeCalc() => [
        _txt('input', 'Timestamp / date (blank = now)',
            hint: 'Unix seconds, milliseconds or ISO-8601'),
        _num('timezoneOffset', 'Timezone offset (hours)', def: 0, min: -14, max: 14),
        _num('addAmount', 'Add amount', def: 1),
        _choice('addUnit', 'Add unit', 'minutes|hours|days|weeks|months|years',
            def: 'days'),
      ];
