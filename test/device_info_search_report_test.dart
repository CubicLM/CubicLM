import 'package:cubiclm/services/device_diagnostics.dart';
import 'package:cubiclm/views/device_info_battery_health_details.dart';
import 'package:cubiclm/views/device_info_report.dart';
import 'package:cubiclm/views/device_info_search.dart';
import 'package:cubiclm/views/device_info_tabs.dart';
import 'package:cubiclm/views/device_info_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('device info search', () {
    test('empty query returns no hits', () {
      expect(searchDeviceInfo('   '), isEmpty);
    });

    test('sim finds the Device SIM section', () {
      final hits = searchDeviceInfo('sim');
      expect(hits, isNotEmpty);
      expect(hits.every((h) => h.tab == 1), isTrue);
    });

    test('benchmark finds the Category tab', () {
      final hits = searchDeviceInfo('benchmark');
      expect(hits, isNotEmpty);
      expect(hits.every((h) => h.tab == 13), isTrue);
    });

    test('wifi finds the Network tab', () {
      final hits = searchDeviceInfo('wifi');
      expect(hits, isNotEmpty);
      expect(hits.any((h) => h.tab == 5), isTrue);
    });

    test('battery spans Dashboard and Battery tabs', () {
      final tabs =
          searchDeviceInfo('battery').map((h) => h.tab).toSet();
      expect(tabs, containsAll([0, 4]));
    });

    test('thermal finds only the Thermal tab', () {
      final hits = searchDeviceInfo('thermal');
      expect(hits, isNotEmpty);
      expect(hits.every((h) => h.tab == 11), isTrue);
    });

    test('tab names resolve', () {
      expect(deviceInfoTabName(0), 'Dashboard');
      expect(deviceInfoTabName(13), 'Category');
      expect(deviceInfoTabName(99), 'Device Info');
    });

    test('shared tab list drives names and search indices', () {
      expect(deviceInfoTabIcons.length, deviceInfoTabNames.length);
      expect(deviceInfoTabName(8), 'Memory');
      for (final hit in deviceInfoSearchIndex) {
        expect(hit.tab, inInclusiveRange(0, deviceInfoTabNames.length - 1),
            reason: hit.section);
      }
    });

    test('live values become searchable hits', () {
      final hits = liveDeviceInfoHits({
        'Processor': 'Tensor G3',
        'RAM': '8.0 GB',
        'Wi-Fi': '',
      });
      expect(hits.any((h) => h.section.contains('Tensor G3')), isTrue);
      expect(hits.any((h) => h.tab == 8), isTrue);
      expect(hits.any((h) => h.section.contains('Wi-Fi')), isFalse);
    });
  });

  group('device report', () {
    test('contains labels and values', () {
      final r = buildDeviceReport(
        deviceLabel: 'Pixel 8',
        processor: 'Tensor G3',
        androidRelease: '14',
        ramTotalGb: 8.0,
        ramAvailGb: 3.5,
        storageTotalGb: 128,
        storageFreeGb: 64,
        batteryLevel: 80,
        appCount: 120,
        sensorCount: 15,
        cameraCount: 3,
      );
      expect(r, contains('Pixel 8'));
      expect(r, contains('Tensor G3'));
      expect(r, contains('8.0 GB total, 3.5 GB free'));
      expect(r, contains('64 GB free of 128 GB'));
      expect(r, contains('80%'));
      expect(r, contains('Apps: 120'));
    });

    test('missing values render as dash, not zero', () {
      final r = buildDeviceReport(
        deviceLabel: '',
        processor: '',
        androidRelease: '',
        ramTotalGb: 0,
        ramAvailGb: 0,
        storageTotalGb: 0,
        storageFreeGb: 0,
        batteryLevel: -1,
        appCount: 0,
        sensorCount: 0,
        cameraCount: 0,
      );
      expect(r, contains('RAM: —'));
      expect(r, contains('Storage: —'));
      expect(r, contains('Battery: —'));
      expect(r, contains('Apps: —'));
      expect(r, isNot(contains('0.0 GB')));
    });

    test('identifiers can be redacted', () {
      final r = buildDeviceReport(
        deviceLabel: 'Pixel',
        processor: 'Tensor',
        androidRelease: '14',
        ramTotalGb: 8,
        ramAvailGb: 4,
        storageTotalGb: 128,
        storageFreeGb: 64,
        batteryLevel: 50,
        appCount: 10,
        sensorCount: 5,
        cameraCount: 2,
        androidId: 'abc123',
        wifiSsid: 'HomeWiFi',
        redactIdentifiers: true,
      );
      expect(r, contains('Android ID: [redacted]'));
      expect(r, contains('Wi-Fi SSID: [redacted]'));
      expect(r, isNot(contains('abc123')));
      expect(r, isNot(contains('HomeWiFi')));
    });

    test('JSON report keeps nulls for unknown values', () {
      final json = buildDeviceJsonReport(DeviceReportData(
        generatedAt: DateTime(2026, 1, 1),
        platform: 'windows',
        deviceLabel: '',
        processor: '',
        soc: '',
        gpu: '',
        osVersion: '',
        tier: '',
        batteryHealth: '',
        ramTotalGb: 0,
        ramAvailGb: 0,
        storageTotalGb: 0,
        storageFreeGb: 0,
        batteryLevel: -1,
        charging: false,
        batteryTempC: 0,
        appCount: 0,
        sensorCount: 0,
        cameraCount: 0,
        androidId: '',
        wifiSsid: '',
        redacted: true,
      ));
      expect(json, contains('"ramTotalGb": null'));
      expect(json, contains('"batteryLevel": null'));
      expect(json, contains('"identifiersRedacted": true'));
    });
  });

  group('device diagnostics', () {
    test('flags low RAM, storage and hot battery', () {
      final warnings = deviceDiagnostics(
        ramTotalGb: 8,
        ramAvailGb: 0.4,
        storageTotalGb: 128,
        storageFreeGb: 5,
        batteryLevel: 10,
        charging: false,
        batteryTempC: 44,
      );
      expect(warnings.length, greaterThanOrEqualTo(4));
      expect(warnings.any((w) => w.severity == 2), isTrue);
    });

    test('healthy device has no warnings', () {
      final warnings = deviceDiagnostics(
        ramTotalGb: 8,
        ramAvailGb: 5,
        storageTotalGb: 128,
        storageFreeGb: 80,
        batteryLevel: 80,
        charging: false,
        batteryTempC: 30,
      );
      expect(warnings, isEmpty);
    });
  });

  group('battery capacity estimate', () {
    test('mid-range SOC extrapolates linearly', () {
      expect(estimatedFullChargeMah(4000, 80), 5000);
      expect(estimatedFullChargeMah(1000, 20), 5000);
    });

    test('low/high SOC and unknown counter stay unknown', () {
      expect(estimatedFullChargeMah(250, 5), -1);
      expect(estimatedFullChargeMah(4900, 98), -1);
      expect(estimatedFullChargeMah(-1, 50), -1);
      expect(estimatedFullChargeMah(4000, -1), -1);
    });
  });

  group('DeferredBuild', () {
    testWidgets('shows placeholder first, content after a frame',
        (t) async {
      await t.pumpWidget(const MaterialApp(
        home: DeferredBuild(
          builder: _content,
        ),
      ));
      expect(find.byType(CircularProgressIndicator),
          findsOneWidget);
      expect(find.text('content'), findsNothing);
      await t.pump();
      expect(find.text('content'), findsOneWidget);
    });
  });
}

Widget _content(BuildContext _) => const Text('content');
