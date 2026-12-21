import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../controllers/device_info_controller.dart';
import '../services/device_diagnostics.dart';
import '../services/device_info_service.dart';
import '../theme/design_tokens.dart';
import 'device_info_widgets.dart';

/// Threshold-based diagnostics card. Shows only actionable warnings.
class DashDiagnosticsCard extends StatelessWidget {
  const DashDiagnosticsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<DeviceInfoController>();
    final dev = Get.find<DeviceInfoService>();
    return Obx(() {
      final st = c.storage.value;
      final totalGb = ((st?.totalBytes ?? 0) / 1e9).round();
      final freeGb = ((st?.freeBytes ?? 0) / 1e9).round();
      final warnings = deviceDiagnostics(
        ramTotalGb: dev.totalRamGB.value,
        ramAvailGb: dev.availableRamGB.value,
        storageTotalGb: totalGb,
        storageFreeGb: freeGb,
        batteryLevel: c.batteryLevel.value,
        charging: c.batteryCharging.value,
        batteryTempC: c.extras.value?.battTempC ?? 0,
      );
      if (warnings.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: devCard(
          context,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(LucideIcons.alertTriangle,
                      size: 18, color: Dt.accent),
                  const SizedBox(width: 8),
                  Text('Diagnostics',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 14, fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 8),
              for (final w in warnings)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        w.severity >= 2
                            ? LucideIcons.alertCircle
                            : LucideIcons.info,
                        size: 15,
                        color: w.severity >= 2
                            ? Colors.redAccent
                            : Colors.orangeAccent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${w.title}: ${w.detail}',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }
}
