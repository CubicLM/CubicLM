part of 'datasheet_home_view.dart';

class DataSheetTrashView extends StatelessWidget {
  const DataSheetTrashView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = datasheetController();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Trash'),
        actions: [
          Obx(() => c.trash.isEmpty
              ? const SizedBox.shrink()
              : TextButton(
                  onPressed: () => Get.dialog(AlertDialog(
                    title: const Text('Empty trash?'),
                    content: const Text(
                        'Everything in trash is deleted forever.'),
                    actions: [
                      TextButton(
                          onPressed: () => Get.back(),
                          child: const Text('Cancel')),
                      FilledButton(
                        onPressed: () {
                          c.purgeTrash();
                          Get.back();
                        },
                        child: const Text('Empty'),
                      ),
                    ],
                  )),
                  child: const Text('Empty all'),
                )),
        ],
      ),
      body: Obx(() {
        if (c.trash.isEmpty) {
          return const Center(child: Text('Trash is empty.'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: c.trash.length,
          itemBuilder: (_, i) {
            final t = c.trash[i];
            return ListTile(
              dense: true,
              leading: Icon(
                  t.type == 'folder'
                      ? LucideIcons.folder
                      : LucideIcons.tableProperties,
                  size: 18),
              title: Text(t.name,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                  '${t.type} · deleted ${DateTime.fromMillisecondsSinceEpoch(t.deletedAt).toLocal().toString().split('.').first}',
                  style: const TextStyle(fontSize: 11)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  tooltip: 'Restore',
                  icon: const Icon(LucideIcons.undo2, size: 18),
                  onPressed: () {
                    if (!c.restoreTrash(t.id)) {
                      Get.snackbar('Restore failed',
                          'Could not read the trashed item.',
                          snackPosition: SnackPosition.BOTTOM);
                    }
                  },
                ),
                IconButton(
                  tooltip: 'Delete forever',
                  icon: const Icon(LucideIcons.trash2,
                      size: 18, color: Colors.red),
                  onPressed: () => c.purgeTrashItem(t.id),
                ),
              ]),
            );
          },
        );
      }),
    );
  }
}
