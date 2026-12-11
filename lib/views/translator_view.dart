import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../controllers/translator_controller.dart';
import 'translator/translator_action_button.dart';
import 'translator/translator_conversation_view.dart';
import 'translator/translator_history_section.dart';
import 'translator/translator_input_card.dart';
import 'translator/translator_lang_bar.dart';
import 'translator/translator_model_strip.dart';
import 'translator/translator_output_card.dart';
import 'translator/translator_tone_bar.dart';

/// CubicTranslator — Google-Translate-style translator.
/// Runs on the loaded local GGUF model (e.g. Qwen2.5-0.5B-Instruct) or,
/// in cloud mode, the configured cloud provider — switched from the
/// model strip with the same switcher sheet as chat.
///
/// Thin shell — one widget per file under views/translator/:
///   translator_model_strip.dart  → model status + no-model banner
///   translator_model_notice.dart → all-language-model notice dialog
///   translator_lang_bar.dart     → From | swap | To pickers
///   translator_language_picker.dart → searchable language sheet
///   translator_input_card.dart   → source text input (+voice/image/doc)
///   translator_tone_bar.dart     → tone/style chips
///   translator_action_button.dart → Translate / Stop + error
///   translator_output_card.dart  → streaming output + actions
///   translator_history_section.dart → favorites + recent translations
///   translator_conversation_view.dart → two-person conversation mode
class TranslatorView extends StatefulWidget {
  const TranslatorView({super.key});

  @override
  State<TranslatorView> createState() => _TranslatorViewState();
}

class _TranslatorViewState extends State<TranslatorView> {
  late final TranslatorController c;

  @override
  void initState() {
    super.initState();
    c = Get.isRegistered<TranslatorController>()
        ? Get.find<TranslatorController>()
        : Get.put(TranslatorController());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.languages, size: 22),
            const SizedBox(width: 10),
            Text('translator_title'.tr,
                style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                    letterSpacing: -0.5)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Conversation mode',
            icon: const Icon(LucideIcons.messagesSquare, size: 21),
            onPressed: () => Get.to(() => const TranslatorConversationView()),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TranslatorModelStrip(c: c),
          const SizedBox(height: 12),
          TranslatorLangBar(c: c),
          const SizedBox(height: 12),
          TranslatorInputCard(c: c),
          const SizedBox(height: 10),
          TranslatorToneBar(c: c),
          const SizedBox(height: 12),
          TranslatorActionButton(c: c),
          const SizedBox(height: 12),
          TranslatorOutputCard(c: c),
          const SizedBox(height: 16),
          TranslatorHistorySection(c: c),
        ],
      ),
    );
  }
}
