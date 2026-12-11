/// CubicFiles — two independent browsers with drag-and-drop file transfer.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../controllers/file_manager_controller.dart';
import '../../services/file_manager/fs_entry.dart';
import '../../utils/app_snackbar.dart';
import 'file_manager_browser.dart';

class FmDualPaneView extends StatefulWidget {
  const FmDualPaneView({super.key});

  @override
  State<FmDualPaneView> createState() => _FmDualPaneViewState();
}

class _FmDualPaneViewState extends State<FmDualPaneView> {
  late final FileManagerController _left = FileManagerController();
  late final FileManagerController _right = FileManagerController();
  int _activePane = 0;

  @override
  void dispose() {
    _left.onClose();
    _right.onClose();
    super.dispose();
  }

  Future<void> _moveToOtherPane(String source) async {
    final sourceController = _activePane == 0 ? _left : _right;
    final targetController = _activePane == 0 ? _right : _left;
    final destination = targetController.currentPath.value;
    if (destination.isEmpty) {
      AppSnackbar.showTop('Choose destination', 'Open a folder in the other pane first',
          logHistory: false);
      return;
    }
    final target = '$destination/${fmBasename(source)}';
    try {
      final type = await FileSystemEntity.type(source);
      if (type == FileSystemEntityType.file) {
        await File(source).rename(target);
      } else if (type == FileSystemEntityType.directory) {
        await Directory(source).rename(target);
      } else {
        throw StateError('Source file not found');
      }
      await Future.wait([_left.refresh(), _right.refresh()]);
    } catch (e) {
      // Cross-volume moves use the existing chunked/cancellable controller.
      sourceController.clipboard
        ..clear()
        ..add(source);
      sourceController.clipboardMove.value = true;
      targetController.clipboard
        ..clear()
        ..add(source);
      targetController.clipboardMove.value = true;
      final error = await targetController.pasteClipboard();
      if (error != null) {
        AppSnackbar.showTop('Transfer failed', error, logHistory: false);
      }
      await Future.wait([_left.refresh(), _right.refresh()]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('CubicFiles · Dual Pane',
            style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w700, fontSize: 16)),
      ),
      body: Row(children: [
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(
                  color: _activePane == 0
                      ? theme.primaryColor
                      : theme.dividerColor,
                  width: _activePane == 0 ? 2 : 1),
            ),
            child: FileManagerBrowserPane(
              controller: _left,
              onFocusPane: () => setState(() => _activePane = 0),
              onDropFile: _moveToOtherPane,
            ),
          ),
        ),
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(
                  color: _activePane == 1
                      ? theme.primaryColor
                      : theme.dividerColor,
                  width: _activePane == 1 ? 2 : 1),
            ),
            child: FileManagerBrowserPane(
              controller: _right,
              onFocusPane: () => setState(() => _activePane = 1),
              onDropFile: _moveToOtherPane,
            ),
          ),
        ),
      ]),
    );
  }
}
