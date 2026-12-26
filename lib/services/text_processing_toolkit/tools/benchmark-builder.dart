part of '../../text_processing_toolkit_service.dart';

/// Benchmark Builder — tool implementation (benchmark-builder).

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

/// Declarative fields for this tool.
List<TptField> _tptFieldsBenchmarkBuilder() => [
        _txt('unit', 'Unit', def: 'ms'),
        _mult('suites', 'Suites (Title: value, value…)',
            def: 'Suite 1: 5, 10\nSuite 2: 8, 12', rows: 4),
      ];
