part of 'personalization_view.dart';

extension PersonalizationDynamic on PersonalizationView {
  /// Display name for the Boot animation setting (subtitle of the tile).
  String _bootAnimName(String id) {
    switch (id) {
      case 'liquid_wave':
        return 'Current: Liquid Wave Dot — tap to preview';
      case 'shimmer':
        return 'Current: CubicLM Shimmer — tap to preview';
      case 'cube3d':
      default:
        return 'Current: 3D Tech Cube — tap to preview';
    }
  }

  /// Display name for the Chat animation setting (subtitle of the tile).
  String _chatAnimName(String id) {
    switch (id) {
      case 'cube3d':
        return 'Current: 3D Tech Cube — tap to preview';
      case 'liquid_wave':
        return 'Current: Liquid Wave Dot — tap to preview';
      case 'shimmer':
      default:
        return 'Current: CubicLM Shimmer — tap to preview';
    }
  }

  String _chatResponseStyleSubtitle(String id) {
    switch (id) {
      case AppConstants.responseStyleBlurry:
        return 'Current: 2. Blurry Sentence Streaming — tap to preview';
      case AppConstants.responseStyleBlurryWord:
        return 'Current: 3. Blurry Word Streaming — tap to preview';
      case AppConstants.responseStyleInstant:
        return 'Current: 4. Instant Full Response — tap to preview';
      case AppConstants.responseStyleDefault:
      default:
        return 'Current: 1. Real-time Typing (Primary Default) — tap to preview';
    }
  }

  Widget _dynamicPalettePreview(BuildContext context, bool isDark) {
    final theme = Theme.of(context).colorScheme;
    final palette = [
      theme.primary,
      theme.secondary,
      theme.tertiary,
      theme.primaryContainer,
    ];

    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: theme.primary.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 2),
          )
        ],
      ),
      child: CustomPaint(
        size: const Size(48, 48),
        painter: _DynamicPalettePainter(palette: palette),
      ),
    );
  }


  /// Typography in one framed, scrollable box. The APK's main font
  /// (Plus Jakarta Sans) stays pinned at the top as the CubicLM font
  /// style with Default priority; every other font scrolls beneath it.
  Widget _buildFontBox(
      BuildContext context, bool isDark, List<String> fonts) {
    return _FontBox(isDark: isDark, fonts: fonts);
  }

}
