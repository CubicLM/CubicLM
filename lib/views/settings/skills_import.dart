part of 'skills_section.dart';

Future<void> _importSkillFromFile(BuildContext context) async {
  try {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['md', 'markdown', 'txt'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    String? content;
    if (file.bytes != null) {
      content = String.fromCharCodes(file.bytes!);
    } else if (file.path != null) {
      content = await File(file.path!).readAsString();
    }
    if (content == null || content.trim().isEmpty) {
      Get.snackbar('Import failed', 'File is empty',
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    // Derive name from filename.
    String name = file.name
        .replaceAll(RegExp(r'\.(md|markdown|txt)$', caseSensitive: false), '');
    name = name.replaceAll(RegExp(r'[-_]+'), ' ').trim();
    if (name.isEmpty) name = 'Imported Skill';
    // Show preview/confirm dialog before saving.
    if (!context.mounted) return;
    await _showImportPreview(context, content, initialName: name);
  } catch (e) {
    Get.snackbar('Import failed', '$e', snackPosition: SnackPosition.BOTTOM);
  }
}

void showImportOptions(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  Get.bottomSheet(
    Container(
      decoration: BoxDecoration(
        color: isDark ? Dt.cardDark : Dt.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).hintColor.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Import Skill',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Choose a source — all imports show a preview before saving.',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: Theme.of(context).hintColor,
                  height: 1.4)),
          const SizedBox(height: 16),
          importOptionTile(
            context,
            isDark,
            icon: LucideIcons.fileText,
            title: 'From file',
            subtitle: 'Pick a .md file from your device',
            onTap: () {
              Get.back();
              _importSkillFromFile(context);
            },
          ),
          importOptionTile(
            context,
            isDark,
            icon: LucideIcons.github,
            title: 'Browse Anthropic skills',
            subtitle: 'Flat list from anthropics/skills on GitHub',
            onTap: () {
              Get.back();
              _browseGithubSkills(context);
            },
          ),
          importOptionTile(
            context,
            isDark,
            icon: LucideIcons.link2,
            title: 'From URL',
            subtitle: 'Paste any direct link to a raw markdown file',
            onTap: () {
              Get.back();
              _importFromUrl(context);
            },
            showDivider: false,
          ),
        ],
      ),
    ),
    isScrollControlled: false,
  );
}

Widget importOptionTile(
  BuildContext context,
  bool isDark, {
  required IconData icon,
  required String title,
  required String subtitle,
  required VoidCallback onTap,
  bool showDivider = true,
}) {
  return Column(children: [
    InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          iconBox(Dt.accent, icon),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: Theme.of(context).hintColor,
                        height: 1.3)),
              ],
            ),
          ),
          Icon(LucideIcons.chevronRight,
              size: 18, color: Theme.of(context).hintColor),
        ]),
      ),
    ),
    if (showDivider)
      Divider(
          height: 1,
          indent: 50,
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.black.withValues(alpha: 0.06)),
  ]);
}

Future<void> _browseGithubSkills(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final source = GithubSkillSource();
  // Show loading sheet first.
  Get.bottomSheet(
    GithubBrowseSheet(source: source, isDark: isDark),
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
  );
}

Future<void> _importFromUrl(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final urlCtrl = TextEditingController();
  final urlOk = await Get.dialog<bool>(
    AlertDialog(
      backgroundColor: isDark ? Dt.cardDark : Dt.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text('Import from URL',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Paste a direct link to a raw markdown file.',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12, color: Theme.of(context).hintColor)),
          const SizedBox(height: 12),
          TextField(
            controller: urlCtrl,
            autofocus: true,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              hintText: 'https://raw.githubusercontent.com/.../SKILL.md',
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Get.back(result: false),
            child: Text('common_cancel'.tr)),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Dt.accent),
          onPressed: () => Get.back(result: true),
          child: const Text('Fetch'),
        ),
      ],
    ),
  );
  final url = urlCtrl.text.trim();
  urlCtrl.dispose();
  if (urlOk != true || url.isEmpty) return;
  if (!context.mounted) return;
  // Show loading.
  Get.dialog(
    Center(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: isDark ? Dt.cardDark : Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const CircularProgressIndicator(color: Dt.accent),
          const SizedBox(height: 16),
          Text('Fetching…',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13, fontWeight: FontWeight.w600)),
        ]),
      ),
    ),
    barrierDismissible: false,
  );
  try {
    final content = await UrlSkillSource().fetchFromUrl(url);
    if (!context.mounted) return;
    Get.back(); // close loading
    final fm = UrlSkillSource.parseFrontmatter(content);
    final name = fm['name']?.isNotEmpty == true
        ? fm['name']!
        : Uri.tryParse(url)
                ?.pathSegments
                .last
                .replaceAll(
                    RegExp(r'\.(md|markdown)$', caseSensitive: false), '')
                .replaceAll(RegExp(r'[-_]+'), ' ')
                .trim() ??
            'Imported Skill';
    final desc = fm['description'] ?? '';
    final author = fm['author'] ?? 'URL';
    // Reuse preview dialog but with url source.
    await _showUrlPreview(context, content,
        initialName: name, initialDesc: desc, initialAuthor: author);
  } catch (e) {
    Get.back(); // close loading if still open
    if (Get.isDialogOpen ?? false) Get.back();
    Get.snackbar('Fetch failed', '$e',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.error,
        colorText: Colors.white);
  }
}


