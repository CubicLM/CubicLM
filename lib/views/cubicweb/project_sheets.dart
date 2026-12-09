
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../controllers/agent_controller.dart';
import '../../core/colors.dart';
import '../../services/agent_workspace.dart';
import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';
import 'project_deploy_sheets.dart';

/// Project sheets, menus, deploy/share flows for the Agent IDE.
/// Extracted from views/agent_ide_view.dart.

AgentController get _c => Get.find<AgentController>();

/// Short framework label (shared with the ask row).
String frameworkShort(String f) {
  if (f == 'Single HTML') {
    return 'HTML';
  }
  if (f == 'HTML + CSS + JS') {
    return 'Trio';
  }
  if (f.startsWith('React')) {
    return 'React';
  }
  if (f.startsWith('Next')) {
    return 'Next';
  }
  if (f.startsWith('Vue')) {
    return 'Vue';
  }
  return f.length > 8 ? f.substring(0, 8) : f;
}

/// History + project switcher sheets. Deploy/share/GitHub,
/// framework/settings, tools and file dialogs live in their
/// sibling feature files.
void showHistorySheet(BuildContext context) async {
  final p = _c.project.value;
  if (p == null) return;
  final checkpoints =
      await Get.find<AgentWorkspaceService>().listCheckpoints(p.id);
  if (!context.mounted) return;
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => SafeArea(
      child: DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.3,
        maxChildSize: 0.85,
        expand: false,
        builder: (_, scrollCtrl) => Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(children: [
              Expanded(
                child: Text('History',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 16, fontWeight: FontWeight.w800)),
              ),
              Text('${checkpoints.length} snapshots',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12, color: Theme.of(context).hintColor)),
            ]),
          ),
          const Divider(height: 1),
          Expanded(
            child: checkpoints.isEmpty
                ? Center(
                    child: Text(
                        'No checkpoints yet.\nSnapshots are saved automatically before each build.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 13, color: Theme.of(context).hintColor)),
                  )
                : ListView.builder(
                    controller: scrollCtrl,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: checkpoints.length,
                    itemBuilder: (_, i) {
                      final cp = checkpoints[i];
                      final dt =
                          DateTime.fromMillisecondsSinceEpoch(cp.timestampMs);
                      final timeStr = '${dt.hour.toString().padLeft(2, '0')}:'
                          '${dt.minute.toString().padLeft(2, '0')}';
                      final dateStr = '${dt.month}/${dt.day} $timeStr';
                      return ListTile(
                        dense: true,
                        leading: Icon(
                          i == 0 ? LucideIcons.dot : LucideIcons.history,
                          size: 16,
                          color:
                              i == 0 ? Dt.accent : Theme.of(context).hintColor,
                        ),
                        title: Text(cp.label,
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: i == 0
                                    ? FontWeight.w700
                                    : FontWeight.w500)),
                        subtitle: Text('$dateStr · ${cp.fileCount} files',
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                color: Theme.of(context).hintColor)),
                        trailing: i == 0
                            ? null
                            : TextButton(
                                onPressed: () async {
                                  Navigator.pop(context);
                                  final count =
                                      await Get.find<AgentWorkspaceService>()
                                          .rollbackToCheckpoint(p.id, cp.id);
                                  await _c.refreshFiles();
                                  _c.revision.value++;
                                  AppSnackbar.showTop(
                                    'Rolled back',
                                    '$count files restored from "${cp.label}"',
                                  );
                                },
                                child: Text('Restore',
                                    style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700)),
                              ),
                      );
                    },
                  ),
          ),
        ]),
      ),
    ),
  );
}

Future<void> onProjectMenu(BuildContext context, String v,
    {required TextEditingController promptCtrl}) async {
  if (v == 'new') {
    _c.project.value = null;
    _c.files.clear();
    _c.previewUrl.value = null;
    _c.lastError.value = null;
    _c.consoleError.value = null;
    _c.buildStatus.value = null;
    _c.transcript.clear();
    promptCtrl.clear();
  } else if (v == 'export') {
    await _c.exportZip();
  } else if (v == 'rename') {
    final p = _c.project.value;
    if (p == null) return;
    final nameCtrl = TextEditingController(text: p.name);
    final next = await Get.dialog<String>(AlertDialog(
      title: const Text('Rename project'),
      content: TextField(
        controller: nameCtrl,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'Name', isDense: true),
      ),
      actions: [
        TextButton(
            onPressed: () => Get.back(result: null),
            child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Get.back(result: nameCtrl.text.trim()),
          child: const Text('Save'),
        ),
      ],
    ));
    if (next != null && next.isNotEmpty) {
      await _c.renameProject(next);
    }
  } else if (v == 'fork') {
    await _c.forkProject();
  } else if (v == 'delete') {
    final p = _c.project.value;
    if (p == null) return;
    final ok = await Get.dialog<bool>(AlertDialog(
      title: const Text('Delete project?'),
      content: Text('"${p.name}" and all its files will be removed.'),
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
    ));
    if (ok == true) {
      await _c.deleteProject(p.id);
      promptCtrl.clear();
    }
  } else if (v == 'switch') {
    showProjectSwitcher(context);
  } else if (v == 'deploy') {
    showDeploySheet(context);
  } else if (v == 'share') {
    shareProjectLink(context);
  } else if (v == 'github') {
    exportToGitHub(context);
  }
}
void showProjectSwitcher(BuildContext context) {
  final ws = Get.find<AgentWorkspaceService>();
  ws.loadProjects();
  showModalBottomSheet(
    context: context,
    builder: (_) => Obx(() => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final p in ws.projects)
                ListTile(
                  leading: const Icon(LucideIcons.folderGit2, size: 20),
                  title: Text(p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: Text(p.framework,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11, color: Theme.of(context).hintColor)),
                  trailing: _c.project.value?.id == p.id
                      ? const Icon(LucideIcons.check,
                          size: 18, color: Dt.accent)
                      : null,
                  onTap: () {
                    Navigator.pop(context);
                    _c.openProject(p);
                  },
                ),
              if (ws.projects.isEmpty)
                const ListTile(title: Text('No projects yet.')),
            ],
          ),
        )),
  );
}
