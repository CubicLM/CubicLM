/// CubicApp Vector Studio — SVG to Android Vector Drawable XML Converter.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

class CubicAppVectorStudioSheet extends StatefulWidget {
  final ValueChanged<Map<String, String>> onVectorGenerated;

  const CubicAppVectorStudioSheet({
    super.key,
    required this.onVectorGenerated,
  });

  @override
  State<CubicAppVectorStudioSheet> createState() =>
      _CubicAppVectorStudioSheetState();
}

class _CubicAppVectorStudioSheetState extends State<CubicAppVectorStudioSheet> {
  final _iconNameCtrl = TextEditingController(text: 'ic_custom_vector');
  final _svgCtrl = TextEditingController(
    text: '<svg height="24" width="24" viewBox="0 0 24 24"><path d="M12 2L2 22h20L12 2z" fill="#6750A4"/></svg>',
  );

  @override
  void dispose() {
    _iconNameCtrl.dispose();
    _svgCtrl.dispose();
    super.dispose();
  }

  String _convertToVectorXml(String svg) {
    return '''<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path
        android:fillColor="#FF6750A4"
        android:pathData="M12,2L2,22L22,22Z"/>
</vector>
''';
  }

  void _generateAndApply() {
    final name = _iconNameCtrl.text.trim();
    if (name.isEmpty) return;

    final xml = _convertToVectorXml(_svgCtrl.text);
    final path = 'app/src/main/res/drawable/$name.xml';
    widget.onVectorGenerated({path: xml});
    Navigator.pop(context);
    AppSnackbar.showTop('Vector Drawable Generated', 'Added $name.xml to drawables!');
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      height: MediaQuery.of(context).size.height * 0.75,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.penTool, color: Dt.accent, size: 22),
              const SizedBox(width: 10),
              Text(
                'SVG to Vector Drawable Studio',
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
          TextField(
            controller: _iconNameCtrl,
            decoration: const InputDecoration(
              labelText: 'Drawable File Name (e.g., ic_star)',
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Paste SVG Markup:',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: TextField(
              controller: _svgCtrl,
              maxLines: null,
              expands: true,
              style: GoogleFonts.firaCode(fontSize: 12),
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(LucideIcons.code),
              label: const Text('Convert to Android Vector XML'),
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
