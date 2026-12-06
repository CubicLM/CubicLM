import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// Termux/ANSI-inspired dark ink used throughout the converter workspace.
abstract final class DocInk {
  static const bg = Color(0xFF0D1117);
  static const panel = Color(0xFF161B22);
  static const raised = Color(0xFF1C2128);
  static const border = Color(0xFF30363D);
  static const text = Color(0xFFE6EDF3);
  static const muted = Color(0xFF8B949E);
  static const green = Color(0xFF3FB950);
  static const cyan = Color(0xFF39C5CF);
  static const blue = Color(0xFF58A6FF);
  static const purple = Color(0xFFBC8CFF);
  static const yellow = Color(0xFFD29922);
  static const orange = Color(0xFFF0883E);
  static const red = Color(0xFFF85149);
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

const categoryNames = <DocCategory, ({String label, String sub, Color color})>{
  DocCategory.organize: (
    label: 'Organize',
    sub: 'rearrange documents',
    color: DocInk.cyan
  ),
  DocCategory.convert: (
    label: 'Convert',
    sub: 'between formats',
    color: DocInk.blue
  ),
  DocCategory.edit: (
    label: 'Edit',
    sub: 'change content',
    color: DocInk.purple
  ),
  DocCategory.security: (
    label: 'Security',
    sub: 'protect & sign',
    color: DocInk.orange
  ),
  DocCategory.ai: (
    label: 'AI Magic',
    sub: 'understand documents',
    color: DocInk.green
  ),
  DocCategory.automata: (
    label: 'Automata Theory',
    sub: 'formal language solver',
    color: DocInk.yellow
  ),
};
