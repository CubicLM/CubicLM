/// CubicFiles — streaming result page for AI file actions and image OCR.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../services/file_manager/ai_file_helper.dart';
import '../../services/file_manager/fs_entry.dart';
import '../../utils/app_snackbar.dart';
import '../../theme/design_tokens.dart';

class AiFileResultView extends StatefulWidget {
  final FsEntry entry;
  final FileAiAction? action;
  final bool imageOcr;

  const AiFileResultView({
    super.key,
    required this.entry,
    this.action,
    this.imageOcr = false,
  });

  @override
  State<AiFileResultView> createState() => _AiFileResultViewState();
}

class _AiFileResultViewState extends State<AiFileResultView> {
  String _result = '';
  String? _error;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    setState(() {
      _busy = true;
      _error = null;
      _result = '';
    });
    try {
      if (widget.imageOcr) {
        _result = await AiFileHelper.extractImageText(widget.entry);
      } else {
        _result = await AiFileHelper.run(
          widget.entry,
          widget.action!,
          onToken: (token) {
            if (mounted) setState(() => _result += token);
          },
        );
      }
    } catch (e) {
      _error = e is FileAiException ? e.message : e.toString();
      _result = '';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.imageOcr
        ? 'Text Recognition'
        : AiFileHelper.actionLabel(widget.action!);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: appFont(fontSize: 15)),
            Text(widget.entry.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.firaCode(fontSize: 10)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Copy result',
            icon: const Icon(LucideIcons.copy, size: 19),
            onPressed: _result.isEmpty
                ? null
                : () async {
                    await Clipboard.setData(ClipboardData(text: _result));
                    if (context.mounted) {
                      AppSnackbar.showTop('Copied', 'Result copied to clipboard',
                          logHistory: false);
                    }
                  },
          ),
        ],
      ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(LucideIcons.alertCircle, size: 44),
                    const SizedBox(height: 14),
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _run,
                      icon: const Icon(LucideIcons.refreshCw),
                      label: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            )
          : SelectionArea(
              child: Markdown(
                data: _result.isEmpty && _busy ? 'Reading file…' : _result,
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
                selectable: false,
              ),
            ),
      bottomNavigationBar: _busy
          ? const SafeArea(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                    SizedBox(width: 12),
                    Text('CubicLM is working…'),
                  ],
                ),
              ),
            )
          : null,
    );
  }
}
