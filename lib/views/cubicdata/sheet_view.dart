/// CubicDataSheet spreadsheet editor: grid, formula bar, per-cell
/// copy/lock/note/style actions, sheets tabs, notes+history drawer.
///
/// Personal on-device space: no database, no sharing. Every mutation
/// goes through [CubicDataController.saveFile] (debounced vault persist).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../services/cubicdata/controller.dart';
import '../../services/cubicdata/formulas.dart';
import '../../services/app_log_service.dart';
import '../../services/cubicdata/models.dart';
import '../../core/colors.dart';
import '../../theme/design_tokens.dart';

part 'sheet_editing.dart';
part 'sheet_grid.dart';
part 'sheet_locking.dart';
part 'sheet_menu.dart';
part 'sheet_style.dart';

class SheetEditorView extends StatefulWidget {
  final String fileId;
  const SheetEditorView({super.key, required this.fileId});

  @override
  State<SheetEditorView> createState() => _SheetEditorViewState();
}

class _SheetEditorViewState extends State<SheetEditorView> {
  CubicDataController get _c {
    try {
      return Get.find<CubicDataController>();
    } catch (_) {
      return Get.put(CubicDataController());
    }
  }

  String? _selected;
  bool _unlockMode = false;
  bool _showStyles = false;
  final _hScroll = ScrollController();
  final _vHeadScroll = ScrollController();
  final List<ScrollController> _rowCtrls = [];
  bool _syncingScroll = false;
  final _formulaCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  static const _colWidth = 88.0;
  static const _rowHeight = 42.0;
  static const _headerWidth = 40.0;

  @override
  void initState() {
    super.initState();
    AppLogService.trackScreen('DataSheet Sheet');
  }

  @override
  void dispose() {
    AppLogService.untrackScreen('DataSheet Sheet');
    _hScroll.dispose();
    _vHeadScroll.dispose();
    for (final c in _rowCtrls) {
      c.dispose();
    }
    _formulaCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  SmartFile? get _file => _c.byId(widget.fileId);

  SheetData? get _sheet {
    final f = _file;
    if (f == null || f.sheets == null || f.sheets!.isEmpty) return null;
    for (final s in f.sheets!) {
      if (s.id == f.activeSheetId) return s;
    }
    return f.sheets!.first;
  }



  // ── Build ──

  /// Rebuild trigger for part-file extensions (setState is @protected).
  void applyState(VoidCallback fn) => setState(fn);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Builder, not Obx: this tree reads plain getters/fields only
    // (setState drives updates) — an empty Obx only spams the logs.
    return Builder(builder: (_) {
      final f = _file;
      if (f == null) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: Text('File not found.')),
        );
      }
      final sheet = _sheet;
      if (sheet == null) {
        return Scaffold(
          appBar: AppBar(title: Text(f.name)),
          body: const Center(child: Text('No sheets yet.')),
        );
      }
      final sel = _selected;
      final selCell = sel != null ? sheet.cells[sel] : null;
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          title: Text(f.name,
              style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w800, fontSize: 17)),
          actions: [
            IconButton(
              tooltip: _unlockMode ? 'Unlock mode ON' : 'Unlock mode',
              icon: Icon(
                  _unlockMode ? LucideIcons.unlock : LucideIcons.lock,
                  color: _unlockMode ? Dt.accent : null),
              onPressed: () =>
                  setState(() => _unlockMode = !_unlockMode),
            ),
            PopupMenuButton<String>(
              onSelected: (v) => _sheetMenu(f, v),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'add', child: Text('Add sheet')),
                PopupMenuItem(
                    value: 'duplicate', child: Text('Duplicate sheet')),
                PopupMenuItem(value: 'delete', child: Text('Delete sheet')),
              ],
            ),
          ],
        ),
        body: Column(children: [
          // Formula bar: ADDR | input.
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              border: Border(
                  bottom: BorderSide(
                      color: isDark ? Colors.white10 : Dt.hairline)),
            ),
            child: Row(children: [
              Container(
                width: 52,
                padding: const EdgeInsets.symmetric(vertical: 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Dt.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(sel ?? '—',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: Dt.accent)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _formulaCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Value or =formula…',
                    border: InputBorder.none,
                    isDense: true,
                  ),
                  style: const TextStyle(
                      fontFamily: 'monospace', fontSize: 13),
                  onSubmitted: _saveCell,
                ),
              ),
              IconButton(
                tooltip: 'Save cell',
                icon: const Icon(LucideIcons.check, size: 18),
                onPressed: () => _saveCell(_formulaCtrl.text),
              ),
            ]),
          ),
          // Selected-cell actions.
          if (sel != null)
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  _actionChip(context, LucideIcons.copy, 'Copy',
                      () => _copySheet(f, sheet, sel)),
                  const SizedBox(width: 6),
                  _actionChip(
                      context,
                      (selCell?.locked ?? false)
                          ? LucideIcons.unlock
                          : LucideIcons.lock,
                      (selCell?.locked ?? false) ? 'Unlock' : 'Lock', () {
                    if (selCell != null && selCell.locked) {
                      if (_unlockMode) {
                        _unlockFlow(f, sheet, sel, selCell);
                      } else {
                        setState(() => _unlockMode = true);
                        Get.snackbar('Unlock mode ON',
                            'Tap the locked cell again to unlock.',
                            snackPosition: SnackPosition.BOTTOM,
                            duration: const Duration(seconds: 2));
                      }
                    } else {
                      _lockFlow(f, sheet, sel);
                    }
                  }),
                  const SizedBox(width: 6),
                  _actionChip(context, LucideIcons.stickyNote, 'Note',
                      () => _notesSheet(f, sheet, sel)),
                  const SizedBox(width: 6),
                  _actionChip(context, LucideIcons.checkSquare, 'Checkbox',
                      () {
                    final c = sheet.cells
                        .putIfAbsent(sel, () => CellData());
                    if (c.locked) {
                      Get.snackbar('Locked', '$sel is locked.',
                          snackPosition: SnackPosition.BOTTOM);
                      return;
                    }
                    if (c.isCheckbox) {
                      c.isChecked = !c.isChecked;
                    } else {
                      c.isCheckbox = true;
                      c.isChecked = false;
                      c.value = 'FALSE';
                    }
                    _c.saveFile(f, detail: 'Checkbox $sel');
                  }),
                  const SizedBox(width: 6),
                  _actionChip(context, LucideIcons.palette, 'Style', () {
                    setState(() => _showStyles = !_showStyles);
                  }),
                  const SizedBox(width: 6),
                  _actionChip(context, LucideIcons.eraser, 'Clear', () {
                    final c = sheet.cells[sel];
                    if (c == null) return;
                    if (c.locked) {
                      Get.snackbar('Locked', '$sel is locked.',
                          snackPosition: SnackPosition.BOTTOM);
                      return;
                    }
                    sheet.cells.remove(sel);
                    _formulaCtrl.clear();
                    _c.saveFile(f, detail: 'Cleared $sel');
                  }),
                ]),
              ),
            ),
          // Style bar.
          if (sel != null && _showStyles)
            _styleBar(f, sheet, sel, isDark),
          // Grid.
          Expanded(child: _grid(f, sheet, isDark)),
          // Sheets tabs.
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              border: Border(
                  top: BorderSide(
                      color: isDark ? Colors.white10 : Dt.hairline)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final s in f.sheets!)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(s.name),
                      selected: s.id == sheet.id,
                      onSelected: (_) {
                        f.activeSheetId = s.id;
                        setState(() => _selected = null);
                        _formulaCtrl.clear();
                        _c.saveFile(f, detail: 'Switched sheet');
                      },
                    ),
                  ),
                IconButton(
                  tooltip: 'Add sheet',
                  icon: const Icon(LucideIcons.plus, size: 18),
                  onPressed: () => _sheetMenu(f, 'add'),
                ),
              ]),
            ),
          ),
        ]),
      );
    });
  }



}
