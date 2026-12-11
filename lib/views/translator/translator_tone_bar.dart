import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../controllers/translator_controller.dart';
import '../../theme/design_tokens.dart';

/// Tone/style chips (Natural, Formal, Casual, Polite, Literal).
/// Changing tone re-translates the current input when auto is on.
class TranslatorToneBar extends StatelessWidget {
  final TranslatorController c;
  const TranslatorToneBar({super.key, required this.c});

  static const _labels = {
    'natural': 'Natural',
    'formal': 'Formal',
    'casual': 'Casual',
    'polite': 'Polite',
    'literal': 'Literal',
  };

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final tone = c.toneId.value;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final t in translatorTones)
            InkWell(
              onTap: () => c.setTone(t),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: t == tone
                      ? Dt.accent.withValues(alpha: 0.14)
                      : Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: t == tone
                        ? Dt.accent.withValues(alpha: 0.5)
                        : Theme.of(context)
                            .dividerColor
                            .withValues(alpha: 0.6),
                  ),
                ),
                child: Text(
                  _labels[t] ?? t,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight:
                        t == tone ? FontWeight.w800 : FontWeight.w600,
                    color: t == tone
                        ? Dt.accent
                        : Theme.of(context).hintColor,
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }
}
