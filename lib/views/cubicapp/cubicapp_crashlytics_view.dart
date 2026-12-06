/// CubicApp Crashlytics View — Firebase Crashlytics & ANR Health Metrics Dashboard.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';


class CubicAppCrashlyticsSheet extends StatefulWidget {
  const CubicAppCrashlyticsSheet({super.key});

  @override
  State<CubicAppCrashlyticsSheet> createState() =>
      _CubicAppCrashlyticsSheetState();
}

class _CubicAppCrashlyticsSheetState extends State<CubicAppCrashlyticsSheet> {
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
              const Icon(LucideIcons.activity, color: Colors.green, size: 22),
              const SizedBox(width: 10),
              Text(
                'Crashlytics & ANR Health Dashboard',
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
            'Monitor production crash rates, crash-free users percentage, and ANR (Application Not Responding) metrics.',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildMetricCard('Crash-Free Users', '99.8%', Colors.green),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetricCard('ANR Rate', '0.02%', Colors.blue),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Top Unhandled Exceptions',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              children: [
                _buildCrashTile(
                  exception: 'NullPointerException in MainActivity.kt:42',
                  occurrences: 3,
                  users: 2,
                ),
                _buildCrashTile(
                  exception: 'ActivityNotFoundException: No Activity found to handle Intent',
                  occurrences: 1,
                  users: 1,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard(String title, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(value, style: GoogleFonts.syne(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  Widget _buildCrashTile({
    required String exception,
    required int occurrences,
    required int users,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(exception,
              style: GoogleFonts.firaCode(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.red)),
          const SizedBox(height: 4),
          Text('$occurrences events • $users users affected',
              style: const TextStyle(fontSize: 11, color: Colors.grey)),
        ],
      ),
    );
  }
}
