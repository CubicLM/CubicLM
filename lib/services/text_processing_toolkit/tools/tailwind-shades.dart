part of '../../text_processing_toolkit_service.dart';

/// Tailwind Shade Generator — tool implementation (tailwind-shades).

TptResult _mediaTailwindShades(Map<String, dynamic> v) {
  final base = _parseColor(_s(v, 'baseColour', '#3b82f6'));
  final name = _s(v, 'colourName', 'primary').trim().isEmpty ? 'primary' : _s(v, 'colourName', 'primary');
  final mode = _s(v, 'mode', 'classic');
  final satBoost = _d(v, 'saturation', 1).clamp(0, 2);
  const steps = [50, 100, 200, 300, 400, 500, 600, 700, 800, 900, 950];
  final colors = <_Rgb>[];
  final hsl = _rgbToHsl(base);
  if (mode == 'oklch') {
    final lab = _rgbToOklch(base);
    final lightnesses = [0.97, 0.93, 0.87, 0.79, 0.71, 0.62, 0.53, 0.44, 0.36, 0.28, 0.2];
    for (final li in lightnesses) {
      colors.add(_oklchToRgb(li, (lab[1] * satBoost).clamp(0, 0.37), lab[2]));
    }
  } else {
    final targets = [0.97, 0.92, 0.84, 0.74, 0.63, 0.52, 0.44, 0.36, 0.28, 0.2, 0.13];
    for (final li in targets) {
      colors.add(_hslToRgb(hsl[0], (hsl[1] * satBoost).clamp(0, 1).toDouble(), li));
    }
  }
  final sb = StringBuffer();
  sb.writeln('TAILWIND SHADES — $name ($mode)');
  sb.writeln('─' * 56);
  for (var i = 0; i < steps.length; i++) {
    sb.writeln('${steps[i].toString().padLeft(4)}: ${colors[i].hex()}');
  }
  sb.writeln('');
  sb.writeln(':root {');
  for (var i = 0; i < steps.length; i++) {
    sb.writeln('  --$name-${steps[i]}: ${colors[i].hex()};');
  }
  sb.writeln('}');
  return _mediaSwatches(
    sb.toString().trimRight(),
    'Generated ${steps.length} Tailwind shades ($mode) for $name.',
    colors,
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsTailwindShades() => [
        _col('baseColour', 'Base color', def: '#3b82f6'),
        _txt('colourName', 'Color name', def: 'primary'),
        _choice('mode', 'Mode', 'classic|oklch', def: 'classic'),
        _num('saturation', 'Saturation', def: 1, min: 0, max: 2),
      ];
