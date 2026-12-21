part of 'datasheet_home_view.dart';

extension _DataSheetFolderMenu on _DataSheetHomeViewState {
  void _folderMenu(Folder folder) {
    final c = datasheetController();
    Get.dialog(AlertDialog(
      title: Text(folder.name),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          dense: true,
          leading: const Icon(LucideIcons.pencil, size: 18),
          title: const Text('Rename'),
          onTap: () {
            Get.back();
            final nameCtrl = TextEditingController(text: folder.name);
            Get.dialog(AlertDialog(
              title: const Text('Rename folder'),
              content: TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration:
                    const InputDecoration(isDense: true),
                onSubmitted: (_) {
                  c.renameFolder(folder.id, nameCtrl.text);
                  Get.back();
                },
              ),
              actions: [
                FilledButton(
                  onPressed: () {
                    c.renameFolder(folder.id, nameCtrl.text);
                    Get.back();
                  },
                  child: const Text('Save'),
                ),
              ],
            ));
          },
        ),
        ListTile(
          dense: true,
          leading: const Icon(LucideIcons.filePlus, size: 18),
          title: const Text('New spreadsheet here'),
          onTap: () {
            final file = c.createFile(
                WorkspaceType.spreadsheet, 'Untitled sheet',
                folderId: folder.id);
            Get.back();
            Get.to(() => SheetEditorView(fileId: file.id));
          },
        ),
        ListTile(
          dense: true,
          leading: const Icon(LucideIcons.folderPlus, size: 18),
          title: const Text('New subfolder'),
          onTap: () {
            Get.back();
            final nameCtrl = TextEditingController();
            Get.dialog(AlertDialog(
              title: const Text('New subfolder'),
              content: TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration:
                    const InputDecoration(isDense: true),
                onSubmitted: (_) {
                  c.createFolder(nameCtrl.text,
                      parentId: folder.id);
                  Get.back();
                },
              ),
              actions: [
                FilledButton(
                  onPressed: () {
                    c.createFolder(nameCtrl.text,
                        parentId: folder.id);
                    Get.back();
                  },
                  child: const Text('Create'),
                ),
              ],
            ));
          },
        ),
        ListTile(
          dense: true,
          leading:
              const Icon(LucideIcons.trash2, size: 18, color: Colors.red),
          title: const Text('Delete folder',
              style: TextStyle(color: Colors.red)),
          onTap: () {
            c.deleteFolder(folder.id);
            Get.back();
          },
        ),
      ]),
    ));
  }

  Widget _menuTile(IconData icon, String label, VoidCallback onTap) {
    return ListTile(
      dense: true,
      leading: Icon(icon, size: 18),
      title: Text(label, style: const TextStyle(fontSize: 14)),
      onTap: onTap,
    );
  }
}
