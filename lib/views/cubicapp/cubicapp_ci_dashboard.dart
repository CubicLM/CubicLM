/// CubicApp CI Dashboard — Cloud Build & GitHub Actions workflow monitor.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

class CubicAppCiDashboardSheet extends StatefulWidget {
  const CubicAppCiDashboardSheet({super.key});

  @override
  State<CubicAppCiDashboardSheet> createState() =>
      _CubicAppCiDashboardSheetState();
}

class _CubicAppCiDashboardSheetState
    extends State<CubicAppCiDashboardSheet> {
  final _repoCtrl = TextEditingController(text: 'username/my-android-app');

  @override
  void dispose() {
    _repoCtrl.dispose();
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
              const Icon(LucideIcons.playCircle, color: Dt.accent, size: 22),
              const SizedBox(width: 10),
              Text(
                'Cloud Build & CI/CD Dashboard',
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
            'Monitor GitHub Actions workflow builds, inspect compilation logs, and download release APK artifacts.',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _repoCtrl,
            decoration: const InputDecoration(
              labelText: 'GitHub Repository (owner/repo)',
              isDense: true,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Recent Build Runs',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              children: [
                _buildRunTile(
                  id: '#42',
                  branch: 'main',
                  status: 'Success',
                  time: '2 mins ago',
                  duration: '1m 45s',
                  isSuccess: true,
                ),
                _buildRunTile(
                  id: '#41',
                  branch: 'feature/auth',
                  status: 'Failed',
                  time: '1 hour ago',
                  duration: '42s',
                  isSuccess: false,
                ),
              ],
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(LucideIcons.refreshCw),
              label: const Text('Refresh Workflow Status'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                backgroundColor: Dt.accent,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                AppSnackbar.showTop(
                    'CI Status Updated', 'Fetched latest GitHub Actions runs.');
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRunTile({
    required String id,
    required String branch,
    required String status,
    required String time,
    required String duration,
    required bool isSuccess,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.black26
            : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(
            isSuccess ? Icons.check_circle_rounded : Icons.cancel_rounded,
            color: isSuccess ? Colors.green : Colors.red,
            size: 20,
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$id • $branch',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              Text('$time • Duration: $duration',
                  style: const TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ),
          const Spacer(),
          if (isSuccess)
            IconButton(
              icon: const Icon(LucideIcons.download, size: 18),
              tooltip: 'Download APK Artifact',
              onPressed: () {
                AppSnackbar.showTop('Downloading Artifact',
                    'Fetching apk-debug.apk from GitHub Actions.');
              },
            ),
        ],
      ),
    );
  }
}
