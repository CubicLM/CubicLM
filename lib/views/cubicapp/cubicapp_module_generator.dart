/// CubicApp Module Generator — Multi-module & Clean Architecture scaffolder.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

class CubicAppModuleGeneratorSheet extends StatefulWidget {
  final ValueChanged<Map<String, String>> onModulesGenerated;

  const CubicAppModuleGeneratorSheet({
    super.key,
    required this.onModulesGenerated,
  });

  @override
  State<CubicAppModuleGeneratorSheet> createState() =>
      _CubicAppModuleGeneratorSheetState();
}

class _CubicAppModuleGeneratorSheetState
    extends State<CubicAppModuleGeneratorSheet> {
  bool _includeCoreNetwork = true;
  bool _includeCoreDatabase = true;
  bool _includeFeatureAuth = true;

  String _generateModuleBuildGradle(String namespace) {
    return '''plugins {
    id("com.android.library")
    id("kotlin-android")
}

android {
    namespace = "$namespace"
    compileSdk = 34

    defaultConfig {
        minSdk = 21
    }
}
''';
  }

  void _generateAndApply() {
    final files = <String, String>{};
    if (_includeCoreNetwork) {
      files['core/network/build.gradle.kts'] =
          _generateModuleBuildGradle('com.cubicapp.core.network');
    }
    if (_includeCoreDatabase) {
      files['core/database/build.gradle.kts'] =
          _generateModuleBuildGradle('com.cubicapp.core.database');
    }
    if (_includeFeatureAuth) {
      files['feature/auth/build.gradle.kts'] =
          _generateModuleBuildGradle('com.cubicapp.feature.auth');
    }

    widget.onModulesGenerated(files);
    Navigator.pop(context);
    AppSnackbar.showTop('Multi-Module Scaffold Complete',
        'Scaffolded Clean Architecture Gradle modules!');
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
              const Icon(LucideIcons.boxes, color: Dt.accent, size: 22),
              const SizedBox(width: 10),
              Text(
                'Multi-Module Clean Architecture Generator',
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
            'Scaffold multi-module Android project structure with modular build.gradle.kts files.',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            value: _includeCoreNetwork,
            onChanged: (val) => setState(() => _includeCoreNetwork = val),
            title: const Text(':core:network Module'),
            subtitle: const Text('Retrofit, Ktor, REST API client module'),
          ),
          SwitchListTile(
            value: _includeCoreDatabase,
            onChanged: (val) => setState(() => _includeCoreDatabase = val),
            title: const Text(':core:database Module'),
            subtitle: const Text('Room DB, DataStore preferences module'),
          ),
          SwitchListTile(
            value: _includeFeatureAuth,
            onChanged: (val) => setState(() => _includeFeatureAuth = val),
            title: const Text(':feature:auth Module'),
            subtitle: const Text('Login, Register, User profile feature module'),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(LucideIcons.sparkles),
              label: const Text('Generate Multi-Module Scaffold'),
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
