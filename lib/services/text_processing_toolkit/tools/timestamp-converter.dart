part of '../../text_processing_toolkit_service.dart';

/// Timestamp Converter — tool implementation (timestamp-converter).

const List<String> _tptMonthAbbr = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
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

/// Declarative fields for this tool.
List<TptField> _tptFieldsTimestampConverter() => [
        _txt('input', 'Timestamp / date (blank = now)',
            hint: 'Unix seconds/ms, ISO 8601, RFC 2822, Excel serial…'),
        _choice('format', 'Input format',
            'auto|iso|iso9075|rfc3339|rfc7231|unix|ms|utc|excel',
            def: 'auto'),
      ];
