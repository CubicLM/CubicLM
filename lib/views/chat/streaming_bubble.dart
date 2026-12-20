import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_markdown_latex/flutter_markdown_latex.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../controllers/chat_controller.dart';
import '../../controllers/settings_controller.dart';
import '../../core/constants.dart';
import '../../services/inference_service.dart';
import '../../utils/sentence_splitter.dart';
import '../../widgets/thinking_orb.dart';
import '../../widgets/thought_disclosure.dart';
import 'chat_format.dart';
import 'chat_markdown_styles.dart';
import 'chat_widgets.dart';
import 'streaming_markdown.dart';

/// Live streaming bubble: reasoning disclosure + answer text + tok/s chip.
/// Extracted from views/chat_view.dart — behavior unchanged.

ChatController get _c => Get.find<ChatController>();

class StreamingBubble extends StatelessWidget {
  final bool isDark;
  const StreamingBubble({super.key, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final controller = _c;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: RepaintBoundary(
          child: Container(
            constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.92),
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Obx(() {
                  final attType = controller.streamingAttachmentType.value;
                  final isImageGen = controller.imageGenTotal.value > 0;
                  final responseStyle =
                      Get.find<SettingsController>().chatResponseStyle.value;

                  if (isImageGen) {
                    return ImageGenIndicator(
                        controller: controller, isDark: isDark);
                  }

                  final thought = controller.streamingThought.value;
                  final answer = controller.streamingAnswer.value;
                  final isThinking = controller.streamingIsThinking.value;

                  final hasThought = thought.trim().isNotEmpty;
                  final hasAnswer = hasPrintable(answer);

                  if (responseStyle == AppConstants.responseStyleInstant) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (hasThought)
                          ThoughtDisclosure(
                              thought: thought,
                              isThinking: isThinking,
                              styleSheet: ChatMarkdownStyles.thoughtStyle(
                                  context, isDark)),
                        _typingHint(context, isDark,
                            attachmentType: attType),
                      ],
                    );
                  }

                  if (!hasThought && !hasAnswer) {
                    return _typingHint(context, isDark,
                        attachmentType: attType);
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (hasThought)
                        ThoughtDisclosure(
                            thought: thought,
                            isThinking: isThinking,
                            styleSheet: ChatMarkdownStyles.thoughtStyle(
                                context, isDark)),
                      if (hasAnswer)
                        Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                  child: RepaintBoundary(
                                      child: _buildStreamingAnswerText(
                                          context,
                                          isDark,
                                          answer,
                                          responseStyle))),
                              BlinkingCursor(
                                  color: Theme.of(context).primaryColor),
                            ]),
                    ],
                  );
                }),
                _StreamingStatsChip(isDark: isDark),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStreamingAnswerText(
      BuildContext context, bool isDark, String answer, String responseStyle) {
    if (responseStyle == AppConstants.responseStyleBlurry) {
      final split = splitSentences(answer);
      final completed = split.completedText;
      final inProgress = split.inProgressText;

      if (inProgress.isEmpty) {
        return ChatMarkdownStyles.cachedStreamingMarkdown(
            context, isDark, completed);
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (completed.isNotEmpty)
            ChatMarkdownStyles.cachedStreamingMarkdown(
                context, isDark, completed),
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 3.5, sigmaY: 3.5),
            child: SelectableText(
              inProgress,
              style: ChatMarkdownStyles.streamStyle(context, isDark).p,
            ),
          ),
        ],
      );
    }

    if (responseStyle == AppConstants.responseStyleBlurryWord) {
      final split = splitWords(answer);
      final completed = split.completedText;
      final inProgress = split.inProgressText;

      if (inProgress.isEmpty) {
        return ChatMarkdownStyles.cachedStreamingMarkdown(
            context, isDark, completed);
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (completed.isNotEmpty)
            ChatMarkdownStyles.cachedStreamingMarkdown(
                context, isDark, completed),
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 3.5, sigmaY: 3.5),
            child: SelectableText(
              inProgress,
              style: ChatMarkdownStyles.streamStyle(context, isDark).p,
            ),
          ),
        ],
      );
    }

    // Long answers: render completed paragraphs once (cached widget) and
    // only re-parse the short streaming tail per tick.
    final split = splitStreamingMarkdown(answer);
    if (split.completed.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ChatMarkdownStyles.cachedStreamingMarkdown(
              context, isDark, split.completed),
          MarkdownBody(
            data: split.tail,
            selectable: true,
            styleSheet: ChatMarkdownStyles.streamStyle(context, isDark),
            builders: {
              'latex': LatexElementBuilder(
                textStyle:
                    ChatMarkdownStyles.streamStyle(context, isDark).p,
              ),
            },
            extensionSet: ChatMarkdownStyles.eliteExtensionSet,
          ),
        ],
      );
    }

    return answer.length > 1500
        ? SelectableText(answer,
            style: ChatMarkdownStyles.streamStyle(context, isDark).p)
        : MarkdownBody(
            data: answer,
            selectable: true,
            styleSheet: ChatMarkdownStyles.streamStyle(context, isDark),
            builders: {
              'latex': LatexElementBuilder(
                textStyle:
                    ChatMarkdownStyles.streamStyle(context, isDark).p,
              ),
            },
            extensionSet: ChatMarkdownStyles.eliteExtensionSet,
          );
  }

  Widget _typingHint(BuildContext context, bool isDark,
      {String? attachmentType}) {
    final controller = _c;
    String? msg = attachmentType == 'image'
        ? 'chat_analyzing_image'.tr
        : attachmentType == 'audio'
            ? 'chat_processing_audio'.tr
            : null;

    if (controller.isSearchMode.value) {
      msg = 'Deep Searching...';
    }

    final settings = Get.find<SettingsController>();
    OrbState? fixed = orbStateFromName(settings.orbChatAnim.value);

    if (controller.isSearchMode.value) {
      fixed = OrbState.searching;
    }

    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (fixed != null)
        ThinkingOrb(size: 22, state: fixed, showLabel: true)
      else
        const ThinkingOrb(size: 22, autoCycle: true, showLabel: true),
      if (msg != null) ...[
        const SizedBox(width: 8),
        Flexible(
            child: Text(msg,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: Theme.of(context).hintColor,
                    fontWeight: FontWeight.w500))),
      ],
    ]);
  }
}

/// Live tok/s + elapsed chip under the streaming bubble. Hidden during
/// image generation (the indicator replaces the whole bubble content).
class _StreamingStatsChip extends StatelessWidget {
  final bool isDark;
  const _StreamingStatsChip({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final controller = _c;
    return RepaintBoundary(
      child: Obx(() {
        if (controller.imageGenTotal.value > 0) {
          return const SizedBox.shrink();
        }
        final inf = Get.find<InferenceService>();
        final tps = inf.tokensPerSecond.value;
        final duration = controller.generationLiveDurationSecs.value;
        if (tps <= 0 && duration <= 0) {
          return const SizedBox.shrink();
        }
        return Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (tps > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .primaryColor
                          .withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text('${tps.toStringAsFixed(1)} tok/s',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            color: Theme.of(context).primaryColor,
                            fontWeight: FontWeight.w700)),
                  ),
                if (tps > 0 && duration > 0) const SizedBox(width: 8),
                if (duration > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .primaryColor
                          .withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const PulsingTimerDot(),
                        const SizedBox(width: 4),
                        Text('${duration}s',
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 10,
                                color: Theme.of(context).primaryColor,
                                fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
              ],
            ));
      }),
    );
  }
}
