import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';

import '../controllers/device_info_controller.dart';
import '../services/device_info_service.dart';
import '../utils/app_snackbar.dart';

/// Structured snapshot used by the text/JSON report builders.
class DeviceReportData {
  final DateTime generatedAt;
  final String platform;
  final String deviceLabel;
  final String processor;
  final String soc;
  final String gpu;
  final String osVersion;
  final String tier;
  final String batteryHealth;
  final double ramTotalGb;
  final double ramAvailGb;
  final int storageTotalGb;
  final int storageFreeGb;
  final int batteryLevel;
  final bool charging;
  final double batteryTempC;
  final int appCount;
  final int sensorCount;
  final int cameraCount;
  final String androidId;
  final String wifiSsid;
  final bool redacted;

  const DeviceReportData({
    required this.generatedAt,
    required this.platform,
    required this.deviceLabel,
    required this.processor,
    required this.soc,
    required this.gpu,
    required this.osVersion,
    required this.tier,
    required this.batteryHealth,
    required this.ramTotalGb,
    required this.ramAvailGb,
    required this.storageTotalGb,
    required this.storageFreeGb,
    required this.batteryLevel,
    required this.charging,
    required this.batteryTempC,
    required this.appCount,
    required this.sensorCount,
    required this.cameraCount,
    required this.androidId,
    required this.wifiSsid,
    required this.redacted,
  });
}

String _dash(String s) => s.trim().isEmpty ? '—' : s.trim();
String _id(String v, bool redact) =>
    redact ? (v.trim().isEmpty ? '—' : '[redacted]') : _dash(v);

/// Plain-text device report. Unknowns render as —, never as 0.
String buildDeviceReport({
  required String deviceLabel,
  required String processor,
  required String androidRelease,
  required double ramTotalGb,
  required double ramAvailGb,
  required int storageTotalGb,
  required int storageFreeGb,
  required int batteryLevel,
  required int appCount,
  required int sensorCount,
  required int cameraCount,
  String platform = 'Android',
  String soc = '',
  String gpu = '',
  String tier = '',
  String batteryHealth = '',
  bool charging = false,
  double batteryTempC = 0,
  String androidId = '',
  String wifiSsid = '',
  bool redactIdentifiers = false,
  DateTime? generatedAt,
}) {
  final when = generatedAt ?? DateTime.now();
  final b = StringBuffer()
    ..writeln('CubicDevice Info report')
    ..writeln('Generated: ${when.toLocal().toString().split('.').first}')
    ..writeln('Platform: $platform')
    ..writeln('Device: ${_dash(deviceLabel)}')
    ..writeln('Processor: ${_dash(processor)}')
    ..writeln('OS: ${_dash(androidRelease)}');
  if (soc.trim().isNotEmpty) b.writeln('SoC: ${_dash(soc)}');
  if (gpu.trim().isNotEmpty) b.writeln('GPU: ${_dash(gpu)}');
  if (tier.trim().isNotEmpty) b.writeln('Device tier: ${tier.toUpperCase()}');
  if (batteryHealth.trim().isNotEmpty) {
    b.writeln('Battery health: ${_dash(batteryHealth)}');
  }
  if (batteryTempC > 0) {
    b.writeln('Battery temperature: ${batteryTempC.toStringAsFixed(1)} °C');
  }
  b
    ..writeln(ramTotalGb > 0
        ? 'RAM: ${ramTotalGb.toStringAsFixed(1)} GB total, ${ramAvailGb.toStringAsFixed(1)} GB free'
        : 'RAM: —')
    ..writeln(storageTotalGb > 0
        ? 'Storage: $storageFreeGb GB free of $storageTotalGb GB'
        : 'Storage: —')
    ..writeln(batteryLevel >= 0
        ? 'Battery: $batteryLevel%${charging ? ' (charging)' : ''}'
        : 'Battery: —')
    ..writeln(
        'Apps: ${appCount > 0 ? appCount : '—'} · Sensors: ${sensorCount > 0 ? sensorCount : '—'} · Cameras: ${cameraCount > 0 ? cameraCount : '—'}');
  if (androidId.trim().isNotEmpty) {
    b.writeln('Android ID: ${_id(androidId, redactIdentifiers)}');
  }
  if (wifiSsid.trim().isNotEmpty) {
    b.writeln('Wi-Fi SSID: ${_id(wifiSsid, redactIdentifiers)}');
  }
  if (redactIdentifiers) {
    b.writeln('\n(Identifiers were redacted before sharing.)');
  }
  return b.toString();
}

/// JSON form for automation / bug reports.
String buildDeviceJsonReport(DeviceReportData d) {
  final map = <String, dynamic>{
    'generatedAt': d.generatedAt.toIso8601String(),
    'platform': d.platform,
    'device': _dash(d.deviceLabel),
    'processor': _dash(d.processor),
    'soc': _dash(d.soc),
    'gpu': _dash(d.gpu),
    'osVersion': _dash(d.osVersion),
    'tier': _dash(d.tier),
    'batteryHealth': _dash(d.batteryHealth),
    'ramTotalGb': d.ramTotalGb > 0 ? d.ramTotalGb : null,
    'ramAvailableGb': d.ramTotalGb > 0 ? d.ramAvailGb : null,
    'storageTotalGb': d.storageTotalGb > 0 ? d.storageTotalGb : null,
    'storageFreeGb': d.storageTotalGb > 0 ? d.storageFreeGb : null,
    'batteryLevel': d.batteryLevel >= 0 ? d.batteryLevel : null,
    'charging': d.charging,
    'batteryTempC': d.batteryTempC > 0 ? d.batteryTempC : null,
    'appCount': d.appCount > 0 ? d.appCount : null,
    'sensorCount': d.sensorCount > 0 ? d.sensorCount : null,
    'cameraCount': d.cameraCount > 0 ? d.cameraCount : null,
    'androidId': d.redacted ? null : _dash(d.androidId),
    'wifiSsid': d.redacted ? null : _dash(d.wifiSsid),
    'identifiersRedacted': d.redacted,
  };
  return const JsonEncoder.withIndent('  ').convert(map);
}

Future<DeviceReportData> _collectDeviceReport({
  required bool redactIdentifiers,
}) async {
  var deviceLabel = '';
  var processor = '';
  var soc = '';
  var gpu = '';
  var release = '';
  var tier = '';
  var batteryHealth = '';
  var ramTotal = 0.0, ramAvail = 0.0;
  var androidId = '';
  var wifiSsid = '';
  try {
    final dev = Get.find<DeviceInfoService>();
    deviceLabel = dev.deviceLabel.value;
    processor = dev.processorName.value.isNotEmpty
        ? dev.processorName.value
        : dev.socHardware.value;
    soc = dev.socHardware.value;
    gpu = dev.gpuName.value;
    release = dev.osVersion.value;
    tier = dev.deviceTier.value;
    ramTotal = dev.totalRamGB.value;
    ramAvail = dev.availableRamGB.value;
  } catch (_) {}

  var batt = -1, stTotal = 0, stFree = 0;
  var apps = 0, sensors = 0, cams = 0;
  var charging = false;
  var battTemp = 0.0;
  try {
    final c = Get.find<DeviceInfoController>();
    // Camera/apps are lazy-loaded now; make sure the report counts
    // are real instead of 0 when those tabs were never visited.
    await c.ensureHeavySections();
    batt = c.batteryLevel.value;
    charging = c.batteryCharging.value;
    final st = c.storage.value;
    stTotal = ((st?.totalBytes ?? 0) / 1e9).round();
    stFree = ((st?.freeBytes ?? 0) / 1e9).round();
    apps = c.apps.value?.length ?? 0;
    sensors = c.extras.value?.sensorCount ?? 0;
    cams = c.cameras.value?.length ?? 0;
    batteryHealth = c.extras.value?.battHealth ?? '';
    battTemp = c.extras.value?.battTempC ?? 0;
    androidId = c.extras.value?.androidId ?? '';
    wifiSsid = '${c.wifi.value?['ssid'] ?? ''}';
  } catch (_) {}

  return DeviceReportData(
    generatedAt: DateTime.now(),
    platform: Platform.operatingSystem,
    deviceLabel: deviceLabel,
    processor: processor,
    soc: soc,
    gpu: gpu,
    osVersion: release,
    tier: tier,
    batteryHealth: batteryHealth,
    ramTotalGb: ramTotal,
    ramAvailGb: ramAvail,
    storageTotalGb: stTotal,
    storageFreeGb: stFree,
    batteryLevel: batt,
    charging: charging,
    batteryTempC: battTemp,
    appCount: apps,
    sensorCount: sensors,
    cameraCount: cams,
    androidId: androidId,
    wifiSsid: wifiSsid,
    redacted: redactIdentifiers,
  );
}

/// Copies a sanitized text report to the clipboard.
Future<void> copyDeviceReport({bool redactIdentifiers = true}) async {
  try {
    final d = await _collectDeviceReport(redactIdentifiers: redactIdentifiers);
    final text = buildDeviceReport(
      deviceLabel: d.deviceLabel,
      processor: d.processor,
      androidRelease: d.osVersion,
      ramTotalGb: d.ramTotalGb,
      ramAvailGb: d.ramAvailGb,
      storageTotalGb: d.storageTotalGb,
      storageFreeGb: d.storageFreeGb,
      batteryLevel: d.batteryLevel,
      appCount: d.appCount,
      sensorCount: d.sensorCount,
      cameraCount: d.cameraCount,
      platform: d.platform,
      soc: d.soc,
      gpu: d.gpu,
      tier: d.tier,
      batteryHealth: d.batteryHealth,
      charging: d.charging,
      batteryTempC: d.batteryTempC,
      androidId: d.androidId,
      wifiSsid: d.wifiSsid,
      redactIdentifiers: redactIdentifiers,
      generatedAt: d.generatedAt,
    );
    await Clipboard.setData(ClipboardData(text: text));
    AppSnackbar.showTop('Report copied', 'Device report copied to clipboard.',
        logHistory: false);
  } catch (e) {
    AppSnackbar.showTop('Copy failed', e.toString(), logHistory: false);
  }
}

/// Gathers the report inputs and opens the share sheet. Errors are shown,
/// not swallowed.
Future<void> shareDeviceReport({bool redactIdentifiers = false}) async {
  try {
    final d = await _collectDeviceReport(redactIdentifiers: redactIdentifiers);
    final text = buildDeviceReport(
      deviceLabel: d.deviceLabel,
      processor: d.processor,
      androidRelease: d.osVersion,
      ramTotalGb: d.ramTotalGb,
      ramAvailGb: d.ramAvailGb,
      storageTotalGb: d.storageTotalGb,
      storageFreeGb: d.storageFreeGb,
      batteryLevel: d.batteryLevel,
      appCount: d.appCount,
      sensorCount: d.sensorCount,
      cameraCount: d.cameraCount,
      platform: d.platform,
      soc: d.soc,
      gpu: d.gpu,
      tier: d.tier,
      batteryHealth: d.batteryHealth,
      charging: d.charging,
      batteryTempC: d.batteryTempC,
      androidId: d.androidId,
      wifiSsid: d.wifiSsid,
      redactIdentifiers: redactIdentifiers,
      generatedAt: d.generatedAt,
    );
    await Share.share(text, subject: 'CubicDevice Info report');
  } catch (e) {
    AppSnackbar.showTop('Share failed', e.toString(), logHistory: false);
  }
}
