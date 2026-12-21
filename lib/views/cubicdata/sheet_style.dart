part of 'sheet_view.dart';

extension _SheetStyle on _SheetEditorViewState {
  Widget _actionChip(BuildContext context, IconData icon, String label,
      VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
              color: Theme.of(context).hintColor.withValues(alpha: 0.3)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 12)),
        ]),
      ),
    );
  }

  Widget _styleBar(
      SmartFile f, SheetData sheet, String addr, bool isDark) {
    final cell = sheet.cells[addr];
    void apply(CellStyle Function(CellStyle) fn) {
      if (cell != null && cell.locked) {
        Get.snackbar('Locked', '$addr is locked.',
            snackPosition: SnackPosition.BOTTOM);
        return;
      }
      final c = sheet.cells.putIfAbsent(addr, () => CellData());
      final cur = c.style ?? const CellStyle();
      c.style = fn(cur);
      if (c.style!.isEmpty) c.style = null;
      _c.saveFile(f, detail: 'Styled $addr');
    }

    Widget swatch(Color color) {
      final hex =
          '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
      final active = cell?.style?.bg?.toUpperCase() == hex;
      return InkWell(
        onTap: () => apply((s) => CellStyle(
            bold: s.bold,
            italic: s.italic,
            underline: s.underline,
            color: s.color,
            bg: active ? null : hex,
            align: s.align,
            fontSize: s.fontSize)),
        child: Container(
          width: 26,
          height: 26,
          margin: const EdgeInsets.only(right: 6),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
                color: active
                    ? Dt.accent
                    : Theme.of(context).hintColor.withValues(alpha: 0.3),
                width: active ? 2 : 1),
          ),
        ),
      );
    }

    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          _styleBtn(context, LucideIcons.bold, cell?.style?.bold ?? false,
              () {
            final b = !(cell?.style?.bold ?? false);
            apply((s) => CellStyle(
                bold: b,
                italic: s.italic,
                underline: s.underline,
                color: s.color,
                bg: s.bg,
                align: s.align,
                fontSize: s.fontSize));
          }),
          _styleBtn(
              context, LucideIcons.italic, cell?.style?.italic ?? false,
              () {
            final v = !(cell?.style?.italic ?? false);
            apply((s) => CellStyle(
                bold: s.bold,
                italic: v,
                underline: s.underline,
                color: s.color,
                bg: s.bg,
                align: s.align,
                fontSize: s.fontSize));
          }),
          _styleBtn(context, LucideIcons.underline,
              cell?.style?.underline ?? false, () {
            final v = !(cell?.style?.underline ?? false);
            apply((s) => CellStyle(
                bold: s.bold,
                italic: s.italic,
                underline: v,
                color: s.color,
                bg: s.bg,
                align: s.align,
                fontSize: s.fontSize));
          }),
          const SizedBox(width: 8),
          for (final c in [
            const Color(0xFFFFEB3B),
            const Color(0xFF4CAF50),
            const Color(0xFF2196F3),
            const Color(0xFFFF9800),
            const Color(0xFFF44336),
            const Color(0xFF252525),
          ])
            swatch(c),
        ]),
      ),
    );
  }

  Widget _styleBtn(
      BuildContext context, IconData icon, bool active, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: active
                ? Dt.accent.withValues(alpha: 0.2)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
                color: Theme.of(context)
                    .hintColor
                    .withValues(alpha: 0.3)),
          ),
          child: Icon(icon,
              size: 15, color: active ? Dt.accent : null),
        ),
      ),
    );
  }

  Color? _parseColor(String? hex) {
    if (hex == null) return null;
    var h = hex.trim();
    if (h.startsWith('#')) h = h.substring(1);
    if (h.length == 6) h = 'FF$h';
    if (h.length != 8) return null;
    final v = int.tryParse(h, radix: 16);
    return v == null ? null : Color(v);
  }
}
