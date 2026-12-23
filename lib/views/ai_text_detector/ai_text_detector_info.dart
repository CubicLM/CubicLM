part of '../ai_text_detector_view.dart';

extension _AiTextDetectorInfo on _AiTextDetectorViewState {
  void _showInfo() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          initialChildSize: 0.82,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (_, controller) => Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: ListView(
              controller: controller,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Dt.accent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(LucideIcons.gauge, color: Dt.accent, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'CubicAI Text Detector & Humanizer',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Why this feature exists & how it works',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              color: Theme.of(context).hintColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 12),
                _infoCard(
                  icon: LucideIcons.alertTriangle,
                  color: Colors.redAccent,
                  title: 'Honest Limitation — Please Read',
                  body:
                      'No detector can guarantee the same percentage as ZeroGPT, Turnitin, or any other detector. This tool gives an ensemble estimate and shows its reasoning (the signals below the meter), but every detector judges differently and they often disagree.\n\n'
                      'Humanization quality depends on the model you have loaded or configured: a weak or small model may still leave a high AI score after both passes. Always review the rewritten text yourself before submitting it.',
                ),
                const SizedBox(height: 12),
                _infoCard(
                  icon: LucideIcons.target,
                  color: Colors.amber,
                  title: 'Why This Tool Was Created',
                  body:
                      'Nowadays, students, teachers, and professionals use AI to generate reports, assignments, or emails. When submitted, third-party AI detectors (like ZeroGPT, Turnitin, or CopyLeaks) often flag 90%+ AI content, degrading the perceived value of their work.\n\n'
                      'CubicAI Text Detector & Humanizer helps you inspect AI probability beforehand and rewrite text into natural human writing while aiming to preserve your facts, dates, names, citations, and structure. Always review the rewrite before submitting — a model can occasionally rephrase a detail.',
                ),
                const SizedBox(height: 12),
                _infoCard(
                  icon: LucideIcons.gauge,
                  color: const Color(0xFF34D399),
                  title: '1. Rainbow Speedometer Gauge (0–100% AI)',
                  body:
                      'The rainbow speedometer arc displays AI probability with a clock needle hand:\n'
                      '• 🟢 0% – 35% (Green): Likely Human text (Safe to submit)\n'
                      '• 🟡 36% – 64% (Yellow/Orange): Mixed signals (Some AI phrasing detected)\n'
                      '• 🔴 65% – 100% (Red): Likely AI writing (High probability of being flagged)\n\n'
                      'The Human Score % is the exact complement (Human % = 100 − AI %).',
                ),
                const SizedBox(height: 12),
                _infoCard(
                  icon: LucideIcons.sparkles,
                  color: Dt.accent,
                  title: '2. Humanize Rewriter & Bypass Engine',
                  body:
                      'Tapping "Humanize" rewrites the text using your loaded model (Local GGUF or Cloud LLM):\n'
                      '• Injects natural sentence burstiness (varying sentence lengths)\n'
                      '• Purges overused AI n-gram cliches (like "delve", "tapestry", "in today\'s fast-paced world")\n'
                      '• Preserves facts, numbers, names, citations, code blocks, and markdown formatting\n'
                      '• Automatically re-checks the text for up to 2 passes, stopping early once AI probability drops to 35% or below. If it stays higher, the final score is shown honestly — no rewrite can guarantee how another detector will judge the text.',
                ),
                const SizedBox(height: 12),
                _infoCard(
                  icon: LucideIcons.sliders,
                  color: Colors.lightBlue,
                  title: '3. Humanization Tones',
                  body:
                      '• Natural: Balanced everyday human voice with varied rhythm.\n'
                      '• Academic: Keeps scholarly tone & technical accuracy without stiff AI clichés.\n'
                      '• Professional: Direct, crisp workplace and business writing.\n'
                      '• Casual: Relaxed conversational style with natural contractions.\n'
                      '• Deep Rewrite: Strongest transformation for stubborn robotic phrasing. Still not a guarantee against any detector.',
                ),
                const SizedBox(height: 12),
                _infoCard(
                  icon: LucideIcons.scale,
                  color: Colors.orangeAccent,
                  title: '5. Honest Limits — Read This',
                  body:
                      '• Our score is an estimate from style signals (sentence burstiness, AI clichés, transition density, paragraph rhythm, human markers) plus your configured model as a second judge. It is not proof of authorship.\n'
                      '• Different detectors (ZeroGPT, Turnitin, CopyLeaks…) use different models and often disagree — especially on short, formal, academic, or heavily edited human text, which heuristics can false-positive.\n'
                      '• The model judge is a small/local model unless you use cloud mode; treat it as a second opinion, never a verdict.\n'
                      '• Humanize improves naturalness; it cannot promise any external detector will pass the text. The honest goal is clearer, more human writing — submit only work you can defend as your own learning.',
                ),
                const SizedBox(height: 12),
                _infoCard(
                  icon: LucideIcons.shieldCheck,
                  color: Colors.purpleAccent,
                  title: '4. Privacy & Responsible Use',
                  body:
                      '• 100% On-Device Privacy in Local Mode: Nothing leaves your phone when using local GGUF models.\n'
                      '• Educational & Fair Use: Designed to refine tone, remove robotic phrasing, and improve writing clarity. Always comply with your school, university, or organization\'s AI policies.',
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: FilledButton.styleFrom(
                      backgroundColor: Dt.accent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Got it',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoCard({
    required IconData icon,
    required Color color,
    required String title,
    required String body,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: color.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              height: 1.48,
              color: Theme.of(context).hintColor,
            ),
          ),
        ],
      ),
    );
  }

}
