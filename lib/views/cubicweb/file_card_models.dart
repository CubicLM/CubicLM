import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// File-card models + line-number wrapper (WebComponent,
/// FileNode, WebTemplate, LineNumberWrapper).
/// File cards + template/component models for the Files pane.
class WebComponent {
  final String name;
  final IconData icon;
  final String prompt;
  const WebComponent(this.name, this.icon, this.prompt);
}
class FileNode {
  final String name;
  final String path;
  final bool isDir;
  final List<FileNode> children;
  bool isExpanded;

  FileNode({
    required this.name,
    required this.path,
    this.isDir = false,
    this.children = const [],
    this.isExpanded = false,
  });
}

class WebTemplate {
  final String name;
  final IconData icon;
  final String desc;
  final String prompt;
  final String framework;
  const WebTemplate(
      this.name, this.icon, this.desc, this.prompt, this.framework);
}

/// A wrapper that adds VS Code style line numbers to the left of its child.
class LineNumberWrapper extends StatelessWidget {
  final String content;
  final Widget child;
  final bool isDark;
  final double fontSize;
  final ScrollController? scrollController;

  /// First displayed line number (for tail previews of long files).
  final int startLine;

  const LineNumberWrapper({
    super.key,
    required this.content,
    required this.child,
    required this.isDark,
    this.fontSize = 12,
    this.scrollController,
    this.startLine = 1,
  });

  @override
  Widget build(BuildContext context) {
    final lines = content.split('\n');
    final lineCount = lines.length;
    final lineDigits = lineCount.toString().length;
    final gutterWidth = (lineDigits * 8.0) + 32.0; // More room for numbers
    
    return SingleChildScrollView(
      controller: scrollController,
      scrollDirection: Axis.vertical,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Line Numbers column (Sticky-ish)
          Container(
            width: gutterWidth,
            padding: const EdgeInsets.only(top: 12, right: 12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F0F14) : Colors.black.withValues(alpha: 0.03),
              border: Border(right: BorderSide(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(lineCount, (i) {
                return SizedBox(
                  height: fontSize * 1.5, // Match line height (1.5)
                  child: Text(
                    '${startLine + i}',
                    style: GoogleFonts.firaCode(
                      fontSize: fontSize * 0.85,
                      fontWeight: FontWeight.w500,
                      color: isDark ? Colors.white24 : Colors.black26,
                    ),
                  ),
                );
              }),
            ),
          ),
          // Code content with horizontal scroll
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), // More padding
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}
