import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../controllers/agent_controller.dart';
import '../../controllers/settings_controller.dart';
import '../../core/colors.dart';
import '../../services/agent_workspace.dart';
import '../../services/inference_service.dart';
import '../../services/local_image_service.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/model_switcher_sheet.dart';
import 'project_sheets.dart';
import 'project_setup_sheets.dart';

AgentController get _c => Get.find<AgentController>();

/// Builder tools, rename/search/add-file dialogs.
/// Short label for the builder composer model pill (mirrors chat).
String builderModelLabel() {
  final s = Get.find<SettingsController>();
  if (s.inferenceMode.value == 'cloud') {
    final m = s.selectedCloudModelName;
    if (m.isEmpty) return 'Cloud';
    final short = m.contains('/') ? m.split('/').last : m;
    return short.length > 18 ? '${short.substring(0, 18)}…' : short;
  }
  final inf = Get.find<InferenceService>();
  final img = Get.find<LocalImageService>();
  final name = inf.isModelLoaded.value
      ? inf.loadedModelName.value
      : img.isModelLoaded.value
          ? img.loadedModelName.value
          : '';
  if (name.isEmpty) return 'Local';
  final stripped = name.replaceAll(
      RegExp(r'\.(gguf|litertlm|safetensors)$', caseSensitive: false), '');
  return stripped.length > 14 ? '${stripped.substring(0, 14)}…' : stripped;
}

Future<void> _pickScreenshot() async {
  final picker = ImagePicker();
  final x =
      await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
  if (x != null) {
    final bytes = await x.readAsBytes();
    _c.attachedImage.value = base64Encode(bytes);
  }
}

void showBuilderToolsSheet(BuildContext context, bool isDark, bool hasProject,
    {required TextEditingController askCtrl,
    required VoidCallback onInserted}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: isDark ? AppColors.surface : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetCtx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 36,
          height: 4,
          margin: const EdgeInsets.only(bottom: 8, top: 12),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surfaceLight : Dt.hairline,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: Row(children: [
            Text('Builder tools',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 16, fontWeight: FontWeight.w800)),
            const Spacer(),
            Text('All options here',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12, color: Theme.of(context).hintColor)),
          ]),
        ),
        Flexible(
          child: ListView(shrinkWrap: true, children: [
            if (!hasProject)
              ListTile(
                leading: const Icon(LucideIcons.layers, size: 22),
                title: Text('Framework — ${frameworkShort(_c.framework.value)}',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 15, fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  showFrameworkSheet(context);
                },
              ),
            if (!hasProject)
              Obx(() => SwitchListTile(
                    secondary: const Icon(LucideIcons.map, size: 22),
                    title: Text('Plan mode',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 15, fontWeight: FontWeight.w600)),
                    value: _c.planMode.value,
                    onChanged: (v) => _c.planMode.value = v,
                  )),
            Obx(() => SwitchListTile(
                  secondary: const Icon(LucideIcons.brain, size: 22),
                  title: Text('Extended thinking',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 15, fontWeight: FontWeight.w600)),
                  value: _c.extendedThinking.value,
                  onChanged: (v) => _c.extendedThinking.value = v,
                )),
            Obx(() => SwitchListTile(
                  secondary: const Icon(LucideIcons.globe, size: 22),
                  title: Text('Web search',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 15, fontWeight: FontWeight.w600)),
                  value: _c.webSearch.value,
                  onChanged: (v) => _c.webSearch.value = v,
                )),
            ListTile(
              leading: const Icon(LucideIcons.puzzle, size: 22),
              title: Text('Component library',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 15, fontWeight: FontWeight.w600)),
              onTap: () {
                Navigator.pop(sheetCtx);
                showComponentLibrary(context, isDark,
                    askCtrl: askCtrl, onInserted: onInserted);
              },
            ),
            ListTile(
              leading: const Icon(LucideIcons.image, size: 22),
              title: Text('Attach screenshot',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 15, fontWeight: FontWeight.w600)),
              onTap: () {
                Navigator.pop(sheetCtx);
                _pickScreenshot();
              },
            ),
            if (hasProject)
              ListTile(
                leading: const Icon(LucideIcons.shieldCheck, size: 22),
                title: Text('Auto-test project',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 15, fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _c.runAutoTest();
                },
              ),
            ListTile(
              leading: const Icon(LucideIcons.box, size: 22),
              title: Text('Switch model',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 15, fontWeight: FontWeight.w600)),
              subtitle: Text(builderModelLabel(),
                  style: GoogleFonts.plusJakartaSans(fontSize: 12)),
              onTap: () {
                Navigator.pop(sheetCtx);
                showModelSwitcherSheet(context);
              },
            ),
          ]),
        ),
        const SizedBox(height: 12),
      ]),
    ),
  );
}

void showRenameDialog(BuildContext context, bool isDark, String path,
    {String? openFile, required ValueSetter<String?> onPickFile}) {
  final pathCtrl = TextEditingController(text: path);
  showDialog(
    context: context,
    builder: (dlgCtx) => AlertDialog(
      backgroundColor: isDark ? AppColors.surface : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text('Rename file',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800)),
      content: TextField(
        controller: pathCtrl,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'New path', isDense: true),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dlgCtx),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () async {
            final ws = Get.find<AgentWorkspaceService>();
            await ws.renameFile(_c.project.value!.id, path, pathCtrl.text);
            if (openFile == path) {
              onPickFile(null);
            }
            await _c.notifyFilesChanged();
            if (dlgCtx.mounted) Navigator.pop(dlgCtx);
          },
          child: const Text('Rename'),
        ),
      ],
    ),
  );
}

Future<void> showSearchResults(BuildContext context, bool isDark, String query,
    {required ValueSetter<String?> onPickFile}) async {
  if (query.trim().isEmpty || _c.project.value == null) return;
  final ws = Get.find<AgentWorkspaceService>();
  final hits = await ws.searchCode(_c.project.value!.id, query);
  if (!context.mounted) return;
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (_) => Container(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.6),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        shrinkWrap: true,
        children: [
          Text('“$query” — ${hits.length} file(s)',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (hits.isEmpty)
            Text('No matches.',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13, color: Theme.of(context).hintColor)),
          for (final e in hits.entries)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(e.key,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13, fontWeight: FontWeight.w700)),
              subtitle: Text('lines ${e.value.join(', ')}',
                  style: GoogleFonts.plusJakartaSans(fontSize: 12)),
              onTap: () {
                Navigator.pop(context);
                onPickFile(e.key);
              },
            ),
        ],
      ),
    ),
  );
}

void showAddDialog(BuildContext context, bool isDark,
    {required ValueSetter<String?> onPickFile}) {
  final pathCtrl = TextEditingController();
  showDialog(
    context: context,
    builder: (dlgCtx) => AlertDialog(
      backgroundColor: isDark ? AppColors.surface : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text('Add file',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800)),
      content: TextField(
        controller: pathCtrl,
        autofocus: true,
        decoration: const InputDecoration(
            labelText: 'Path (e.g. about.html)', isDense: true),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dlgCtx),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () async {
            final ws = Get.find<AgentWorkspaceService>();
            final pid = _c.project.value?.id;
            if (pid == null) {
              if (dlgCtx.mounted) Navigator.pop(dlgCtx);
              return;
            }
            final err = await ws.writeFile(pid, pathCtrl.text, '');
            if (dlgCtx.mounted) Navigator.pop(dlgCtx);
            if (err != null) {
              Get.snackbar('Add failed', err,
                  snackPosition: SnackPosition.BOTTOM);
            } else {
              await _c.notifyFilesChanged();
            }
          },
          child: const Text('Add'),
        ),
      ],
    ),
  );
}

/// Combined build-setup switcher: Framework | Component Library |
/// Design System as three tabs in one sheet (was three separate sheets).
