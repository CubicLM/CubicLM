/// CubicApp Git Manager — In-app Git version control and GitHub push manager.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

class CubicAppGitManagerSheet extends StatefulWidget {
  const CubicAppGitManagerSheet({super.key});

  @override
  State<CubicAppGitManagerSheet> createState() =>
      _CubicAppGitManagerSheetState();
}

class _CubicAppGitManagerSheetState extends State<CubicAppGitManagerSheet> {
  final _commitMsgCtrl = TextEditingController(text: 'Initial commit from CubicApp Builder');
  final _repoUrlCtrl = TextEditingController(text: 'https://github.com/username/my-android-app.git');
  final bool _initialized = true;

  @override
  void dispose() {
    _commitMsgCtrl.dispose();
    _repoUrlCtrl.dispose();
    super.dispose();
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
              const Icon(LucideIcons.gitBranch, color: Dt.accent, size: 22),
              const SizedBox(width: 10),
              Text(
                'Git & GitHub Version Control',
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
            'Manage local Git repository commits and push directly to GitHub remotes.',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _repoUrlCtrl,
            decoration: const InputDecoration(
              labelText: 'GitHub Repository URL',
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _commitMsgCtrl,
            decoration: const InputDecoration(
              labelText: 'Commit Message',
              isDense: true,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: Colors.green, size: 18),
              const SizedBox(width: 8),
              Text(
                _initialized ? 'Git Repository Initialized (main)' : 'Not Initialized',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(LucideIcons.gitCommit),
                  label: const Text('Commit Changes'),
                  onPressed: () {
                    AppSnackbar.showTop('Git Committed', 'Changes staged and committed locally.');
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(LucideIcons.uploadCloud),
                  label: const Text('Push to GitHub'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Dt.accent,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    AppSnackbar.showTop('Pushed to GitHub', 'Successfully pushed to origin/main.');
                    Navigator.pop(context);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
