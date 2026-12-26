part of '../../text_processing_toolkit_service.dart';

/// Port Generator — tool implementation (port-generator).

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

/// Declarative fields for this tool.
List<TptField> _tptFieldsPortGenerator() => [
        _num('count', 'Count', def: 5, min: 1, max: 100),
        _bool('sort', 'Sort ports', def: true),
        _num('minPort', 'Minimum port', def: 1024, min: 1, max: 65535),
        _num('maxPort', 'Maximum port', def: 65535, min: 1, max: 65535),
      ];
