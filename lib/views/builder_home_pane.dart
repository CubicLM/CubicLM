/// CubicWeb Builder — Home tab (templates strip/gallery entry,
/// empty state, model readiness, error banner).
part of 'agent_ide_view.dart';

extension _AgentIdeHomePane on _AgentIdeViewState {
  /// Trailing "View more" card at the end of the templates strip:
  /// opens the full gallery page with every starter.
  Widget _viewMoreTemplatesCard(BuildContext context, bool isDark) {
    return SizedBox(
      width: 216,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openTemplatesGallery(context),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Dt.accent.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Dt.accent.withValues(alpha: 0.35)),
          ),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Dt.accent.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(LucideIcons.layoutGrid,
                      size: 18, color: Dt.accent),
                ),
                const Spacer(),
                Text('View all templates',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text('${webTemplates.length} starters · every framework',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 10.5,
                        height: 1.35,
                        color: Theme.of(context).hintColor)),
                const SizedBox(height: 8),
                Row(children: [
                  Text('View more',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Dt.accent)),
                  const SizedBox(width: 4),
                  const Icon(LucideIcons.arrowRight,
                      size: 14, color: Dt.accent),
                ]),
              ]),
        ),
      ),
    );
  }

  void _openTemplatesGallery(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TemplatesGalleryView(
          onPick: (t) {
            Navigator.of(context).pop();
            _refresh(() => _tab = 'preview');
            c.startFromTemplate(t);
          },
        ),
      ),
    );
  }

  /// First-run home: real starter templates + recent projects + model
  /// readiness. This makes the builder immediately useful instead of a blank
  /// "Preview unavailable" screen.
  Widget _emptyBuilderHome(BuildContext context, bool isDark) {
    final projects = c.projectsOf();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [Color(0xFFF97316), Color(0xFFEA580C)]),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(LucideIcons.globe,
                size: 21, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Build a website',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 19, fontWeight: FontWeight.w800)),
              Text('Start from a template or describe your idea below.',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      color: Theme.of(context).hintColor)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        _modelReadinessCard(context, isDark),
        const SizedBox(height: 14),
        // Scratch entry: no template — describe it below and AI builds
        // the whole site from zero.
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            // Scratch builds happen in Chat: shift there, then focus.
            _refresh(() => _tab = 'chat');
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _askFocus.requestFocus();
            });
            AppSnackbar.showTop('Start from scratch',
                'Describe your website below — AI will build it from zero.',
                logHistory: false);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [Color(0xFF0F766E), Color(0xFF115E59)]),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(children: [
              const Icon(LucideIcons.filePlus, size: 22, color: Colors.white),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Start from Scratch',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white)),
                      Text(
                          'No template — describe your idea below and AI builds it from zero.',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 11.5, color: Colors.white70)),
                    ]),
              ),
              const Icon(LucideIcons.arrowRight,
                  size: 18, color: Colors.white70),
            ]),
          ),
        ),
        const SizedBox(height: 22),
        Row(children: [
          Text('Start from a template',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 14, fontWeight: FontWeight.w800)),
          const Spacer(),
          Text('${webTemplates.length} starters · every framework',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11, color: Theme.of(context).hintColor)),
        ]),
        const SizedBox(height: 10),
        // Horizontal strip (a few visible) + trailing "View more" card
        // opening the full gallery page with every starter.
        SizedBox(
          height: 168,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: webTemplates.length + 1,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              if (i == webTemplates.length) {
                return _viewMoreTemplatesCard(context, isDark);
              }
              final t = webTemplates[i];
              return SizedBox(
                width: 216,
                child: StarterTemplateCard(
                  template: t,
                  isDark: isDark,
                  onTap: () {
                    _refresh(() => _tab = 'preview');
                    c.startFromTemplate(t);
                  },
                ),
              );
            },
          ),
        ),
        if (projects.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('Recent projects',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 14, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          for (final p in projects.take(6))
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(LucideIcons.folderGit2, size: 19),
              title: Text(p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13, fontWeight: FontWeight.w600)),
              subtitle: Text(p.framework,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 10.5,
                      color: Theme.of(context).hintColor)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  tooltip: 'Delete project',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(LucideIcons.trash2,
                      size: 16, color: AppColors.error),
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (dctx) => AlertDialog(
                        title: Text('Delete "${p.name}"?'),
                        content: const Text(
                            'This permanently deletes the project and its files. This cannot be undone.'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(dctx, false),
                              child: const Text('Cancel')),
                          FilledButton(
                              style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.error),
                              onPressed: () => Navigator.pop(dctx, true),
                              child: const Text('Delete')),
                        ],
                      ),
                    );
                    if (ok != true) return;
                    await c.deleteProject(p.id);
                    _refresh(() {});
                    AppSnackbar.showTop('Project deleted', p.name,
                        logHistory: false);
                  },
                ),
                const Icon(LucideIcons.arrowUpRight, size: 15),
              ]),
              onTap: () {
                _refresh(() => _tab = 'preview');
                c.openProject(p);
              },
            ),
        ],
        const SizedBox(height: 18),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(LucideIcons.sparkles,
              size: 14, color: Theme.of(context).hintColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
                'Templates are complete HTML projects with live preview. '
                'Connect a model to edit them with AI or generate a new site from scratch.',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    height: 1.5,
                    color: Theme.of(context).hintColor)),
          ),
        ]),
      ]),
    );
  }

  Widget _modelReadinessCard(BuildContext context, bool isDark) {
    final settings = Get.find<SettingsController>();
    return Obx(() {
      final cloud = settings.inferenceMode.value == 'cloud';
      final label = builderModelLabel();
      var ready = false;
      if (cloud) {
        try {
          ready = Get.find<CloudService>().isConfigured;
        } catch (_) {}
      } else {
        try {
          ready = Get.find<InferenceService>().isModelLoaded.value;
        } catch (_) {}
      }
      return InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => showModelSwitcherSheet(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            color: (ready ? AppColors.success : const Color(0xFFF59E0B))
                .withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: (ready ? AppColors.success : const Color(0xFFF59E0B))
                    .withValues(alpha: 0.28)),
          ),
          child: Row(children: [
            Icon(ready ? LucideIcons.checkCircle2 : LucideIcons.plugZap,
                size: 16,
                color:
                    ready ? AppColors.success : const Color(0xFFF59E0B)),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                  ready
                      ? 'AI ready · $label'
                      : 'No model connected — templates still work',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
            ),
            Text('Change',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Dt.accent)),
          ]),
        ),
      );
    });
  }

  Widget _errorBanner(BuildContext context, bool isDark) {
    final raw = c.lastError.value;
    if (raw == null || raw.trim().isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 2),
      padding: const EdgeInsets.fromLTRB(12, 9, 6, 9),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(LucideIcons.alertTriangle,
            size: 15, color: AppColors.error),
        const SizedBox(width: 8),
        Expanded(
          child: Text(_friendlyError(raw),
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12, height: 1.4, color: AppColors.error)),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: 'Dismiss',
          icon: const Icon(LucideIcons.x, size: 14),
          onPressed: () => c.lastError.value = null,
        ),
      ]),
    );
  }
}
