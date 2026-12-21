import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../core/colors.dart';
import '../../models/skill_model.dart';
import '../../services/skills/github_skill_source.dart';
import '../../services/skills/skill_registry_service.dart';
import '../../services/skills/url_skill_source.dart';
import '../../theme/design_tokens.dart';
import 'apple_widgets.dart';

part 'skills_github.dart';
part 'skills_import.dart';
part 'skills_preview.dart';

/// Skills section + import/preview/delete flows.
/// Extracted from views/settings_view.dart.
// ── Skills ──
Widget buildSkillsSection(BuildContext context, bool isDark) {
  final registry = Get.find<SkillRegistryService>();
  return Obx(() {
    final all = registry.skills.toList();
    final enabledCount = all.where((s) => s.enabled).length;
    return appleGroupedCard(context, isDark, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
        child: Row(children: [
          iconBox(Dt.accent, LucideIcons.sparkles),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Skills',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  all.isEmpty
                      ? 'No skills installed'
                      : '$enabledCount of ${all.length} enabled — appended to system prompt',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).hintColor),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: () => showImportOptions(context),
            icon: const Icon(LucideIcons.upload, size: 16),
            label: Text('Import',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13, fontWeight: FontWeight.w700)),
            style: FilledButton.styleFrom(
              backgroundColor: Dt.accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              minimumSize: const Size(0, 36),
            ),
          ),
        ]),
      ),
      if (all.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Text(
            'Skills are offline instruction blocks that teach the model how to handle certain tasks. Import a .md file or enable a built-in skill.',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12, height: 1.4, color: Theme.of(context).hintColor),
          ),
        )
      else
        for (var i = 0; i < all.length; i++) ...[
          Divider(
              height: 1,
              indent: 20,
              endIndent: 20,
              color: isDark
                  ? AppColors.border.withValues(alpha: 0.5)
                  : AppColors.borderLightMode.withValues(alpha: 0.5)),
          skillTile(context, isDark, all[i]),
        ],
      const SizedBox(height: 8),
    ]);
  });
}

Widget skillTile(BuildContext context, bool isDark, SkillModel skill) {
  final registry = Get.find<SkillRegistryService>();
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: skill.enabled
                ? Dt.accent.withValues(alpha: 0.15)
                : Theme.of(context).hintColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            skill.isBuiltIn ? LucideIcons.award : LucideIcons.fileText,
            size: 18,
            color: skill.enabled ? Dt.accent : Theme.of(context).hintColor,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Text(skill.name,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).colorScheme.onSurface)),
                ),
                if (skill.isBuiltIn)
                  Container(
                    margin: const EdgeInsets.only(left: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.info.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text('BUILT-IN',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                            color: AppColors.info)),
                  ),
                Container(
                  margin: const EdgeInsets.only(left: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Theme.of(context).hintColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(skill.source,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).hintColor)),
                ),
              ]),
              const SizedBox(height: 2),
              Text(skill.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).hintColor)),
              const SizedBox(height: 2),
              Text('${skill.author} · v${skill.version}',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color:
                          Theme.of(context).hintColor.withValues(alpha: 0.8))),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Column(children: [
          Switch(
            value: skill.enabled,
            activeThumbColor: Dt.accent,
            onChanged: (v) =>
                v ? registry.enable(skill.id) : registry.disable(skill.id),
          ),
          InkWell(
            onTap: () => showSkillPreview(context, isDark, skill),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(LucideIcons.eye,
                  size: 18, color: Theme.of(context).hintColor),
            ),
          ),
          if (!skill.isBuiltIn || true)
            InkWell(
              onTap: () => confirmDeleteSkill(context, isDark, skill),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(LucideIcons.trash2,
                    size: 18, color: AppColors.error.withValues(alpha: 0.8)),
              ),
            ),
        ]),
      ],
    ),
  );
}

