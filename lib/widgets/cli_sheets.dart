/// Bottom sheets for the terminal CLI manager: installed list, install
/// catalog, install/update/repair flow, CLI details, recent commands.
/// Mobile-first: one primary action per card, rest behind ⋮ / sheets.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../controllers/agent_controller.dart';
import '../core/colors.dart';
import '../services/runtime/cli_manager.dart';
import '../services/runtime/cli_manifest.dart';
import '../services/runtime/cli_providers.dart';
import '../theme/design_tokens.dart';
import '../utils/app_snackbar.dart';
import 'app_ui.dart';
import 'package:google_fonts/google_fonts.dart';

part 'cli_sheets_catalog.dart';
part 'cli_sheets_detail.dart';
part 'cli_sheets_manager.dart';
part 'cli_sheets_op.dart';
part 'cli_sheets_recent.dart';

Color _statusColor(CliStatus s) {
  switch (s) {
    case CliStatus.ready:
    case CliStatus.updateAvailable:
      return const Color(0xFF4ADE80);
    case CliStatus.installing:
    case CliStatus.verifying:
    case CliStatus.uninstalling:
      return Dt.accent;
    case CliStatus.authRequired:
      return const Color(0xFFFBBF24);
    case CliStatus.notInstalled:
      return const Color(0xFF6E6B65);
    case CliStatus.runtimeMissing:
    case CliStatus.binaryMissing:
    case CliStatus.broken:
    case CliStatus.error:
      return AppColors.error;
    case CliStatus.installed:
      return const Color(0xFF89DCEB);
  }
}

// ── Installed CLI Tools ──

