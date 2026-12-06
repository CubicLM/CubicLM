/// CubicApp Asset Builder — Generates Adaptive Launcher Icons, M3 Theme.kt, and strings.xml.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

class CubicAppAssetBuilderSheet extends StatefulWidget {
  final Map<String, String> projectFiles;
  final ValueChanged<Map<String, String>> onFilesGenerated;

  const CubicAppAssetBuilderSheet({
    super.key,
    required this.projectFiles,
    required this.onFilesGenerated,
  });

  @override
  State<CubicAppAssetBuilderSheet> createState() =>
      _CubicAppAssetBuilderSheetState();
}

class _CubicAppAssetBuilderSheetState extends State<CubicAppAssetBuilderSheet> {
  Color _primaryColor = const Color(0xFF6750A4);
  Color _secondaryColor = const Color(0xFF625B71);
  String _appName = 'My CubicApp';

  @override
  void initState() {
    super.initState();
    // Try to parse existing app name from manifest or readme
    final readme = widget.projectFiles['README.md'];
    if (readme != null && readme.contains('# ')) {
      _appName = readme.split('\n').first.replaceAll('# ', '').trim();
    }
  }

  String _toHex(Color color) {
    return '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
  }

  String _generateColorsXml() {
    return '''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="purple_200">#FFBB86FC</color>
    <color name="purple_500">${_toHex(_primaryColor)}</color>
    <color name="purple_700">${_toHex(_secondaryColor)}</color>
    <color name="teal_200">#FF03DAC5</color>
    <color name="teal_700">#FF018786</color>
    <color name="black">#FF000000</color>
    <color name="white">#FFFFFFFF</color>
</resources>
''';
  }

  String _generateThemeKt() {
    return '''package com.cubicapp.generated

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

private val LightColors = lightColorScheme(
    primary = Color(0x${_primaryColor.toARGB32().toRadixString(16)}),
    secondary = Color(0x${_secondaryColor.toARGB32().toRadixString(16)}),
)

private val DarkColors = darkColorScheme(
    primary = Color(0x${_primaryColor.toARGB32().toRadixString(16)}),
    secondary = Color(0x${_secondaryColor.toARGB32().toRadixString(16)}),
)

@Composable
fun CubicAppTheme(
    darkTheme: Boolean = isSystemInDarkTheme(),
    content: @Composable () -> Unit
) {
    val colors = if (darkTheme) DarkColors else LightColors
    MaterialTheme(
        colorScheme = colors,
        content = content
    )
}
''';
  }

  String _generateAdaptiveIconXml() {
    return '''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/white"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
''';
  }

  String _generateStringsXml() {
    return '''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="app_name">$_appName</string>
    <string name="welcome_message">Welcome to $_appName</string>
    <string name="action_ok">OK</string>
    <string name="action_cancel">Cancel</string>
</resources>
''';
  }

  void _applyAssets() {
    final updates = <String, String>{};
    updates['app/src/main/res/values/colors.xml'] = _generateColorsXml();
    updates['app/src/main/res/values/strings.xml'] = _generateStringsXml();
    updates['app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml'] =
        _generateAdaptiveIconXml();
    updates['app/src/main/java/com/cubicapp/generated/Theme.kt'] =
        _generateThemeKt();

    widget.onFilesGenerated(updates);
    Navigator.pop(context);
    AppSnackbar.showTop('Assets Generated',
        'Material 3 Theme, colors.xml, strings.xml, & Adaptive Icons added!');
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      height: MediaQuery.of(context).size.height * 0.7,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.palette, color: Dt.accent, size: 22),
              const SizedBox(width: 10),
              Text(
                'Material 3 Theme & Asset Generator',
                style: GoogleFonts.syne(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Generate Material 3 Color Schemes, Theme.kt, adaptive launcher icons, and strings.xml automatically.',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
          // Primary Color Picker
          ListTile(
            leading: CircleAvatar(backgroundColor: _primaryColor),
            title: const Text('Primary Brand Color'),
            subtitle: Text(_toHex(_primaryColor)),
            trailing: ElevatedButton(
              onPressed: () {
                setState(() {
                  _primaryColor = _primaryColor == const Color(0xFF6750A4)
                      ? const Color(0xFF0061A4)
                      : const Color(0xFF6750A4);
                });
              },
              child: const Text('Toggle Preset'),
            ),
          ),
          // Secondary Color Picker
          ListTile(
            leading: CircleAvatar(backgroundColor: _secondaryColor),
            title: const Text('Secondary Brand Color'),
            subtitle: Text(_toHex(_secondaryColor)),
            trailing: ElevatedButton(
              onPressed: () {
                setState(() {
                  _secondaryColor = _secondaryColor == const Color(0xFF625B71)
                      ? const Color(0xFF535F70)
                      : const Color(0xFF625B71);
                });
              },
              child: const Text('Toggle Preset'),
            ),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(LucideIcons.sparkles),
              label: const Text('Generate Theme & Adaptive Assets'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                backgroundColor: Dt.accent,
                foregroundColor: Colors.white,
              ),
              onPressed: _applyAssets,
            ),
          ),
        ],
      ),
    );
  }
}
