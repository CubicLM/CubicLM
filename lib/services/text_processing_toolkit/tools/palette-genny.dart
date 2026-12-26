part of '../../text_processing_toolkit_service.dart';

/// Palette Generator — tool implementation (palette-genny).

int _mediaSeedHash(String seed) {
  var hash = 2166136261;
  for (final c in seed.codeUnits) {
    hash ^= c;
    hash = (hash * 16777619) & 0xFFFFFFFF;
  }
  return hash;
}

List<_Rgb> _mediaPaletteForStrategy(String strategy, int count, math.Random rnd) {
  const themed = <String, List<String>>{
    'thermos': ['#0F4C5C', '#17877B', '#FFC857', '#E36414', '#9A031E'],
    'specimen': ['#F4F1DE', '#E07A5F', '#3D405B', '#81B29A', '#F2CC8F'],
    'souvenir': ['#FFD166', '#EF476F', '#118AB2', '#06D6A0', '#073B4C'],
    'curfew': ['#22223B', '#4A4E69', '#9A8C98', '#C9ADA7', '#F2E9E4'],
    'telegraph': ['#264653', '#2A9D8F', '#E9C46A', '#F4A261', '#E76F51'],
    '70s': ['#606C38', '#283618', '#DDA15E', '#BC6C25', '#FEFAE0'],
    '80s': ['#FF006E', '#FB5607', '#FFBE0B', '#3A86FF', '#8338EC'],
    '90s': ['#00A896', '#02C39A', '#F0F7EE', '#FFB35C', '#E63946'],
    'y2k': ['#C0C0C0', '#FF71CE', '#01CDFE', '#05FFA1', '#B967FF'],
    'ocean-sunset': ['#FF7E5F', '#FEB47B', '#6A11CB', '#2575FC', '#FFD29D'],
    'forest-morning': ['#D8F3DC', '#95D5B2', '#52B788', '#2D6A4F', '#1B4332'],
    'desert-dusk': ['#CB997E', '#DDBEA9', '#FFE8D6', '#B7B7A4', '#6B705C'],
    'arctic': ['#CAF0F8', '#90E0EF', '#00B4D8', '#0077B6', '#03045E'],
    'volcanic': ['#370617', '#6A040F', '#9D0208', '#DC2F02', '#F48C06'],
    'meadow': ['#606C38', '#DDA15E', '#FEFAE0', '#BC6C25', '#283618'],
    'bauhaus': ['#E63946', '#F1FAEE', '#1D3557', '#457B9D', '#F4D35E'],
    'art-deco': ['#0B3954', '#087E8B', '#BFD7EA', '#FF6663', '#E0FBFC'],
    'japanese': ['#F4F1DE', '#E07A5F', '#3D405B', '#81B29A', '#F2CC8F'],
    'scandinavian': ['#F1EDE4', '#A8B5A2', '#6B705C', '#FFE8D6', '#CB997E'],
    'mexican': ['#EF476F', '#FFD166', '#06D6A0', '#118AB2', '#073B4C'],
  };
  final fixed = themed[strategy];
  if (fixed != null) {
    final colors = fixed.map(_parseColor).toList();
    if (colors.length == count) return colors;
    final out = <_Rgb>[];
    for (var i = 0; i < count; i++) {
      out.add(colors[i % colors.length]);
    }
    return out;
  }
  final baseHue = rnd.nextDouble() * 360;
  List<_Rgb> fromHues(List<double> hues, double sat, double light) {
    return hues.map((hue) => _hslToRgb(hue, sat, light)).toList();
  }
  switch (strategy) {
    case 'analogous':
      return fromHues(
          [for (var i = 0; i < count; i++) baseHue + i * 30], 0.65, 0.55);
    case 'complementary':
      return fromHues(
          [for (var i = 0; i < count; i++) baseHue + (i.isEven ? 0 : 180) + (i ~/ 2) * 12],
          0.7,
          0.5);
    case 'triadic':
      return fromHues(
          [for (var i = 0; i < count; i++) baseHue + (i % 3) * 120 + (i ~/ 3) * 10],
          0.65,
          0.52);
    case 'split-complementary':
      return fromHues(
          [for (var i = 0; i < count; i++) baseHue + [0, 150, 210][i % 3] + (i ~/ 3) * 10],
          0.65,
          0.52);
    case 'tetradic':
      return fromHues(
          [for (var i = 0; i < count; i++) baseHue + (i % 4) * 90 + (i ~/ 4) * 8],
          0.6,
          0.52);
    case 'monochromatic':
      return [
        for (var i = 0; i < count; i++)
          _hslToRgb(baseHue, 0.55 + i * 0.02, 0.22 + i * (0.5 / math.max(1, count - 1))),
      ];
    case 'true-random':
      return [
        for (var i = 0; i < count; i++)
          _hslToRgb(rnd.nextDouble() * 360, 0.45 + rnd.nextDouble() * 0.4,
              0.35 + rnd.nextDouble() * 0.35),
      ];
    case 'random-cohesive':
    default:
      final sat = 0.45 + rnd.nextDouble() * 0.3;
      var hue = baseHue;
      return [
        for (var i = 0; i < count; i++) ...[
          _hslToRgb(hue, sat, 0.32 + rnd.nextDouble() * 0.4),
        ],
        // mutate hue slightly for next (handled imperatively below)
      ].map((c) => c).toList();
  }
}

TptResult _mediaPaletteGenny(Map<String, dynamic> v) {
  final strategy = _s(v, 'strategy', 'random-cohesive');
  final count = _i(v, 'count', 5).clamp(2, 10);
  final seed = _s(v, 'seed').trim();
  final rnd = seed.isEmpty
      ? math.Random.secure()
      : math.Random(_mediaSeedHash(seed));
  List<_Rgb> colors;
  if (strategy == 'random-cohesive') {
    final baseHue = rnd.nextDouble() * 360;
    final sat = 0.45 + rnd.nextDouble() * 0.3;
    colors = [];
    var hue = baseHue;
    for (var i = 0; i < count; i++) {
      colors.add(_hslToRgb(hue, sat, 0.3 + rnd.nextDouble() * 0.42));
      hue += (rnd.nextDouble() - 0.35) * 60;
    }
  } else {
    colors = _mediaPaletteForStrategy(strategy, count, rnd);
  }
  final text = _mediaPaletteText(colors);
  final css = ':root {\n${[
    for (var i = 0; i < colors.length; i++) '  --color-${i + 1}: ${colors[i].hex()};',
  ].join('\n')}\n}';
  return _mediaSwatches(
    'PALETTE ($strategy)${seed.isEmpty ? '' : ' · seed "$seed"'}\n${'─' * 56}\n$text',
    'Generated $count-color palette ($strategy).',
    colors,
    artifactText: '$text\n\n$css',
    artifactName: 'palette.txt',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsPaletteGenny() => [
        _choice('strategy', 'Strategy',
            'random-cohesive|true-random|analogous|complementary|triadic|split-complementary|tetradic|monochromatic|thermos|specimen|souvenir|curfew|telegraph|70s|80s|90s|y2k|ocean-sunset|forest-morning|desert-dusk|arctic|volcanic|meadow|bauhaus|art-deco|japanese|scandinavian|mexican',
            def: 'random-cohesive'),
        _num('count', 'Colors', def: 5, min: 2, max: 10),
        _txt('seed', 'Seed (optional)'),
      ];
