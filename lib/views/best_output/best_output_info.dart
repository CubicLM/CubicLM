import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/colors.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/app_ui.dart';

/// Info sheet explaining what Best Artificial Output does and how the backup works.
Future<void> showBestOutputInfo(BuildContext context) {
  return showAppBottomSheet<void>(
    context,
    builder: (ctx) => _BestOutputInfoSheet(),
  );
}

class _BestOutputInfoSheet extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.sizeOf(context).height;
    final hint = Theme.of(context).hintColor;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: screenH * 0.86),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Dt.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(LucideIcons.sparkles,
                      size: 20, color: Dt.accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'How Best Artificial Output works',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'A council of AI models debates, rates and votes',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          color: hint,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(LucideIcons.x, size: 20),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Every selected model answers your prompt, reads every '
                    'other model\'s answer, critiques it by name, defends its '
                    'own reasoning, votes — and the top-rated model merges the '
                    'strongest points into one final consensus answer. The '
                    'marks one model gives another are shown back to the whole '
                    'council during the debate and final vote.',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      height: 1.5,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const _InfoStep(
                    number: 1,
                    icon: LucideIcons.pencil,
                    color: Color(0xFF8B5CF6),
                    title: 'Independent answers',
                    body:
                        'Every council model writes its own answer to your '
                        'prompt. All answers appear in the answers list below.',
                  ),
                  const _InfoStep(
                    number: 2,
                    icon: LucideIcons.eye,
                    color: Color(0xFF38BDF8),
                    title: 'Full peer review',
                    body:
                        'Every model reads every other model\'s answer and '
                        'gives each a score out of 10 plus a named critique: '
                        'what is right, what is wrong, and what information is '
                        'lacking. Marks show up in the peer rating matrix — and '
                        'that same marking board is shown back to every model '
                        'in the next rounds.',
                  ),
                  const _InfoStep(
                    number: 3,
                    icon: LucideIcons.messagesSquare,
                    color: Color(0xFFEC4899),
                    title: 'Debate & revise',
                    body:
                        'Each model reads the critiques about its own answer '
                        'plus the full marking board, replies to its critics '
                        'by name, defends what is right and may publish a '
                        'revised answer. Turn off the debate switch for a '
                        'faster, cheaper run.',
                  ),
                  const _InfoStep(
                    number: 4,
                    icon: LucideIcons.vote,
                    color: Color(0xFF10B981),
                    title: 'Final vote & percentages',
                    body:
                        'Every model scores every other model\'s final answer '
                        'after seeing the earlier peer markings and debate '
                        'replies, and names the best one. A model\'s percentage '
                        'is its average peer score × 10, rounded to one decimal '
                        '(not normalized to 100%).',
                  ),
                  const _InfoStep(
                    number: 5,
                    icon: LucideIcons.sparkles,
                    color: Dt.accent,
                    title: 'Consensus final answer',
                    body:
                        'The council\'s top-rated model merges the strongest '
                        'correct points from every answer, using the critiques, '
                        'debate replies and votes to settle disagreements, and '
                        'writes the final answer.',
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.warning.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(LucideIcons.shieldCheck,
                            size: 20, color: AppColors.warning),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Backup model (helper)',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Pick an extra model before running. If a '
                                'council model errors, times out or goes '
                                'offline at any step, the backup silently '
                                'takes over as that model for the rest of the '
                                'run so the council still finishes.',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12.5,
                                  height: 1.45,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface
                                      .withValues(alpha: 0.85),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Reading the live wire',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const _LegendRow(
                    color: Color(0xFF38BDF8),
                    label: 'Reading / critique flow',
                    text: 'A model is reading another model\'s answer.',
                  ),
                  const _LegendRow(
                    color: Color(0xFFEC4899),
                    label: 'Reply flow',
                    text: 'A model is answering its critics / revising.',
                  ),
                  const _LegendRow(
                    color: Color(0xFF10B981),
                    label: 'Vote flow',
                    text: 'A model is scoring every other final answer.',
                  ),
                  const _LegendRow(
                    color: Dt.accent,
                    label: 'Merge flow',
                    text: 'The top-rated model is writing the final answer.',
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Moving dashes travel from the model being read to the '
                    'model reading it. Each node pulses while it is writing, '
                    'reading or thinking, and the center badge shows the '
                    'current round.',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      height: 1.45,
                      color: hint,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .dividerColor
                          .withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(LucideIcons.lightbulb,
                            size: 17, color: hint),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Best Artificial Output uses your configured cloud providers '
                            'because it makes many peer-review calls. Expect '
                            'it to use more tokens and time than a normal '
                            'chat. Each model\'s vote marks are visible by '
                            'tapping a cell in the peer rating matrix.',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11.5,
                              height: 1.45,
                              color: hint,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context),
                      style: FilledButton.styleFrom(
                        backgroundColor: Dt.accent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      child: Text(
                        'Got it',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoStep extends StatelessWidget {
  final int number;
  final IconData icon;
  final Color color;
  final String title;
  final String body;

  const _InfoStep({
    required this.number,
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 17, color: color),
              ),
              Positioned(
                left: -4,
                top: -5,
                child: Container(
                  width: 16,
                  height: 16,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$number',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    height: 1.45,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.82),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  final Color color;
  final String label;
  final String text;

  const _LegendRow({
    required this.color,
    required this.label,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 4,
            margin: const EdgeInsets.only(top: 7),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  height: 1.45,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.82),
                ),
                children: [
                  TextSpan(
                    text: '$label — ',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                  TextSpan(text: text),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
