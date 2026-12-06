/// CubicApp AI Refactor — AI-powered Kotlin code refactoring assistant.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

class CubicAppAiRefactorSheet extends StatefulWidget {
  final ValueChanged<String> onRefactorRequested;

  const CubicAppAiRefactorSheet({
    super.key,
    required this.onRefactorRequested,
  });

  @override
  State<CubicAppAiRefactorSheet> createState() =>
      _CubicAppAiRefactorSheetState();
}

class _CubicAppAiRefactorSheetState extends State<CubicAppAiRefactorSheet> {
  final _promptCtrl = TextEditingController(
    text: 'Convert this Activity layout to modern Jetpack Compose M3',
  );

  @override
  void dispose() {
    _promptCtrl.dispose();
    super.dispose();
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
              const Icon(LucideIcons.wand2, color: Dt.accent, size: 22),
              const SizedBox(width: 10),
              Text(
                'AI Kotlin Refactoring Agent',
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
            'Ask AI to refactor, optimize, or convert your Android Kotlin code instantly.',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                label: const Text('Convert XML to Compose'),
                onPressed: () => setState(() => _promptCtrl.text =
                    'Convert this Activity layout to modern Jetpack Compose M3'),
              ),
              ActionChip(
                label: const Text('Add Coroutine Error Handling'),
                onPressed: () => setState(() => _promptCtrl.text =
                    'Add robust try-catch exception handling with Dispatchers.IO'),
              ),
              ActionChip(
                label: const Text('Extract Composable'),
                onPressed: () => setState(() => _promptCtrl.text =
                    'Extract repetitive UI into a reusable Composable function'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _promptCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Refactor Instruction',
              border: OutlineInputBorder(),
            ),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(LucideIcons.sparkles),
              label: const Text('Execute AI Refactor'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                backgroundColor: Dt.accent,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                final prompt = _promptCtrl.text.trim();
                if (prompt.isEmpty) return;
                widget.onRefactorRequested(prompt);
                Navigator.pop(context);
                AppSnackbar.showTop('AI Refactor Initiated',
                    'Processing refactoring instruction via AI model.');
              },
            ),
          ),
        ],
      ),
    );
  }
}
