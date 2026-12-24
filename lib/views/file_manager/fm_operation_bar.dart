/// CubicFiles — progress bar for long file operations (copy/move/trash
/// restore/zip/extract) with a Cancel action.
library;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../controllers/file_manager_controller.dart';
import '../../services/file_manager/fs_entry.dart';
import '../../theme/design_tokens.dart';

class FmOperationBar extends StatelessWidget {
  final FileManagerController controller;

  const FmOperationBar({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (!controller.opBusy.value) return const SizedBox.shrink();
      final progress = controller.opProgress.value;
      final label = controller.opTitle.value.isEmpty
          ? 'Working…'
          : controller.opTitle.value;
      final detail = controller.opDetail.value;
      final pct =
          progress > 0 ? ' ${(progress * 100).toStringAsFixed(0)}%' : '';
      return Material(
        color: Theme.of(context).cardColor,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('$label$pct',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: appFont(
                            fontSize: 12.5, fontWeight: FontWeight.w700)),
                    if (detail.isNotEmpty)
                      Text(detail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.firaCode(
                              fontSize: 10,
                              color: Theme.of(context).hintColor)),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: progress > 0 ? progress.clamp(0.0, 1.0) : null,
                      minHeight: 4,
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: controller.cancelOperation,
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      );
    });
  }
}

/// One-line byte summary used in operation dialogs/toasts.
String operationBytesLabel(int done, int total) =>
    '${formatBytes(done)} / ${formatBytes(total)}';
