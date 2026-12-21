part of 'personalization_view.dart';

extension PersonalizationCards on PersonalizationView {
  /// Small badge pill used for Default / signature markers.
  Widget _pill(BuildContext context, String text, {bool accent = false}) {
    final color = accent ? Theme.of(context).primaryColor : Theme.of(context).hintColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text,
          style: PersonalizationView._font(controller.selectedFontFamily.value,
              fontSize: 10, fontWeight: FontWeight.w800, color: color)),
    );
  }

  Widget _colorSwatch(BuildContext context, bool isDark, _ThemeOption theme, {required bool isBold}) {
    return Obx(() {
      final isSelected =
          controller.selectedThemeName.value == theme.name &&
          !controller.dynamicColorEnabled.value &&
          controller.isBoldTheme.value == isBold;
      
      final primaryColor = theme.palette[0];
      
      return GestureDetector(
        onTap: () => controller.setTheme(
          theme.name,
          theme.name == 'CubicLM' ? null : primaryColor,
          isBold: isBold,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? (isBold ? Colors.white : primaryColor)
                      : (isDark
                          ? Colors.white.withValues(alpha: 0.14)
                          : Colors.black.withValues(alpha: 0.1)),
                  width: isSelected ? 2.5 : 1,
                ),
                boxShadow: isBold && isSelected
                    ? [
                        BoxShadow(
                          color: primaryColor.withValues(alpha: 0.4),
                          blurRadius: 10,
                          spreadRadius: 1,
                        )
                      ]
                    : null,
              ),
              child: Center(
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: primaryColor,
                    border: isBold
                        ? Border.all(color: Colors.white.withValues(alpha: 0.3), width: 1.5)
                        : null,
                  ),
                  child: isSelected
                      ? const Icon(LucideIcons.check,
                          color: Colors.white, size: 18)
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              theme.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: PersonalizationView._font(controller.selectedFontFamily.value,
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected 
                    ? (isDark ? Colors.white : Colors.black)
                    : (isDark ? AppColors.textSecondary : Dt.textSecondary)),
            ),
          ],
        ),
      );
    });
  }


  Widget _buildPreviewCard(BuildContext context, bool isDark) {
    final accent = controller.customAccentColor.value ?? Theme.of(context).primaryColor;
    final family = controller.selectedFontFamily.value;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.07) : Dt.hairline,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(LucideIcons.sparkles, color: accent, size: 20),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('pers_sample_header'.tr,
                        style: PersonalizationView._font(family, fontWeight: FontWeight.w800, fontSize: 18)),
                    Text('pers_sample_desc'.tr,
                        style: PersonalizationView._font(family, fontSize: 13, color: Theme.of(context).hintColor)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () {},
                  style: FilledButton.styleFrom(backgroundColor: accent),
                  child: Text('pers_primary_btn'.tr, style: PersonalizationView._font(family)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: () {},
                  style: OutlinedButton.styleFrom(foregroundColor: accent, side: BorderSide(color: accent)),
                  child: Text('pers_secondary_btn'.tr, style: PersonalizationView._font(family)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Slider(
            value: 0.6,
            onChanged: (v) {},
            activeColor: accent,
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: AppColors.glassDecoration(context, intensity: controller.glassIntensity.value),
            child: Text('pers_glass_preview'.trParams({'font': family}),
                textAlign: TextAlign.center,
                style: PersonalizationView._font(family, fontSize: 12, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _appleGroupedCard(BuildContext context, bool isDark, {required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.02) : Dt.pillMuted.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(24),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }

  Widget _appleListTile(BuildContext context, bool isDark,
      {Widget? leading, required String title, String? subtitle, Widget? trailing, bool showDivider = true, VoidCallback? onTap, TextStyle? titleStyle}) {
    return Column(children: [
      InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          child: Row(children: [
            if (leading != null) ...[leading, const SizedBox(width: 16)],
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title,
                  style: titleStyle ?? PersonalizationView._font(controller.selectedFontFamily.value,
                      fontSize: 15, fontWeight: FontWeight.w700, color: isDark ? AppColors.textPrimary : Dt.textPrimary)),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(subtitle,
                    style: PersonalizationView._font(controller.selectedFontFamily.value,
                        fontSize: 12, fontWeight: FontWeight.w500, color: Theme.of(context).hintColor))
              ],
            ])),
            if (trailing != null) trailing,
          ]),
        ),
      ),
      if (showDivider)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Divider(
              height: 1, color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
        ),
    ]);
  }

  Widget _sectionLabel(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 20, bottom: 8),
      child: Text(title,
          style: PersonalizationView._font(controller.selectedFontFamily.value,
              fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: Theme.of(context).hintColor)),
    );
  }
}
