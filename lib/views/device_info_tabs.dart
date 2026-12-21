import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// Single source of truth for CubicDevice Info tab order + icons.
/// DeviceInfoView (segmented bar, grid jump, PageView) and the
/// search delegate both consume these — index meaning stays in
/// sync by construction instead of by a "keep in sync" comment.
const deviceInfoTabNames = <String>[
  'Dashboard',
  'Device',
  'System',
  'CPU',
  'Battery',
  'Network',
  'Connectivity',
  'Display',
  'Memory',
  'Camera',
  'Sensors',
  'Thermal',
  'Apps',
  'Category',
];

const deviceInfoTabIcons = <IconData>[
  LucideIcons.layoutDashboard,
  LucideIcons.smartphone,
  LucideIcons.shieldCheck,
  LucideIcons.cpu,
  LucideIcons.batteryMedium,
  LucideIcons.wifi,
  LucideIcons.radio,
  LucideIcons.monitor,
  LucideIcons.hardDrive,
  LucideIcons.camera,
  LucideIcons.compass,
  LucideIcons.flame,
  LucideIcons.layers,
  LucideIcons.award,
];
