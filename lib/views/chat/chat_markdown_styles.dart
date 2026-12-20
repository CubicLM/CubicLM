import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_markdown_latex/flutter_markdown_latex.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:google_fonts/google_fonts.dart';

import '../../core/colors.dart';
import '../../theme/design_tokens.dart';

/// Markdown styles + parsed-widget cache for chat streaming/final bubbles.
/// Extracted from views/chat_view.dart — behavior unchanged.
class ChatMarkdownStyles {
  ChatMarkdownStyles._();

  static final md.ExtensionSet eliteExtensionSet = md.ExtensionSet(
    [
      ...md.ExtensionSet.gitHubFlavored.blockSyntaxes,
      LatexBlockSyntax(),
    ],
    [
      ...md.ExtensionSet.gitHubFlavored.inlineSyntaxes,
      LatexInlineSyntax(),
    ],
  );

  static final Map<int, MarkdownStyleSheet> _streamCache = {};
  static final Map<int, MarkdownStyleSheet> _thoughtCache = {};

  static int _key(BuildContext c, bool isDark) =>
      Object.hash(isDark, Theme.of(c).hashCode);

  static MarkdownStyleSheet streamStyle(BuildContext c, bool isDark) {
    final key = _key(c, isDark);
    return _streamCache.putIfAbsent(key, () => _buildStreamStyle(c, isDark));
  }

  static MarkdownStyleSheet thoughtStyle(BuildContext c, bool isDark) {
    final key = _key(c, isDark);
    return _thoughtCache.putIfAbsent(
        key, () => _buildThoughtStyle(c, isDark));
  }

  /// Cache of already-parsed completed streaming markdown. Returning the
  /// identical widget instance on later rebuilds lets Flutter skip the
  /// re-parse of the completed prefix on every streaming tick.
  static final Map<String, Widget> _widgetCache = {};

  static Widget cachedStreamingMarkdown(
      BuildContext c, bool isDark, String data) {
    if (data.isEmpty) return const SizedBox.shrink();
    final key = '${_key(c, isDark)}|$data';
    final hit = _widgetCache[key];
    if (hit != null) return hit;
    if (_widgetCache.length >= 64) _widgetCache.clear();
    final widget = MarkdownBody(
      data: data,
      selectable: true,
      styleSheet: streamStyle(c, isDark),
      builders: {
        'latex': LatexElementBuilder(
          textStyle: streamStyle(c, isDark).p,
        ),
      },
      extensionSet: eliteExtensionSet,
    );
    _widgetCache[key] = widget;
    return widget;
  }

  static MarkdownStyleSheet _buildStreamStyle(BuildContext c, bool isDark) {
    final clr = isDark ? AppColors.textPrimary : Dt.textPrimary;
    final muted = isDark ? AppColors.textSecondary : Dt.textSecondary;
    final base =
        GoogleFonts.sourceSerif4(fontSize: 15.5, color: clr, height: 1.6);
    return MarkdownStyleSheet.fromTheme(Theme.of(c)).copyWith(
        p: base,
        pPadding: const EdgeInsets.only(bottom: 12),
        h1: base.copyWith(
            fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5),
        h2: base.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
        h3: base.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
        strong: base.copyWith(fontWeight: FontWeight.w700),
        em: base.copyWith(fontStyle: FontStyle.italic),
        listBullet: base,
        listIndent: 24,
        blockquote: base.copyWith(color: muted, fontSize: 14),
        blockquoteDecoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.03)
              : Colors.black.withValues(alpha: 0.03),
          border: Border(
              left: BorderSide(color: Theme.of(c).primaryColor, width: 3)),
          borderRadius:
              const BorderRadius.horizontal(right: Radius.circular(8)),
        ),
        blockquotePadding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        code: GoogleFonts.firaCode(fontSize: 13, color: clr),
        codeblockDecoration: const BoxDecoration(),
        codeblockPadding: EdgeInsets.zero);
  }

  static MarkdownStyleSheet _buildThoughtStyle(BuildContext c, bool isDark) {
    final muted = Theme.of(c).hintColor;
    final base = GoogleFonts.plusJakartaSans(
        fontSize: 13, color: muted, height: 1.5, fontWeight: FontWeight.w500);
    final codeBg = isDark ? AppColors.surfaceLight : Dt.hairline;
    return MarkdownStyleSheet.fromTheme(Theme.of(c)).copyWith(
        p: base,
        strong: base.copyWith(fontWeight: FontWeight.w700),
        em: base.copyWith(fontStyle: FontStyle.italic),
        listBullet: base,
        code: GoogleFonts.firaCode(
            fontSize: 11, color: muted, backgroundColor: codeBg),
        codeblockDecoration: BoxDecoration(
            color: codeBg, borderRadius: BorderRadius.circular(10)));
  }
}
