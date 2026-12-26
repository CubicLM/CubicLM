part of '../../text_processing_toolkit_service.dart';

/// Meta Tag Generator — tool implementation (meta-tag-genny).

String _tptAttr(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('"', '&quot;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

TptResult _tptMetaTagGenny(Map<String, dynamic> v) {
  final title = _s(v, 'title');
  final description = _s(v, 'description');
  final url = _s(v, 'url');
  final image = _s(v, 'image');
  final siteName = _s(v, 'siteName');
  final twitterHandle = _s(v, 'twitterHandle');
  final ogType = _s(v, 'ogType', 'website');
  final twitterCard = _s(v, 'twitterCard', 'summary_large_image');
  final metaKeywords = _s(v, 'metaKeywords');
  final canonicalUrl = _s(v, 'canonicalUrl');
  final robots = _s(v, 'robots');
  final themeColor = _s(v, 'themeColor');
  final t = <String>[];
  String e(String s) => _tptAttr(s);
  if (title.trim().isNotEmpty) {
    t.add('<title>${e(title)}</title>');
    t.add('<meta name="title" content="${e(title)}" />');
  }
  if (description.trim().isNotEmpty) {
    t.add('<meta name="description" content="${e(description)}" />');
  }
  if (metaKeywords.trim().isNotEmpty) {
    t.add('<meta name="keywords" content="${e(metaKeywords)}" />');
  }
  if (robots.trim().isNotEmpty) {
    t.add('<meta name="robots" content="${e(robots)}" />');
  }
  if (themeColor.trim().isNotEmpty) {
    t.add('<meta name="theme-color" content="${e(themeColor)}" />');
  }
  if (canonicalUrl.trim().isNotEmpty) {
    t.add('<link rel="canonical" href="${e(canonicalUrl)}" />');
  }
  t.add('');
  t.add('<!-- Open Graph / Facebook -->');
  t.add('<meta property="og:type" content="${e(ogType)}" />');
  if (url.trim().isNotEmpty) {
    t.add('<meta property="og:url" content="${e(url)}" />');
  }
  if (title.trim().isNotEmpty) {
    t.add('<meta property="og:title" content="${e(title)}" />');
  }
  if (description.trim().isNotEmpty) {
    t.add('<meta property="og:description" content="${e(description)}" />');
  }
  if (image.trim().isNotEmpty) {
    t.add('<meta property="og:image" content="${e(image)}" />');
  }
  if (siteName.trim().isNotEmpty) {
    t.add('<meta property="og:site_name" content="${e(siteName)}" />');
  }
  t.add('');
  t.add('<!-- Twitter -->');
  t.add('<meta name="twitter:card" content="${e(twitterCard)}" />');
  if (url.trim().isNotEmpty) {
    t.add('<meta name="twitter:url" content="${e(url)}" />');
  }
  if (title.trim().isNotEmpty) {
    t.add('<meta name="twitter:title" content="${e(title)}" />');
  }
  if (description.trim().isNotEmpty) {
    t.add('<meta name="twitter:description" content="${e(description)}" />');
  }
  if (image.trim().isNotEmpty) {
    t.add('<meta name="twitter:image" content="${e(image)}" />');
  }
  if (twitterHandle.trim().isNotEmpty) {
    t.add('<meta name="twitter:creator" content="${e(twitterHandle)}" />');
  }
  if (siteName.trim().isNotEmpty) {
    t.add('<meta name="twitter:site" content="${e(siteName)}" />');
  }
  return TptResult(
    output: t.join('\n'),
    detail: 'Generated ${t.where((l) => l.startsWith('<')).length} meta/link tag(s).',
  );
}

// ── Keycode info ─────────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsMetaTagGenny() => [
        _txt('title', 'Title', def: 'My Page Title'),
        _mult('description', 'Description',
            def: 'A brief description of the page for search engines', rows: 2),
        _txt('url', 'URL', def: 'https://example.com'),
        _txt('image', 'Image URL', def: 'https://example.com/image.png'),
        _txt('siteName', 'Site name', def: 'Example Site'),
        _txt('twitterHandle', 'Twitter handle', def: '@example'),
        _choice('ogType', 'Open Graph type', 'website|article|product|profile', def: 'website'),
        _choice('twitterCard', 'Twitter card',
            'summary_large_image|summary|app|player', def: 'summary_large_image'),
        _txt('metaKeywords', 'Keywords', def: 'tools, utilities, online'),
        _txt('canonicalUrl', 'Canonical URL', def: 'https://example.com'),
        _txt('robots', 'Robots', def: 'index,follow'),
        _col('themeColor', 'Theme color', def: '#3b82f6'),
      ];
