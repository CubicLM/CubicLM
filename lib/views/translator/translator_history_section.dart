import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/translator_controller.dart';
import '../../theme/design_tokens.dart';
import 'translator_script_font.dart';

/// Favorites + recent history list under the translation. Tap an entry
/// to load it back; star toggles favorite; trash deletes. Stored
/// locally in Hive (no cloud sync).
class TranslatorHistorySection extends StatelessWidget {
  final TranslatorController c;
  const TranslatorHistorySection({super.key, required this.c});

  Widget _item(BuildContext context, TranslatorHistoryItem item,
      {required bool isFavorite}) {
    final hint = Theme.of(context).hintColor;
    final rtlOut = translatorIsRtl(item.targetId);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.6)),
      ),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        title: Text(
          item.sourceText,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.plusJakartaSans(fontSize: 13),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Directionality(
                textDirection:
                    rtlOut ? TextDirection.rtl : TextDirection.ltr,
                child: Text(
                  item.translation,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: translatorTextStyle(
                    context,
                    langId: item.targetId,
                    text: item.translation,
                    fontSize: 13,
                    color: Dt.accent,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${TranslatorController.labelOf(item.sourceId)} → '
                '${TranslatorController.labelOf(item.targetId)}'
                '${item.tone != 'natural' ? ' · ${item.tone}' : ''}',
                style: GoogleFonts.plusJakartaSans(fontSize: 11, color: hint),
              ),
            ],
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: isFavorite ? 'Remove favorite' : 'Add favorite',
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              padding: EdgeInsets.zero,
              icon: Icon(LucideIcons.star,
                  size: 17, color: isFavorite ? Dt.accent : hint),
              onPressed: () => isFavorite
                  ? c.deleteFavorite(item)
                  : c.toggleFavorite(item),
            ),
            IconButton(
              tooltip: isFavorite ? 'Delete favorite' : 'Delete from history',
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              padding: EdgeInsets.zero,
              icon: Icon(LucideIcons.trash2, size: 16, color: hint),
              onPressed: () => isFavorite
                  ? c.deleteFavorite(item)
                  : c.deleteHistoryItem(item),
            ),
          ],
        ),
        onTap: () => c.loadHistoryItem(item),
      ),
    );
  }

  Widget _header(BuildContext context, String title, VoidCallback? onClear) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Row(
        children: [
          Text(title,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: Theme.of(context).hintColor)),
          const Spacer(),
          if (onClear != null)
            TextButton(
              onPressed: onClear,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text('Clear',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Dt.accent)),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final favs = c.favorites.toList();
      final hist = c.history.toList();
      if (favs.isEmpty && hist.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (favs.isNotEmpty) ...[
            _header(context, 'FAVORITES', null),
            ...favs.map((i) => _item(context, i, isFavorite: true)),
          ],
          if (hist.isNotEmpty) ...[
            _header(context, 'RECENT TRANSLATIONS', c.clearHistory),
            ...hist
                .take(20)
                .map((i) => _item(context, i,
                    isFavorite: c.isFavoriteKey(i.key))),
          ],
        ],
      );
    });
  }
}
