import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../controllers/slide_deck_controller.dart';
import '../../core/colors.dart';
import '../../theme/design_tokens.dart';
import '../../utils/slide_deck.dart';

class SlideOutlineView extends StatelessWidget {
  final SlideDeckController c = Get.find<SlideDeckController>();

  SlideOutlineView({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                'Presentation Outline',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: () => c.showingOutline.value = false,
                icon: const Icon(LucideIcons.x),
              ),
            ],
          ),
          const Divider(),
          Expanded(
            child: Obx(() => ListView.builder(
                  itemCount: c.outline.length,
                  itemBuilder: (context, index) {
                    final item = c.outline[index];
                    return _outlineItem(context, isDark, index, item);
                  },
                )),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: c.generating.value
                  ? null
                  : () => c.outline.add(SlideOutline(
                      title: 'New card', layout: 'bullets')),
              icon: const Icon(LucideIcons.plus, size: 15),
              label: const Text('Add card'),
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: c.generating.value ? null : c.generateFromOutline,
              icon: const Icon(LucideIcons.presentation),
              label: const Text('Generate Full Deck'),
              style: FilledButton.styleFrom(
                backgroundColor: Dt.accent,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _outlineItem(
      BuildContext context, bool isDark, int index, SlideOutline item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.03)
            : Dt.pillMuted.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.07) : Dt.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: Dt.accent,
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.title,
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(LucideIcons.chevronUp, size: 14),
                tooltip: 'Move up',
                onPressed: index == 0
                    ? null
                    : () {
                        final it = c.outline.removeAt(index);
                        c.outline.insert(index - 1, it);
                        c.outline.refresh();
                      },
              ),
              IconButton(
                icon: const Icon(LucideIcons.chevronDown, size: 14),
                tooltip: 'Move down',
                onPressed: index >= c.outline.length - 1
                    ? null
                    : () {
                        final it = c.outline.removeAt(index);
                        c.outline.insert(index + 1, it);
                        c.outline.refresh();
                      },
              ),
              IconButton(
                icon: const Icon(LucideIcons.pencil, size: 14),
                onPressed: () => _editOutlineItem(context, isDark, index, item),
              ),
              IconButton(
                icon: const Icon(LucideIcons.trash2, size: 14, color: AppColors.error),
                onPressed: () => c.outline.removeAt(index),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 32),
            child: Text(
              item.description,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).hintColor,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 32, top: 6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Dt.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Dt.accent.withValues(alpha: 0.3)),
              ),
              child: Text(
                Slide.normLayout(item.layout),
                style: GoogleFonts.firaCode(
                    fontSize: 10, fontWeight: FontWeight.w600, color: Dt.accent),
              ),
            ),
          ),
          if (item.keyPoints.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 32, top: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: item.keyPoints
                    .map((p) => Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Dt.accent.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            p,
                            style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Dt.accent),
                          ),
                        ))
                    .toList(),
              ),
            ),
        ],
      ),
    );
  }

  void _editOutlineItem(
      BuildContext context, bool isDark, int index, SlideOutline item) {
    final titleCtrl = TextEditingController(text: item.title);
    final descCtrl = TextEditingController(text: item.description);
    final intentCtrl = TextEditingController(text: item.intent);
    final imageCtrl = TextEditingController(text: item.imageQuery);
    final pointsCtrl = TextEditingController(text: item.keyPoints.join('\n'));
    var selectedLayout = Slide.normLayout(item.layout);
    const layouts = [
      'cover', 'section', 'bullets', 'icongrid', 'bignumber', 'split',
      'fullimage', 'quote', 'stats', 'chart', 'table', 'timeline',
      'process', 'comparison', 'summary',
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: isDark ? AppColors.surface : Colors.white,
          title: const Text('Edit Slide Outline'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
                TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description')),
                TextField(controller: intentCtrl, decoration: const InputDecoration(labelText: 'Intent (what this card must achieve)')),
                TextField(controller: imageCtrl, decoration: const InputDecoration(labelText: 'Image query (visuals for this card)')),
                TextField(
                  controller: pointsCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Key Points (one per line)'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedLayout,
                  isDense: true,
                  decoration: const InputDecoration(labelText: 'Layout'),
                  items: [
                    for (final l in layouts)
                      DropdownMenuItem(value: l, child: Text(l)),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedLayout = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            TextButton(
              onPressed: () {
                c.outline[index] = SlideOutline(
                  title: titleCtrl.text,
                  description: descCtrl.text,
                  intent: intentCtrl.text,
                  imageQuery: imageCtrl.text,
                  keyPoints: pointsCtrl.text.split('\n').where((s) => s.trim().isNotEmpty).toList(),
                  layout: selectedLayout,
                );
                c.outline.refresh();
                Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
