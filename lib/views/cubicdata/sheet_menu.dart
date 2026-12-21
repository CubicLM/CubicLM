part of 'sheet_view.dart';

extension _SheetMenu on _SheetEditorViewState {
  void _sheetMenu(SmartFile f, String action) {
    final sheets = f.sheets ?? [];
    if (action == 'add') {
      final n = sheets.length + 1;
      final s = SheetData(
          id: CubicDataController.newId('sh_'), name: 'Sheet$n');
      f.sheets = [...sheets, s];
      f.activeSheetId = s.id;
      _c.saveFile(f, detail: 'Added ${s.name}');
      applyState(() {
        _selected = null;
      });
      _formulaCtrl.clear();
      return;
    }
    final sheet = _sheet;
    if (sheet == null) return;
    if (action == 'duplicate') {
      final copy = SheetData(
        id: CubicDataController.newId('sh_'),
        name: '${sheet.name} (Copy)',
        rows: sheet.rows,
        cols: sheet.cols,
        cells: {
          for (final e in sheet.cells.entries)
            e.key: CellData.fromJson(e.value.toJson())
        },
        frozenRows: sheet.frozenRows,
        frozenCols: sheet.frozenCols,
      );
      f.sheets = [...sheets, copy];
      f.activeSheetId = copy.id;
      _c.saveFile(f, detail: 'Duplicated ${sheet.name}');
      return;
    }
    if (action == 'delete') {
      if (sheets.length <= 1) {
        Get.snackbar('Keep one sheet',
            'A spreadsheet needs at least one sheet.',
            snackPosition: SnackPosition.BOTTOM);
        return;
      }
      Get.dialog(AlertDialog(
        title: Text('Delete ${sheet.name}?'),
        content: const Text('Cells in this sheet will be lost.'),
        actions: [
          TextButton(
              onPressed: () => Get.back(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              f.sheets = sheets.where((s) => s.id != sheet.id).toList();
              f.activeSheetId = f.sheets!.first.id;
              applyState(() => _selected = null);
              _formulaCtrl.clear();
              _c.saveFile(f, detail: 'Deleted ${sheet.name}');
              Get.back();
            },
            child: const Text('Delete'),
          ),
        ],
      ));
    }
  }
}
