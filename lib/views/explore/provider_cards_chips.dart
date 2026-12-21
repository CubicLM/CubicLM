part of 'provider_cards.dart';

Widget buildModelBadges(BuildContext context, AiModel model) {
  return Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      if (model.isVision)
        badge(context, 'model_filter_vision'.tr, Colors.orange),
      if (_c.isUncensoredModel(model))
        badge(context, 'model_filter_uncensored'.tr, Colors.red),
      if (_c.isImageModel(model)) badge(context, 'Imaging', Colors.purple),
      if (model.template == 'llama3') badge(context, 'Llama 3', Colors.blue),
      if (model.template == 'gemma') badge(context, 'Gemma', Colors.cyan),
    ],
  );
}

Widget companyChip(
  BuildContext context,
  String label,
  IconData icon,
  bool selected,
  VoidCallback onTap,
  bool isDark,
) {
  return InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(20),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: selected
            ? Dt.accent.withValues(alpha: 0.15)
            : (isDark ? Colors.white.withValues(alpha: 0.05) : Dt.pillMuted),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected ? Dt.accent : Colors.transparent,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 13,
            color: selected ? Dt.accent : Theme.of(context).hintColor,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? Dt.accent : Theme.of(context).hintColor,
            ),
          ),
        ],
      ),
    ),
  );
}

Widget badge(BuildContext context, String text, Color color) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: color.withValues(alpha: 0.3), width: 0.5),
    ),
    child: Text(
      text,
      style: GoogleFonts.plusJakartaSans(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        color: color,
      ),
    ),
  );
}

Widget miniFilterChip(
    BuildContext context, String label, bool selected, VoidCallback onTap) {
  return InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color:
            selected ? Dt.accent.withValues(alpha: 0.15) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: selected
              ? Dt.accent.withValues(alpha: 0.4)
              : Theme.of(context).dividerColor.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (selected) ...[
            const Icon(LucideIcons.check, size: 12, color: Dt.accent),
            const SizedBox(width: 4),
          ],
          Text(label,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: selected ? Dt.accent : Theme.of(context).hintColor)),
        ],
      ),
    ),
  );
}

