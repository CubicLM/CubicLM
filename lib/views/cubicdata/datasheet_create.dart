part of 'datasheet_home_view.dart';

extension _DataSheetCreate on _DataSheetHomeViewState {
  void _openFile(SmartFile file) {    switch (file.type) {
      case WorkspaceType.spreadsheet:
        Get.to(() => SheetEditorView(fileId: file.id));
        break;
      case WorkspaceType.document:
        Get.to(() => DocEditorView(fileId: file.id));
        break;
      case WorkspaceType.hybrid:
        Get.to(() => HybridEditorView(fileId: file.id));
        break;
    }
  }

  void _newSheet(BuildContext context) {
    // 8 new-file archetypes with the exact web names: plain types plus
    // hybrid files pre-seeded with one starter block.
    const archetypes = [
      ('spreadsheet', '', 'Grid Spreadsheet', LucideIcons.tableProperties),
      ('document', '', 'Document Memo Notes', LucideIcons.fileText),
      ('hybrid', 'spreadsheet', 'Micro Spreadsheet',
          LucideIcons.tableProperties),
      ('hybrid', 'code', 'Developer Script File', LucideIcons.code),
      ('hybrid', 'checklist', 'Bento Task Checker', LucideIcons.listChecks),
      ('hybrid', 'prompt', 'Automated Prompt File',
          LucideIcons.terminalSquare),
      ('hybrid', 'reference', 'Reference URL link', LucideIcons.link),
      ('hybrid', 'multi', 'Multi Module Canvas', LucideIcons.layoutGrid),
    ];
    Get.bottomSheet(SafeArea(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius:
              const BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('New file',
                style:
                    TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          ),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            childAspectRatio: 3.4,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final a in archetypes)
                InkWell(
                  onTap: () {
                    Get.back();
                    _nameAndCreate(context, a.$1, a.$2, null);
                  },
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    margin: const EdgeInsets.all(4),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                          color: Theme.of(context)
                              .hintColor
                              .withValues(alpha: 0.25)),
                    ),
                    child: Row(children: [
                      Icon(a.$4, size: 16, color: Dt.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(a.$3,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12)),
                      ),
                    ]),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ]),
      ),
    ));
  }

  void _nameAndCreate(
      BuildContext context, String kind, String seed, String? folderId) {
    final nameCtrl = TextEditingController();
    Get.dialog(AlertDialog(
      title: const Text('Name your file'),
      content: TextField(
        controller: nameCtrl,
        autofocus: true,
        decoration: const InputDecoration(
            hintText: 'Budget 2026', isDense: true),
        onSubmitted: (_) =>
            _createAndOpen(nameCtrl.text, kind, seed, folderId),
      ),
      actions: [
        TextButton(
            onPressed: () => Get.back(), child: const Text('Cancel')),
        FilledButton(
          onPressed: () =>
              _createAndOpen(nameCtrl.text, kind, seed, folderId),
          child: const Text('Create'),
        ),
      ],
    ));
  }

  void _createAndOpen(
      String name, String kind, String seed, String? folderId) {
    final c = datasheetController();
    final fileName = name.trim().isEmpty ? 'Untitled' : name.trim();
    final SmartFile file;
    if (kind == 'hybrid') {
      file = c.createHybridWith(seed, fileName, folderId: folderId);
    } else {
      file = c.createFile(
        kind == 'document'
            ? WorkspaceType.document
            : WorkspaceType.spreadsheet,
        fileName,
        folderId: folderId,
      );
    }
    Get.back();
    _openFile(file);
  }

  void _newFolder() {
    final nameCtrl = TextEditingController();
    Get.dialog(AlertDialog(
      title: const Text('New folder'),
      content: TextField(
        controller: nameCtrl,
        autofocus: true,
        decoration:
            const InputDecoration(hintText: 'Projects', isDense: true),
        onSubmitted: (_) {
          datasheetController().createFolder(nameCtrl.text);
          Get.back();
        },
      ),
      actions: [
        TextButton(
            onPressed: () => Get.back(), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            datasheetController().createFolder(nameCtrl.text);
            Get.back();
          },
          child: const Text('Create'),
        ),
      ],
    ));
  }

}
