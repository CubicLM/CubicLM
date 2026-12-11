import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/translator_controller.dart';
import '../../theme/design_tokens.dart';
import 'translator_script_font.dart';

class _Turn {
  final String text;
  final String langId;
  final bool fromLeft;
  const _Turn(this.text, this.langId, this.fromLeft);
}

/// Conversation mode: two people, two languages. Pick a side, speak or
/// type, and the message is translated to the other side's language.
/// Tap a bubble to hear it, or to load it as the next message.
class TranslatorConversationView extends StatefulWidget {
  const TranslatorConversationView({super.key});

  @override
  State<TranslatorConversationView> createState() =>
      _TranslatorConversationViewState();
}

class _TranslatorConversationViewState
    extends State<TranslatorConversationView> {
  late final TranslatorController c;
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_Turn> _turns = [];
  bool _sideLeft = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    c = Get.find<TranslatorController>();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String get _leftLang =>
      c.effectiveSourceId == 'auto' ? 'en' : c.effectiveSourceId;
  String get _rightLang => c.targetId.value;

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _busy) return;
    final src = _sideLeft ? _leftLang : _rightLang;
    final tgt = _sideLeft ? _rightLang : _leftLang;
    if (src == tgt) {
      Get.snackbar('Same language',
          'Both sides are ${TranslatorController.labelOf(src)}. Change the pair in CubicTranslator first.',
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    setState(() => _busy = true);
    try {
      final translated = await c.translateText(
        text: text,
        sourceId: src,
        targetId: tgt,
        tone: c.toneId.value,
      );
      if (!mounted) return;
      setState(() {
        _turns.add(_Turn(text, src, _sideLeft));
        _turns.add(_Turn(translated, tgt, !_sideLeft));
        _busy = false;
      });
      _input.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(_scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      Get.snackbar('Translation failed',
          e.toString().replaceFirst('Exception: ', ''),
          snackPosition: SnackPosition.BOTTOM);
    }
  }

  Widget _bubble(_Turn turn) {
    final isLeft = turn.fromLeft;
    final align = isLeft ? Alignment.centerLeft : Alignment.centerRight;
    return Align(
      alignment: align,
      child: GestureDetector(
        onTap: () {
          setState(() {
            _sideLeft = turn.fromLeft;
            _input.text = turn.text;
          });
        },
        child: Container(
          constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.78),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: isLeft
                ? Theme.of(context).cardColor
                : Dt.accent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: Theme.of(context).dividerColor.withValues(alpha: 0.6)),
          ),
          child: Column(
            crossAxisAlignment:
                isLeft ? CrossAxisAlignment.start : CrossAxisAlignment.end,
            children: [
              Directionality(
                textDirection: translatorIsRtl(turn.langId)
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                child: Text(
                  turn.text,
                  style: translatorTextStyle(
                    context,
                    langId: turn.langId,
                    text: turn.text,
                    fontSize: 14.5,
                    height: 1.45,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(TranslatorController.labelOf(turn.langId),
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).hintColor)),
                  const SizedBox(width: 4),
                  InkWell(
                    onTap: () => c.speakText(turn.text, turn.langId),
                    child: Icon(LucideIcons.volume2,
                        size: 14, color: Theme.of(context).hintColor),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Conversation',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 16, fontWeight: FontWeight.w800)),
            Obx(() => Text(
                  '${TranslatorController.labelOf(_leftLang)} ↔ '
                  '${TranslatorController.labelOf(_rightLang)}',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5, color: Theme.of(context).hintColor),
                )),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _turns.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Pick a side below, type or speak, and the message '
                        'appears in both languages.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5,
                            height: 1.5,
                            color: Theme.of(context).hintColor),
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.all(16),
                    itemCount: _turns.length,
                    itemBuilder: (_, i) => _bubble(_turns[i]),
                  ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              border: Border(
                  top: BorderSide(
                      color: Theme.of(context)
                          .dividerColor
                          .withValues(alpha: 0.6))),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _sideChip(
                        selected: _sideLeft,
                        label: TranslatorController.labelOf(_leftLang),
                        onTap: () => setState(() => _sideLeft = true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _sideChip(
                        selected: !_sideLeft,
                        label: TranslatorController.labelOf(_rightLang),
                        onTap: () => setState(() => _sideLeft = false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _input,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(
                          hintText: _sideLeft
                              ? 'Message in ${TranslatorController.labelOf(_leftLang)}…'
                              : 'Message in ${TranslatorController.labelOf(_rightLang)}…',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (_busy)
                      const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      FilledButton(
                        onPressed: _send,
                        style: FilledButton.styleFrom(
                          backgroundColor: Dt.accent,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                        ),
                        child: const Icon(LucideIcons.send, size: 17),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sideChip(
      {required bool selected,
      required String label,
      required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? Dt.accent.withValues(alpha: 0.14)
              : Theme.of(context).dividerColor.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? Dt.accent.withValues(alpha: 0.5)
                : Colors.transparent,
          ),
        ),
        child: Text(label,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: selected ? Dt.accent : Theme.of(context).hintColor)),
      ),
    );
  }
}
