import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../controllers/battle_arena_controller.dart';
import '../controllers/cloud_model_controller.dart';
import '../core/colors.dart';
import '../services/tts_service.dart';
import '../theme/design_tokens.dart';
import '../utils/prompt_export.dart';
import '../utils/thought_parser.dart';
import '../services/app_log_service.dart';
import '../widgets/code_block.dart';
import 'best_output/best_output_view.dart';

part 'battle_banner.dart';
part 'battle_monitor.dart';
part 'battle_responses.dart';

/// Battle Arena: race up to 4 cloud models on one prompt with a live
/// monitor (finish order, speed, information) and an overall verdict.
class BattleArenaView extends StatefulWidget {
  const BattleArenaView({super.key});

  @override
  State<BattleArenaView> createState() => _BattleArenaViewState();
}

class _BattleArenaViewState extends State<BattleArenaView> {
  late final BattleArenaController c;
  final _promptCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    AppLogService.trackScreen('Battle Arena');
    c = Get.isRegistered<BattleArenaController>()
        ? Get.find<BattleArenaController>()
        : Get.put(BattleArenaController());
    _promptCtrl.text = c.prompt.value;
  }

  @override
  void dispose() {
    AppLogService.untrackScreen('Battle Arena');
    _promptCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: Text('Battle Arena',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Tooltip(
              message: 'Open Best Artificial Output — peer review, debate & consensus',
              child: TextButton.icon(
                onPressed: () => Get.to(() => const BestOutputView()),
                icon: const Icon(LucideIcons.sparkles, size: 16),
                label: Text(
                  'Best Artificial Output',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: Dt.accent,
                  backgroundColor: Dt.accent.withValues(alpha: 0.12),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 9, vertical: 8),
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Obx(() {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            _bestOutputBannerCard(context, isDark),
            _contendersCard(context, isDark),
            const SizedBox(height: 12),
            _promptCard(context, isDark),
            if (c.entries.isNotEmpty) ...[
              const SizedBox(height: 12),
              _monitorCard(context, isDark),
            ],
            if (c.verdict.value != null) ...[
              const SizedBox(height: 12),
              _verdictCard(context, isDark),
            ],
            if (c.entries.isNotEmpty) ...[
              const SizedBox(height: 12),
              _responsesHeader(context),
              for (final e in c.entries) _responseTile(context, isDark, e),
            ],
          ],
        );
      }),
    );
  }

  // ── Best Output Banner ──

}
