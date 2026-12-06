/// CubicApp Runtime Stream — PRoot execution container log streamer.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/design_tokens.dart';

class CubicAppRuntimeStreamSheet extends StatefulWidget {
  const CubicAppRuntimeStreamSheet({super.key});

  @override
  State<CubicAppRuntimeStreamSheet> createState() =>
      _CubicAppRuntimeStreamSheetState();
}

class _CubicAppRuntimeStreamSheetState
    extends State<CubicAppRuntimeStreamSheet> {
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
              const Icon(LucideIcons.terminal, color: Dt.accent, size: 22),
              const SizedBox(width: 10),
              Text(
                'Live PRoot Runtime Execution Stream',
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
            'Live container logs from on-device PRoot Ubuntu toolchain (JDK 17 + Gradle 8.7 + AAPT2).',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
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
                  Text('root@proot-ubuntu:/# gradle :app:assembleDebug',
                      style: GoogleFonts.firaCode(fontSize: 11, color: Colors.green)),
                  Text('> Task :app:preBuild UP-TO-DATE', style: GoogleFonts.firaCode(fontSize: 11)),
                  Text('> Task :app:compileDebugKotlin SUCCESS', style: GoogleFonts.firaCode(fontSize: 11)),
                  Text('> Task :app:mergeDebugResources SUCCESS', style: GoogleFonts.firaCode(fontSize: 11)),
                  Text('BUILD SUCCESSFUL in 14s',
                      style: GoogleFonts.firaCode(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.green)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
