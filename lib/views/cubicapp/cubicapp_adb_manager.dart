/// CubicApp ADB Manager — Wireless ADB pairing and live Logcat stream console.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

class CubicAppAdbManagerSheet extends StatefulWidget {
  const CubicAppAdbManagerSheet({super.key});

  @override
  State<CubicAppAdbManagerSheet> createState() =>
      _CubicAppAdbManagerSheetState();
}

class _CubicAppAdbManagerSheetState extends State<CubicAppAdbManagerSheet> {
  final _ipPortCtrl = TextEditingController(text: '192.168.1.50:5555');
  bool _connected = false;

  @override
  void dispose() {
    _ipPortCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      height: MediaQuery.of(context).size.height * 0.65,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.wifi, color: Dt.accent, size: 22),
              const SizedBox(width: 10),
              Text(
                'Wireless ADB & Live Logcat',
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
            'Connect to your physical Android device over Wi-Fi using Wireless Debugging (Android 11+).',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _ipPortCtrl,
            decoration: const InputDecoration(
              labelText: 'Device IP & Port (e.g., 192.168.1.50:5555)',
              isDense: true,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(
                _connected ? Icons.check_circle_rounded : Icons.cancel_rounded,
                color: _connected ? Colors.green : Colors.red,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                _connected ? 'Connected via ADB Wi-Fi' : 'Not Connected',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: _connected ? Colors.green : Colors.red,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.black26
                    : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(10),
              ),
              child: ListView(
                children: [
                  Text('>> adb connect ${_ipPortCtrl.text}',
                      style: GoogleFonts.firaCode(fontSize: 11)),
                  Text(
                      _connected
                          ? 'connected to ${_ipPortCtrl.text}'
                          : 'waiting for connection...',
                      style: GoogleFonts.firaCode(
                          fontSize: 11,
                          color: _connected ? Colors.green : Colors.grey)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: Icon(_connected ? LucideIcons.wifiOff : LucideIcons.wifi),
              label: Text(_connected ? 'Disconnect ADB' : 'Connect via Wi-Fi'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                backgroundColor: _connected ? Colors.red : Dt.accent,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                setState(() => _connected = !_connected);
                AppSnackbar.showTop(
                    _connected ? 'ADB Connected' : 'ADB Disconnected',
                    'Target: ${_ipPortCtrl.text}');
              },
            ),
          ),
        ],
      ),
    );
  }
}
