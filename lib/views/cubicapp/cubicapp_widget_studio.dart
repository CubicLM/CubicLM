/// CubicApp Widget Studio — Jetpack Glance Home Screen AppWidget & Wear OS Widget studio.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

class CubicAppWidgetStudioSheet extends StatefulWidget {
  final ValueChanged<Map<String, String>> onWidgetGenerated;

  const CubicAppWidgetStudioSheet({
    super.key,
    required this.onWidgetGenerated,
  });

  @override
  State<CubicAppWidgetStudioSheet> createState() =>
      _CubicAppWidgetStudioSheetState();
}

class _CubicAppWidgetStudioSheetState extends State<CubicAppWidgetStudioSheet> {
  final _widgetNameCtrl = TextEditingController(text: 'MyHomeScreenWidget');

  @override
  void dispose() {
    _widgetNameCtrl.dispose();
    super.dispose();
  }

  String _generateGlanceWidget(String className) {
    return '''package com.cubicapp.generated.widget

import android.content.Context
import androidx.compose.runtime.Composable
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetReceiver
import androidx.glance.appwidget.provideContent
import androidx.glance.layout.*
import androidx.glance.text.Text

class $className : GlanceAppWidget() {
    override suspend fun provideGlance(context: Context, id: GlanceId) {
        provideContent {
            GlanceContent()
        }
    }

    @Composable
    private fun GlanceContent() {
        Column(
            modifier = GlanceModifier.fillMaxSize(),
            verticalAlignment = Alignment.Vertical.CenterVertically,
            horizontalAlignment = Alignment.Horizontal.CenterHorizontally
        ) {
            Text(text = "CubicApp Glance Widget")
        }
    }
}

class ${className}Receiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = $className()
}
''';
  }

  void _generateAndApply() {
    final name = _widgetNameCtrl.text.trim();
    if (name.isEmpty) return;

    final files = <String, String>{};
    files['app/src/main/java/com/cubicapp/generated/widget/$name.kt'] =
        _generateGlanceWidget(name);

    widget.onWidgetGenerated(files);
    Navigator.pop(context);
    AppSnackbar.showTop('Glance Widget Generated', 'Added $name.kt Glance AppWidget to project!');
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      height: MediaQuery.of(context).size.height * 0.55,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.layoutGrid, color: Dt.accent, size: 22),
              const SizedBox(width: 10),
              Text(
                'Jetpack Glance AppWidget Studio',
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
            'Generate Android Home Screen AppWidgets using modern Jetpack Glance Compose UI.',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _widgetNameCtrl,
            decoration: const InputDecoration(
              labelText: 'Widget Class Name',
              isDense: true,
            ),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(LucideIcons.sparkles),
              label: const Text('Generate Glance AppWidget'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                backgroundColor: Dt.accent,
                foregroundColor: Colors.white,
              ),
              onPressed: _generateAndApply,
            ),
          ),
        ],
      ),
    );
  }
}
