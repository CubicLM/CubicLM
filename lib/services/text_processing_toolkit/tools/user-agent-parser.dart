part of '../../text_processing_toolkit_service.dart';

/// User-Agent Parser — tool implementation (user-agent-parser).

TptResult _tptUserAgentParser(Map<String, dynamic> v) {
  final ua = _s(v, 'input').trim();
  if (ua.isEmpty) throw ArgumentError('Enter a User-Agent string.');
  final lower = ua.toLowerCase();
  var browser = 'Unknown';
  var browserVersion = '';
  var os = 'Unknown';
  var osVersion = '';
  var engine = 'Unknown';
  var device = 'Desktop';

  String? firstGroup(RegExp re) => re.firstMatch(ua)?.group(1);
  if (lower.contains('applewebkit')) {
    engine = firstGroup(RegExp(r'AppleWebKit/([\d.]+)', caseSensitive: false)) ?? 'WebKit';
    if (lower.contains('gecko/') && lower.contains('firefox')) engine = 'Gecko';
  }
  if (lower.contains('trident')) engine = 'Trident';
  if (ua.contains('Gecko/') && !ua.contains('like Gecko')) engine = 'Gecko';

  if (RegExp(r'Edg/|EdgA/|EdgiOS/', caseSensitive: false).hasMatch(ua)) {
    browser = 'Edge';
    browserVersion = firstGroup(RegExp(r'Edg(?:A|iOS)?/([\d.]+)')) ?? '';
  } else if (RegExp(r'OPR/|Opera', caseSensitive: false).hasMatch(ua)) {
    browser = 'Opera';
    browserVersion = firstGroup(RegExp(r'(?:OPR|Opera)[/ ]([\d.]+)', caseSensitive: false)) ?? '';
  } else if (RegExp('Firefox', caseSensitive: false).hasMatch(ua)) {
    browser = 'Firefox';
    browserVersion = firstGroup(RegExp(r'Firefox/([\d.]+)', caseSensitive: false)) ?? '';
  } else if (RegExp('Chrome', caseSensitive: false).hasMatch(ua)) {
    browser = 'Chrome';
    browserVersion = firstGroup(RegExp(r'Chrome/([\d.]+)', caseSensitive: false)) ?? '';
  } else if (RegExp('Safari', caseSensitive: false).hasMatch(ua)) {
    browser = 'Safari';
    browserVersion = firstGroup(RegExp(r'Version/([\d.]+)', caseSensitive: false)) ?? '';
  } else if (RegExp(r'MSIE|Trident', caseSensitive: false).hasMatch(ua)) {
    browser = 'Internet Explorer';
    browserVersion = firstGroup(RegExp(r'MSIE ([\d.]+)')) ??
        firstGroup(RegExp(r'rv:([\d.]+)')) ?? '';
  } else if (RegExp(r'bot|crawler|spider|slurp', caseSensitive: false).hasMatch(lower)) {
    browser = 'Bot / Crawler';
    final m = RegExp(r'([A-Za-z0-9_-]+bot|Googlebot|bingbot|Slurp|DuckDuckBot)[/ ]?([\d.]*)', caseSensitive: false)
        .firstMatch(ua);
    if (m != null) {
      browser = m.group(1)!;
      browserVersion = m.group(2) ?? '';
    }
  }

  final win = RegExp(r'Windows NT ([\d.]+)', caseSensitive: false).firstMatch(ua);
  if (win != null) {
    os = 'Windows';
    const winMap = {
      '10.0': '10 / 11', '6.3': '8.1', '6.2': '8', '6.1': '7',
      '6.0': 'Vista', '5.2': 'XP x64', '5.1': 'XP',
    };
    osVersion = winMap[win[1]] ?? win[1]!;
  } else if (RegExp(r'mac os x ([\d_.]+)', caseSensitive: false).hasMatch(ua)) {
    os = 'macOS';
    osVersion = firstGroup(RegExp(r'mac OS X ([\d_.]+)', caseSensitive: false))!.replaceAll('_', '.');
  } else if (RegExp(r'android ([\d.]+)', caseSensitive: false).hasMatch(ua)) {
    os = 'Android';
    osVersion = firstGroup(RegExp(r'Android ([\d.]+)', caseSensitive: false)) ?? '';
  } else if (RegExp(r'iPhone|iPad|iPod', caseSensitive: false).hasMatch(ua)) {
    os = 'iOS';
    osVersion = firstGroup(RegExp(r'OS ([\d_]+)', caseSensitive: false))?.replaceAll('_', '.') ?? '';
  } else if (RegExp(r'CrOS', caseSensitive: false).hasMatch(ua)) {
    os = 'ChromeOS';
  } else if (lower.contains('linux')) {
    os = 'Linux';
  }

  if (RegExp(r'mobile|iphone|ipod|android.*mobile|blackberry|opera mini|iemobile', caseSensitive: false)
      .hasMatch(lower)) {
    device = 'Mobile';
  } else if (RegExp(r'tablet|ipad|android(?!.*mobile)|kindle|silk', caseSensitive: false)
      .hasMatch(lower)) {
    device = 'Tablet';
  }
  if (RegExp(r'bot|crawler|spider', caseSensitive: false).hasMatch(lower)) {
    device = 'Bot';
  }

  final rows = <List<String>>[
    ['Browser', browser],
    ['Browser Version', browserVersion.isEmpty ? 'N/A' : browserVersion],
    ['OS', os],
    ['OS Version', osVersion.isEmpty ? 'N/A' : osVersion],
    ['Engine', engine],
    ['Device', device],
  ];
  final sb = StringBuffer();
  for (final r in rows) {
    sb.writeln('${r[0].padRight(16)} ${r[1]}');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '$browser${browserVersion.isEmpty ? '' : ' $browserVersion'} on $os${osVersion.isEmpty ? '' : ' $osVersion'} ($device).',
    meta: {for (final r in rows) r[0]: r[1]},
  );
}

// ── HTTP status codes ────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsUserAgentParser() => [
        _mult('input', 'User-Agent string',
            def:
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
            rows: 3),
      ];
