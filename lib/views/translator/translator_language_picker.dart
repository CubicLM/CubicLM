import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/translator_controller.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/app_ui.dart';
import 'translator_script_font.dart';

/// Searchable language picker (bottom sheet) — replaces the plain
/// dropdowns: search by English name, native name or code; recent
/// languages first; current selection checked. Picking the opposite
/// side's language swaps the pair (handled by the controller setters).
Future<void> showTranslatorLanguagePicker(
  BuildContext context,
  TranslatorController c, {
  required bool isSource,
}) {
  return showAppBottomSheet<void>(
    context,
    builder: (_) => _TranslatorLanguagePicker(c: c, isSource: isSource),
  );
}

class _TranslatorLanguagePicker extends StatefulWidget {
  final TranslatorController c;
  final bool isSource;
  const _TranslatorLanguagePicker({required this.c, required this.isSource});

  @override
  State<_TranslatorLanguagePicker> createState() =>
      _TranslatorLanguagePickerState();
}

class _TranslatorLanguagePickerState
    extends State<_TranslatorLanguagePicker> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _matches(TranslatorLanguage l) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return l.label.toLowerCase().contains(q) ||
        l.nativeName.toLowerCase().contains(q) ||
        l.id.toLowerCase() == q;
  }

  void _pick(String id) {
    if (widget.isSource) {
      widget.c.setSource(id);
    } else {
      widget.c.setTarget(id);
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.72,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Text(
              widget.isSource ? 'From' : 'To',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              controller: _searchCtrl,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Search languages…',
                prefixIcon: const Icon(LucideIcons.search, size: 17),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Obx(() {
              final current =
                  widget.isSource ? c.sourceId.value : c.targetId.value;
              final opposite = widget.isSource
                  ? c.targetId.value
                  : c.effectiveSourceId;
              // Touch detected for the Auto subtitle.
              final detected = c.detectedId.value;

              Widget langRow(TranslatorLanguage l) {
                final isCurrent = l.id == current;
                final isOpposite = l.id == opposite && !isCurrent;
                return ListTile(
                  dense: true,
                  leading: Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isCurrent
                          ? Dt.accent.withValues(alpha: 0.12)
                          : Theme.of(context)
                              .dividerColor
                              .withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      l.id.toUpperCase(),
                      style: GoogleFonts.firaCode(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: isCurrent ? Dt.accent : null,
                      ),
                    ),
                  ),
                  title: Text(
                    l.label,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight:
                          isCurrent ? FontWeight.w800 : FontWeight.w600,
                      color: isOpposite
                          ? Theme.of(context).hintColor
                          : Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  subtitle: l.nativeName.isEmpty || l.nativeName == l.label
                      ? null
                      : Text(l.nativeName,
                          style: translatorTextStyle(context,
                              langId: l.id,
                              text: l.nativeName,
                              fontSize: 12)),
                  trailing: isCurrent
                      ? const Icon(LucideIcons.check,
                          size: 18, color: Dt.accent)
                      : isOpposite
                          ? Tooltip(
                              message: 'Tap to swap languages',
                              child: Icon(LucideIcons.arrowLeftRight,
                                  size: 16,
                                  color: Theme.of(context).hintColor),
                            )
                          : null,
                  onTap: () => _pick(l.id),
                );
              }

              final items = <Widget>[];
              if (widget.isSource &&
                  (_query.isEmpty ||
                      'auto detect'.contains(_query.toLowerCase()))) {
                items.add(ListTile(
                  dense: true,
                  leading: Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: current == 'auto'
                          ? Dt.accent.withValues(alpha: 0.12)
                          : Theme.of(context)
                              .dividerColor
                              .withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(LucideIcons.sparkles,
                        size: 17, color: current == 'auto' ? Dt.accent : null),
                  ),
                  title: Text('Auto-detect',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: current == 'auto'
                              ? FontWeight.w800
                              : FontWeight.w600)),
                  subtitle: Text(
                    detected.isNotEmpty
                        ? 'Detected: ${TranslatorController.labelOf(detected)}'
                        : 'Detect the language of the text',
                    style: GoogleFonts.plusJakartaSans(fontSize: 12),
                  ),
                  trailing: current == 'auto'
                      ? const Icon(LucideIcons.check,
                          size: 18, color: Dt.accent)
                      : null,
                  onTap: () => _pick('auto'),
                ));
              }

              TranslatorLanguage? byId(String id) {
                for (final l in TranslatorController.languages) {
                  if (l.id == id) return l;
                }
                return null;
              }

              final recentFiltered = _query.isEmpty
                  ? c.recentLangIds
                      .where((id) => id != current && id != 'auto')
                      .map(byId)
                      .whereType<TranslatorLanguage>()
                      .toList()
                  : <TranslatorLanguage>[];
              if (recentFiltered.isNotEmpty) {
                items.add(Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 2),
                  child: Text('RECENT',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: Theme.of(context).hintColor)),
                ));
                items.addAll(recentFiltered.map(langRow));
              }

              final all = TranslatorController.languages.where(_matches);
              items.addAll(all.map(langRow));
              return ListView(padding: EdgeInsets.zero, children: items);
            }),
          ),
        ],
      ),
    );
  }
}
