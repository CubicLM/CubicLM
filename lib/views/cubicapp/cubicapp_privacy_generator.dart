/// CubicApp Privacy Generator — Generates Google Play Store Privacy Policy and Data Safety declaration.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

class CubicAppPrivacyGeneratorSheet extends StatefulWidget {
  final ValueChanged<Map<String, String>> onPrivacyGenerated;

  const CubicAppPrivacyGeneratorSheet({
    super.key,
    required this.onPrivacyGenerated,
  });

  @override
  State<CubicAppPrivacyGeneratorSheet> createState() =>
      _CubicAppPrivacyGeneratorSheetState();
}

class _CubicAppPrivacyGeneratorSheetState
    extends State<CubicAppPrivacyGeneratorSheet> {
  final _appNameCtrl = TextEditingController(text: 'My Android App');
  final _developerCtrl = TextEditingController(text: 'Developer');

  @override
  void dispose() {
    _appNameCtrl.dispose();
    _developerCtrl.dispose();
    super.dispose();
  }

  String _generatePrivacyPolicy(String appName, String developer) {
    return '''# Privacy Policy for $appName

**Effective date:** ${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}

$developer ("us", "we", or "our") operates the $appName mobile application (the "Service").

This page informs you of our policies regarding the collection, use, and disclosure of personal data when you use our Service and the choices you have associated with that data.

## Information Collection and Use
We collect several different types of information for various purposes to provide and improve our Service to you.

### Types of Data Collected
- **Usage Data:** Information on how the application is accessed and used.
- **Diagnostics & Crash Logs:** Collected via Firebase Crashlytics to improve app stability.

## Security of Data
The security of your data is important to us, but remember that no method of transmission over the Internet or method of electronic storage is 100% secure.

## Changes to This Privacy Policy
We may update our Privacy Policy from time to time. We will notify you of any changes by posting the new Privacy Policy on this page.

## Contact Us
If you have any questions about this Privacy Policy, please contact us.
''';
  }

  void _generateAndApply() {
    final appName = _appNameCtrl.text.trim();
    final developer = _developerCtrl.text.trim();
    if (appName.isEmpty) return;

    final policy = _generatePrivacyPolicy(appName, developer);
    final files = {'PRIVACY_POLICY.md': policy};

    widget.onPrivacyGenerated(files);
    Navigator.pop(context);
    Clipboard.setData(ClipboardData(text: policy));
    AppSnackbar.showTop('Privacy Policy Generated',
        'PRIVACY_POLICY.md added to project & copied to clipboard!');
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
              const Icon(LucideIcons.shieldAlert, color: Dt.accent, size: 22),
              const SizedBox(width: 10),
              Text(
                'Play Store Privacy Policy Generator',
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
            'Generate a compliant Privacy Policy markdown document required for Google Play Console submission.',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _appNameCtrl,
            decoration: const InputDecoration(
              labelText: 'Application Name',
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _developerCtrl,
            decoration: const InputDecoration(
              labelText: 'Developer / Company Name',
              isDense: true,
            ),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(LucideIcons.fileText),
              label: const Text('Generate Privacy Policy Document'),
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
