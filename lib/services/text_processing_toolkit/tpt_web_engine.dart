part of '../text_processing_toolkit_service.dart';

/// Web helpers: meta/OG generators, keycode info, UA parser, HTTP status
/// codes, JSON diff, MIME lookup, SafeLink decoding and device info.
TptResult? _runTptWebTool(String slug, Map<String, dynamic> v) {
  switch (slug) {
    case 'device-info':
      return _tptDeviceInfo();
    case 'open-graph-gen':
      return _tptOpenGraphGen(v);
    case 'meta-tag-genny':
      return _tptMetaTagGenny(v);
    case 'keycode-info':
      return _tptKeycodeInfo(v);
    case 'user-agent-parser':
      return _tptUserAgentParser(v);
    case 'http-status-codes':
      return _tptHttpStatusCodes(v);
    case 'json-diff-viewer':
      return _tptJsonDiffViewer(v);
    case 'mime-types':
      return _tptMimeTypes(v);
    case 'safelink-decoder':
      return _tptSafelinkDecoder(v);
  }
  return null;
}

// ── Device info ──────────────────────────────────────────────────────────

TptResult _tptDeviceInfo() {
  String osName = 'Unknown';
  var isWeb = false;
  try {
    isWeb = kIsWeb;
  } catch (_) {}
  if (!isWeb) {
    try {
      osName = Platform.operatingSystem;
    } catch (_) {}
  }
  final platform = defaultTargetPlatform.name;
  String osVersion = '';
  String host = '';
  var cores = 0;
  String locale = '';
  if (!isWeb) {
    try {
      osVersion = Platform.operatingSystemVersion;
      host = Platform.localHostname;
      cores = Platform.numberOfProcessors;
      locale = Platform.localeName;
    } catch (_) {}
  }
  final now = DateTime.now();
  final tz = now.timeZoneName;
  final offsetMin = now.timeZoneOffset.inMinutes;
  final rows = <List<String>>[
    ['Platform', isWeb ? 'Web' : osName],
    ['Target platform', platform],
    ['OS version', osVersion.isEmpty ? 'N/A' : osVersion],
    ['Hostname', host.isEmpty ? 'N/A' : host],
    ['CPU cores', cores > 0 ? cores.toString() : 'N/A'],
    ['Locale', locale.isEmpty ? 'N/A' : locale],
    ['Timezone', '$tz (UTC${offsetMin >= 0 ? '+' : '-'}${(offsetMin.abs() ~/ 60).toString().padLeft(2, '0')}:${(offsetMin.abs() % 60).toString().padLeft(2, '0')})'],
    ['Current time (UTC)', DateTime.now().toUtc().toIso8601String()],
    ['Dart version', Platform.version.split(' ').first],
    ['Logical processors', cores > 0 ? cores.toString() : 'N/A'],
  ];
  final sb = StringBuffer();
  for (final r in rows) {
    sb.writeln('${r[0].padRight(20)} ${r[1]}');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'Device and runtime information collected.',
    meta: {for (final r in rows) r[0]: r[1]},
  );
}

// ── Meta generators ──────────────────────────────────────────────────────

String _tptAttr(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('"', '&quot;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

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

class _TptKeyInfo {
  final String key;
  final String code;
  final int keyCode;
  final int location;
  const _TptKeyInfo(this.key, this.code, this.keyCode, [this.location = 0]);
}

_TptKeyInfo _tptResolveKey(String raw, bool shift, bool ctrl, bool alt) {
  const named = <String, _TptKeyInfo>{
    'enter': _TptKeyInfo('Enter', 'Enter', 13),
    'return': _TptKeyInfo('Enter', 'Enter', 13),
    'escape': _TptKeyInfo('Escape', 'Escape', 27),
    'esc': _TptKeyInfo('Escape', 'Escape', 27),
    'tab': _TptKeyInfo('Tab', 'Tab', 9),
    'backspace': _TptKeyInfo('Backspace', 'Backspace', 8),
    'delete': _TptKeyInfo('Delete', 'Delete', 46),
    'del': _TptKeyInfo('Delete', 'Delete', 46),
    'insert': _TptKeyInfo('Insert', 'Insert', 45),
    'home': _TptKeyInfo('Home', 'Home', 36),
    'end': _TptKeyInfo('End', 'End', 35),
    'pageup': _TptKeyInfo('PageUp', 'PageUp', 33),
    'pagedown': _TptKeyInfo('PageDown', 'PageDown', 34),
    'arrowup': _TptKeyInfo('ArrowUp', 'ArrowUp', 38),
    'up': _TptKeyInfo('ArrowUp', 'ArrowUp', 38),
    'arrowdown': _TptKeyInfo('ArrowDown', 'ArrowDown', 40),
    'down': _TptKeyInfo('ArrowDown', 'ArrowDown', 40),
    'arrowleft': _TptKeyInfo('ArrowLeft', 'ArrowLeft', 37),
    'left': _TptKeyInfo('ArrowLeft', 'ArrowLeft', 37),
    'arrowright': _TptKeyInfo('ArrowRight', 'ArrowRight', 39),
    'right': _TptKeyInfo('ArrowRight', 'ArrowRight', 39),
    'shift': _TptKeyInfo('Shift', 'ShiftLeft', 16, 1),
    'control': _TptKeyInfo('Control', 'ControlLeft', 17, 1),
    'ctrl': _TptKeyInfo('Control', 'ControlLeft', 17, 1),
    'alt': _TptKeyInfo('Alt', 'AltLeft', 18, 1),
    'option': _TptKeyInfo('Alt', 'AltLeft', 18, 1),
    'meta': _TptKeyInfo('Meta', 'MetaLeft', 91, 1),
    'os': _TptKeyInfo('OS', 'OSLeft', 91, 1),
    'cmd': _TptKeyInfo('Meta', 'MetaLeft', 91, 1),
    'command': _TptKeyInfo('Meta', 'MetaLeft', 91, 1),
    'capslock': _TptKeyInfo('CapsLock', 'CapsLock', 20),
    'space': _TptKeyInfo(' ', 'Space', 32),
    'spacebar': _TptKeyInfo(' ', 'Space', 32),
    'contextmenu': _TptKeyInfo('ContextMenu', 'ContextMenu', 93),
    'numlock': _TptKeyInfo('NumLock', 'NumLock', 144),
    'scrolllock': _TptKeyInfo('ScrollLock', 'ScrollLock', 145),
    'pause': _TptKeyInfo('Pause', 'Pause', 19),
    'printscreen': _TptKeyInfo('PrintScreen', 'PrintScreen', 44),
    'clear': _TptKeyInfo('Clear', 'NumpadClear', 12),
    'plus': _TptKeyInfo('+', 'NumpadAdd', 107, 3),
    'minus': _TptKeyInfo('-', 'NumpadSubtract', 109, 3),
  };
  final lower = raw.toLowerCase();
  if (named.containsKey(lower)) return named[lower]!;
  if (RegExp(r'^f([1-9]|1[0-2])$').hasMatch(lower)) {
    final n = int.parse(lower.substring(1));
    return _TptKeyInfo('F$n', 'F$n', 111 + n);
  }
  if (RegExp(r'^numpad([0-9])$').hasMatch(lower)) {
    final d = lower.substring(6);
    return _TptKeyInfo(d, 'Numpad$d', 96 + int.parse(d), 3);
  }
  if (raw == ' ') return named['space']!;
  if (raw.runes.length == 1) {
    final r = raw.runes.first;
    final ch = String.fromCharCode(r);
    final up = ch.toUpperCase();
    if (RegExp(r'^[A-Z]$').hasMatch(up)) {
      final effective = shift ? up : ch.toLowerCase();
      return _TptKeyInfo(effective, 'Key$up', up.codeUnitAt(0));
    }
    if (RegExp(r'^[0-9]$').hasMatch(ch)) {
      return _TptKeyInfo(ch, 'Digit$ch', ch.codeUnitAt(0));
    }
    const punct = <String, List<Object>>{
      ';': [186, 'Semicolon'], ':': [186, 'Semicolon'],
      '=': [187, 'Equal'], '+': [187, 'Equal'],
      ',': [188, 'Comma'], '<': [188, 'Comma'],
      '-': [189, 'Minus'], '_': [189, 'Minus'],
      '.': [190, 'Period'], '>': [190, 'Period'],
      '/': [191, 'Slash'], '?': [191, 'Slash'],
      '`': [192, 'Backquote'], '~': [192, 'Backquote'],
      '[': [219, 'BracketLeft'], '{': [219, 'BracketLeft'],
      '\\': [220, 'Backslash'], '|': [220, 'Backslash'],
      ']': [221, 'BracketRight'], '}': [221, 'BracketRight'],
      "'": [222, 'Quote'], '"': [222, 'Quote'],
    };
    final p = punct[ch];
    if (p != null) {
      return _TptKeyInfo(ch, p[1] as String, p[0] as int);
    }
  }
  throw ArgumentError('Unknown key: "$raw". Use a single character or key name like Enter, Escape, F1, ArrowUp.');
}

TptResult _tptKeycodeInfo(Map<String, dynamic> v) {
  final raw = _s(v, 'key', 'a');
  final ctrl = _b(v, 'ctrlKey');
  final shift = _b(v, 'shiftKey');
  final alt = _b(v, 'altKey');
  final meta = _b(v, 'metaKey');
  final info = _tptResolveKey(raw, shift, ctrl, alt);
  final cp = info.key.isNotEmpty ? info.key.runes.first : 0;
  final rows = <List<String>>[
    ['key', info.key],
    ['code', info.code],
    ['keyCode', info.keyCode.toString()],
    ['which', info.keyCode.toString()],
    ['charCode', info.key == info.key.toUpperCase() || shift ? '0' : cp.toString()],
    ['altKey', alt.toString()],
    ['ctrlKey', ctrl.toString()],
    ['shiftKey', shift.toString()],
    ['metaKey', meta.toString()],
    ['location', info.location.toString()],
  ];
  final sb = StringBuffer();
  sb.writeln('KEYCODE INFO');
  for (final r in rows) {
    sb.writeln('${r[0].padRight(10)} ${r[1]}');
  }
  final modifiers = <String>[
    if (ctrl) 'Ctrl',
    if (shift) 'Shift',
    if (alt) 'Alt',
    if (meta) 'Meta',
  ];
  sb.writeln('');
  sb.writeln(
    'Key: ${info.key.isEmpty ? '(none)' : info.key}   Code: ${info.code}   '
    'KeyCode: ${info.keyCode}${modifiers.isEmpty ? '' : '   Modifiers: ${modifiers.join('+')}'}',
  );
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${info.code} (keyCode ${info.keyCode})${modifiers.isEmpty ? '' : ' with ${modifiers.join('+')}'}.',
    meta: {for (final r in rows) r[0]: r[1]},
  );
}

// ── User-Agent parser ────────────────────────────────────────────────────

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

const List<List<String>> _tptHttpStatuses = [
  ['100', 'Continue', 'Server has received the request headers; client should proceed.'],
  ['101', 'Switching Protocols', 'Server is switching protocols as requested.'],
  ['102', 'Processing', 'Server has received and is processing the request.'],
  ['103', 'Early Hints', 'Return some response headers before the final HTTP message.'],
  ['200', 'OK', 'Standard successful HTTP response.'],
  ['201', 'Created', 'Request fulfilled and a new resource has been created.'],
  ['202', 'Accepted', 'Request accepted for processing but not yet completed.'],
  ['203', 'Non-Authoritative Information', 'Returned meta-information is from a cached copy.'],
  ['204', 'No Content', 'Server processed the request but returns no content.'],
  ['205', 'Reset Content', 'Tell the user agent to reset the document view.'],
  ['206', 'Partial Content', 'Server is delivering only part of the resource.'],
  ['207', 'Multi-Status', 'Provides status for multiple independent operations.'],
  ['208', 'Already Reported', 'Results of a previous enumeration were already reported.'],
  ['226', 'IM Used', 'Server fulfilled a GET request for the resource (instance manipulations).'],
  ['300', 'Multiple Choices', 'Multiple options for the resource that the client may follow.'],
  ['301', 'Moved Permanently', 'Resource has been permanently moved to a new URL.'],
  ['302', 'Found', 'Resource has been temporarily moved.'],
  ['303', 'See Other', 'Response can be found at another URI using GET.'],
  ['304', 'Not Modified', 'Resource has not been modified since the last request.'],
  ['305', 'Use Proxy', 'Requested resource must be accessed through a proxy.'],
  ['307', 'Temporary Redirect', 'Repeat the request to another URI with the same method.'],
  ['308', 'Permanent Redirect', 'Permanently redirect using the same HTTP method.'],
  ['400', 'Bad Request', 'Server cannot or will not process the request due to client error.'],
  ['401', 'Unauthorized', 'Authentication is required and has failed or not been provided.'],
  ['402', 'Payment Required', 'Reserved for future use; related to digital payment systems.'],
  ['403', 'Forbidden', 'Server understood the request but refuses to authorize it.'],
  ['404', 'Not Found', 'Server cannot find the requested resource.'],
  ['405', 'Method Not Allowed', 'Request method is known but not supported by the target resource.'],
  ['406', 'Not Acceptable', 'No acceptable content representation could be found.'],
  ['407', 'Proxy Authentication Required', 'Client must authenticate with the proxy first.'],
  ['408', 'Request Timeout', 'Server did not receive a complete request in time.'],
  ['409', 'Conflict', 'Request conflicts with the current state of the target resource.'],
  ['410', 'Gone', 'Requested resource is no longer available and will not return.'],
  ['411', 'Length Required', 'Content-Length header field is required.'],
  ['412', 'Precondition Failed', 'One or more conditions in the request headers failed.'],
  ['413', 'Payload Too Large', 'Request entity is larger than limits defined by the server.'],
  ['414', 'URI Too Long', 'Request URI is longer than the server is willing to interpret.'],
  ['415', 'Unsupported Media Type', 'Media format of the requested data is not supported.'],
  ['416', 'Range Not Satisfiable', 'Range specified in the Range header cannot be fulfilled.'],
  ['417', 'Expectation Failed', 'Expect header requirements cannot be met by the server.'],
  ['418', "I'm a Teapot", 'Refused brewing coffee because it is a teapot (RFC 2324).'],
  ['421', 'Misdirected Request', 'Request was directed at a server that cannot produce a response.'],
  ['422', 'Unprocessable Entity', 'Request was well-formed but contains semantic errors.'],
  ['423', 'Locked', 'Target resource is locked.'],
  ['424', 'Failed Dependency', 'Request failed because a previous request failed.'],
  ['425', 'Too Early', 'Server is unwilling to risk processing a request that might be replayed.'],
  ['426', 'Upgrade Required', 'Client should switch to a different protocol.'],
  ['428', 'Precondition Required', 'Origin server requires the request to be conditional.'],
  ['429', 'Too Many Requests', 'User has sent too many requests in a given amount of time.'],
  ['431', 'Request Header Fields Too Large', 'Header fields are too large for the server to process.'],
  ['451', 'Unavailable For Legal Reasons', 'Resource is unavailable due to legal demands.'],
  ['500', 'Internal Server Error', 'Server encountered an unexpected condition.'],
  ['501', 'Not Implemented', 'Request method is not supported by the server.'],
  ['502', 'Bad Gateway', 'Server acting as gateway received an invalid response.'],
  ['503', 'Service Unavailable', 'Server is not ready to handle the request (overload/maintenance).'],
  ['504', 'Gateway Timeout', 'Gateway did not receive a timely response from an upstream server.'],
  ['505', 'HTTP Version Not Supported', 'HTTP version used in the request is not supported.'],
  ['506', 'Variant Also Negotiates', 'Transparent content negotiation for the request is circular.'],
  ['507', 'Insufficient Storage', 'Server cannot store the representation needed to complete the request.'],
  ['508', 'Loop Detected', 'Server detected an infinite loop while processing the request.'],
  ['510', 'Not Extended', 'Further extensions to the request are required.'],
  ['511', 'Network Authentication Required', 'Client needs to authenticate to gain network access.'],
];

String _tptHttpCategory(String code) {
  switch (code[0]) {
    case '1':
      return 'Informational';
    case '2':
      return 'Success';
    case '3':
      return 'Redirection';
    case '4':
      return 'Client Error';
    case '5':
      return 'Server Error';
    default:
      return 'Other';
  }
}

TptResult _tptHttpStatusCodes(Map<String, dynamic> v) {
  final q = _s(v, 'search').trim().toLowerCase();
  final rows = _tptHttpStatuses
      .where((r) =>
          q.isEmpty ||
          r[0].contains(q) ||
          r[1].toLowerCase().contains(q) ||
          r[2].toLowerCase().contains(q) ||
          _tptHttpCategory(r[0]).toLowerCase().contains(q))
      .toList();
  final sb = StringBuffer();
  sb.writeln('HTTP STATUS CODES (${rows.length} of ${_tptHttpStatuses.length})');
  sb.writeln('─' * 64);
  for (final r in rows) {
    sb.writeln('${r[0]} ${r[1]}  [${_tptHttpCategory(r[0])}]');
    sb.writeln('     ${r[2]}');
  }
  if (rows.isEmpty) {
    sb.writeln('No status codes match "$q".');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${rows.length} HTTP status code${rows.length == 1 ? '' : 's'} listed.',
    meta: {'count': rows.length, 'total': _tptHttpStatuses.length},
  );
}

// ── JSON diff viewer ─────────────────────────────────────────────────────

void _tptJsonFlatten(dynamic value, String path, Map<String, String> out) {
  if (value == null) {
    out[path] = 'null';
    return;
  }
  if (value is Map) {
    for (final e in value.entries) {
      final k = e.key.toString();
      _tptJsonFlatten(e.value, path.isEmpty ? k : '$path.$k', out);
    }
    return;
  }
  if (value is List) {
    for (var i = 0; i < value.length; i++) {
      _tptJsonFlatten(value[i], '$path[$i]', out);
    }
    return;
  }
  out[path] = jsonEncode(value);
}

TptResult _tptJsonDiffViewer(Map<String, dynamic> v) {
  final leftRaw = _s(v, 'left');
  final rightRaw = _s(v, 'right');
  dynamic left, right;
  try {
    left = jsonDecode(leftRaw);
  } catch (e) {
    throw ArgumentError('Invalid left JSON: $e');
  }
  try {
    right = jsonDecode(rightRaw);
  } catch (e) {
    throw ArgumentError('Invalid right JSON: $e');
  }
  final a = <String, String>{};
  final b = <String, String>{};
  _tptJsonFlatten(left, '', a);
  _tptJsonFlatten(right, '', b);
  final keys = <String>{...a.keys, ...b.keys}.toList()..sort();
  final added = <String>[];
  final removed = <String>[];
  final changed = <String>[];
  final unchanged = <String>[];
  for (final key in keys) {
    if (!a.containsKey(key)) {
      added.add('+ $key: ${b[key]}');
    } else if (!b.containsKey(key)) {
      removed.add('- $key: ${a[key]}');
    } else if (a[key] != b[key]) {
      changed.add('~ $key: ${a[key]} → ${b[key]}');
    } else {
      unchanged.add(key);
    }
  }
  final sb = StringBuffer();
  final totalChanges = added.length + removed.length + changed.length;
  sb.writeln('JSON DIFF — $totalChanges change${totalChanges == 1 ? '' : 's'} '
      '(${unchanged.length} unchanged, ${keys.length} total fields)');
  sb.writeln('─' * 60);
  for (final l in added) {
    sb.writeln(l);
  }
  for (final l in removed) {
    sb.writeln(l);
  }
  for (final l in changed) {
    sb.writeln(l);
  }
  if (totalChanges == 0) {
    sb.writeln('No differences found — the JSON documents are structurally equal.');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: totalChanges == 0
        ? 'JSON documents are identical (${keys.length} fields compared).'
        : '$totalChanges difference${totalChanges == 1 ? '' : 's'}: ${added.length} added, ${removed.length} removed, ${changed.length} changed.',
    meta: {
      'added': added.length,
      'removed': removed.length,
      'changed': changed.length,
      'unchanged': unchanged.length,
    },
  );
}

// ── MIME types lookup ────────────────────────────────────────────────────

class _TptMimeEntry {
  final String ext;
  final String mime;
  final String description;
  const _TptMimeEntry(this.ext, this.mime, this.description);
}

const List<_TptMimeEntry> _tptMimeTable = [
  _TptMimeEntry('txt', 'text/plain', 'Plain text'),
  _TptMimeEntry('html', 'text/html', 'HTML document'),
  _TptMimeEntry('htm', 'text/html', 'HTML document'),
  _TptMimeEntry('css', 'text/css', 'Cascading Style Sheets'),
  _TptMimeEntry('csv', 'text/csv', 'Comma-separated values'),
  _TptMimeEntry('md', 'text/markdown', 'Markdown document'),
  _TptMimeEntry('js', 'text/javascript', 'JavaScript'),
  _TptMimeEntry('mjs', 'text/javascript', 'JavaScript module'),
  _TptMimeEntry('json', 'application/json', 'JSON data'),
  _TptMimeEntry('xml', 'application/xml', 'XML document'),
  _TptMimeEntry('xhtml', 'application/xhtml+xml', 'XHTML document'),
  _TptMimeEntry('pdf', 'application/pdf', 'PDF document'),
  _TptMimeEntry('zip', 'application/zip', 'ZIP archive'),
  _TptMimeEntry('gz', 'application/gzip', 'Gzip archive'),
  _TptMimeEntry('tar', 'application/x-tar', 'TAR archive'),
  _TptMimeEntry('rar', 'application/vnd.rar', 'RAR archive'),
  _TptMimeEntry('7z', 'application/x-7z-compressed', '7-Zip archive'),
  _TptMimeEntry('doc', 'application/msword', 'Microsoft Word document'),
  _TptMimeEntry('docx', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', 'Microsoft Word OOXML document'),
  _TptMimeEntry('xls', 'application/vnd.ms-excel', 'Microsoft Excel spreadsheet'),
  _TptMimeEntry('xlsx', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'Microsoft Excel OOXML spreadsheet'),
  _TptMimeEntry('ppt', 'application/vnd.ms-powerpoint', 'Microsoft PowerPoint presentation'),
  _TptMimeEntry('pptx', 'application/vnd.openxmlformats-officedocument.presentationml.presentation', 'Microsoft PowerPoint OOXML presentation'),
  _TptMimeEntry('odt', 'application/vnd.oasis.opendocument.text', 'OpenDocument text'),
  _TptMimeEntry('ods', 'application/vnd.oasis.opendocument.spreadsheet', 'OpenDocument spreadsheet'),
  _TptMimeEntry('epub', 'application/epub+zip', 'EPUB eBook'),
  _TptMimeEntry('rtf', 'application/rtf', 'Rich Text Format'),
  _TptMimeEntry('wasm', 'application/wasm', 'WebAssembly binary'),
  _TptMimeEntry('bin', 'application/octet-stream', 'Arbitrary binary data'),
  _TptMimeEntry('exe', 'application/vnd.microsoft.portable-executable', 'Windows executable'),
  _TptMimeEntry('apk', 'application/vnd.android.package-archive', 'Android package'),
  _TptMimeEntry('deb', 'application/vnd.debian.binary-package', 'Debian package'),
  _TptMimeEntry('dmg', 'application/x-apple-diskimage', 'Apple disk image'),
  _TptMimeEntry('png', 'image/png', 'PNG image'),
  _TptMimeEntry('jpg', 'image/jpeg', 'JPEG image'),
  _TptMimeEntry('jpeg', 'image/jpeg', 'JPEG image'),
  _TptMimeEntry('gif', 'image/gif', 'GIF image'),
  _TptMimeEntry('webp', 'image/webp', 'WebP image'),
  _TptMimeEntry('avif', 'image/avif', 'AVIF image'),
  _TptMimeEntry('svg', 'image/svg+xml', 'SVG vector image'),
  _TptMimeEntry('ico', 'image/x-icon', 'Icon'),
  _TptMimeEntry('bmp', 'image/bmp', 'Bitmap image'),
  _TptMimeEntry('tif', 'image/tiff', 'TIFF image'),
  _TptMimeEntry('tiff', 'image/tiff', 'TIFF image'),
  _TptMimeEntry('heic', 'image/heic', 'HEIC image'),
  _TptMimeEntry('mp3', 'audio/mpeg', 'MP3 audio'),
  _TptMimeEntry('wav', 'audio/wav', 'WAV audio'),
  _TptMimeEntry('ogg', 'audio/ogg', 'OGG audio'),
  _TptMimeEntry('oga', 'audio/ogg', 'OGG audio'),
  _TptMimeEntry('aac', 'audio/aac', 'AAC audio'),
  _TptMimeEntry('flac', 'audio/flac', 'FLAC audio'),
  _TptMimeEntry('m4a', 'audio/mp4', 'MPEG-4 audio'),
  _TptMimeEntry('opus', 'audio/opus', 'Opus audio'),
  _TptMimeEntry('midi', 'audio/midi', 'MIDI'),
  _TptMimeEntry('mp4', 'video/mp4', 'MP4 video'),
  _TptMimeEntry('m4v', 'video/mp4', 'MP4 video'),
  _TptMimeEntry('webm', 'video/webm', 'WebM video'),
  _TptMimeEntry('ogv', 'video/ogg', 'OGG video'),
  _TptMimeEntry('mov', 'video/quicktime', 'QuickTime video'),
  _TptMimeEntry('avi', 'video/x-msvideo', 'AVI video'),
  _TptMimeEntry('mpeg', 'video/mpeg', 'MPEG video'),
  _TptMimeEntry('mkv', 'video/x-matroska', 'Matroska video'),
  _TptMimeEntry('woff', 'font/woff', 'Web Open Font Format'),
  _TptMimeEntry('woff2', 'font/woff2', 'Web Open Font Format 2'),
  _TptMimeEntry('ttf', 'font/ttf', 'TrueType font'),
  _TptMimeEntry('otf', 'font/otf', 'OpenType font'),
  _TptMimeEntry('eot', 'application/vnd.ms-fontobject', 'Embedded OpenType font'),
  _TptMimeEntry('ics', 'text/calendar', 'iCalendar'),
  _TptMimeEntry('vcf', 'text/vcard', 'vCard'),
  _TptMimeEntry('eml', 'message/rfc822', 'Email message'),
  _TptMimeEntry('sql', 'application/sql', 'SQL statements'),
  _TptMimeEntry('yaml', 'application/yaml', 'YAML data'),
  _TptMimeEntry('yml', 'application/yaml', 'YAML data'),
  _TptMimeEntry('map', 'application/json', 'Source map'),
];

TptResult _tptMimeTypes(Map<String, dynamic> v) {
  final raw = _s(v, 'query').trim();
  final q = raw.toLowerCase();
  final sb = StringBuffer();
  List<_TptMimeEntry> matches;
  if (q.isEmpty) {
    matches = _tptMimeTable;
    sb.writeln('MIME TYPES (${matches.length} entries)');
    sb.writeln('─' * 64);
  } else if (q.contains('/')) {
    final exact = _tptMimeTable.where((e) => e.mime == q).toList();
    matches = exact.isNotEmpty
        ? exact
        : _tptMimeTable.where((e) => e.mime.contains(q)).toList();
    sb.writeln('MIME LOOKUP: $raw');
    sb.writeln('─' * 64);
    if (matches.isEmpty) {
      sb.writeln('No MIME type matches "$raw". Try a type like image/png or text/*.');
    } else {
      for (final e in matches) {
        sb.writeln('${e.mime}  →  .${e.ext}  (${e.description})');
      }
    }
  } else {
    final ext = q.startsWith('.') ? q.substring(1) : q;
    final exact = _tptMimeTable.where((e) => e.ext == ext).toList();
    if (exact.isNotEmpty) {
      matches = exact;
    } else {
      matches = _tptMimeTable
          .where((e) =>
              e.ext.contains(ext) ||
              e.mime.contains(ext) ||
              e.description.toLowerCase().contains(ext))
          .toList();
    }
    sb.writeln('MIME LOOKUP: $raw');
    sb.writeln('─' * 64);
    if (matches.isEmpty) {
      sb.writeln('No file type matches "$raw". Try an extension like json, png, pdf.');
    } else {
      for (final e in matches.take(80)) {
        sb.writeln('${e.ext.padRight(6)} →  ${e.mime}  (${e.description})');
      }
      if (matches.length > 80) {
        sb.writeln('…and ${matches.length - 80} more.');
      }
    }
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${matches.length} MIME type${matches.length == 1 ? '' : 's'} matched${q.isEmpty ? '' : ' "$raw"'}.',
    meta: {
      'query': raw,
      'count': matches.length,
      if (matches.length == 1) 'mime': matches.first.mime,
      if (matches.length == 1) 'extension': matches.first.ext,
    },
  );
}

// ── Outlook SafeLink decoder ─────────────────────────────────────────────

TptResult _tptSafelinkDecoder(Map<String, dynamic> v) {
  final raw = _s(v, 'input').trim();
  if (raw.isEmpty) throw ArgumentError('Enter an Outlook SafeLink URL.');
  Uri uri;
  try {
    uri = Uri.parse(raw);
  } catch (_) {
    throw ArgumentError('Invalid URL.');
  }
  final host = uri.host.toLowerCase();
  if (!host.endsWith('.safelinks.protection.outlook.com') &&
      host != 'safelinks.protection.outlook.com') {
    throw ArgumentError('Invalid SafeLink URL: host must be *.safelinks.protection.outlook.com.');
  }
  final params = uri.queryParameters;
  var decoded = params['url'];
  if (decoded == null || decoded.isEmpty) {
    throw ArgumentError('No "url" parameter found in the SafeLink URL.');
  }
  var guard = 0;
  while (guard < 3 && RegExp(r'^https?%3A', caseSensitive: false).hasMatch(decoded!)) {
    decoded = Uri.decodeComponent(decoded);
    guard++;
  }
  final data = params['data'];
  final reserved = params['reserved'];
  final sb = StringBuffer();
  sb.writeln('DECODED URL');
  sb.writeln(decoded);
  sb.writeln('');
  if (data != null && data.isNotEmpty) {
    final dataParts = data.split('|');
    sb.writeln('Metadata (data param):');
    sb.writeln('  Sender / recipient info: ${dataParts.length > 2 ? dataParts[2] : data}');
  }
  if (reserved != null) sb.writeln('Reserved: $reserved');
  final decodedUrl = decoded ?? '';
  if (!RegExp(r'^https?://', caseSensitive: false).hasMatch(decodedUrl)) {
    sb.writeln('');
    sb.writeln('Warning: decoded value does not look like an http(s) URL.');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'SafeLink decoded to ${Uri.tryParse(decodedUrl)?.host ?? decodedUrl}.',
    meta: {
      'decoded': decoded,
      if (data != null) 'data': data,
      if (reserved != null) 'reserved': reserved,
    },
  );
}
