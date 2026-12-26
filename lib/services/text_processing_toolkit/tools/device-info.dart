part of '../../text_processing_toolkit_service.dart';

/// Device Info — tool implementation (device-info).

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

/// Declarative fields for this tool.
List<TptField> _tptFieldsDeviceInfo() => [];
