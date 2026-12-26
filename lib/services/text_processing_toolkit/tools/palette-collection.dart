part of '../../text_processing_toolkit_service.dart';

/// Palette Collection — tool implementation (palette-collection).

class _MediaCollectionPalette {
  final String name;
  final String category;
  final List<String> colors;
  const _MediaCollectionPalette(this.name, this.category, this.colors);
}

const List<_MediaCollectionPalette> _mediaCollection = [
  _MediaCollectionPalette('Forest Morning', 'nature', ['#D8F3DC', '#95D5B2', '#52B788', '#2D6A4F', '#1B4332']),
  _MediaCollectionPalette('Ocean Sunset', 'nature', ['#FF7E5F', '#FEB47B', '#6A11CB', '#2575FC', '#FFD29D']),
  _MediaCollectionPalette('Desert Dusk', 'nature', ['#CB997E', '#DDBEA9', '#FFE8D6', '#B7B7A4', '#6B705C']),
  _MediaCollectionPalette('Arctic', 'nature', ['#CAF0F8', '#90E0EF', '#00B4D8', '#0077B6', '#03045E']),
  _MediaCollectionPalette('Volcanic', 'nature', ['#370617', '#6A040F', '#9D0208', '#DC2F02', '#F48C06']),
  _MediaCollectionPalette('Meadow', 'nature', ['#606C38', '#DDA15E', '#FEFAE0', '#BC6C25', '#283618']),
  _MediaCollectionPalette('GMK Botanical', 'keycaps', ['#2E4057', '#F2CC8F', '#E07A5F', '#81B29A', '#F4F1DE']),
  _MediaCollectionPalette('Retro Keycaps', 'keycaps', ['#E63946', '#F1FAEE', '#1D3557', '#457B9D', '#A8DADC']),
  _MediaCollectionPalette('Pastel Keys', 'keycaps', ['#FFC8DD', '#FFAFCC', '#BDE0FE', '#A2D2FF', '#CDB4DB']),
  _MediaCollectionPalette('Neon Tokyo', 'movies', ['#FF71CE', '#01CDFE', '#05FFA1', '#B967FF', '#121212']),
  _MediaCollectionPalette('Amélie Warmth', 'movies', ['#C75146', '#DDA15E', '#FEFAE0', '#606C38', '#283618']),
  _MediaCollectionPalette('Blade Runner', 'movies', ['#0B132B', '#1C2541', '#3A506B', '#5BC0BE', '#FF6B6B']),
  _MediaCollectionPalette('Impressionist Garden', 'art', ['#E9EDC9', '#CCD5AE', '#FAEDCD', '#D4A373', '#FEFAE0']),
  _MediaCollectionPalette('Ukiyo-e Waves', 'art', ['#CAF0F8', '#ADE8F4', '#90E0EF', '#48CAE4', '#023E8A']),
  _MediaCollectionPalette('Bauhaus Primary', 'art', ['#E63946', '#F4D35E', '#1D3557', '#457B9D', '#F1FAEE']),
  _MediaCollectionPalette('Art Deco Gold', 'art', ['#0B3954', '#087E8B', '#BFD7EA', '#E0FBFC', '#FFD166']),
  _MediaCollectionPalette('Nordic Minimal', 'design', ['#F1EDE4', '#A8B5A2', '#6B705C', '#FFE8D6', '#CB997E']),
  _MediaCollectionPalette('Swiss Grid', 'design', ['#FFFFFF', '#000000', '#E30613', '#F39200', '#009640']),
  _MediaCollectionPalette('Brutalist Pop', 'design', ['#FF0000', '#00FF00', '#0000FF', '#FFFF00', '#000000']),
  _MediaCollectionPalette('70s Warmth', 'era', ['#606C38', '#283618', '#DDA15E', '#BC6C25', '#FEFAE0']),
  _MediaCollectionPalette('80s Neon', 'era', ['#FF006E', '#FB5607', '#FFBE0B', '#3A86FF', '#8338EC']),
  _MediaCollectionPalette('90s Grunge', 'era', ['#00A896', '#02C39A', '#F0F7EE', '#FFB35C', '#E63946']),
  _MediaCollectionPalette('Y2K Chrome', 'era', ['#C0C0C0', '#FF71CE', '#01CDFE', '#05FFA1', '#B967FF']),
  _MediaCollectionPalette('Cozy Autumn', 'mood', ['#CB997E', '#DDBEA9', '#FFE8D6', '#B7B7A4', '#6B705C']),
  _MediaCollectionPalette('Midnight Oil', 'mood', ['#22223B', '#4A4E69', '#9A8C98', '#C9ADA7', '#F2E9E4']),
  _MediaCollectionPalette('Citrus Punch', 'mood', ['#FFD166', '#EF476F', '#118AB2', '#06D6A0', '#073B4C']),
  _MediaCollectionPalette('Monsoon', 'nature', ['#264653', '#2A9D8F', '#E9C46A', '#F4A261', '#E76F51']),
  _MediaCollectionPalette('Sakura', 'nature', ['#FFC8DD', '#FFAFCC', '#FFC8DD', '#FFF0F3', '#BDE0FE']),
  _MediaCollectionPalette('Golden Hour', 'nature', ['#FFB703', '#FB8500', '#023047', '#219EBC', '#FFD166']),
  _MediaCollectionPalette('Deep Sea', 'nature', ['#03045E', '#0077B6', '#00B4D8', '#90E0EF', '#CAF0F8']),
  _MediaCollectionPalette('Matcha Latte', 'keycaps', ['#E9EDC9', '#CCD5AE', '#FAEDCD', '#D4A373', '#FEFAE0']),
  _MediaCollectionPalette('Retrowave Keys', 'keycaps', ['#2B2D42', '#EF233C', '#8D99AE', '#EDF2F4', '#D90429']),
  _MediaCollectionPalette('Vaporwave', 'movies', ['#FF71CE', '#01CDFE', '#05FFA1', '#B967FF', '#121212']),
  _MediaCollectionPalette('Noir', 'movies', ['#0B0B0B', '#1A1A1A', '#3A3A3A', '#D9D9D9', '#F5F5F5']),
  _MediaCollectionPalette('Impasto', 'art', ['#F28482', '#F6BD60', '#84A59D', '#F5CAC3', '#F7EDE2']),
  _MediaCollectionPalette('Klimt Gold', 'art', ['#B9975B', '#CBAA5E', '#E3C565', '#8C6D2F', '#5B4A1F']),
  _MediaCollectionPalette('Memphis 80s', 'design', ['#FF4365', '#00F5D4', '#FEE440', '#9B5DE5', '#F15BB5']),
  _MediaCollectionPalette('Pastel Dream', 'design', ['#FFC8DD', '#BDE0FE', '#A2D2FF', '#CDB4DB', '#FFAFCC']),
  _MediaCollectionPalette('Terracotta', 'mood', ['#CB997E', '#DDBEA9', '#FFE8D6', '#B7B7A4', '#6B705C']),
  _MediaCollectionPalette('Cyber Neon', 'era', ['#00F5D4', '#F15BB5', '#9B5DE5', '#FEE440', '#00BBF9']),
  _MediaCollectionPalette('Sepia Photo', 'era', ['#704214', '#A67C52', '#D2B48C', '#F5DEB3', '#3B2314']),
];

TptResult _mediaPaletteCollection(Map<String, dynamic> v) {
  final category = _s(v, 'category', 'all').toLowerCase();
  final query = _s(v, 'search').trim().toLowerCase();
  final matches = _mediaCollection.where((p) {
    if (category != 'all' && p.category != category) return false;
    if (query.isEmpty) return true;
    return p.name.toLowerCase().contains(query) ||
        p.colors.any((c) => c.toLowerCase().contains(query));
  }).toList();
  final sb = StringBuffer();
  sb.writeln('PALETTE COLLECTION — ${matches.length} palette${matches.length == 1 ? '' : 's'}${category == 'all' ? '' : ' in $category'}${query.isEmpty ? '' : ' matching "$query"'}');
  sb.writeln('─' * 64);
  for (final p in matches) {
    sb.writeln('${p.name} [${p.category}]');
    sb.writeln('  ${p.colors.join('  ')}');
  }
  if (matches.isEmpty) {
    sb.writeln('No palettes match. Try a different category or search.');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${matches.length} curated palette${matches.length == 1 ? '' : 's'} listed.',
    preview: matches.isEmpty
        ? null
        : TptPreview(kind: 'swatches', colors: matches.first.colors),
    meta: {'count': matches.length},
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsPaletteCollection() => [
        _choice('category', 'Category', 'all|nature|keycaps|movies|art|design|mood|era', def: 'all'),
        _txt('search', 'Search palettes'),
      ];
