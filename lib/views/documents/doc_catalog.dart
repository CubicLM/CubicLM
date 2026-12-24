import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// Converter palette as a [ThemeExtension], so CubicDocuments follows
/// the app light/dark theme instead of always rendering dark.
/// Access via `DocInk.of(context).bg` etc.; registered on the app
/// ThemeData (see core/theme.dart), with a brightness fallback.
class DocInk extends ThemeExtension<DocInk> {
  final Color bg;
  final Color panel;
  final Color raised;
  final Color border;
  final Color text;
  final Color muted;
  final Color green;
  final Color cyan;
  final Color blue;
  final Color purple;
  final Color yellow;
  final Color orange;
  final Color red;

  const DocInk({
    required this.bg,
    required this.panel,
    required this.raised,
    required this.border,
    required this.text,
    required this.muted,
    required this.green,
    required this.cyan,
    required this.blue,
    required this.purple,
    required this.yellow,
    required this.orange,
    required this.red,
  });

  /// Original GitHub-dark inspired palette (dark app theme).
  static const dark = DocInk(
    bg: Color(0xFF0D1117),
    panel: Color(0xFF161B22),
    raised: Color(0xFF1C2128),
    border: Color(0xFF30363D),
    text: Color(0xFFE6EDF3),
    muted: Color(0xFF8B949E),
    green: Color(0xFF3FB950),
    cyan: Color(0xFF39C5CF),
    blue: Color(0xFF58A6FF),
    purple: Color(0xFFBC8CFF),
    yellow: Color(0xFFD29922),
    orange: Color(0xFFF0883E),
    red: Color(0xFFF85149),
  );

  /// Warm light counterpart (matches the app's light canvas).
  static const light = DocInk(
    bg: Color(0xFFF8F4ED),
    panel: Color(0xFFFFFFFF),
    raised: Color(0xFFF3EDE2),
    border: Color(0xFFDCD4C6),
    text: Color(0xFF26221C),
    muted: Color(0xFF6F6A5E),
    green: Color(0xFF1E8A46),
    cyan: Color(0xFF0B7B8C),
    blue: Color(0xFF0969DA),
    purple: Color(0xFF8250DF),
    yellow: Color(0xFF9A6700),
    orange: Color(0xFFC2571B),
    red: Color(0xFFCF222E),
  );

  factory DocInk.of(BuildContext context) {
    final theme = Theme.of(context);
    final base = theme.extension<DocInk>() ??
        (theme.brightness == Brightness.dark ? dark : light);
    // Primary actions (run buttons, highlights) follow the user's
    // Personalize accent color, like the rest of the app.
    final primary = theme.primaryColor;
    return base.green == primary ? base : base.copyWith(green: primary);
  }

  @override
  DocInk copyWith({
    Color? bg,
    Color? panel,
    Color? raised,
    Color? border,
    Color? text,
    Color? muted,
    Color? green,
    Color? cyan,
    Color? blue,
    Color? purple,
    Color? yellow,
    Color? orange,
    Color? red,
  }) =>
      DocInk(
        bg: bg ?? this.bg,
        panel: panel ?? this.panel,
        raised: raised ?? this.raised,
        border: border ?? this.border,
        text: text ?? this.text,
        muted: muted ?? this.muted,
        green: green ?? this.green,
        cyan: cyan ?? this.cyan,
        blue: blue ?? this.blue,
        purple: purple ?? this.purple,
        yellow: yellow ?? this.yellow,
        orange: orange ?? this.orange,
        red: red ?? this.red,
      );

  @override
  ThemeExtension<DocInk> lerp(ThemeExtension<DocInk>? other, double t) {
    if (other is! DocInk) return this;
    Color? mix(Color a, Color b) => Color.lerp(a, b, t);
    return DocInk(
      bg: mix(bg, other.bg)!,
      panel: mix(panel, other.panel)!,
      raised: mix(raised, other.raised)!,
      border: mix(border, other.border)!,
      text: mix(text, other.text)!,
      muted: mix(muted, other.muted)!,
      green: mix(green, other.green)!,
      cyan: mix(cyan, other.cyan)!,
      blue: mix(blue, other.blue)!,
      purple: mix(purple, other.purple)!,
      yellow: mix(yellow, other.yellow)!,
      orange: mix(orange, other.orange)!,
      red: mix(red, other.red)!,
    );
  }
}

enum DocCategory { organize, convert, edit, security, ai, automata }

enum DocToolKind { flow, editor, signer, automata, grid }

class DocToolSpec {
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final DocCategory category;
  final List<String> extensions;
  final bool multiple;
  final DocToolKind kind;

  const DocToolSpec({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.category,
    required this.extensions,
    this.multiple = false,
    this.kind = DocToolKind.flow,
  });

  bool get acceptsImages => extensions.contains('jpg');

  String get fileHint => multiple
      ? '${extensions.take(4).join(' · ')} (multiple)'
      : extensions.join(' · ');
}

const pdfOnly = ['pdf'];
const imageTypes = ['jpg', 'jpeg', 'png', 'bmp', 'tiff', 'tif', 'gif', 'webp'];
const officeTypes = ['docx', 'doc', 'rtf', 'odt'];
const sheetTypes = ['xlsx', 'xls', 'xlsm', 'ods', 'csv'];
const slideTypes = ['pptx', 'ppt', 'odp'];
const summaryTypes = [
  'pdf',
  'docx',
  'xlsx',
  'pptx',
  'odt',
  'ods',
  'odp',
  'txt',
  'md',
  'rtf',
  'html',
  'csv'
];

const docTools = <DocToolSpec>[
  DocToolSpec(
    id: 'merge_pdf',
    title: 'Merge PDF',
    description: 'Combine multiple PDFs into one unified document.',
    icon: LucideIcons.gitMerge,
    category: DocCategory.organize,
    extensions: pdfOnly,
    multiple: true,
  ),
  DocToolSpec(
    id: 'pdf_compare',
    title: 'PDF Compare / Diff',
    description: 'Compare text between two versions of a PDF document.',
    icon: LucideIcons.gitCommit,
    category: DocCategory.organize,
    extensions: pdfOnly,
    multiple: true,
  ),
  DocToolSpec(
    id: 'pdf_grid_organizer',
    title: 'Visual Page Organizer',
    description: 'View page thumbnails to visually reorder, rotate or delete pages.',
    icon: LucideIcons.layoutGrid,
    category: DocCategory.organize,
    extensions: pdfOnly,
    kind: DocToolKind.grid,
  ),
  DocToolSpec(
    id: 'split_pdf',
    title: 'Split PDF',
    description: 'Extract pages or split into separate files.',
    icon: LucideIcons.scissors,
    category: DocCategory.organize,
    extensions: pdfOnly,
  ),
  DocToolSpec(
    id: 'delete_pages',
    title: 'Delete Pages',
    description: 'Remove unwanted pages from your PDF.',
    icon: LucideIcons.trash2,
    category: DocCategory.organize,
    extensions: pdfOnly,
  ),
  DocToolSpec(
    id: 'rotate_pdf',
    title: 'Rotate PDF',
    description: 'Rotate your PDF pages permanently.',
    icon: LucideIcons.rotateCw,
    category: DocCategory.organize,
    extensions: pdfOnly,
  ),
  DocToolSpec(
    id: 'word_to_pdf',
    title: 'Word to PDF',
    description: 'Convert DOC, DOCX, RTF and ODT documents to PDF.',
    icon: LucideIcons.fileText,
    category: DocCategory.convert,
    extensions: officeTypes,
    multiple: true,
  ),
  DocToolSpec(
    id: 'pdf_to_word',
    title: 'PDF to Word',
    description: 'Convert PDF to editable Word documents.',
    icon: LucideIcons.fileOutput,
    category: DocCategory.convert,
    extensions: pdfOnly,
    multiple: true,
  ),
  DocToolSpec(
    id: 'excel_to_pdf',
    title: 'Excel to PDF',
    description: 'Convert XLS, XLSX, ODS and CSV spreadsheets to PDF.',
    icon: LucideIcons.table2,
    category: DocCategory.convert,
    extensions: sheetTypes,
    multiple: true,
  ),
  DocToolSpec(
    id: 'pdf_to_excel',
    title: 'PDF to Excel',
    description: 'Extract PDF text into an editable Excel grid (position-based columns).',
    icon: LucideIcons.table,
    category: DocCategory.convert,
    extensions: pdfOnly,
    multiple: true,
  ),
  DocToolSpec(
    id: 'ppt_to_pdf',
    title: 'PowerPoint to PDF',
    description: 'Convert PPT, PPTX and ODP slideshows to PDF.',
    icon: LucideIcons.presentation,
    category: DocCategory.convert,
    extensions: slideTypes,
    multiple: true,
  ),
  DocToolSpec(
    id: 'pdf_to_ppt',
    title: 'PDF to Powerpoint',
    description:
        'Turn PDF pages into editable bullet slides or high-fidelity full-page slides.',
    icon: LucideIcons.fileType2,
    category: DocCategory.convert,
    extensions: pdfOnly,
    multiple: true,
  ),
  DocToolSpec(
    id: 'jpg_to_pdf',
    title: 'JPG to PDF',
    description: 'Convert JPG, PNG, BMP, TIFF images to PDF.',
    icon: LucideIcons.image,
    category: DocCategory.convert,
    extensions: imageTypes,
    multiple: true,
  ),
  DocToolSpec(
    id: 'pdf_to_jpg',
    title: 'PDF to JPG',
    description: 'Convert PDF pages to images.',
    icon: LucideIcons.fileDown,
    category: DocCategory.convert,
    extensions: pdfOnly,
    multiple: true,
  ),
  DocToolSpec(
    id: 'extract_images',
    title: 'Extract PDF Images',
    description: 'Scrape all images from a PDF file.',
    icon: LucideIcons.copy,
    category: DocCategory.convert,
    extensions: pdfOnly,
    multiple: true,
  ),
  DocToolSpec(
    id: 'openoffice_to_pdf',
    title: 'OpenOffice to PDF',
    description: 'Convert ODT, ODS, ODP to PDF.',
    icon: LucideIcons.fileUp,
    category: DocCategory.convert,
    extensions: ['odt', 'ods', 'odp'],
    multiple: true,
  ),
  DocToolSpec(
    id: 'edit_pdf',
    title: 'Edit PDF',
    description: 'Add text, shapes, and annotations to PDF.',
    icon: LucideIcons.pencil,
    category: DocCategory.edit,
    extensions: pdfOnly,
    kind: DocToolKind.editor,
  ),
  DocToolSpec(
    id: 'flatten_pdf',
    title: 'Flatten PDF',
    description:
        'Flatten pages to images, removing form fields and annotations while keeping the appearance.',
    icon: LucideIcons.layers,
    category: DocCategory.edit,
    extensions: pdfOnly,
  ),
  DocToolSpec(
    id: 'replace_text',
    title: 'Replace Text',
    description:
        'Replace whole matching text lines; affected pages are rasterized so the old text is removed.',
    icon: LucideIcons.type,
    category: DocCategory.edit,
    extensions: pdfOnly,
  ),
  DocToolSpec(
    id: 'ocr_pdf',
    title: 'OCR PDF',
    description: 'Make scanned PDFs searchable and selectable (Android / iOS).',
    icon: LucideIcons.scan,
    category: DocCategory.edit,
    extensions: pdfOnly,
    multiple: true,
  ),
  DocToolSpec(
    id: 'compress_pdf',
    title: 'Compress PDF',
    description: 'Reduce file size while maintaining quality.',
    icon: LucideIcons.minimize2,
    category: DocCategory.edit,
    extensions: pdfOnly,
    multiple: true,
  ),
  DocToolSpec(
    id: 'protect_pdf',
    title: 'Protect PDF',
    description: 'Encrypt your PDF with a password.',
    icon: LucideIcons.lock,
    category: DocCategory.security,
    extensions: pdfOnly,
    multiple: true,
  ),
  DocToolSpec(
    id: 'unlock_pdf',
    title: 'Unlock PDF',
    description: 'Remove password security from PDF.',
    icon: LucideIcons.unlock,
    category: DocCategory.security,
    extensions: pdfOnly,
    multiple: true,
  ),
  DocToolSpec(
    id: 'watermark_pdf',
    title: 'Watermark PDF',
    description: 'Stamp custom text or confidential watermark across PDF pages.',
    icon: LucideIcons.stamp,
    category: DocCategory.security,
    extensions: pdfOnly,
    multiple: true,
  ),
  DocToolSpec(
    id: 'pdf_redaction',
    title: 'PDF Redaction',
    description:
        'Permanently remove keyword matches; affected pages are rasterized so the text cannot be recovered.',
    icon: LucideIcons.eyeOff,
    category: DocCategory.security,
    extensions: pdfOnly,
    multiple: true,
  ),
  DocToolSpec(
    id: 'edit_metadata',
    title: 'Edit PDF Metadata',
    description: 'Edit PDF Title, Author, Subject, and Keywords properties.',
    icon: LucideIcons.fileCode2,
    category: DocCategory.security,
    extensions: pdfOnly,
  ),
  DocToolSpec(
    id: 'pdf_to_svg',
    title: 'PDF Text to SVG',
    description:
        'Export extracted PDF text as SVG text elements (not vector paths or page graphics).',
    icon: LucideIcons.image,
    category: DocCategory.convert,
    extensions: pdfOnly,
    multiple: true,
  ),
  DocToolSpec(
    id: 'redact_pdf',
    title: 'Redact PDF',
    description:
        'Permanently remove sensitive content by flattening the selected areas.',
    icon: LucideIcons.eraser,
    category: DocCategory.security,
    extensions: pdfOnly,
    kind: DocToolKind.editor,
  ),
  DocToolSpec(
    id: 'verify_signature',
    title: 'Check Signature',
    description:
        'Check whether a PDF contains a digital signature object (presence check, not cryptographic validation).',
    icon: LucideIcons.badgeCheck,
    category: DocCategory.security,
    extensions: pdfOnly,
  ),
  DocToolSpec(
    id: 'sign_pdf',
    title: 'Sign PDF',
    description: 'Add your signature to documents (drawn or digital ID).',
    icon: LucideIcons.penTool,
    category: DocCategory.security,
    extensions: pdfOnly,
    kind: DocToolKind.signer,
  ),
  DocToolSpec(
    id: 'ai_summary',
    title: 'AI Summary',
    description: 'Get concise summaries using your configured AI model.',
    icon: LucideIcons.sparkles,
    category: DocCategory.ai,
    extensions: summaryTypes,
    multiple: true,
  ),
  DocToolSpec(
    id: 'doc_qa',
    title: 'Chat with Document',
    description: 'Ask questions and get page citations from long documents.',
    icon: LucideIcons.messageSquare,
    category: DocCategory.ai,
    extensions: summaryTypes,
  ),
  DocToolSpec(
    id: 'translate_doc',
    title: 'Translate Document',
    description: 'Translate documents to another language preserving layout.',
    icon: LucideIcons.languages,
    category: DocCategory.ai,
    extensions: summaryTypes,
    multiple: true,
  ),
  DocToolSpec(
    id: 'ai_entity_extraction',
    title: 'AI Entity Extraction',
    description: 'Extract structured fields (Invoice #, Totals, Dates) into JSON.',
    icon: LucideIcons.fileSpreadsheet,
    category: DocCategory.ai,
    extensions: summaryTypes,
    multiple: true,
  ),
  DocToolSpec(
    id: 'automata_solver',
    title: 'Automata Theory Solver',
    description: 'DFA, NFA, Regex→NFA, NFA→DFA, DFA Minimize — all in one.',
    icon: LucideIcons.network,
    category: DocCategory.automata,
    extensions: [],
    kind: DocToolKind.automata,
  ),
];

final categoryNames = <DocCategory, ({String label, String sub, Color color})>{
  DocCategory.organize: (
    label: 'Organize',
    sub: 'rearrange documents',
    color: DocInk.dark.cyan
  ),
  DocCategory.convert: (
    label: 'Convert',
    sub: 'between formats',
    color: DocInk.dark.blue
  ),
  DocCategory.edit: (
    label: 'Edit',
    sub: 'change content',
    color: DocInk.dark.purple
  ),
  DocCategory.security: (
    label: 'Security',
    sub: 'protect & sign',
    color: DocInk.dark.orange
  ),
  DocCategory.ai: (
    label: 'AI Magic',
    sub: 'understand documents',
    color: DocInk.dark.green
  ),
  DocCategory.automata: (
    label: 'Automata Theory',
    sub: 'formal language solver',
    color: DocInk.dark.yellow
  ),
};
