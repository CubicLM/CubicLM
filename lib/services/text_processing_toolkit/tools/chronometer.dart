part of '../../text_processing_toolkit_service.dart';

/// Chronometer — tool implementation (chronometer).

TptResult _specialChronometer(Map<String, dynamic> v) {
  final elapsedRaw = _s(v, 'elapsed').trim();
  final elapsed = double.tryParse(elapsedRaw);
  if (elapsed != null && elapsed >= 0) {
    final totalMs = (elapsed * 1000).round();
    final mins = totalMs ~/ 60000;
    final secs = (totalMs % 60000) ~/ 1000;
    final ms = totalMs % 1000;
    return TptResult(
      output: '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}.${ms.toString().padLeft(3, '0')}',
      detail: 'Formatted elapsed time.',
      meta: {'elapsedSeconds': elapsed},
    );
  }
  return const TptResult(
    output:
        'Chronometer — use the on-screen stopwatch to time laps. It keeps running time, lap splits and total elapsed, and can export the lap list as text.',
    detail: 'Interactive stopwatch screen.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsChronometer() => [];
