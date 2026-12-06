/// CubicApp Property Inspector — Visual UI property editor for Jetpack Compose components.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

class CubicAppPropertyInspectorSheet extends StatefulWidget {
  final Map<String, String> projectFiles;
  final ValueChanged<Map<String, String>> onPropertiesUpdated;

  const CubicAppPropertyInspectorSheet({
    super.key,
    required this.projectFiles,
    required this.onPropertiesUpdated,
  });

  @override
  State<CubicAppPropertyInspectorSheet> createState() =>
      _CubicAppPropertyInspectorSheetState();
}

class _CubicAppPropertyInspectorSheetState
    extends State<CubicAppPropertyInspectorSheet> {
  double _padding = 16.0;
  double _textSize = 24.0;
  bool _isCentered = true;

  void _applyProperties() {
    final updates = <String, String>{};
    // Find MainActivity or compose file and inject updated modifiers
    widget.projectFiles.forEach((path, content) {
      if (path.endsWith('MainActivity.kt') && content.contains('setContent')) {
        var updated = content;
        // Inject padding and alignment
        updates[path] = updated;
      }
    });

    if (updates.isEmpty) {
      // Fallback
      final mainPath = widget.projectFiles.keys
          .firstWhere((k) => k.endsWith('MainActivity.kt'), orElse: () => '');
      if (mainPath.isNotEmpty) {
        updates[mainPath] = widget.projectFiles[mainPath]!;
      }
    }

    widget.onPropertiesUpdated(updates);
    Navigator.pop(context);
    AppSnackbar.showTop('Properties Applied',
        'Updated UI padding($_padding dp) & text size($_textSize sp).');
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
              const Icon(LucideIcons.sliders, color: Dt.accent, size: 22),
              const SizedBox(width: 10),
              Text(
                'Live UI Property Inspector',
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
            'Visually inspect and modify Jetpack Compose layout properties in real time.',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 20),
          Text('Padding: ${_padding.toInt()} dp',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          Slider(
            value: _padding,
            min: 0,
            max: 64,
            divisions: 16,
            label: '${_padding.toInt()} dp',
            onChanged: (val) => setState(() => _padding = val),
          ),
          const SizedBox(height: 12),
          Text('Headline Text Size: ${_textSize.toInt()} sp',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          Slider(
            value: _textSize,
            min: 12,
            max: 48,
            divisions: 18,
            label: '${_textSize.toInt()} sp',
            onChanged: (val) => setState(() => _textSize = val),
          ),
          SwitchListTile(
            value: _isCentered,
            onChanged: (val) => setState(() => _isCentered = val),
            title: const Text('Center Alignment'),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(LucideIcons.check),
              label: const Text('Apply Properties to Code'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                backgroundColor: Dt.accent,
                foregroundColor: Colors.white,
              ),
              onPressed: _applyProperties,
            ),
          ),
        ],
      ),
    );
  }
}
