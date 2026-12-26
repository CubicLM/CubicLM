part of '../../text_processing_toolkit_service.dart';

/// Harmony Generator — tool implementation (harmony-genny).

TptResult _mediaHarmony(Map<String, dynamic> v) {
  final base = _parseColor(_s(v, 'baseColour', '#3b82f6'));
  final type = _s(v, 'harmonyType', 'complementary');
  final hsl = _rgbToHsl(base);
  final h = hsl[0], s = hsl[1], l = hsl[2];
  List<double> offsets;
  List<double> lights = [];
  switch (type) {
    case 'analogous':
      offsets = [-30, 0, 30];
      break;
    case 'triadic':
      offsets = [0, 120, 240];
      break;
    case 'split-complementary':
      offsets = [0, 150, 210];
      break;
    case 'tetradic':
      offsets = [0, 90, 180, 270];
      break;
    case 'square':
      offsets = [0, 90, 180, 270];
      break;
    case 'monochromatic':
      offsets = [0];
      lights = [0.2, 0.35, 0.5, 0.65, 0.8];
      break;
    case 'shades':
      offsets = [0];
      lights = [0.15, 0.3, 0.45, 0.6, 0.75, 0.9];
      break;
    case 'complementary':
    default:
      offsets = [0, 180];
  }
  final colors = <_Rgb>[
    if (lights.isNotEmpty)
      for (final li in lights) _hslToRgb(h, s, li.clamp(0, 1).toDouble())
    else
      for (final o in offsets) _hslToRgb(h + o, s, l),
  ];
  final text = _mediaPaletteText(colors);
  return _mediaSwatches(
    'HARMONY ($type) from ${base.hex()}\n${'─' * 56}\n$text',
    '$type harmony generated from ${base.hex()}.',
    colors,
    artifactText: text,
    artifactName: 'harmony.txt',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsHarmonyGenny() => [
        _col('baseColour', 'Base color', def: '#3b82f6'),
        _choice('harmonyType', 'Harmony type',
            'complementary|analogous|triadic|split-complementary|tetradic|square|monochromatic|shades',
            def: 'complementary'),
      ];
