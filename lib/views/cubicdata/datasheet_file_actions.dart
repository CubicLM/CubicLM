part of 'datasheet_home_view.dart';

extension _DataSheetFileActions on _DataSheetHomeViewState {
  void _fileMenu(SmartFile file) {
    final c = datasheetController();
    Get.bottomSheet(SafeArea(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius:
              const BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(file.name,
                  style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w800, fontSize: 15)),
            ),
          ),
          _menuTile(LucideIcons.pencil, 'Rename', () {
            Get.back();
            _renameFile(file);
          }),
          _menuTile(
              file.isFavorite ? LucideIcons.starOff : LucideIcons.star,
              file.isFavorite ? 'Unfavorite' : 'Favorite', () {
            c.toggleFavorite(file.id);
            Get.back();
          }),
          _menuTile(
              LucideIcons.pin, file.isPinned ? 'Unpin' : 'Pin', () {
            c.togglePin(file.id);
            Get.back();
          }),
          _menuTile(LucideIcons.folderInput, 'Move to folder', () {
            Get.back();
            _moveFile(file);
          }),
          _menuTile(LucideIcons.tags, 'Edit tags', () {
            Get.back();
            _editTags(file);
          }),
          _menuTile(LucideIcons.trash2, 'Delete', () {
            Get.back();
            _confirmDeleteFile(file);
          }),
        ]),
      ),
    ));
  }

  /// Delete file only after typing its exact name (web parity), with
  /// a copy button so long names need no retyping.
  void _confirmDeleteFile(SmartFile file) {
    final confirmCtrl = TextEditingController();
    var copied = false;
    Get.dialog(AlertDialog(
      title: const Text('Delete file?',
          style: TextStyle(color: Colors.red)),
      content: StatefulBuilder(
        builder: (ctx, setState) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text('Type "${file.name}" to confirm deletion.',
                    style: const TextStyle(fontSize: 13)),
              ),
              IconButton(
                tooltip: 'Copy name',
                icon: Icon(
                    copied ? LucideIcons.check : LucideIcons.copy,
                    size: 15,
                    color: copied ? Colors.green : null),
                onPressed: () async {
                  await Clipboard.setData(
                      ClipboardData(text: file.name));
                  setState(() => copied = true);
                },
              ),
            ]),
            const SizedBox(height: 8),
            TextField(
              controller: confirmCtrl,
              autofocus: true,
              decoration: InputDecoration(
                  hintText: file.name, isDense: true),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) =>
                  _tryDeleteFile(file, confirmCtrl.text),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Get.back(), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: confirmCtrl.text.trim() == file.name.trim()
                ? Colors.red
                : Colors.grey,
          ),
          onPressed: () => _tryDeleteFile(file, confirmCtrl.text),
          child: const Text('Delete'),
        ),
      ],
    ));
  }

  void _tryDeleteFile(SmartFile file, String typed) {
    if (typed.trim() != file.name.trim()) {
      Get.snackbar('No match', 'Type the exact file name.',
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    datasheetController().deleteFile(file.id);
    Get.back();
    Get.snackbar('Moved to trash', file.name,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 3));
  }

  void _renameFile(SmartFile file) {
    final nameCtrl = TextEditingController(text: file.name);
    Get.dialog(AlertDialog(
      title: const Text('Rename'),
      content: TextField(
        controller: nameCtrl,
        autofocus: true,
        decoration: const InputDecoration(isDense: true),
        onSubmitted: (_) {
          datasheetController().renameFile(file.id, nameCtrl.text);
          Get.back();
        },
      ),
      actions: [
        TextButton(
            onPressed: () => Get.back(), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            datasheetController().renameFile(file.id, nameCtrl.text);
            Get.back();
          },
          child: const Text('Save'),
        ),
      ],
    ));
  }

  void _moveFile(SmartFile file) {
    final c = datasheetController();
    Get.bottomSheet(SafeArea(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius:
              const BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _menuTile(LucideIcons.home, 'Root (no folder)', () {
            c.moveFile(file.id, null);
            Get.back();
          }),
          for (final fo in c.folders)
            _menuTile(LucideIcons.folder, '${c.folderPath(fo.id)}${fo.name}',
                () {
              c.moveFile(file.id, fo.id);
              Get.back();
            }),
        ]),
      ),
    ));
  }

  void _editTags(SmartFile file) {
    final tagCtrl = TextEditingController(text: file.tags.join(', '));
    Get.dialog(AlertDialog(
      title: const Text('Tags (comma separated)'),
      content: TextField(
        controller: tagCtrl,
        autofocus: true,
        decoration: const InputDecoration(
            hintText: 'finance, 2026', isDense: true),
        onSubmitted: (_) {
          datasheetController().setTags(
              file.id, tagCtrl.text.split(','));
          Get.back();
        },
      ),
      actions: [
        TextButton(
            onPressed: () => Get.back(), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            datasheetController()
                .setTags(file.id, tagCtrl.text.split(','));
            Get.back();
          },
          child: const Text('Save'),
        ),
      ],
    ));
  }

}
