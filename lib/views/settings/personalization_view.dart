import 'package:flutter/material.dart';
import 'dart:ui';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../controllers/settings_controller.dart';
import '../../core/constants.dart';
import '../../theme/design_tokens.dart';
import '../../core/colors.dart';
import 'boot_animation_picker.dart';
import 'chat_response_style_picker.dart';


part 'personalize_signature.dart';
part 'personalize_minimal.dart';
part 'personalize_bold.dart';
part 'personalization_cards.dart';
part 'personalization_dynamic.dart';
part 'personalization_widgets.dart';
class PersonalizationView extends GetView<SettingsController> {
  const PersonalizationView({super.key});

  /// Extra preset swatches for the More-themes grid (single-hue
  /// palettes derived from one base color each).
  static List<_ThemeOption> _presetThemes() {
    List<Color> shades(Color c) => [
          c,
          c.withValues(alpha: 0.7),
          c.withValues(alpha: 0.4),
          c.withValues(alpha: 0.2),
        ];
    return [
      _ThemeOption(
          name: 'Custom DeepOrange',
          label: 'Deep Orange',
          palette: shades(Colors.deepOrange)),
      _ThemeOption(
          name: 'Custom LightGreen',
          label: 'Light Green',
          palette: shades(Colors.lightGreen)),
      _ThemeOption(
          name: 'Custom LightBlue',
          label: 'Light Blue',
          palette: shades(Colors.lightBlue)),
      _ThemeOption(
          name: 'Custom Brown', label: 'Brown', palette: shades(Colors.brown)),
      _ThemeOption(
          name: 'Custom BlueGrey',
          label: 'Blue Grey',
          palette: shades(Colors.blueGrey)),
      _ThemeOption(
          name: 'Custom Indigo',
          label: 'Indigo',
          palette: shades(const Color(0xFF6366F1))),
      _ThemeOption(
          name: 'Custom Emerald',
          label: 'Emerald',
          palette: shades(const Color(0xFF10B981))),
      _ThemeOption(
          name: 'Custom Rose',
          label: 'Rose',
          palette: shades(const Color(0xFFF43F5E))),
      _ThemeOption(
          name: 'Custom Violet',
          label: 'Violet',
          palette: shades(const Color(0xFF8B5CF6))),
      _ThemeOption(
          name: 'Custom Pink',
          label: 'Pink',
          palette: shades(const Color(0xFFEC4899))),
    ];
  }

  /// Crash-proof font lookup. GoogleFonts.getFont THROWS for families
  /// absent from the bundled map (e.g. a stale persisted value like
  /// 'Source Sans Pro', or offline first run) — that killed this whole
  /// page 44x. Falls back to the default text style instead.
  static TextStyle _font(String family,
      {double? fontSize,
      FontWeight? fontWeight,
      Color? color,
      double? letterSpacing}) {
    try {
      return GoogleFonts.getFont(family,
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: color,
          letterSpacing: letterSpacing);
    } catch (_) {
      return TextStyle(
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: color,
          letterSpacing: letterSpacing);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final themes = [
      ..._presetThemes(),
      _ThemeOption(
        name: 'Android Blue',
        label: 'Blue',
        palette: [const Color(0xFF1A73E8), const Color(0xFF669DF6), const Color(0xFFADCCFE), const Color(0xFFE8F0FE)],
      ),
      _ThemeOption(
        name: 'Android Green',
        label: 'Green',
        palette: [const Color(0xFF1E8E3E), const Color(0xFF5BB974), const Color(0xFFA1E3AD), const Color(0xFFE6F4EA)],
      ),
      _ThemeOption(
        name: 'Android Purple',
        label: 'Purple',
        palette: [const Color(0xFF9334E6), const Color(0xFFC58AF9), const Color(0xFFE1D0FE), const Color(0xFFF3E8FD)],
      ),
      _ThemeOption(
        name: 'Android Red',
        label: 'Red',
        palette: [const Color(0xFFD93025), const Color(0xFFEE675C), const Color(0xFFF8B0AB), const Color(0xFFFCE8E6)],
      ),
      _ThemeOption(
        name: 'Android Yellow',
        label: 'Yellow',
        palette: [const Color(0xFFF9AB00), const Color(0xFFFDD663), const Color(0xFFFDE293), const Color(0xFFFEF7E0)],
      ),
      _ThemeOption(
        name: 'Android Cyan',
        label: 'Cyan',
        palette: [const Color(0xFF0097A7), const Color(0xFF4DD0E1), const Color(0xFFB2EBF2), const Color(0xFFE0F7FA)],
      ),
      _ThemeOption(
        name: 'Android Teal',
        label: 'Teal',
        palette: [const Color(0xFF00796B), const Color(0xFF4DB6AC), const Color(0xFFB2DFDB), const Color(0xFFE0F2F1)],
      ),
      _ThemeOption(
        name: 'Android Pink',
        label: 'Pink',
        palette: [const Color(0xFFE91E63), const Color(0xFFF06292), const Color(0xFFF8BBD0), const Color(0xFFFCE4EC)],
      ),
      _ThemeOption(
        name: 'Android Indigo',
        label: 'Indigo',
        palette: [const Color(0xFF3F51B5), const Color(0xFF7986CB), const Color(0xFFC5CAE9), const Color(0xFFE8EAF6)],
      ),
      _ThemeOption(
        name: 'Android Orange',
        label: 'Orange',
        palette: [const Color(0xFFFF9800), const Color(0xFFFFB74D), const Color(0xFFFFE0B2), const Color(0xFFFFF3E0)],
      ),
      _ThemeOption(
        name: 'Android DeepPurple',
        label: 'Deep Purple',
        palette: [const Color(0xFF673AB7), const Color(0xFF9575CD), const Color(0xFFD1C4E9), const Color(0xFFEDE7F6)],
      ),
      _ThemeOption(
        name: 'Android Lime',
        label: 'Lime',
        palette: [const Color(0xFFAFB42B), const Color(0xFFDCE775), const Color(0xFFF0F4C3), const Color(0xFFF9FBE7)],
      ),
      _ThemeOption(
        name: 'Android Brown',
        label: 'Brown',
        palette: [const Color(0xFF795548), const Color(0xFFA1887F), const Color(0xFFD7CCC8), const Color(0xFFEFEBE9)],
      ),
      _ThemeOption(
        name: 'Android Slate',
        label: 'Slate',
        palette: [const Color(0xFF607D8B), const Color(0xFF90A4AE), const Color(0xFFCFD8DC), const Color(0xFFECEFF1)],
      ),
      _ThemeOption(
        name: 'Android DeepOrange',
        label: 'Deep Orange',
        palette: [const Color(0xFFE64A19), const Color(0xFFFF7043), const Color(0xFFFFCCBC), const Color(0xFFFBE9E7)],
      ),
      _ThemeOption(
        name: 'Android Orchid',
        label: 'Orchid',
        palette: [const Color(0xFF8E24AA), const Color(0xFFBA68C8), const Color(0xFFE1BEE7), const Color(0xFFF3E5F5)],
      ),
      _ThemeOption(
        name: 'Android Sky',
        label: 'Sky',
        palette: [const Color(0xFF0288D1), const Color(0xFF4FC3F7), const Color(0xFFB3E5FC), const Color(0xFFE1F5FE)],
      ),
      _ThemeOption(
        name: 'Android Forest',
        label: 'Forest',
        palette: [const Color(0xFF388E3C), const Color(0xFF81C784), const Color(0xFFC8E6C9), const Color(0xFFE8F5E9)],
      ),
      _ThemeOption(
        name: 'Android Midnight',
        label: 'Midnight',
        palette: [const Color(0xFF283593), const Color(0xFF5C6BC0), const Color(0xFFC5CAE9), const Color(0xFFE8EAF6)],
      ),
    ];

    final fonts = [
      'Plus Jakarta Sans',
      'Inter',
      'Roboto',
      'Outfit',
      'Work Sans',
      'Lexend',
      'Montserrat',
      'Open Sans',
      'Poppins',
      'Source Sans 3',
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.8),
        flexibleSpace: ClipRRect(
          child: Obx(() => BackdropFilter(
            filter: ImageFilter.blur(sigmaX: AppColors.blurSigma, sigmaY: AppColors.blurSigma),
            child: Container(color: Colors.transparent),
          )),
        ),
        title: Text('settings_personalize'.tr,
            style: _font(controller.selectedFontFamily.value,
                fontWeight: FontWeight.w800, fontSize: 24, letterSpacing: -1)),
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () => Get.back(),
        ),
      ),
      body: Obx(() => ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            children: [
              _sectionLabel(context, 'pers_dynamic_color'.tr),
              _appleGroupedCard(context, isDark, children: [
                _MaterialYouTile(isDark: isDark),
                if (controller.dynamicColorEnabled.value)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    child: Row(
                      children: [
                        _dynamicPalettePreview(context, isDark),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            'Using system-generated palette based on your current wallpaper.',
                            style: _font(controller.selectedFontFamily.value,
                                fontSize: 12,
                                color: Theme.of(context).hintColor,
                                fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                  ),
              ]),
              const SizedBox(height: 24),
              _sectionLabel(context, 'pers_signature_theme'.tr),
              _buildSignatureThemeCard(context, isDark),
              const SizedBox(height: 24),
              _buildMinimalThemeSection(context, isDark, themes),
              const SizedBox(height: 24),
              _buildBoldThemeSection(context, isDark, themes),
              const SizedBox(height: 24),
              _sectionLabel(context, 'pers_glass_effects'.tr),
              _appleGroupedCard(context, isDark, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(LucideIcons.layers, size: 16, color: Theme.of(context).primaryColor),
                          const SizedBox(width: 10),
                          Text('pers_glass_intensity'.tr,
                              style: _font(controller.selectedFontFamily.value,
                                  fontSize: 15, fontWeight: FontWeight.w700)),
                          const Spacer(),
                          Text('${(controller.glassIntensity.value * 100).round()}%',
                              style: _font(controller.selectedFontFamily.value,
                                  fontSize: 13, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w800)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Slider(
                        value: controller.glassIntensity.value,
                        min: 0.1,
                        max: 1.0,
                        divisions: 18,
                        onChanged: (v) => controller.setGlassIntensity(v),
                      ),
                    ],
                  ),
                ),
              ]),
              const SizedBox(height: 24),
              _sectionLabel(context, 'Boot Animation'),
              _appleGroupedCard(context, isDark, children: [
                _appleListTile(
                  context,
                  isDark,
                  leading: Icon(LucideIcons.clapperboard, size: 20, color: Theme.of(context).primaryColor),
                  title: 'Boot animation',
                  subtitle: _bootAnimName(controller.bootAnimation.value),
                  showDivider: false,
                  trailing: Icon(LucideIcons.chevronRight,
                      size: 18, color: Theme.of(context).hintColor),
                  onTap: () =>
                      Get.to(() => const BootAnimationPickerView()),
                ),
              ]),
              const SizedBox(height: 24),
              _sectionLabel(context, 'Chat animation'),
              _appleGroupedCard(context, isDark, children: [
                _appleListTile(
                  context,
                  isDark,
                  leading: Icon(LucideIcons.messageSquare, size: 20, color: Theme.of(context).primaryColor),
                  title: 'Chat animation',
                  subtitle: _chatAnimName(controller.chatAnimation.value),
                  showDivider: false,
                  trailing: Icon(LucideIcons.chevronRight,
                      size: 18, color: Theme.of(context).hintColor),
                  onTap: () => Get.to(
                      () => const BootAnimationPickerView(mode: 'chat')),
                ),
              ]),
              const SizedBox(height: 24),
              _sectionLabel(context, 'chat_response_style'.tr),
              _appleGroupedCard(context, isDark, children: [
                _appleListTile(
                  context,
                  isDark,
                  leading: Icon(LucideIcons.sparkles, size: 20, color: Theme.of(context).primaryColor),
                  title: 'chat_response_style'.tr,
                  subtitle: _chatResponseStyleSubtitle(controller.chatResponseStyle.value),
                  showDivider: false,
                  trailing: Icon(LucideIcons.chevronRight,
                      size: 18, color: Theme.of(context).hintColor),
                  onTap: () => Get.to(
                      () => const ChatResponseStylePickerView()),
                ),
              ]),
              const SizedBox(height: 24),
              _sectionLabel(context, 'pers_typography'.tr),
              _buildFontBox(context, isDark, fonts),
              const SizedBox(height: 28),
              _sectionLabel(context, 'pers_preview'.tr),
              _buildPreviewCard(context, isDark),
              const SizedBox(height: 40),
            ],
          )),
    );
  }
}

