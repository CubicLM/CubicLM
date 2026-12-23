part of '../ai_text_detector_view.dart';

extension _AiTextDetectorActions on _AiTextDetectorViewState {
  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (text.trim().isEmpty) return;
    _applyState(() {
      _input.text = text;
      _result = null;
      _afterResult = null;
      _humanized = null;
      _passes = 0;
      _error = '';
    });
  }

  Future<void> _importDocument() async {
    try {
      final res = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'docx', 'txt', 'md', 'pptx'],
      );
      if (res == null || res.files.isEmpty) return;
      final file = res.files.first;
      final path = file.path;
      if (path == null) return;

      _setStage('Extracting document text…');
      _applyState(() => _busy = true);
      final ext = file.extension ?? path.split('.').last;
      final text = await DocumentExtractorService.extractText(path, ext);
      if (!mounted) return;

      if (text.trim().isEmpty) {
        _applyState(() {
          _error = 'No readable text could be extracted from this document.';
          _busy = false;
          _stage = '';
        });
        return;
      }

      _applyState(() {
        _input.text = text;
        _result = null;
        _afterResult = null;
        _humanized = null;
        _passes = 0;
        _busy = false;
        _stage = '';
        _error = '';
      });
      Get.snackbar('Document Imported', 'Loaded text from ${file.name}');
    } catch (e) {
      if (!mounted) return;
      _applyState(() {
        _error = 'Failed to import document: $e';
        _busy = false;
        _stage = '';
      });
    }
  }

  Future<void> _exportDocument() async {
    final text = _humanized;
    if (text == null || text.trim().isEmpty) return;

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Export Humanized Document',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(LucideIcons.fileText, color: Dt.accent),
                title: const Text('Word Document (.docx)'),
                subtitle: const Text('Polished formatted Word report'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final blocks = text
                      .split(RegExp(r'\n\s*\n'))
                      .map((p) => OfficeBlock(kind: BlockKind.paragraph, text: p.trim()))
                      .toList();
                  final bytes = OfficeIO.writeDocx(blocks, title: 'Humanized Report');
                  final saved = await ExportFile.saveBytes(
                    bytes: bytes,
                    fileName: 'humanized_document.docx',
                    mimeType: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
                  );
                  if (saved != null) {
                    Get.snackbar('Exported', 'Saved to $saved');
                  }
                },
              ),
              ListTile(
                leading: const Icon(LucideIcons.fileCode, color: Dt.accent),
                title: const Text('Plain Text / Markdown (.txt)'),
                subtitle: const Text('UTF-8 plain text file'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final bytes = Uint8List.fromList(utf8.encode(text));
                  final saved = await ExportFile.saveBytes(
                    bytes: bytes,
                    fileName: 'humanized_document.txt',
                    mimeType: 'text/plain',
                  );
                  if (saved != null) {
                    Get.snackbar('Exported', 'Saved to $saved');
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _detect() async {
    final text = _input.text.trim();
    if (text.isEmpty) {
      _applyState(() => _error = 'Paste some text first.');
      return;
    }
    _applyState(() {
      _busy = true;
      _error = '';
      _stage = 'Analyzing style…';
      _humanized = null;
      _afterResult = null;
      _passes = 0;
    });
    try {
      final r = await TextDetectorService.detect(text, onStage: _setStage);
      if (!mounted) return;
      _applyState(() {
        _result = r;
        _busy = false;
        _stage = '';
      });
    } catch (e) {
      if (!mounted) return;
      _applyState(() {
        _error = e.toString();
        _busy = false;
        _stage = '';
      });
    }
  }

  Future<void> _humanize() async {
    final text = _input.text.trim();
    if (text.isEmpty) {
      _applyState(() => _error = 'Paste some text first.');
      return;
    }
    _applyState(() {
      _busy = true;
      _error = '';
      _stage = 'Preparing rewrite…';
      _humanized = null;
      _afterResult = null;
      _passes = 0;
    });
    try {
      final initial = _result ??
          await TextDetectorService.detect(text, onStage: _setStage);
      var check = initial;
      var current = text;
      var passes = 0;
      for (var pass = 0; pass < 2; pass++) {
        try {
          final flagged = check.sentences
              .where((s) => s.aiScore >= 60)
              .map((s) => s.text)
              .toList();
          current = await TextDetectorService.rewriteHuman(
            current,
            pass: pass,
            tone: _tone,
            feedback: check.signals
                .map((s) => '${s.label}: ${s.detail}')
                .toList(),
            flaggedSentences: flagged,
            onStage: _setStage,
          );
          _setStage('Re-checking AI probability…');
          check = await TextDetectorService.detect(current, onStage: _setStage);
        } catch (e) {
          if (pass == 0) rethrow;
          // Keep the previous pass result instead of losing it when a
          // later polish pass times out or fails.
          _setStage('Pass ${pass + 1} failed — keeping pass $pass result.');
          break;
        }
        passes++;
        if (check.aiProbability <= 35) break;
      }
      if (!mounted) return;
      _applyState(() {
        _result = initial;
        _humanized = current;
        _afterResult = check;
        _passes = passes;
        _busy = false;
        _stage = '';
      });
    } catch (e) {
      if (!mounted) return;
      _applyState(() {
        _error = e is TimeoutException
            ? 'The model took too long and timed out (3 min). Try again with shorter text, or switch model.'
            : e.toString();
        _busy = false;
        _stage = '';
      });
    }
  }

  Future<void> _copyHumanized() async {
    final text = _humanized;
    if (text == null) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    Get.snackbar('Copied', 'Humanized text copied to clipboard.');
  }

  void _useHumanized() {
    final text = _humanized;
    if (text == null) return;
    _applyState(() {
      _input.text = text;
      _result = _afterResult;
      _afterResult = null;
      _humanized = null;
      _error = '';
    });
  }

}
