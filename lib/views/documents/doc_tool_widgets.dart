part of 'doc_tool_screen.dart';

extension _DocToolWidgets on _DocToolScreenState {
  Widget _sectionLabel(String label) => Text(
        label,
        style: GoogleFonts.firaCode(
          fontSize: 10.5,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w700,
          color: DocInk.of(context).cyan,
        ),
      );

  Widget _smallButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) =>
      OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 14),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          foregroundColor: DocInk.of(context).text,
          side: BorderSide(color: DocInk.of(context).border),
          padding: const EdgeInsets.symmetric(vertical: 8),
          textStyle: GoogleFonts.firaCode(fontSize: 11),
        ),
      );

  Widget _options() {
    final id = widget.tool.id;
    final pages = <Widget>[];
    if (['split_pdf', 'delete_pages', 'rotate_pdf', 'ocr_pdf'].contains(id)) {
      pages.add(_field(
        label: id == 'ocr_pdf'
            ? 'Pages to OCR  (e.g. 1-3,5 ; empty = all)'
            : 'Pages  (e.g. 1-3,5,9- ; empty = all)',
        controller: TextEditingController(text: _opt.pageSpec),
        onChanged: (v) => _opt.pageSpec = v,
      ));
      if (id == 'split_pdf') {
        pages.add(_toggle('One PDF per page', _opt.splitEach,
            (v) => _applyState(() => _opt.splitEach = v)));
      }
      if (id == 'rotate_pdf') {
        pages.add(_segment(
          'Direction',
          ['90°', '180°', '270°'],
          [90, 180, 270].indexOf(_opt.rotate),
          (i) => _applyState(() => _opt.rotate = [90, 180, 270][i]),
        ));
      }
    }
    if (id == 'merge_pdf') {
      pages.add(const DocHint(
          'Files are merged in the order shown above. Annotations/forms are preserved on the first file; later files are flattened.'));
    }
    if (id == 'edit_metadata') {
      pages.add(_field(
          label: 'Title',
          controller: TextEditingController(text: _opt.metaTitle),
          onChanged: (v) => _opt.metaTitle = v));
      pages.add(_field(
          label: 'Author',
          controller: TextEditingController(text: _opt.metaAuthor),
          onChanged: (v) => _opt.metaAuthor = v));
      pages.add(_field(
          label: 'Subject',
          controller: TextEditingController(text: _opt.metaSubject),
          onChanged: (v) => _opt.metaSubject = v));
      pages.add(_field(
          label: 'Keywords',
          controller: TextEditingController(text: _opt.metaKeywords),
          onChanged: (v) => _opt.metaKeywords = v));
    }
    if (id == 'protect_pdf') {
      pages.add(_toggle('Allow printing', _opt.allowPrint,
          (v) => _applyState(() => _opt.allowPrint = v)));
      pages.add(_toggle('Allow copying', _opt.allowCopy,
          (v) => _applyState(() => _opt.allowCopy = v)));
      pages.add(_toggle('Allow modification', _opt.allowModify,
          (v) => _applyState(() => _opt.allowModify = v)));
      pages.add(_toggle('Allow annotations', _opt.allowAnnotate,
          (v) => _applyState(() => _opt.allowAnnotate = v)));
    }
    if (id == 'watermark_pdf') {
      pages.add(_field(
        label: 'Opacity  (0.05 - 0.95)',
        controller: TextEditingController(text: '${_opt.watermarkOpacity}'),
        onChanged: (v) => _opt.watermarkOpacity =
            (double.tryParse(v) ?? 0.25).clamp(0.05, 0.95),
      ));
      pages.add(_field(
        label: 'Font size',
        controller: TextEditingController(text: '${_opt.watermarkFontSize}'),
        onChanged: (v) => _opt.watermarkFontSize =
            (int.tryParse(v) ?? 36).clamp(8, 200),
        number: true,
      ));
      pages.add(_dropdown(
        'Position',
        ['center', 'top', 'bottom'],
        _opt.watermarkPosition,
        (v) => _applyState(() => _opt.watermarkPosition = v!),
      ));
      pages.add(_field(
        label: 'Rotation (degrees)',
        controller: TextEditingController(text: '${_opt.watermarkAngle}'),
        onChanged: (v) => _opt.watermarkAngle = double.tryParse(v) ?? -45,
      ));
    }
    if (['ai_summary', 'doc_qa', 'translate_doc', 'ai_entity_extraction']
        .contains(id)) {
      pages.add(_toggle('Force local model', _opt.localOnly,
          (v) => _applyState(() => _opt.localOnly = v)));
      pages.add(_toggle('Redact PII before sending', _opt.redactPii,
          (v) => _applyState(() => _opt.redactPii = v)));
    }
    if (_isPdf && id != 'unlock_pdf') {
      pages.add(_field(
        label: 'PDF password (if protected)',
        controller: TextEditingController(text: _opt.inputPassword),
        onChanged: (v) => _opt.inputPassword = v,
        obscure: true,
      ));
    }
    if (id == 'protect_pdf') {
      pages.add(_field(
        label: 'New password',
        controller: TextEditingController(text: _opt.newPassword),
        onChanged: (v) => _opt.newPassword = v,
        obscure: true,
      ));
      pages.add(_field(
        label: 'Owner password (optional)',
        controller: TextEditingController(text: _opt.ownerPassword),
        onChanged: (v) => _opt.ownerPassword = v,
        obscure: true,
      ));
      pages.add(const DocHint('AES-256 encryption; keep your password safe.'));
    }
    if (id == 'unlock_pdf') {
      pages.add(_field(
        label: 'Current password',
        controller: TextEditingController(text: _opt.inputPassword),
        onChanged: (v) => _opt.inputPassword = v,
        obscure: true,
      ));
    }
    if (id == 'jpg_to_pdf') {
      pages.add(_dropdown(
        'Page size',
        ['auto', 'a4', 'letter', 'a5'],
        _opt.pageSize,
        (v) => _applyState(() => _opt.pageSize = v!),
      ));
      pages.add(_toggle('Landscape', _opt.landscape,
          (v) => _applyState(() => _opt.landscape = v)));
      pages.add(_toggle(
          'Fit inside page', _opt.fit, (v) => _applyState(() => _opt.fit = v)));
    }
    if (id == 'pdf_to_jpg' || id == 'ocr_pdf') {
      pages.add(_dropdown(
        'Resolution',
        ['100', '150', '200', '300'],
        _opt.dpi.round().toString(),
        (v) => _applyState(() => _opt.dpi = double.parse(v!)),
      ));
    }
    if (id == 'pdf_to_jpg') {
      pages.add(_toggle(
          'JPEG (off = PNG)', _opt.jpeg, (v) => _applyState(() => _opt.jpeg = v)));
      if (_opt.jpeg) {
        pages.add(_field(
          label: 'Quality  (1-100)',
          controller: TextEditingController(text: '${_opt.quality}'),
          onChanged: (v) =>
              _opt.quality = (int.tryParse(v) ?? 90).clamp(1, 100),
          number: true,
        ));
      }
    }
    if (id == 'pdf_to_ppt') {
      pages.add(_toggle('Visual pages (high fidelity)', _opt.visualPpt,
          (v) => _applyState(() => _opt.visualPpt = v)));
      pages.add(const DocHint(
          'Visual pages use a full-page image per slide. Off produces editable bullet slides.'));
    }
    if (id == 'replace_text') {
      pages.add(_field(
        label: 'Find text',
        controller: TextEditingController(text: _opt.find),
        onChanged: (v) => _opt.find = v,
      ));
      pages.add(_field(
        label: 'Replace with',
        controller: TextEditingController(text: _opt.replace),
        onChanged: (v) => _opt.replace = v,
      ));
      pages.add(const DocHint(
          'Replaces the whole line containing the match. Affected pages are rasterized, so text selection on those pages is lost.'));
    }
    if (id == 'ocr_pdf') {
      pages.add(_dropdown(
        'Language',
        ['latin', 'chinese', 'devanagari', 'japanese', 'korean'],
        _opt.script,
        (v) => _applyState(() => _opt.script = v!),
      ));
      pages.add(_dropdown(
        'Output',
        ['pdf', 'docx', 'xlsx', 'txt'],
        _opt.ocrOutput,
        (v) => _applyState(() => _opt.ocrOutput = v!),
        labels: const [
          'Searchable PDF',
          'Word (DOCX)',
          'Excel (XLSX)',
          'Text (TXT)',
        ],
      ));
      pages.add(const DocHint(
          'OCR uses ML Kit on-device and is available on Android / iOS. Text exports keep page breaks.'));
    }
    if (id == 'compress_pdf') {
      pages.add(_dropdown(
        'Compression',
        ['90', '75', '50'],
        '${_opt.compressQuality}',
        (v) => _applyState(() => _opt.compressQuality = int.parse(v!)),
        labels: const [
          'High quality (larger)',
          'Balanced',
          'Smallest file',
        ],
      ));
      pages.add(_dropdown(
        'Max image resolution',
        ['200', '150', '100'],
        '${_opt.compressDpi.round()}',
        (v) => _applyState(() => _opt.compressDpi = double.parse(v!)),
      ));
      pages.add(const DocHint(
          'Streams are re-encoded at maximum compression and images downsampled to the chosen resolution. The smaller of the two results is kept — the file never grows.'));
    }
    if (id == 'extract_images') {
      pages.add(const DocHint(
          'Embedded JPEGs are saved as-is; Flate / RGB / CMYK / indexed images become PNG. Fax scans are skipped.'));
    }
    if (id == 'ai_summary') {
      pages.add(_field(
        label: 'Focus',
        controller: TextEditingController(text: _opt.focus),
        onChanged: (v) => _opt.focus = v,
      ));
      pages.add(const DocHint(
          'Uses your active cloud model, or the loaded on-device model. Long documents are summarized in sections.'));
    }
    if (id == 'watermark_pdf') {
      pages.add(_field(
        label: 'Watermark text',
        controller: TextEditingController(text: _opt.watermarkText),
        onChanged: (v) => _opt.watermarkText = v,
      ));
    }
    if (id == 'pdf_redaction') {
      pages.add(_field(
        label: 'Keyword to redact',
        controller: TextEditingController(text: _opt.redactKeyword),
        onChanged: (v) => _opt.redactKeyword = v,
      ));
      pages.add(const DocHint(
          'Matching pages are rasterized so the removed text cannot be recovered.'));
    }
    if (id == 'doc_qa') {
      pages.add(_field(
        label: 'Your question',
        controller: TextEditingController(text: _opt.question),
        onChanged: (v) => _opt.question = v,
      ));
      pages.add(const DocHint(
          'Long documents are searched by section; the most relevant passages are sent to the model.'));
    }
    if (id == 'translate_doc') {
      pages.add(_field(
        label: 'Target language',
        controller: TextEditingController(text: _opt.targetLanguage),
        onChanged: (v) => _opt.targetLanguage = v,
      ));
    }
    if (pages.isEmpty) {
      pages.add(const DocHint('No options needed — just run the tool.'));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: pages
          .map((w) =>
              Padding(padding: const EdgeInsets.only(bottom: 10), child: w))
          .toList(),
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    required ValueChanged<String> onChanged,
    bool obscure = false,
    bool number = false,
  }) =>
      TextField(
        controller: controller,
        onChanged: onChanged,
        obscureText: obscure,
        keyboardType: number ? TextInputType.number : null,
        style: GoogleFonts.firaCode(fontSize: 12, color: DocInk.of(context).text),
        cursorColor: DocInk.of(context).green,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: GoogleFonts.firaCode(fontSize: 10.5, color: DocInk.of(context).muted),
          filled: true,
          fillColor: DocInk.of(context).panel,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: DocInk.of(context).border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: DocInk.of(context).green),
          ),
        ),
      );

  Widget _toggle(String label, bool value, ValueChanged<bool> onChanged) =>
      InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Icon(
                value ? LucideIcons.checkSquare : LucideIcons.square,
                size: 16,
                color: value ? DocInk.of(context).green : DocInk.of(context).muted,
              ),
              const SizedBox(width: 8),
              Text(label,
                  style:
                      GoogleFonts.firaCode(fontSize: 11.5, color: DocInk.of(context).text)),
            ],
          ),
        ),
      );

  Widget _dropdown(String label, List<String> values, String value,
          ValueChanged<String?> onChanged,
          {List<String>? labels}) =>
      InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          labelStyle: GoogleFonts.firaCode(fontSize: 10.5, color: DocInk.of(context).muted),
          filled: true,
          fillColor: DocInk.of(context).panel,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: DocInk.of(context).border),
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: DocInk.of(context).border),
          ),
        ),
        child: DropdownButton<String>(
          value: values.contains(value) ? value : values.first,
          dropdownColor: DocInk.of(context).panel,
          isExpanded: true,
          underline: const SizedBox.shrink(),
          style: GoogleFonts.firaCode(fontSize: 12, color: DocInk.of(context).text),
          items: [
            for (var i = 0; i < values.length; i++)
              DropdownMenuItem(
                value: values[i],
                child: Text(labels?[i] ?? values[i]),
              ),
          ],
          onChanged: onChanged,
        ),
      );

  Widget _segment(
    String label,
    List<String> labels,
    int selected,
    ValueChanged<int> onChanged,
  ) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DocHint(label),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < labels.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => onChanged(i),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: selected == i
                          ? DocInk.of(context).green.withValues(alpha: 0.15)
                          : null,
                      foregroundColor:
                          selected == i ? DocInk.of(context).green : DocInk.of(context).text,
                      side: BorderSide(
                          color: selected == i ? DocInk.of(context).green : DocInk.of(context).border),
                      textStyle: GoogleFonts.firaCode(fontSize: 11),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    child: Text(labels[i]),
                  ),
                ),
              ],
            ],
          ),
        ],
      );
}
