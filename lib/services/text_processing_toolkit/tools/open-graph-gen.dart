part of '../../text_processing_toolkit_service.dart';

/// OG Meta Generator — tool implementation (open-graph-gen).

TptResult _tptOpenGraphGen(Map<String, dynamic> v) {
  final title = _s(v, 'title');
  final desc = _s(v, 'desc');
  final url = _s(v, 'url');
  final siteName = _s(v, 'siteName');
  final locale = _s(v, 'locale');
  final image = _s(v, 'image');
  final imageAlt = _s(v, 'imageAlt');
  final imageWidth = _s(v, 'imageWidth');
  final imageHeight = _s(v, 'imageHeight');
  final type = _s(v, 'type', 'website');
  final twitterCard = _s(v, 'twitterCard', 'summary_large_image');
  final twitterSite = _s(v, 'twitterSite');
  final tags = <String>[];
  void add(String property, String content) {
    if (content.trim().isEmpty) return;
    tags.add('<meta property="$property" content="${_tptAttr(content)}" />');
  }

  add('og:title', title);
  add('og:description', desc);
  add('og:url', url);
  add('og:image', image);
  add('og:image:alt', imageAlt);
  add('og:image:width', imageWidth);
  add('og:image:height', imageHeight);
  add('og:type', type);
  add('og:site_name', siteName);
  add('og:locale', locale);
  add('twitter:site', twitterSite);
  add('twitter:card', twitterCard);
  add('twitter:title', title);
  add('twitter:description', desc);
  add('twitter:image', image);
  if (tags.isEmpty) {
    return const TptResult(
      output: '',
      detail: 'Fill in at least a title or description to generate tags.',
    );
  }
  return TptResult(
    output: tags.join('\n'),
    detail: '${tags.length} Open Graph / Twitter meta tag${tags.length == 1 ? '' : 's'} generated.',
    meta: {'tagCount': tags.length},
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsOpenGraphGen() => [
        _txt('title', 'Title', def: 'My Page Title'),
        _mult('desc', 'Description', def: 'A brief description of the page', rows: 2),
        _txt('url', 'URL', def: 'https://example.com'),
        _txt('siteName', 'Site name', def: 'Example Site'),
        _txt('locale', 'Locale', def: 'en_US'),
        _txt('image', 'Image URL', def: 'https://example.com/image.png'),
        _txt('imageAlt', 'Image alt'),
        _txt('imageWidth', 'Image width'),
        _txt('imageHeight', 'Image height'),
        _choice('type', 'Open Graph type', 'website|article|product|profile', def: 'website'),
        _choice('twitterCard', 'Twitter card',
            'summary_large_image|summary|app|player', def: 'summary_large_image'),
        _txt('twitterSite', 'Twitter @site'),
      ];
