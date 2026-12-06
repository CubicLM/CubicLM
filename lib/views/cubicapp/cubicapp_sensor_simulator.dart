/// CubicApp Sensor Simulator — Virtual hardware controls for GPS, network connectivity, and battery.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

class CubicAppSensorSimulatorSheet extends StatefulWidget {
  const CubicAppSensorSimulatorSheet({super.key});

  @override
  State<CubicAppSensorSimulatorSheet> createState() =>
      _CubicAppSensorSimulatorSheetState();
}

class _CubicAppSensorSimulatorSheetState
    extends State<CubicAppSensorSimulatorSheet> {
  final double _latitude = 37.7749;
  final double _longitude = -122.4194;
  bool _isOnline = true;
  double _batteryLevel = 85.0;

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
              const Icon(LucideIcons.compass, color: Dt.accent, size: 22),
              const SizedBox(width: 10),
              Text(
                'Virtual Hardware & Sensor Simulator',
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
            'Simulate device sensors, GPS coordinates, network connectivity, and battery levels during test preview.',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            value: _isOnline,
            onChanged: (val) => setState(() => _isOnline = val),
            title: const Text('Network Connectivity'),
            subtitle: Text(_isOnline ? 'Online (Wi-Fi / 5G)' : 'Offline (No Internet)'),
          ),
          const SizedBox(height: 8),
          Text('Battery Level: ${_batteryLevel.toInt()}%',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          Slider(
            value: _batteryLevel,
            min: 5,
            max: 100,
            divisions: 19,
            label: '${_batteryLevel.toInt()}%',
            onChanged: (val) => setState(() => _batteryLevel = val),
          ),
          const SizedBox(height: 8),
          const Text('Simulated GPS Location',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text('Lat: ${_latitude.toStringAsFixed(4)}',
                    style: GoogleFonts.firaCode(fontSize: 12)),
              ),
              Expanded(
                child: Text('Lng: ${_longitude.toStringAsFixed(4)}',
                    style: GoogleFonts.firaCode(fontSize: 12)),
              ),
            ],
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(LucideIcons.check),
              label: const Text('Apply Sensor Overrides'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                backgroundColor: Dt.accent,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(context);
                AppSnackbar.showTop('Sensor Overrides Active',
                    'Simulated GPS, Network(${_isOnline ? "Online" : "Offline"}), & Battery applied.');
              },
            ),
          ),
        ],
      ),
    );
  }
}
