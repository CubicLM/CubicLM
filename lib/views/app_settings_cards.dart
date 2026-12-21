part of 'app_settings_view.dart';

extension AppSettingsCards on AppSettingsView {
  Widget _buildFontSizeCard(BuildContext context, bool isDark) {
    const min = 0.8;
    const max = 1.4;

    String scaleLabel(double v) {
      if (v <= 0.85) return 'typography_compact'.tr;
      if (v <= 0.95) return 'typography_default'.tr;
      if (v <= 1.05) return 'typography_comfortable'.tr;
      if (v <= 1.25) return 'typography_large'.tr;
      return 'typography_accessible'.tr;
    }

    return _appleGroupedCard(context, isDark, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(LucideIcons.type, size: 16, color: Theme.of(context).primaryColor),
            const SizedBox(width: 10),
            Text('typography_scale'.tr,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 15, fontWeight: FontWeight.w700)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8)),
              child: Text(scaleLabel(controller.fontScale.value),
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      color: Theme.of(context).primaryColor,
                      fontWeight: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 12),
          Slider(
            value: controller.fontScale.value.clamp(min, max),
            min: min,
            max: max,
            divisions: 12,
            activeColor: Theme.of(context).primaryColor,
            onChanged: (v) => controller.setFontScale(v),
          ),
        ]),
      ),
    ]);
  }

  String _themeModeName(ThemeMode m) => m == ThemeMode.light
      ? 'theme_light'.tr
      : m == ThemeMode.dark
          ? 'theme_dark'.tr
          : 'theme_system'.tr;

  IconData _themeModeIcon(ThemeMode m) => m == ThemeMode.light
      ? LucideIcons.sun
      : m == ThemeMode.dark
          ? LucideIcons.moon
          : LucideIcons.sunMoon;

  // ── Thinking Orbs ──

  Widget _orbTile(
    BuildContext context,
    bool isDark, {
    required IconData icon,
    required String title,
    required String subtitle,
    required String slot,
    required RxString selection,
    bool showDivider = true,
  }) {
    return Column(children: [
      InkWell(
        onTap: () => _openOrbPicker(context, isDark,
            title: title, slot: slot, selection: selection),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(children: [
            Icon(icon, size: 20, color: Theme.of(context).hintColor),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.textPrimary
                                : Dt.textPrimary)),
                    const SizedBox(height: 3),
                    Text(subtitle,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Theme.of(context).hintColor)),
                  ]),
            ),
            const SizedBox(width: 12),
            // Live preview of the current selection.
            Obx(() {
              final fixed = orbStateFromName(selection.value);
              return fixed != null
                  ? ThinkingOrb(size: 26, state: fixed)
                  : const ThinkingOrb(size: 26, autoCycle: true);
            }),
            const SizedBox(width: 10),
            Icon(LucideIcons.chevronRight,
                size: 18, color: Theme.of(context).hintColor),
          ]),
        ),
      ),
      if (showDivider)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Divider(
              height: 1,
              color: isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : Colors.black.withValues(alpha: 0.03)),
        ),
    ]);
  }

  void _openOrbPicker(
    BuildContext context,
    bool isDark, {
    required String title,
    required String slot,
    required RxString selection,
  }) {
    showAppBottomSheet(
      context,
      builder: (sheetCtx) {
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.75),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppSheetHeader(
                    title: title, onClose: () => Navigator.pop(sheetCtx)),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    children: [
                      _orbOption(sheetCtx, isDark,
                          value: 'random',
                          name: 'orb_random'.tr,
                          description: 'orb_random_desc'.tr,
                          icon: LucideIcons.shuffle,
                          slot: slot,
                          selection: selection),
                      for (final s in OrbState.values)
                        _orbOption(sheetCtx, isDark,
                            value: s.name,
                            name: s.label,
                            description: s.description,
                            orbState: s,
                            slot: slot,
                            selection: selection),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _orbOption(
    BuildContext sheetCtx,
    bool isDark, {
    required String value,
    required String name,
    required String description,
    IconData? icon,
    OrbState? orbState,
    required String slot,
    required RxString selection,
  }) {
    final selected = selection.value == value;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        Get.find<SettingsController>().setOrbAnim(slot, value);
        Navigator.pop(sheetCtx);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Row(children: [
          SizedBox(
            width: 34,
            height: 34,
            child: Center(
              child: orbState != null
                  ? ThinkingOrb(size: 24, state: orbState)
                  : Icon(icon, size: 20, color: Theme.of(sheetCtx).hintColor),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(name,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color:
                              isDark ? AppColors.textPrimary : Dt.textPrimary)),
                  const SizedBox(height: 2),
                  Text(description,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Theme.of(sheetCtx).hintColor)),
                ]),
          ),
          if (selected)
            Icon(LucideIcons.check, size: 20, color: Theme.of(sheetCtx).primaryColor),
        ]),
      ),
    );
  }

  // ── Shared Apple-style helpers ──

}
