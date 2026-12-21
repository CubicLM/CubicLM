part of 'chat_sidebar.dart';

extension _ChatSidebarDialogs on _ChatSidebarState {
  void _showNewFolderDialog(BuildContext context, bool isDark) {
    final nameController = TextEditingController();
    Get.dialog(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('New Folder',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
        content: TextField(
          controller: nameController,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Folder name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final name = nameController.text.trim();
              if (name.isNotEmpty) {
                _c.createFolder(name);
              }
              Get.back();
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  void _showProjectSettings(BuildContext context, ChatProject p, bool isDark) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        expand: false,
        builder: (_, sc) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Text('Project Settings: ${p.name}',
                      style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w800, fontSize: 18)),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(LucideIcons.trash2,
                        size: 20, color: AppColors.error),
                    onPressed: () {
                      _c.deleteProject(p.id);
                      Navigator.pop(context);
                    },
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: sc,
                padding: const EdgeInsets.all(16),
                children: [
                  Text('Instructions',
                      style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w700, fontSize: 14)),
                  const SizedBox(height: 8),
                  TextField(
                    maxLines: 3,
                    controller: TextEditingController(text: p.instructions),
                    onChanged: (v) {
                      final updated = p.copyWith(instructions: v);
                      _c.projects[_c.projects.indexOf(p)] = updated;
                      Get.find<HiveService>().saveProject(p.id, updated.toMap());
                    },
                    decoration: InputDecoration(
                      hintText: 'Add project-wide instructions...',
                      filled: true,
                      fillColor: isDark
                          ? Colors.white.withValues(alpha: 0.05)
                          : Dt.pillMuted,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Text('Knowledge Base Files',
                          style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w700, fontSize: 14)),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () async {
                          final picked = await FilePicker.pickFiles(
                            allowMultiple: true,
                            type: FileType.custom,
                            allowedExtensions: [
                              'pdf', 'docx', 'txt', 'md', 'dart', 'py', 'js'
                            ],
                          );
                          if (picked != null) {
                            final newPaths = picked.files
                                .map((f) => f.path)
                                .whereType<String>()
                                .toList();
                            final updated = p.copyWith(
                                filePaths: [...p.filePaths, ...newPaths]);
                            _c.projects[_c.projects.indexOf(p)] = updated;
                            Get.find<HiveService>().saveProject(p.id, updated.toMap());
                            _c.invalidateProjectCache(p.id);
                            _applyState(() {});
                          }
                        },
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Add Files'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (p.filePaths.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text('No files added to this project.',
                            style: TextStyle(color: Theme.of(context).hintColor)),
                      ),
                    )
                  else
                    ...p.filePaths.map((path) => ListTile(
                          dense: true,
                          leading: const Icon(LucideIcons.fileText, size: 18),
                          title: Text(path.split(Platform.pathSeparator).last,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(path,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 10)),
                          trailing: IconButton(
                            icon: const Icon(LucideIcons.x, size: 16),
                            onPressed: () {
                              final updated = p.copyWith(
                                filePaths: p.filePaths.where((e) => e != path).toList(),
                              );
                              _c.projects[_c.projects.indexOf(p)] = updated;
                              Get.find<HiveService>().saveProject(p.id, updated.toMap());
                              _c.invalidateProjectCache(p.id);
                              _applyState(() {});
                            },
                          ),
                        )),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showCreateProjectDialog(BuildContext context, bool isDark) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        title: const Text('New Project'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Project Name'),
          onSubmitted: (v) {
            if (v.trim().isNotEmpty) {
              _c.createProject(v.trim());
              Navigator.pop(ctx);
            }
          },
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) {
                _c.createProject(ctrl.text.trim());
                Navigator.pop(ctx);
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

}
