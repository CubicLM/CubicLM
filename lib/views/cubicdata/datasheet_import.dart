part of 'datasheet_home_view.dart';

extension _DataSheetImport on _DataSheetHomeViewState {
  /// Imports a vault JSON (e.g. an orphaned cubicdatasheet_vault.json
  /// found in device storage): merges folders + files by id, skipping
  /// duplicates. Trash/activity are not imported.
  Future<void> _importVault() async {
    final c = datasheetController();
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (picked == null || picked.files.isEmpty) return;
      final bytes = picked.files.first.bytes;
      if (bytes == null || bytes.isEmpty) {
        Get.snackbar('Import failed', 'Could not read the file.',
            snackPosition: SnackPosition.BOTTOM);
        return;
      }
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic>) {
        Get.snackbar('Import failed', 'Not a CubicDataSheet vault file.',
            snackPosition: SnackPosition.BOTTOM);
        return;
      }
      final knownFiles = c.files.map((f) => f.id).toSet();
      final knownFolders = c.folders.map((f) => f.id).toSet();
      var filesIn = 0;
      var foldersIn = 0;
      var skipped = 0;
      if (decoded['folders'] is List) {
        for (final e in (decoded['folders'] as List)) {
          if (e is! Map) continue;
          try {
            final fo =
                Folder.fromJson(Map<String, dynamic>.from(e));
            if (fo.id.isEmpty || knownFolders.contains(fo.id)) {
              skipped++;
              continue;
            }
            knownFolders.add(fo.id);
            c.folders.add(fo);
            foldersIn++;
          } catch (_) {
            skipped++;
          }
        }
      }
      if (decoded['files'] is List) {
        for (final e in (decoded['files'] as List)) {
          if (e is! Map) continue;
          try {
            final f =
                SmartFile.fromJson(Map<String, dynamic>.from(e));
            if (f.id.isEmpty || knownFiles.contains(f.id)) {
              skipped++;
              continue;
            }
            knownFiles.add(f.id);
            c.files.add(f);
            filesIn++;
          } catch (_) {
            skipped++;
          }
        }
      }
      c.files.refresh();
      c.folders.refresh();
      // Never dangle: entries pointing at folders that were not
      // imported (or don't exist) fall back to root, otherwise they
      // would vanish from the tree.
      final folderIds = c.folders.map((fo) => fo.id).toSet();
      for (final fo in c.folders) {
        if (fo.parentId != null && !folderIds.contains(fo.parentId)) {
          fo.parentId = null;
        }
      }
      for (final f in c.files) {
        if (f.folderId != null && !folderIds.contains(f.folderId)) {
          f.folderId = null;
        }
      }
      c.files.refresh();
      c.folders.refresh();
      c.log('edit',
          'Imported vault: $filesIn files, $foldersIn folders ($skipped skipped)');
      c.scheduleSave();
      Get.snackbar('Import done',
          '$filesIn files, $foldersIn folders ($skipped skipped).',
          snackPosition: SnackPosition.BOTTOM,
          duration: const Duration(seconds: 4));
    } catch (e) {
      Get.snackbar('Import failed', '$e',
          snackPosition: SnackPosition.BOTTOM);
    }
  }

  void _showAbout(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('CubicDataSheet'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _aboutRow('What is this?',
                  'Your personal sheets and docs space: spreadsheets with formulas, documents, and hybrid canvases.'),
              _aboutRow('Where is my data?',
                  'One vault file in Download/CubicLM/DataSheet. It stays on your device even if the app is uninstalled — import it back anytime with the upload button above.'),
              _aboutRow('Cell locks',
                  'Lock levels Soft, Protected, Vault (password) and Permanent (RESTORE phrase). Turn on Unlock mode in a sheet header to unlock.'),
              _aboutRow('Copy anything',
                  'Every selected cell offers Plain, Formula, Markdown and JSON copy. The dashboard keeps a clipboard cache with re-copy.'),
              _aboutRow('Find everything',
                  'Use the search button for fuzzy search across files, cells, formulas, notes and docs — or type > for commands.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  Widget _aboutRow(String title, String body) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(body,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5, height: 1.45)),
        ],
      ),
    );
  }

}
