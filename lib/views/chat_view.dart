import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/chat_controller.dart';
import '../services/tts_service.dart';
import '../theme/design_tokens.dart';
import '../widgets/voice_overlay.dart';
import 'chat/chat_app_bar.dart';
import 'chat/chat_bars.dart';
import 'chat/chat_sidebar.dart';
import 'chat/input_bar.dart';
import 'chat/message_list.dart';
import 'chat/selection_bar.dart';

/// Per-mounted-instance Scaffold key for [ChatView]. ChatView can exist
/// twice in the tree at once (home IndexedStack + a pushed route) — a
/// single shared GlobalKey then duplicates and corrupts the tree
/// ("Duplicate GlobalKey … ChatView"). Each mounted element owns its
/// key and registers it as the controller's active one; unmount clears
/// it again so history-search always targets a live Scaffold.
class _ChatViewElement extends StatelessElement {
  final scaffoldKey = GlobalKey<ScaffoldState>();

  _ChatViewElement(super.widget);

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    try {
      Get.find<ChatController>().chatScaffoldKey = scaffoldKey;
    } catch (_) {}
  }

  @override
  void unmount() {
    try {
      final c = Get.find<ChatController>();
      if (identical(c.chatScaffoldKey, scaffoldKey)) {
        c.chatScaffoldKey = null;
      }
    } catch (_) {}
    super.unmount();
  }
}

/// Chat page shell. Feature implementations live in lib/views/chat/:
/// app bar (chat_app_bar), message list (message_list), streaming bubble
/// (streaming_bubble), input bar (input_bar), selection bar
/// (selection_bar), sidebar (chat_sidebar), bars (chat_bars), dialogs
/// (chat_dialogs), empty state (empty_state), markdown styles
/// (chat_markdown_styles).
// ignore: must_be_immutable
class ChatView extends GetView<ChatController> {
  const ChatView({super.key});

  @override
  StatelessElement createElement() => _ChatViewElement(this);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final themeBg = Theme.of(context).scaffoldBackgroundColor;
    final canvasBg =
        Color.lerp(themeBg, Dt.accent, isDark ? 0.06 : 0.04) ?? themeBg;
    return Scaffold(
      key: (context as _ChatViewElement).scaffoldKey,
      backgroundColor: canvasBg,
      drawer: ChatSidebar(isDark: isDark),
      appBar: chatAppBar(context, isDark),
      body: Stack(
        children: [
          Column(
            children: [
              modelLoadingBar(context, isDark),
              contextBar(context, isDark),
              Obx(() => controller.findActive.value
                  ? findBar(context, isDark)
                  : const SizedBox.shrink()),
              Expanded(
                child: RepaintBoundary(
                  child: ChatMessageList(isDark: isDark),
                ),
              ),
              Obx(() => controller.selectionMode.value
                  ? selectionBar(context, isDark)
                  : inputBar(context, isDark)),
            ],
          ),
          Obx(() {
            if (!controller.voiceMode.value) return const SizedBox.shrink();
            final tts = Get.isRegistered<TtsService>()
                ? Get.find<TtsService>()
                : null;
            return VoiceOverlay(
              isListening: controller.isListening.value,
              isSpeaking: tts?.isSpeaking.value ?? false,
              text: controller.inputText.value,
              onStop: () => controller.setVoiceMode(false),
            );
          }),
        ],
      ),
    );
  }
}
