/// CubicDataSheet home: personal file vault (folders + spreadsheets).
/// Everything persists into one uninstall-safe vault file; no database,
/// no sharing. Document/hybrid editors arrive in phase 2 — creation is
/// spreadsheet-first so every listed file always opens.
library;

import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../services/cubicdata/controller.dart';
import '../../services/cubicdata/models.dart';
import '../../services/app_log_service.dart';
import '../../theme/design_tokens.dart';
import 'dashboard_view.dart';
import 'doc_view.dart';
import 'hybrid_view.dart';
import 'palette_view.dart';
import 'sheet_view.dart';

part 'datasheet_create.dart';
part 'datasheet_file_actions.dart';
part 'datasheet_folder_menu.dart';
part 'datasheet_import.dart';
part 'datasheet_trash.dart';
part 'datasheet_tree.dart';

CubicDataController datasheetController() {
  try {
    return Get.find<CubicDataController>();
  } catch (_) {
    return Get.put(CubicDataController());
  }
}

class DataSheetHomeView extends StatefulWidget {
  const DataSheetHomeView({super.key});

  @override
  State<DataSheetHomeView> createState() => _DataSheetHomeViewState();
}

class _DataSheetHomeViewState extends State<DataSheetHomeView> {
  final _expanded = <String>{};

  void _applyState(void Function() fn) => setState(fn);

  @override
  void initState() {
    super.initState();
    AppLogService.trackScreen('DataSheet');
  }

  @override
  void dispose() {
    AppLogService.untrackScreen('DataSheet');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final c = datasheetController();
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text('CubicDataSheet',
            style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w800, fontSize: 19)),
        actions: [
          IconButton(
            tooltip: 'Search & commands',
            icon: const Icon(LucideIcons.search, size: 20),
            onPressed: () =>
                Get.to(() => const DataSheetPaletteView()),
          ),
          IconButton(
            tooltip: 'Dashboard',
            icon: const Icon(LucideIcons.layoutDashboard, size: 20),
            onPressed: () =>
                Get.to(() => const DataSheetDashboardView()),
          ),
          IconButton(
            tooltip: 'Import vault JSON',
            icon: const Icon(LucideIcons.upload, size: 20),
            onPressed: () => _importVault(),
          ),
          IconButton(
            tooltip: 'New folder',
            icon: const Icon(LucideIcons.folderPlus, size: 20),
            onPressed: () => _newFolder(),
          ),
          IconButton(
            tooltip: 'About CubicDataSheet',
            icon: const Icon(LucideIcons.info, size: 20),
            onPressed: () => _showAbout(context),
          ),
          Obx(() => c.trash.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: 'Trash',
                  icon: Badge(
                    label: Text('${c.trash.length}'),
                    child: const Icon(LucideIcons.trash2, size: 20),
                  ),
                  onPressed: () =>
                      Get.to(() => const DataSheetTrashView()),
                )),
        ],
      ),
      body: Obx(() {
        if (!c.loaded.value) {
          return const Center(child: CircularProgressIndicator());
        }
        final roots =
            c.folders.where((f) => f.parentId == null).toList();
        final rootFiles = c.filesIn(null);
        if (roots.isEmpty && rootFiles.isEmpty) {
          return _emptyState(context, isDark);
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
          children: [
            for (final folder in roots) _folderNode(folder, 0, isDark),
            for (final file in rootFiles) _fileRow(file, isDark),
          ],
        );
      }),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _newSheet(context),
        backgroundColor: Dt.accent,
        icon: const Icon(LucideIcons.plus, color: Colors.white),
        label: const Text('New', style: TextStyle(color: Colors.white)),
      ),
    );
  }

}

