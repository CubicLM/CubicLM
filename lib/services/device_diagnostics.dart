/// Pure threshold-based diagnostics for CubicDevice Info.
class DeviceDiagnostic {
  final String title;
  final String detail;
  final int severity; // 0 info, 1 warning, 2 critical

  const DeviceDiagnostic(this.title, this.detail, this.severity);
}

List<DeviceDiagnostic> deviceDiagnostics({
  required double ramTotalGb,
  required double ramAvailGb,
  required int storageTotalGb,
  required int storageFreeGb,
  required int batteryLevel,
  required bool charging,
  required double batteryTempC,
}) {
  final out = <DeviceDiagnostic>[];

  if (ramTotalGb > 0) {
    final ratio = ramAvailGb / ramTotalGb;
    if (ratio < 0.10 || ramAvailGb < 0.5) {
      out.add(DeviceDiagnostic(
        'RAM pressure critical',
        '${ramAvailGb.toStringAsFixed(1)} GB free of ${ramTotalGb.toStringAsFixed(1)} GB.',
        2,
      ));
    } else if (ratio < 0.20) {
      out.add(DeviceDiagnostic(
        'RAM pressure high',
        '${ramAvailGb.toStringAsFixed(1)} GB free of ${ramTotalGb.toStringAsFixed(1)} GB.',
        1,
      ));
    }
  }

  if (storageTotalGb > 0) {
    final ratio = storageFreeGb / storageTotalGb;
    if (ratio < 0.10) {
      out.add(DeviceDiagnostic(
        'Storage almost full',
        '$storageFreeGb GB free of $storageTotalGb GB.',
        2,
      ));
    } else if (ratio < 0.20) {
      out.add(DeviceDiagnostic(
        'Storage running low',
        '$storageFreeGb GB free of $storageTotalGb GB.',
        1,
      ));
    }
  }

  if (batteryLevel >= 0 && batteryLevel <= 15 && !charging) {
    out.add(DeviceDiagnostic(
      'Battery low',
      '$batteryLevel% remaining and not charging.',
      1,
    ));
  }

  if (batteryTempC > 43) {
    out.add(DeviceDiagnostic(
      'Battery overheating',
      '${batteryTempC.toStringAsFixed(1)} °C — let the device cool.',
      2,
    ));
  } else if (batteryTempC > 39) {
    out.add(DeviceDiagnostic(
      'Battery warm',
      '${batteryTempC.toStringAsFixed(1)} °C.',
      1,
    ));
  }

  return out;
}
