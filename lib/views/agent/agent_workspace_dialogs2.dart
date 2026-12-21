part of 'agent_workspace_view.dart';

extension _AgentWorkspaceDialogs on _AgentWorkspaceViewState {
  Future<void> _showDeployDialog(BuildContext context) async {
    final tokenCtrl = TextEditingController();
    var provider = 'vercel';
    try {
      final res = await Get.dialog<bool>(
        StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: const Text('Deploy project'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Deploy current project files to a static host.'),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: provider,
                  isDense: true,
                  decoration: const InputDecoration(labelText: 'Provider'),
                  items: const [
                    DropdownMenuItem(value: 'vercel', child: Text('Vercel')),
                    DropdownMenuItem(value: 'netlify', child: Text('Netlify')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => provider = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: tokenCtrl,
                  decoration: InputDecoration(
                    labelText: provider == 'netlify'
                        ? 'Netlify Personal Access Token'
                        : 'Vercel API Token',
                    hintText: 'Enter personal access token',
                  ),
                  obscureText: true,
                ),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Get.back(result: false),
                  child: const Text('Cancel')),
              FilledButton(
                onPressed: () => Get.back(result: true),
                style: FilledButton.styleFrom(backgroundColor: Dt.accent),
                child: const Text('Deploy'),
              ),
            ],
          ),
        ),
      );
      if (res == true && tokenCtrl.text.trim().isNotEmpty) {
        await controller.deployProject(provider, tokenCtrl.text.trim());
      }
    } finally {
      tokenCtrl.dispose();
    }
  }

  Future<void> _showNewProjectDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    var template = 'Static HTML';
    try {
      final ok = await Get.dialog<bool>(
        StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: const Text('New workspace project'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Project name',
                    hintText: 'Leave blank for auto name',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: template,
                  isDense: true,
                  decoration: const InputDecoration(labelText: 'Template'),
                  items: const [
                    DropdownMenuItem(
                        value: 'Static HTML',
                        child: Text('Static HTML / CSS / JS')),
                    DropdownMenuItem(
                        value: 'React ESM', child: Text('React ESM + Tailwind')),
                    DropdownMenuItem(
                        value: 'Flutter Web', child: Text('Flutter starter')),
                    DropdownMenuItem(
                        value: 'Python', child: Text('Python script sandbox')),
                    DropdownMenuItem(
                        value: 'Node', child: Text('Node.js script sandbox')),
                    DropdownMenuItem(
                        value: 'Android App',
                        child: Text('Android App (buildable APK)')),
                    DropdownMenuItem(
                        value: 'Blank', child: Text('Blank workspace')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => template = v);
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Get.back(result: false),
                  child: const Text('Cancel')),
              FilledButton(
                onPressed: () => Get.back(result: true),
                style: FilledButton.styleFrom(backgroundColor: Dt.accent),
                child: const Text('Create'),
              ),
            ],
          ),
        ),
      );
      if (ok == true) {
        await controller.createTemplateProject(nameCtrl.text, template);
      }
    } finally {
      nameCtrl.dispose();
    }
  }

  Future<void> _showRenameProjectDialog(BuildContext context) async {
    final pid = controller.projectId.value;
    if (pid == null) return;
    final current = Get.find<AgentWorkspaceService>()
            .projects
            .firstWhereOrNull((p) => p.id == pid)
            ?.name ??
        '';
    final ctrl = TextEditingController(text: current);
    try {
      final ok = await Get.dialog<bool>(
        AlertDialog(
          title: const Text('Rename project'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Name'),
          ),
          actions: [
            TextButton(
                onPressed: () => Get.back(result: false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Get.back(result: true),
                child: const Text('Rename')),
          ],
        ),
      );
      if (ok == true && ctrl.text.trim().isNotEmpty) {
        await controller.renameCurrentProject(ctrl.text.trim());
      }
    } finally {
      ctrl.dispose();
    }
  }

  Future<void> _showDeleteProjectDialog(BuildContext context) async {
    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Delete project?'),
        content: const Text(
            'All workspace files and checkpoints for this project will be deleted.'),
        actions: [
          TextButton(
              onPressed: () => Get.back(result: false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Get.back(result: true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await controller.deleteCurrentProject();
    }
  }

  void _showMobileCheckpointsSheet(BuildContext context, bool isDark) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _checkpointCard(ctx, isDark),
              const SizedBox(height: 12),
              _watcherCard(ctx, isDark),
            ],
          ),
        ),
      ),
    );
  }

}
