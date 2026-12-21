part of 'personalization_view.dart';

/// Material You tile with real support detection. Android 12+ exposes
/// wallpaper colors via [DynamicColorPlugin.getCorePalette]; older
/// releases (and some OEM skins) return null - there the switch is
/// disabled with an explanation instead of silently doing nothing.
class _MaterialYouTile extends StatefulWidget {
  final bool isDark;
  const _MaterialYouTile({required this.isDark});

  @override
  State<_MaterialYouTile> createState() => _MaterialYouTileState();
}

class _MaterialYouTileState extends State<_MaterialYouTile> {
  bool? _supported;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    try {
      final palette = await DynamicColorPlugin.getCorePalette();
      if (mounted) setState(() => _supported = palette != null);
    } catch (_) {
      if (mounted) setState(() => _supported = false);
    }
  }

  SettingsController get _settings => Get.find<SettingsController>();

  @override
  Widget build(BuildContext context) {
    final supported = _supported ?? true;
    return Obx(() {
      final on = _settings.dynamicColorEnabled.value && supported;
      return _PersonalizeSwitchTile(
        isDark: widget.isDark,
        title: 'pers_material_you'.tr,
        subtitle: supported
            ? 'pers_material_you_desc'.tr
            : 'Requires Android 12+ with wallpaper colors — not available on this device.',
        value: on,
        enabled: supported,
        onChanged: (v) => _settings.setDynamicColorEnabled(v),
        onDisabledTap: () => Get.snackbar(
          'Material You unavailable',
          'Wallpaper colors need Android 12 or newer.',
          snackPosition: SnackPosition.BOTTOM,
        ),
      );
    });
  }
}

/// Switch tile honoring an enabled flag (shared apple tile has none).
class _PersonalizeSwitchTile extends StatelessWidget {
  final bool isDark;
  final String title;
  final String subtitle;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;
  final VoidCallback? onDisabledTap;

  const _PersonalizeSwitchTile({
    required this.isDark,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.onDisabledTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: InkWell(
        onTap: enabled ? null : onDisabledTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(children: [
            Icon(LucideIcons.wand2,
                size: 20, color: Theme.of(context).primaryColor),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title,
                      style: PersonalizationView._font(
                          Get.find<SettingsController>()
                              .selectedFontFamily
                              .value,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.textPrimary
                              : Dt.textPrimary)),
                  const SizedBox(height: 3),
                  Text(subtitle,
                      style: PersonalizationView._font(
                          Get.find<SettingsController>()
                              .selectedFontFamily
                              .value,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Theme.of(context).hintColor)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Switch.adaptive(
              value: value,
              activeThumbColor: Theme.of(context).primaryColor,
              // Disabled switch: null callback greys it out properly.
              onChanged: enabled ? onChanged : null,
            ),
          ]),
        ),
      ),
    );
  }
}
/// thumbVisibility demands one, and there is no PrimaryScrollController
/// inside this card.
class _FontBox extends StatefulWidget {
  final bool isDark;
  final List<String> fonts;

  const _FontBox({required this.isDark, required this.fonts});

  @override
  State<_FontBox> createState() => _FontBoxState();
}

class _FontBoxState extends State<_FontBox> {
  static const _hero = 'Plus Jakarta Sans';
  late final ScrollController _scrollCtrl;

  @override
  void initState() {
    super.initState();
    _scrollCtrl = ScrollController();
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  SettingsController get _settings => Get.find<SettingsController>();

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final rest = widget.fonts.where((f) => f != _hero).toList();
    final cardColor = isDark
        ? Colors.white.withValues(alpha: 0.02)
        : Dt.pillMuted.withValues(alpha: 0.5);
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.05)
        : Colors.black.withValues(alpha: 0.03);
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(24),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _heroRow(context),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Divider(height: 1, color: dividerColor),
          ),
          Container(
            constraints: const BoxConstraints(maxHeight: 300),
            child: Scrollbar(
              controller: _scrollCtrl,
              thumbVisibility: true,
              child: ListView.separated(
                controller: _scrollCtrl,
                padding: EdgeInsets.zero,
                itemCount: rest.length,
                separatorBuilder: (_, __) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Divider(height: 1, color: dividerColor),
                ),
                itemBuilder: (ctx, i) => _row(ctx, rest[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroRow(BuildContext context) {
    final selected = _settings.selectedFontFamily.value == _hero;
    return InkWell(
      onTap: () => _settings.setFontFamily(_hero),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        decoration: BoxDecoration(
          color: Theme.of(context).primaryColor.withValues(alpha: selected ? 0.1 : 0.04),
          borderRadius:
              const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(
            color: Theme.of(context).primaryColor.withValues(alpha: selected ? 0.5 : 0.2),
          ),
        ),
        margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_hero,
                      style: PersonalizationView._font(_hero,
                          fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _badge(context, 'CubicLM', accent: true),
                      const SizedBox(width: 6),
                      _badge(context, 'typography_default'.tr.toUpperCase(),
                          accent: false),
                    ],
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(LucideIcons.checkCircle2,
                  size: 24, color: Theme.of(context).primaryColor),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, String name) {
    final selected = _settings.selectedFontFamily.value == name;
    return InkWell(
      onTap: () => _settings.setFontFamily(name),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PersonalizationView._font(name,
                      fontSize: 14, fontWeight: FontWeight.w600)),
            ),
            if (selected)
              Icon(LucideIcons.check, size: 18, color: Theme.of(context).primaryColor),
          ],
        ),
      ),
    );
  }

  Widget _badge(BuildContext context, String text, {bool accent = false}) {
    final color = accent ? Theme.of(context).primaryColor : Theme.of(context).hintColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text,
          style: PersonalizationView._font(
              _settings.selectedFontFamily.value,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: color)),
    );
  }
}

class _ThemeOption {
  final String name;
  final String label;
  final List<Color> palette;
  _ThemeOption({required this.name, required this.label, required this.palette});
}

/// Draws a premium 4-color diagonal split palette (Stock Android style)
class _DynamicPalettePainter extends CustomPainter {
  final List<Color> palette;
  _DynamicPalettePainter({required this.palette});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    // Top Quadrant
    final path1 = Path()
      ..moveTo(size.width / 2, size.height / 2)
      ..lineTo(0, 0)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path1, paint..color = palette[0]);

    // Right Quadrant
    final path2 = Path()
      ..moveTo(size.width / 2, size.height / 2)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path2, paint..color = palette[1]);

    // Bottom Quadrant
    final path3 = Path()
      ..moveTo(size.width / 2, size.height / 2)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path3, paint..color = palette[2]);

    // Left Quadrant
    final path4 = Path()
      ..moveTo(size.width / 2, size.height / 2)
      ..lineTo(0, size.height)
      ..lineTo(0, 0)
      ..close();
    canvas.drawPath(path4, paint..color = palette[3]);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

/// Horizontal swipeable grid for More Themes.
/// Groups themes into pages of 8 (2 rows of 4 items each) so users can
/// swipe left/right to discover all available theme colors.
class _HorizontalThemeGrid extends StatefulWidget {
  final List<_ThemeOption> themes;
  final bool isDark;
  final bool isBold;
  final Widget Function(BuildContext, bool, _ThemeOption, {required bool isBold}) swatchBuilder;

  const _HorizontalThemeGrid({
    required this.themes,
    required this.isDark,
    required this.isBold,
    required this.swatchBuilder,
  });

  @override
  State<_HorizontalThemeGrid> createState() => _HorizontalThemeGridState();
}

class _HorizontalThemeGridState extends State<_HorizontalThemeGrid> {
  late final PageController _pageController;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const itemsPerPage = 8;
    final pages = <List<_ThemeOption>>[];
    for (var i = 0; i < widget.themes.length; i += itemsPerPage) {
      pages.add(widget.themes.sublist(
        i,
        (i + itemsPerPage > widget.themes.length) ? widget.themes.length : i + itemsPerPage,
      ));
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 200,
            child: PageView.builder(
              controller: _pageController,
              itemCount: pages.length,
              onPageChanged: (page) {
                setState(() {
                  _currentPage = page;
                });
              },
              itemBuilder: (context, pageIndex) {
                final pageThemes = pages[pageIndex];
                return GridView.builder(
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.75,
                  ),
                  itemCount: pageThemes.length,
                  itemBuilder: (ctx, i) =>
                      widget.swatchBuilder(context, widget.isDark, pageThemes[i], isBold: widget.isBold),
                );
              },
            ),
          ),
          if (pages.length > 1) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(pages.length, (index) {
                final isActive = index == _currentPage;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: isActive ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: isActive
                        ? Theme.of(context).primaryColor
                        : (widget.isDark
                            ? Colors.white.withValues(alpha: 0.2)
                            : Colors.black.withValues(alpha: 0.15)),
                    borderRadius: BorderRadius.circular(3),
                  ),
                );
              }),
            ),
          ],
        ],
      ),
    );
  }
}

