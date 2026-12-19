import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/best_output_controller.dart';
import '../../core/colors.dart';
import '../../services/app_log_service.dart';
import '../../theme/design_tokens.dart';
import 'best_output_answers.dart';
import 'best_output_final_card.dart';
import 'best_output_info.dart';
import 'best_output_picker.dart';
import 'best_output_pipeline.dart';
import 'best_output_ratings_card.dart';
import 'best_output_shared.dart';
import 'best_output_votes_card.dart';

/// Best Artificial Output: a cloud-model council that answers, peer-reviews, debates,
/// votes, and merges a consensus final answer — with a backup helper model.
class BestOutputView extends StatefulWidget {
  const BestOutputView({super.key});

  @override
  State<BestOutputView> createState() => _BestOutputViewState();
}

class _BestOutputViewState extends State<BestOutputView> {
  late final BestOutputController c;
  final _promptCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    AppLogService.trackScreen('Best Artificial Output');
    c = Get.isRegistered<BestOutputController>()
        ? Get.find<BestOutputController>()
        : Get.put(BestOutputController());
    _promptCtrl.text = c.prompt.value;
  }

  @override
  void dispose() {
    AppLogService.untrackScreen('Best Artificial Output');
    _promptCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: Dt.accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(9),
              ),
              child: const Icon(LucideIcons.sparkles,
                  size: 16, color: Dt.accent),
            ),
            const SizedBox(width: 9),
            Text(
              'Best Artificial Output',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'How Best Artificial Output works',
            onPressed: () => showBestOutputInfo(context),
            icon: const Icon(LucideIcons.info, size: 21),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 32 + bottom),
        children: [
          _setupCard(context),
          Obx(() => c.participants.isEmpty
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: BestOutputPipelineCard(c: c),
                )),
          Obx(() {
            final showFinal = c.finalText.value.trim().isNotEmpty ||
                (c.running.value && c.phase.value == 'finalizing');
            if (!showFinal) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: BestOutputFinalCard(c: c),
            );
          }),
          Obx(() => c.votes.isEmpty
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: BestOutputVotesCard(c: c),
                )),
          Obx(() => c.ratings.isEmpty
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: BestOutputRatingsCard(c: c),
                )),
          Obx(() => c.participants.isEmpty
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: BestOutputAnswersSection(c: c),
                )),
        ],
      ),
    );
  }

  // ── Setup card ──

  Widget _setupCard(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Obx(() {
      final running = c.running.value;
      final picks = c.picks.toList();
      final names = c.pickNames;
      final helper = c.helperPick.value;
      final helperName = helper == null ? '' : c.helperDisplayName;
      final canRun = c.canRun;
      final reason = c.runBlockReason;
      final debating = c.useDiscussion.value;
      final calls = picks.length * (debating ? 4 : 3) + 1;
      final backingNames = <String>[];
      for (final p in c.participants) {
        if (p.usedHelper.value) backingNames.add(p.name);
      }

      return boCard(
        context,
        children: [
          boHeader(
            context,
            icon: LucideIcons.sparkles,
            title: 'Best Artificial Output Council',
            subtitle:
                '2–4 cloud models answer, critique each other by name, debate, vote and merge one final consensus answer.',
            color: Dt.accent,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                'COUNCIL MODELS',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: hint,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  color: Dt.accent.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${picks.length}/${BestOutputController.maxParticipants}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: Dt.accent,
                  ),
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: running ||
                        picks.length >= BestOutputController.maxParticipants
                    ? null
                    : () => showBestOutputPicker(
                          context,
                          c: c,
                          forHelper: false,
                        ),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                icon: Icon(
                  picks.length >= BestOutputController.maxParticipants
                      ? LucideIcons.check
                      : LucideIcons.plus,
                  size: 15,
                ),
                label: Text(
                  picks.length >= BestOutputController.maxParticipants
                      ? 'Full'
                      : 'Add model',
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          if (picks.isEmpty)
            GestureDetector(
              onTap: running
                  ? null
                  : () => showBestOutputPicker(
                        context,
                        c: c,
                        forHelper: false,
                      ),
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                decoration: BoxDecoration(
                  color: Dt.accent.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Dt.accent.withValues(alpha: 0.22),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Dt.accent.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(LucideIcons.plus,
                          size: 15, color: Dt.accent),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Add 2–4 cloud models. Each one answers, reads every other answer, critiques by name and votes.',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.8,
                          height: 1.4,
                          color: hint,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (var i = 0; i < picks.length; i++)
                  _pickChip(
                    context,
                    picks[i],
                    names[picks[i].id] ??
                        councilFallbackName(picks[i].provider, picks[i].model),
                    BestOutputController
                        .councilPalette[i % BestOutputController.councilPalette.length],
                    running,
                    hint,
                  ),
              ],
            ),
          const SizedBox(height: 12),
          _helperTile(
            context,
            helper,
            helperName,
            running,
            backingNames,
            hint,
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              Text(
                'PROMPT',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: hint,
                ),
              ),
              const Spacer(),
              if (!running && c.prompt.value.trim().isNotEmpty)
                GestureDetector(
                  onTap: () {
                    c.prompt.value = '';
                    _promptCtrl.clear();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 4, vertical: 2),
                    child: Text(
                      'Clear',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: hint,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _promptCtrl,
            readOnly: running,
            maxLines: 5,
            minLines: 3,
            textInputAction: TextInputAction.newline,
            onChanged: (v) => c.prompt.value = v,
            style: GoogleFonts.plusJakartaSans(fontSize: 13.5, height: 1.45),
            decoration: InputDecoration(
              hintText: 'Ask the council anything…',
              hintStyle: GoogleFonts.plusJakartaSans(
                fontSize: 13.5,
                color: hint.withValues(alpha: 0.8),
              ),
              filled: true,
              fillColor: Theme.of(context).dividerColor.withValues(alpha: 0.14),
              contentPadding: const EdgeInsets.all(12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.5),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.5),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: running
                      ? Theme.of(context).dividerColor.withValues(alpha: 0.5)
                      : Dt.accent.withValues(alpha: 0.65),
                  width: 1.3,
                ),
              ),
            ),
          ),
          const SizedBox(height: 11),
          Container(
            padding: const EdgeInsets.fromLTRB(11, 7, 6, 7),
            decoration: BoxDecoration(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  LucideIcons.messagesSquare,
                  size: 16,
                  color: debating ? const Color(0xFFEC4899) : hint,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Debate & revise round',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        debating
                            ? 'Each model replies to its critics by name and may submit a revised answer.'
                            : 'Off — skips the debate round for fewer calls and a faster result.',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.3,
                          height: 1.32,
                          color: hint,
                        ),
                      ),
                    ],
                  ),
                ),
                Transform.scale(
                  scale: 0.82,
                  child: Switch.adaptive(
                    value: debating,
                    activeThumbColor: Dt.accent,
                    activeTrackColor: Dt.accent.withValues(alpha: 0.45),
                    onChanged: running
                        ? null
                        : (v) => c.setUseDiscussion(v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 13),
          if (running) ...[
            Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Dt.accent,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.stepLabel.value.isEmpty
                            ? 'Council running…'
                            : c.stepLabel.value,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'Watch the live wire, peer ratings and debate log below.',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.5,
                          color: hint,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: c.stop,
                icon: const Icon(LucideIcons.square, size: 14),
                label: const Text('Stop council'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: BorderSide(
                    color: AppColors.error.withValues(alpha: 0.42),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ] else ...[
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: canRun
                    ? () {
                        FocusScope.of(context).unfocus();
                        c.run();
                      }
                    : null,
                icon: const Icon(LucideIcons.sparkles, size: 17),
                label: const Text('Run Best Artificial Output Council'),
                style: FilledButton.styleFrom(
                  backgroundColor: Dt.accent,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor:
                      Theme.of(context).dividerColor.withValues(alpha: 0.35),
                  disabledForegroundColor: hint,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            if (reason != null)
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(LucideIcons.info, size: 12, color: hint),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        reason,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.8,
                          height: 1.35,
                          color: hint,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(LucideIcons.cloud, size: 12, color: hint),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        '~$calls cloud calls${debating ? ' incl. debate' : ''} · '
                        'configured cloud providers only · expect more tokens '
                        'and time than a single chat. Tap the ⓘ button for the '
                        'full flow.',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.4,
                          height: 1.35,
                          color: hint,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (!running && c.participants.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: c.clearResults,
                  icon: const Icon(LucideIcons.trash2, size: 14),
                  label: const Text('Clear results'),
                  style: TextButton.styleFrom(
                    foregroundColor: hint,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 4),
                    minimumSize: const Size(0, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ],
      );
    });
  }

  Widget _pickChip(
    BuildContext context,
    BestOutputPick pick,
    String name,
    Color color,
    bool running,
    Color hint,
  ) {
    return Tooltip(
      message: c.pickLabel(pick),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 5, 4, 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 3),
            Tooltip(
              message: running ? 'Locked while running' : 'Remove from council',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: running
                    ? null
                    : () => c.togglePick(pick.provider, pick.model),
                child: Padding(
                  padding: const EdgeInsets.all(2.5),
                  child: Icon(
                    LucideIcons.x,
                    size: 13,
                    color: running ? hint.withValues(alpha: 0.4) : hint,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _helperTile(
    BuildContext context,
    BestOutputPick? helper,
    String helperName,
    bool running,
    List<String> backingNames,
    Color hint,
  ) {
    final hasHelper = helper != null;
    final tone = hasHelper ? Dt.accent : AppColors.warning;
    final backing = backingNames.isNotEmpty
        ? 'Currently covering for ${backingNames.join(', ')}'
        : '';
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 9, 4, 9),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tone.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Container(
            width: 31,
            height: 31,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              LucideIcons.shieldCheck,
              size: 17,
              color: hasHelper ? AppColors.success : AppColors.warning,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'BACKUP MODEL (HELPER)',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 9.2,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: hint,
                  ),
                ),
                const SizedBox(height: 2),
                if (!hasHelper)
                  Text(
                    'Required — if a model fails or goes offline, the backup takes over its work and continues every later step.',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.2,
                      height: 1.35,
                      color: hint,
                    ),
                  )
                else ...[
                  Text(
                    helperName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.3,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    c.pickLabel(helper),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 9.8,
                      color: hint,
                    ),
                  ),
                  if (backing.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(LucideIcons.zap,
                            size: 10, color: AppColors.warning),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            backing,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 9.8,
                              fontWeight: FontWeight.w700,
                              color: AppColors.warning,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(width: 4),
          TextButton(
            onPressed: running
                ? null
                : () => showBestOutputPicker(
                      context,
                      c: c,
                      forHelper: true,
                    ),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 30),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: GoogleFonts.plusJakartaSans(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: Text(hasHelper ? 'Change' : 'Choose'),
          ),
          if (hasHelper && !running)
            IconButton(
              tooltip: 'Remove backup',
              onPressed: () => c.setHelper(null),
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              icon: Icon(LucideIcons.x, size: 16, color: hint),
            ),
        ],
      ),
    );
  }
}

/// Local fallback name if a plan map is ever missing an entry.
String councilFallbackName(String provider, String model) {
  final tail = model.contains('/') ? model.split('/').last : model;
  return tail.isEmpty ? provider : tail;
}
