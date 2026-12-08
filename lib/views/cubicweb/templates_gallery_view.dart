import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/colors.dart';
import '../../theme/design_tokens.dart';
import '../../utils/web_templates.dart';

/// Shared starter-template card (Home horizontal row + gallery grid).
class StarterTemplateCard extends StatelessWidget {
  final WebStarterTemplate template;
  final VoidCallback onTap;
  final bool isDark;
  const StarterTemplateCard({
    super.key,
    required this.template,
    required this.onTap,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final t = template;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surface : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Dt.hairline),
        ),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: t.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(t.icon, size: 18, color: t.accent),
              ),
              const Spacer(),
              Text(t.name,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5, fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text(t.tagline,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 10.5,
                      height: 1.35,
                      color: Theme.of(context).hintColor)),
              const SizedBox(height: 6),
              Text(t.framework,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: t.accent)),
            ]),
      ),
    );
  }
}

/// Full template gallery ("View more"): every starter in a searchable
/// grid. Tapping a template hands it back via [onPick].
class TemplatesGalleryView extends StatefulWidget {
  final void Function(WebStarterTemplate template)? onPick;
  const TemplatesGalleryView({super.key, this.onPick});

  @override
  State<TemplatesGalleryView> createState() => _TemplatesGalleryViewState();
}

class _TemplatesGalleryViewState extends State<TemplatesGalleryView> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? webTemplates
        : webTemplates
            .where((t) =>
                t.name.toLowerCase().contains(q) ||
                t.framework.toLowerCase().contains(q) ||
                t.tagline.toLowerCase().contains(q))
            .toList();
    return Scaffold(
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.surface : Colors.white,
        foregroundColor: isDark ? Colors.white : Dt.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('All Templates',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : Dt.textPrimary)),
            Text('${webTemplates.length} starters · every framework',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).hintColor)),
          ],
        ),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: TextField(
            autofocus: false,
            decoration: InputDecoration(
              hintText: 'Search templates or frameworks…',
              hintStyle: GoogleFonts.plusJakartaSans(
                  fontSize: 13, color: Theme.of(context).hintColor),
              prefixIcon: const Icon(LucideIcons.search, size: 16),
              isDense: true,
              filled: true,
              fillColor: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.black.withValues(alpha: 0.04),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                    color: isDark ? Colors.white12 : Colors.black12),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                    color: isDark ? Colors.white12 : Colors.black12),
              ),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text('No templates match "$_query"',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          color: Theme.of(context).hintColor)))
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 0.98,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, i) {
                    final t = filtered[i];
                    return StarterTemplateCard(
                      template: t,
                      isDark: isDark,
                      onTap: () {
                        if (widget.onPick != null) {
                          widget.onPick!(t);
                        } else {
                          Navigator.pop(context, t);
                        }
                      },
                    );
                  },
                ),
        ),
      ]),
    );
  }
}
