part of 'skills_section.dart';

Future<void> _showUrlPreview(BuildContext context, String content,
    {required String initialName,
    String initialDesc = '',
    String initialAuthor = 'URL'}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final nameCtrl = TextEditingController(text: initialName);
  final descCtrl = TextEditingController(text: initialDesc);
  final authorCtrl = TextEditingController(text: initialAuthor);
  final previewOk = await Get.dialog<bool>(
    AlertDialog(
      backgroundColor: isDark ? Dt.cardDark : Dt.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text('Import Skill',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                labelText: 'Name',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descCtrl,
              decoration: InputDecoration(
                labelText: 'Description (optional)',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: authorCtrl,
              decoration: InputDecoration(
                labelText: 'Author',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
            ),
            const SizedBox(height: 14),
            Text('Preview — ${content.length} chars (untrusted text)',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).hintColor)),
            const SizedBox(height: 6),
            Container(
              constraints: const BoxConstraints(maxHeight: 220),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.04)
                    : Dt.pillMuted.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : Dt.hairline),
              ),
              child: SingleChildScrollView(
                child: Text(
                  content.length > 4000
                      ? '${content.substring(0, 4000)}\n…(truncated)'
                      : content,
                  style: GoogleFonts.plusJakartaSans(fontSize: 12, height: 1.4),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Get.back(result: false),
            child: Text('common_cancel'.tr)),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Dt.accent),
          onPressed: () => Get.back(result: true),
          child: const Text('Import'),
        ),
      ],
    ),
  );
  if (previewOk != true) {
    nameCtrl.dispose();
    descCtrl.dispose();
    authorCtrl.dispose();
    return;
  }
  try {
    final registry = Get.find<SkillRegistryService>();
    await registry.importFromMarkdown(
      content,
      name: nameCtrl.text,
      description: descCtrl.text,
      author: authorCtrl.text,
      source: 'url',
      enabled: true,
    );
    Get.snackbar('Skill imported', nameCtrl.text.trim(),
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.success,
        colorText: Colors.white);
  } catch (e) {
    Get.snackbar('Import failed', '$e', snackPosition: SnackPosition.BOTTOM);
  } finally {
    nameCtrl.dispose();
    descCtrl.dispose();
    authorCtrl.dispose();
  }
}

Future<void> _showImportPreview(BuildContext context, String content,
    {required String initialName}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final nameCtrl = TextEditingController(text: initialName);
  final descCtrl = TextEditingController();
  final authorCtrl = TextEditingController(text: 'User');
  final previewOk = await Get.dialog<bool>(
    AlertDialog(
      backgroundColor: isDark ? Dt.cardDark : Dt.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text('Import Skill',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                labelText: 'Name',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descCtrl,
              decoration: InputDecoration(
                labelText: 'Description (optional)',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: authorCtrl,
              decoration: InputDecoration(
                labelText: 'Author',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
            ),
            const SizedBox(height: 14),
            Text('Preview — ${content.length} chars',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).hintColor)),
            const SizedBox(height: 6),
            Container(
              constraints: const BoxConstraints(maxHeight: 220),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.04)
                    : Dt.pillMuted.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : Dt.hairline),
              ),
              child: SingleChildScrollView(
                child: Text(
                  content.length > 4000
                      ? '${content.substring(0, 4000)}\n…(truncated)'
                      : content,
                  style: GoogleFonts.plusJakartaSans(fontSize: 12, height: 1.4),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Get.back(result: false),
            child: Text('common_cancel'.tr)),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Dt.accent),
          onPressed: () => Get.back(result: true),
          child: const Text('Import'),
        ),
      ],
    ),
  );
  if (previewOk != true) return;
  try {
    final registry = Get.find<SkillRegistryService>();
    await registry.importFromMarkdown(
      content,
      name: nameCtrl.text,
      description: descCtrl.text,
      author: authorCtrl.text,
      source: 'file',
      enabled: true,
    );
    Get.snackbar('Skill imported', nameCtrl.text.trim(),
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.success,
        colorText: Colors.white);
  } catch (e) {
    Get.snackbar('Import failed', '$e', snackPosition: SnackPosition.BOTTOM);
  } finally {
    nameCtrl.dispose();
    descCtrl.dispose();
    authorCtrl.dispose();
  }
}

void showSkillPreview(BuildContext context, bool isDark, SkillModel skill) {
  Get.dialog(
    AlertDialog(
      backgroundColor: isDark ? Dt.cardDark : Dt.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(skill.name,
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800)),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${skill.author} · v${skill.version} · ${skill.source}',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12, color: Theme.of(context).hintColor)),
            const SizedBox(height: 4),
            Text(skill.description,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                    color: Theme.of(context).hintColor)),
            const SizedBox(height: 12),
            Container(
              constraints: const BoxConstraints(maxHeight: 320),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.04)
                    : Dt.pillMuted.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: SingleChildScrollView(
                child: Text(skill.content,
                    style:
                        GoogleFonts.plusJakartaSans(fontSize: 12, height: 1.4)),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Get.back(), child: const Text('Close')),
      ],
    ),
  );
}

void confirmDeleteSkill(BuildContext context, bool isDark, SkillModel skill) {
  Get.dialog(
    AlertDialog(
      backgroundColor: isDark ? Dt.cardDark : Dt.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text('Delete skill?',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
      content: Text('Delete "${skill.name}"? This cannot be undone.',
          style: GoogleFonts.plusJakartaSans(fontSize: 13)),
      actions: [
        TextButton(
            onPressed: () => Get.back(), child: Text('common_cancel'.tr)),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: () {
            Get.back();
            Get.find<SkillRegistryService>().delete(skill.id);
          },
          child: const Text('Delete'),
        ),
      ],
    ),
  );
}


