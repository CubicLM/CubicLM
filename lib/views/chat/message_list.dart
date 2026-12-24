import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/chat_controller.dart';
import '../../models/chat_session.dart';
import '../../theme/design_tokens.dart';
import 'artifact_renderer.dart';
import 'chat_bubble.dart';
import 'chat_dialogs.dart';
import 'chat_format.dart';
import 'empty_state.dart';
import 'selection_bar.dart';
import 'streaming_bubble.dart';

/// Message list with streaming follow, date separators, scroll-to-bottom
/// button, and the artifact split layout.
/// Extracted from views/chat_view.dart — behavior unchanged.

ChatController get _c => Get.find<ChatController>();

class ChatMessageList extends StatelessWidget {
  final bool isDark;
  const ChatMessageList({super.key, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final controller = _c;
    return Obx(() {
      if (controller.currentSessionId.value.isEmpty ||
          controller.messages.isEmpty) {
        return emptyState(context, isDark);
      }
      final showArtifact = controller.showArtifactPanel.value;
      final activeId = controller.activeArtifactId.value;
      final artifact = activeId != null &&
              controller.artifacts.containsKey(activeId)
          ? controller.artifacts[activeId]
          : null;

      final streaming = controller.isStreaming.value;
      final n = controller.messages.length;
      final currentSession = controller.sessions
          .firstWhereOrNull((s) => s.id == controller.currentSessionId.value);
      final branchedFrom =
          (currentSession != null && currentSession.branchedFromId.isNotEmpty)
              ? currentSession
              : null;

      Widget chatStack = Stack(
        children: [
          NotificationListener<ScrollUpdateNotification>(
            onNotification: (note) {
              if (note.dragDetails != null && streaming) {
                if ((note.scrollDelta ?? 0) < 0) {
                  controller.pauseStreamingFollow();
                } else {
                  controller.resumeStreamingFollowIfNearBottom();
                }
              }
              return false;
            },
            child: ListView.builder(
              controller: controller.scrollController,
              padding: const EdgeInsets.only(top: 12, bottom: 12),
              // ignore: deprecated_member_use
              cacheExtent: 1000,
              physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics()),
              addAutomaticKeepAlives: false,
              addRepaintBoundaries: true,
              itemCount: n + (streaming ? 1 : 0) + (branchedFrom != null ? 1 : 0),
              itemBuilder: (_, i) {
                if (branchedFrom != null && i == 0) {
                  return _branchBanner(context, branchedFrom);
                }
                final msgIndex = branchedFrom != null ? i - 1 : i;
                if (msgIndex == n && streaming) {
                  return StreamingBubble(isDark: isDark);
                }
                final msg = controller.messages[msgIndex];
                Widget? dateHeader;
                if (msgIndex == 0 ||
                    !isSameDay(controller.messages[msgIndex - 1].timestamp,
                        msg.timestamp)) {
                  dateHeader = dateChip(msg.timestamp, isDark);
                }
                final hasRevisions =
                    msg.revisions != null && msg.revisions!.isNotEmpty;
                // Only the very last message (when it is an
                // assistant reply and not streaming) shows
                // "Suggested next steps". Older chips hide as
                // soon as the user taps one / sends next msg.
                final isLatestAssistant = msgIndex == n - 1 &&
                    !streaming &&
                    msg.role == 'assistant';
                final bubble = ChatBubble(
                  message: msg,
                  showSuggestions: isLatestAssistant,
                  onCopy: () {
                    Clipboard.setData(ClipboardData(text: msg.content));
                  },
                  onRetry: () => controller.regenerateFromMessage(msg),
                  onBranch: () => controller.branchNewChat(msg),
                  onEdit: msg.role == 'user'
                      ? () => showEditDialog(context, msg)
                      : null,
                  onDelete: () =>
                      confirmDeleteMessage(context, msg, isDark),
                  onPrevRevision: hasRevisions && msg.revisionIndex > 0
                      ? () => controller.navigateRevision(msg, -1)
                      : null,
                  onNextRevision: hasRevisions &&
                          msg.revisionIndex < msg.revisions!.length - 1
                      ? () => controller.navigateRevision(msg, 1)
                      : null,
                );

                Widget content = dateHeader != null
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          dateHeader,
                          selectableRow(context, msg, bubble, isDark)
                        ],
                      )
                    : selectableRow(context, msg, bubble, isDark);

                return RepaintBoundary(
                  key: controller.findKeyFor(msg.id),
                  child: _MessageEntrance(
                    key: ValueKey('anim_${msg.id}'),
                    messageId: msg.id,
                    child: content,
                  ),
                );
              },
            ),
          ),
          Positioned(
            bottom: 16,
            right: 16,
            child: Obx(() => AnimatedScale(
                  scale: controller.showScrollToBottom.value ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutBack,
                  child: Semantics(
                    label: 'Scroll to bottom',
                    button: true,
                    child: FloatingActionButton.small(
                      onPressed: controller.jumpToBottom,
                      backgroundColor: isDark ? Dt.cardDark : Dt.card,
                      foregroundColor: Theme.of(context).primaryColor,
                      elevation: 4,
                      child: const Icon(Icons.arrow_downward_rounded,
                          size: 20),
                    ),
                  ),
                )),
          ),
        ],
      );

      if (!showArtifact || artifact == null || artifact.isEmpty) {
        return chatStack;
      }

      return LayoutBuilder(builder: (context, constraints) {
        if (constraints.maxWidth > 900) {
          return Row(
            children: [
              Expanded(flex: 1, child: chatStack),
              Expanded(
                flex: 1,
                child: ArtifactRenderer(
                  id: controller.activeArtifactId.value!,
                  versions: artifact,
                  onClose: controller.closeArtifact,
                ),
              ),
            ],
          );
        }
        return Stack(
          children: [
            chatStack,
            Positioned.fill(
              child: ArtifactRenderer(
                id: controller.activeArtifactId.value!,
                versions: artifact,
                onClose: controller.closeArtifact,
              ),
            ),
          ],
        );
      });
    });
  }

  /// Shown at the top of a branched chat: where it came from, with a
  /// tap-back to the source chat.
  Widget _branchBanner(BuildContext context, ChatSession session) {
    final sourceTitle = session.branchedFromTitle.isEmpty
        ? 'previous chat'
        : session.branchedFromTitle;
    final snippet = session.branchedFromSnippet;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _c.openChat(session.branchedFromId),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Dt.accent.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Dt.accent.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Icon(LucideIcons.gitBranch, size: 16, color: Dt.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Branched from "$sourceTitle"',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: appFont(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Dt.accent,
                      ),
                    ),
                    if (snippet.isNotEmpty)
                      Text(
                        snippet,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: appFont(
                          fontSize: 11,
                          color: Theme.of(context).hintColor,
                        ),
                      ),
                  ],
                ),
              ),
              Icon(Icons.open_in_new_rounded,
                  size: 16, color: Theme.of(context).hintColor),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ids that already played the entrance animation (process-wide, so a
/// message animates only the first time it appears in the list).
final Set<String> _animatedMessageIds = {};

class _MessageEntrance extends StatefulWidget {
  final Widget child;
  final String messageId;
  const _MessageEntrance({super.key, required this.child, required this.messageId});

  @override
  State<_MessageEntrance> createState() => _MessageEntranceState();
}

class _MessageEntranceState extends State<_MessageEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;
  bool _shouldAnimate = false;

  @override
  void initState() {
    super.initState();
    _shouldAnimate = !_animatedMessageIds.contains(widget.messageId);

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    // Gentle GPU-composited fade + very slight upward settle (no shove/bounce).
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.035),
      end: Offset.zero,
    ).animate(curved);
    _fade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.9, curve: Curves.easeOut),
      ),
    );

    final disableMotion = WidgetsBinding
            .instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    if (_shouldAnimate && !disableMotion) {
      _animatedMessageIds.add(widget.messageId);
      _controller.forward();
    } else {
      _animatedMessageIds.add(widget.messageId);
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_shouldAnimate) return widget.child;
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(
        position: _slide,
        child: widget.child,
      ),
    );
  }
}
