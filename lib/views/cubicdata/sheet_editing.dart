part of 'sheet_view.dart';

extension _SheetEditing on _SheetEditorViewState {
  /// Keeps one controller per body row; all rows share identical widths
  /// so a single offset fits every list.
  void _ensureRowCtrls(int n) {
    while (_rowCtrls.length < n) {
      _rowCtrls.add(ScrollController());
    }
    while (_rowCtrls.length > n) {
      _rowCtrls.removeLast().dispose();
    }
  }

  /// Syncs sticky headers with the body: horizontal scrolls drive the
  /// column header + every row; vertical scrolls drive the row headers.
  /// Axis (not depth) distinguishes them, so nesting changes can't break it.
  bool _onGridScroll(ScrollNotification note) {
    if (_syncingScroll) return false;
    if (note is! ScrollUpdateNotification) return false;
    _syncingScroll = true;
    try {
      if (note.metrics.axis == Axis.horizontal) {
        final off = note.metrics.pixels;
        if (_hScroll.hasClients) _hScroll.jumpTo(off);
        for (final c in _rowCtrls) {
          if (c.hasClients) c.jumpTo(off);
        }
      } else {
        final off = note.metrics.pixels;
        if (_vHeadScroll.hasClients) _vHeadScroll.jumpTo(off);
      }
    } catch (_) {
      // Controllers mid-attach during first layout — next scroll syncs.
    } finally {
      _syncingScroll = false;
    }
    return false;
  }

  String _display(SheetData sheet, String addr) {
    final cell = sheet.cells[addr];
    if (cell == null) return '';
    if (cell.isCheckbox) return cell.isChecked ? 'TRUE' : 'FALSE';
    if (cell.formula != null && cell.formula!.startsWith('=')) {
      return evaluateFormula(cell.formula!, _file!.sheets!, sheet.id, {});
    }
    return cell.value;
  }

  void _select(String addr) {
    applyState(() => _selected = addr);
    final cell = _sheet?.cells[addr];
    _formulaCtrl.text = cell?.formula ?? cell?.value ?? '';
  }

  void _saveCell(String raw) {
    final f = _file;
    final sheet = _sheet;
    final addr = _selected;
    if (f == null || sheet == null || addr == null) return;
    final cell = sheet.cells[addr];
    if (cell != null && cell.locked) {
      Get.snackbar('Locked', '$addr is locked — unlock it first.',
          snackPosition: SnackPosition.BOTTOM,
          duration: const Duration(seconds: 2));
      return;
    }
    final text = raw.trim();
    final now = DateTime.now().millisecondsSinceEpoch;
    if (text.isEmpty) {
      if (cell != null) {
        cell.history ??= [];
        cell.history!.add(CellHistoryEntry(
            timestamp: now,
            user: 'You',
            oldValue: cell.value,
            newValue: '',
            oldFormula: cell.formula,
            newFormula: null));
        cell.value = '';
        cell.formula = null;
      }
    } else if (text.startsWith('=')) {
      final err = detectFormulaError(text);
      if (err != null) {
        Get.snackbar('Formula issue', err,
            snackPosition: SnackPosition.BOTTOM,
            duration: const Duration(seconds: 2));
      }
      final c = sheet.cells.putIfAbsent(addr, () => CellData());
      c.history ??= [];
      c.history!.add(CellHistoryEntry(
          timestamp: now,
          user: 'You',
          oldValue: c.value,
          newValue: '',
          oldFormula: c.formula,
          newFormula: text));
      c.formula = text;
      c.value = '';
    } else {
      final c = sheet.cells.putIfAbsent(addr, () => CellData());
      c.history ??= [];
      c.history!.add(CellHistoryEntry(
          timestamp: now,
          user: 'You',
          oldValue: c.value,
          newValue: text,
          oldFormula: c.formula,
          newFormula: null));
      c.value = text;
      c.formula = null;
    }
    _c.saveFile(f, detail: 'Edited $addr');
  }

  void _onCellTap(SheetData sheet, SmartFile f, String addr) {
    final cell = sheet.cells[addr];
    if (cell != null && cell.locked) {
      if (_unlockMode) {
        _unlockFlow(f, sheet, addr, cell);
      } else {
        _select(addr);
        Get.snackbar(
            'Locked ($addr)', 'Turn on Unlock mode (header) to unlock it.',
            snackPosition: SnackPosition.BOTTOM,
            duration: const Duration(seconds: 2));
      }
      return;
    }
    if (cell != null && cell.isCheckbox) {
      cell.isChecked = !cell.isChecked;
      _c.saveFile(f, detail: 'Toggled $addr');
      _select(addr);
      return;
    }
    _select(addr);
  }

  // ── Lock / unlock ──


  // ── Copy ──

  void _copySheet(SmartFile f, SheetData sheet, String addr) {
    final cell = sheet.cells[addr];
    final display = _display(sheet, addr);
    Get.bottomSheet(
      SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _copyOption(f, addr, 'Plain text', display, display),
              _copyOption(f, addr, 'Formula',
                  cell?.formula ?? display, cell?.formula ?? display),
              _copyOption(f, addr, 'Markdown', '|$addr|$display|',
                  '|$addr|$display|'),
              _copyOption(
                  f,
                  addr,
                  'JSON',
                  '{"cell":"$addr"}',
                  '{"cell":"$addr","value":"${cell?.value ?? ''}","formula":"${cell?.formula ?? ''}","lock":${cell?.lockLevel.index ?? 0}}'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _copyOption(SmartFile f, String addr, String label, String shown,
      String raw) {
    return ListTile(
      dense: true,
      leading: const Icon(LucideIcons.copy, size: 18),
      title: Text(label, style: const TextStyle(fontSize: 14)),
      subtitle: Text(shown,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11)),
      onTap: () async {
        Get.back();
        await Clipboard.setData(ClipboardData(text: raw));
        _c.pushClipboard(
            content: raw,
            type: label,
            cellAddress: addr,
            fileName: f.name);
        _c.log('copy', 'Copied $addr ($label)',
            fileId: f.id, fileName: f.name);
        Get.snackbar('Copied', '$addr ($label)',
            snackPosition: SnackPosition.BOTTOM,
            duration: const Duration(seconds: 2));
      },
    );
  }

  // ── Notes + history ──

  void _notesSheet(SmartFile f, SheetData sheet, String addr) {
    final cell = sheet.cells[addr];
    if (cell != null && cell.locked) {
      Get.snackbar('Locked', '$addr is locked.',
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    _noteCtrl.text = cell?.note ?? '';
    Get.bottomSheet(
      SafeArea(
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Notes — $addr',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 8),
                TextField(
                  controller: _noteCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'Add a note…',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (v) {
                    final c =
                        sheet.cells.putIfAbsent(addr, () => CellData());
                    c.note = v.isEmpty ? null : v;
                    _c.saveFile(f, detail: 'Noted $addr');
                  },
                ),
                const SizedBox(height: 12),
                Text('History',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w800, fontSize: 13)),
                const SizedBox(height: 4),
                if (cell?.history == null || cell!.history!.isEmpty)
                  const Text('No edits yet.',
                      style: TextStyle(fontSize: 12))
                else
                  for (final h in cell.history!.reversed.take(20))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                          '"${h.oldValue}" → "${h.newValue}"${h.newFormula != null ? ' (${h.newFormula})' : ''}',
                          style: const TextStyle(fontSize: 12)),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
