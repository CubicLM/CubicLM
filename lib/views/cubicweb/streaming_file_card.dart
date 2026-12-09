import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../controllers/agent_controller.dart';
import '../../theme/design_tokens.dart';
import '../../utils/syntax_highlight.dart';
import 'file_card_models.dart';

/// Live streaming file card (read-only highlighted preview
/// while the AI writes). Extracted from file_cards.dart.
/// Live streaming file card: read-only highlighted view of the code
/// AS the AI writes it.
class StreamingFileCard extends StatefulWidget {
  final String path;
  final bool isDark;
  final String themeId;
  const StreamingFileCard(
      {super.key,
      required this.path,
      required this.isDark,
      this.themeId = 'auto'});

  @override
  State<StreamingFileCard> createState() => StreamingFileCardState();
}

class StreamingFileCardState extends State<StreamingFileCard> {
  final _scroll = ScrollController();
  int _shown = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AgentController>();
    return Obx(() {
      final content = c.streamingFiles[widget.path] ?? '';
      if (content.length != _shown) {
        _shown = content.length;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients && _scroll.position.maxScrollExtent > 0) {
            _scroll.jumpTo(_scroll.position.maxScrollExtent);
          }
        });
      }
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: editorThemeById(widget.themeId)?.bg ??
              const Color(0xFF0D0D10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Dt.accent.withValues(alpha: 0.4)),
        ),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(children: [
                Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                        shape: BoxShape.circle, color: Dt.accent)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(widget.path,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.firaCode(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFE0E0E6))),
                ),
                Text('${(content.length / 1024).toStringAsFixed(1)} KB',
                    style: GoogleFonts.firaCode(
                        fontSize: 10, color: const Color(0xFF707076))),
              ]),
              const SizedBox(height: 10),
              Container(
                constraints: const BoxConstraints(maxHeight: 360),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: LineNumberWrapper(
                  content: content,
                  isDark: true,
                  scrollController: _scroll,
                  child: SelectableText.rich(
                    buildHighlightedSpan(highlight(content, widget.path,
                        isDark: true,
                        palette: SyntaxPalette(true,
                            spec: editorThemeById(widget.themeId)))),
                    style: GoogleFonts.firaCode(fontSize: 11.5, height: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(children: [
                const SizedBox(
                  width: 10,
                  height: 10,
                  child: CircularProgressIndicator(strokeWidth: 1.5),
                ),
                const SizedBox(width: 8),
                Text('AI is writing… edits unlock when done',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF707076))),
              ]),
            ]),
      );
    });
  }
}
