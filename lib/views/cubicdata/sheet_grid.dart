part of 'sheet_view.dart';

extension _SheetGrid on _SheetEditorViewState {
  Widget _grid(SmartFile f, SheetData sheet, bool isDark) {
    final line = isDark ? Colors.white10 : Dt.hairline;
    _ensureRowCtrls(sheet.rows);

    return Column(children: [
      // Sticky column headers (share the body horizontal controller).
      Row(children: [
        Container(
          width: _SheetEditorViewState._headerWidth,
          height: _SheetEditorViewState._rowHeight,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isDark ? AppColors.surface : const Color(0xFFF1F1F4),
            border: Border(
                right: BorderSide(color: line),
                bottom: BorderSide(color: line)),
          ),
          child: Text('#',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).hintColor)),
        ),
        Expanded(
          child: SingleChildScrollView(
            controller: _hScroll,
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            child: Row(children: [
              for (var c = 0; c < sheet.cols; c++)
                Container(
                  width: _SheetEditorViewState._colWidth,
                  height: _SheetEditorViewState._rowHeight,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color:
                        isDark ? AppColors.surface : const Color(0xFFF1F1F4),
                    border: Border(
                        right: BorderSide(color: line),
                        bottom: BorderSide(color: line)),
                  ),
                  child: Text(idxToColLabel(c),
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).hintColor)),
                ),
            ]),
          ),
        ),
      ]),
      Expanded(
        child: NotificationListener<ScrollNotification>(
          onNotification: _onGridScroll,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Sticky row headers (driven by body vertical scroll).
              SizedBox(
                width: _SheetEditorViewState._headerWidth,
                child: ListView.builder(
                  controller: _vHeadScroll,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: sheet.rows,
                  itemBuilder: (_, r) => Container(
                    height: _SheetEditorViewState._rowHeight,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color:
                          isDark ? AppColors.surface : const Color(0xFFF1F1F4),
                      border:
                          Border(bottom: BorderSide(color: line)),
                    ),
                    child: Text('${r + 1}',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Theme.of(context).hintColor)),
                  ),
                ),
              ),
              // Body rows: one vertical list, each row scrolls horizontally.
              Expanded(
                child: ListView.builder(
                  itemCount: sheet.rows,
                  itemBuilder: (_, r) => SizedBox(
                    height: _SheetEditorViewState._rowHeight,
                    child: ListView.builder(
                      controller: _rowCtrls[r],
                      scrollDirection: Axis.horizontal,
                      itemCount: sheet.cols,
                    itemBuilder: (_, c) => _cell(
                        f,
                        sheet,
                        '${idxToColLabel(c)}${r + 1}',
                        isDark,
                        line),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ]);
  }

  // NOTE: horizontal sync is driven by scroll notifications (see
  // _onGridScroll) — every row keeps its own controller because one
  // controller cannot attach to several scrollables.
  Widget _cell(SmartFile f, SheetData sheet, String addr, bool isDark,
      Color line) {
    final cell = sheet.cells[addr];
    final isSel = _selected == addr;
    final display = _display(sheet, addr);
    final style = cell?.style;
    final locked = cell?.locked ?? false;
    Border border = Border(
        right: BorderSide(color: line), bottom: BorderSide(color: line));
    if (isSel) {
      border = Border.all(color: Dt.accent, width: 2);
    } else if (locked) {
      border = Border(
          right: BorderSide(color: line),
          bottom: BorderSide(color: line),
          left: BorderSide(color: _lockColor(cell!.lockLevel), width: 3));
    }
    return InkWell(
      onTap: () => applyState(() => _onCellTap(sheet, f, addr)),
      child: Container(
        width: _SheetEditorViewState._colWidth,
        height: _SheetEditorViewState._rowHeight,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: _alignOf(style?.align),
        decoration: BoxDecoration(
          color: _parseColor(style?.bg) ??
              (isSel
                  ? Dt.accent.withValues(alpha: 0.08)
                  : Colors.transparent),
          border: border,
        ),
        child: cell != null && cell.isCheckbox
            ? Checkbox(
                value: cell.isChecked,
                activeColor: Dt.accent,
                materialTapTargetSize:
                    MaterialTapTargetSize.shrinkWrap,
                onChanged: (_) =>
                    applyState(() => _onCellTap(sheet, f, addr)),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (locked)
                    Padding(
                      padding: const EdgeInsets.only(right: 3),
                      child: Icon(LucideIcons.lock,
                          size: 10,
                          color: _lockColor(cell!.lockLevel)),
                    ),
                  Flexible(
                    child: Text(
                      display,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: (style?.bold ?? false)
                            ? FontWeight.w700
                            : FontWeight.w400,
                        fontStyle: (style?.italic ?? false)
                            ? FontStyle.italic
                            : FontStyle.normal,
                        decoration: (style?.underline ?? false)
                            ? TextDecoration.underline
                            : TextDecoration.none,
                        color: _parseColor(style?.color) ??
                            (display.startsWith('#')
                                ? AppColors.error
                                : null),
                        fontSize: style?.fontSize ?? 12.5,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Alignment _alignOf(String? a) {
    switch (a) {
      case 'center':
        return Alignment.center;
      case 'right':
        return Alignment.centerRight;
      default:
        return Alignment.centerLeft;
    }
  }

  Color _lockColor(LockLevel l) {
    switch (l) {
      case LockLevel.none:
        return Colors.transparent;
      case LockLevel.soft:
        return Colors.lightBlue;
      case LockLevel.protected:
        return Colors.amber;
      case LockLevel.vault:
        return Colors.orange;
      case LockLevel.permanent:
        return Colors.red;
    }
  }
}
