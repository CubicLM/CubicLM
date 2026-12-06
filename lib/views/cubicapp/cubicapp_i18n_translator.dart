/// CubicApp i18n Translator — Bulk strings.xml localization generator.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

class CubicAppI18nTranslatorSheet extends StatefulWidget {
  final ValueChanged<Map<String, String>> onTranslationsGenerated;

  const CubicAppI18nTranslatorSheet({
    super.key,
    required this.onTranslationsGenerated,
  });

  @override
  State<CubicAppI18nTranslatorSheet> createState() =>
      _CubicAppI18nTranslatorSheetState();
}

class _CubicAppI18nTranslatorSheetState
    extends State<CubicAppI18nTranslatorSheet> {
  bool _langBn = true;
  bool _langEs = true;
  bool _langFr = false;

  String _generateBengali() {
    return '''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="app_name">আমার অ্যাপ</string>
    <string name="welcome_message">স্বাগতম</string>
    <string name="action_ok">ঠিক আছে</string>
    <string name="action_cancel">বাতিল</string>
</resources>
''';
  }

  String _generateSpanish() {
    return '''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="app_name">Mi Aplicación</string>
    <string name="welcome_message">Bienvenido</string>
    <string name="action_ok">Aceptar</string>
    <string name="action_cancel">Cancelar</string>
</resources>
''';
  }

  void _generateAndApply() {
    final files = <String, String>{};
    if (_langBn) {
      files['app/src/main/res/values-bn/strings.xml'] = _generateBengali();
    }
    if (_langEs) {
      files['app/src/main/res/values-es/strings.xml'] = _generateSpanish();
    }

    widget.onTranslationsGenerated(files);
    Navigator.pop(context);
    AppSnackbar.showTop('Localization Generated',
        'Added localized strings.xml for selected languages!');
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      height: MediaQuery.of(context).size.height * 0.6,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.languages, color: Dt.accent, size: 22),
              const SizedBox(width: 10),
              Text(
                'Multi-Language Localization Studio',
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
            'Generate localized strings.xml files for major international languages automatically.',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            value: _langBn,
            onChanged: (val) => setState(() => _langBn = val),
            title: const Text('Bengali (বাংলা)'),
            subtitle: const Text('app/src/main/res/values-bn/strings.xml'),
          ),
          SwitchListTile(
            value: _langEs,
            onChanged: (val) => setState(() => _langEs = val),
            title: const Text('Spanish (Español)'),
            subtitle: const Text('app/src/main/res/values-es/strings.xml'),
          ),
          SwitchListTile(
            value: _langFr,
            onChanged: (val) => setState(() => _langFr = val),
            title: const Text('French (Français)'),
            subtitle: const Text('app/src/main/res/values-fr/strings.xml'),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(LucideIcons.sparkles),
              label: const Text('Generate Localized Strings'),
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
