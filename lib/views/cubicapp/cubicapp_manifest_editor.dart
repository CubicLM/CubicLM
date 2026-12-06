/// CubicApp Manifest Editor — Visual permission and component manager for AndroidManifest.xml.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

class ManifestPermission {
  final String key;
  final String label;
  final String description;

  const ManifestPermission({
    required this.key,
    required this.label,
    required this.description,
  });
}

const commonAndroidPermissions = [
  ManifestPermission(
    key: 'android.permission.INTERNET',
    label: 'Internet Access',
    description: 'Allows app to create network sockets and fetch web data.',
  ),
  ManifestPermission(
    key: 'android.permission.CAMERA',
    label: 'Camera',
    description: 'Required to capture photos and video streams.',
  ),
  ManifestPermission(
    key: 'android.permission.ACCESS_FINE_LOCATION',
    label: 'Fine Location (GPS)',
    description: 'Access precise location data from GPS and cell towers.',
  ),
  ManifestPermission(
    key: 'android.permission.READ_EXTERNAL_STORAGE',
    label: 'Read Storage / Media',
    description: 'Access photos, videos, and files stored on device.',
  ),
  ManifestPermission(
    key: 'android.permission.RECORD_AUDIO',
    label: 'Microphone',
    description: 'Record audio for voice input or sound recording.',
  ),
  ManifestPermission(
    key: 'android.permission.POST_NOTIFICATIONS',
    label: 'Post Notifications',
    description: 'Show push and local notifications (Android 13+).',
  ),
  ManifestPermission(
    key: 'android.permission.VIBRATE',
    label: 'Haptic Feedback / Vibrate',
    description: 'Control device vibration hardware for touch feedback.',
  ),
];

class CubicAppManifestEditorSheet extends StatefulWidget {
  final String currentManifestXml;
  final ValueChanged<String> onManifestUpdated;

  const CubicAppManifestEditorSheet({
    super.key,
    required this.currentManifestXml,
    required this.onManifestUpdated,
  });

  @override
  State<CubicAppManifestEditorSheet> createState() =>
      _CubicAppManifestEditorSheetState();
}

class _CubicAppManifestEditorSheetState
    extends State<CubicAppManifestEditorSheet> {
  late Set<String> _enabledPermissions;

  @override
  void initState() {
    super.initState();
    _enabledPermissions = _parsePermissions(widget.currentManifestXml);
  }

  Set<String> _parsePermissions(String xml) {
    final active = <String>{};
    for (final perm in commonAndroidPermissions) {
      if (xml.contains(perm.key)) {
        active.add(perm.key);
      }
    }
    return active;
  }

  String _buildUpdatedManifest() {
    var xml = widget.currentManifestXml;
    // Remove existing common permission tags
    for (final perm in commonAndroidPermissions) {
      final tag = '<uses-permission android:name="${perm.key}"/>\n';
      xml = xml.replaceAll(tag, '');
      xml = xml.replaceAll(
          '<uses-permission android:name="${perm.key}" />\n', '');
    }

    // Build new permission tags
    final permTags = StringBuffer();
    for (final p in _enabledPermissions) {
      permTags.writeln('    <uses-permission android:name="$p"/>');
    }

    if (xml.contains('<application')) {
      xml = xml.replaceFirst('<application', '${permTags.toString()}<application');
    }

    return xml;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      height: MediaQuery.of(context).size.height * 0.75,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.shieldCheck, color: Dt.accent, size: 22),
              const SizedBox(width: 10),
              Text(
                'AndroidManifest Permissions Editor',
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
            'Toggle Android permissions visually. CubicApp Builder will automatically update app/src/main/AndroidManifest.xml.',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView.builder(
              itemCount: commonAndroidPermissions.length,
              itemBuilder: (ctx, idx) {
                final perm = commonAndroidPermissions[idx];
                final isChecked = _enabledPermissions.contains(perm.key);
                return SwitchListTile(
                  value: isChecked,
                  onChanged: (enabled) {
                    setState(() {
                      if (enabled) {
                        _enabledPermissions.add(perm.key);
                      } else {
                        _enabledPermissions.remove(perm.key);
                      }
                    });
                  },
                  title: Text(
                    perm.label,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${perm.key}\n${perm.description}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.6),
                    ),
                  ),
                  isThreeLine: true,
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(LucideIcons.check),
              label: const Text('Apply Changes to Manifest'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                backgroundColor: Dt.accent,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                final updated = _buildUpdatedManifest();
                widget.onManifestUpdated(updated);
                Navigator.pop(context);
                AppSnackbar.showTop('Manifest Updated',
                    'AndroidManifest.xml permissions saved successfully.');
              },
            ),
          ),
        ],
      ),
    );
  }
}
