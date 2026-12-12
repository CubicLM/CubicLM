/// CubicAgent Workspace — document read/write tools.
///
/// The everyday workflow "here is a PDF/Word file — do the work and
/// give me a report back as PDF/Word" needs two capabilities plain
/// text tools cannot provide:
///
/// - read_document: extract text from PDF/DOCX/PPTX/XLSX/ODT/ODS/ODP
///   (and text formats) inside the workspace, paged by character
///   offset so long documents can be read fully without blowing the
///   context window in one call.
/// - make_document: turn markdown content (inline or from a workspace
///   .md/.txt file) into a real .pdf and/or .docx report file in the
///   workspace, then read the output back to verify it.
///
/// Extraction reuses [DocumentExtractorService] (Syncfusion PDF +
/// ZIP/XML docx) and [OfficeIO] (ODF/XLSX); DOCX writing reuses
/// [OfficeIO.writeDocx]; PDF writing uses the Syncfusion writer
/// (package:pdf output renders blank in Android PDFium — the own
/// PdfFileViewer engine — device-verified; Syncfusion output is
/// standard and renders everywhere).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../document_extractor_service.dart';
import '../documents/doc_models.dart';
import '../documents/office_io.dart';
import 'tool_interface.dart';

// DOCX goes through OfficeIO: the generic extractor's docx path
// returns 'null' text for these files (device/test-verified), while
// OfficeIO (the converter's own parser) reads them correctly.
const _extractViaExtractor = {'pdf', 'pptx'};
const _extractViaOfficeIO = {'docx', 'xlsx', 'odt', 'ods', 'odp'};
const _textExts = {
  'txt', 'md', 'json', 'csv', 'log', 'yaml', 'yml', 'xml', 'html',
  'dart', 'kt', 'java', 'js', 'ts', 'tsx', 'jsx', 'py', 'c', 'cpp',
  'h', 'hpp', 'go', 'rs', 'rb', 'php', 'css', 'scss', 'sh',
};

/// Jailed path resolution (mirrors the file tools' rules).
String? _jailed(String root, String rel) {
  if (root.trim().isEmpty || rel.trim().isEmpty) return null;
  if (rel.startsWith('/') || rel.startsWith('\\') || rel.contains(':')) {
    return null;
  }
  final parts = rel
      .replaceAll('\\', '/')
      .split('/')
      .where((p) => p.isNotEmpty && p != '.')
      .toList();
  if (parts.isEmpty || parts.any((p) => p == '..')) return null;
  String resolvedRoot;
  try {
    resolvedRoot = Directory(root).existsSync()
        ? Directory(root).resolveSymbolicLinksSync()
        : root;
  } catch (_) {
    return null;
  }
  resolvedRoot =
      resolvedRoot.replaceAll('\\', '/').replaceAll(RegExp(r'/+$'), '');
  final target = '$resolvedRoot/${parts.join('/')}';
  if (!target.startsWith('$resolvedRoot/')) return null;
  if (FileSystemEntity.typeSync(target, followLinks: false) ==
      FileSystemEntityType.link) {
    return null;
  }
  return target;
}

String _extOf(String path) {
  final base = path.replaceAll('\\', '/').split('/').last;
  final i = base.lastIndexOf('.');
  return i < 0 ? '' : base.substring(i + 1).toLowerCase();
}

/// Extract full plain text from a document file (any supported kind).
Future<String> extractDocumentText(String absPath) async {
  final ext = _extOf(absPath);
  if (_extractViaExtractor.contains(ext)) {
    return DocumentExtractorService.extractText(absPath, ext);
  }
  if (_extractViaOfficeIO.contains(ext)) {
    final bytes = await File(absPath).readAsBytes();
    final doc = await OfficeIO.read(
        DocFile(name: absPath.split('/').last, bytes: bytes));
    return doc.toPlainText();
  }
  if (_textExts.contains(ext)) {
    final bytes = await File(absPath).readAsBytes();
    return utf8.decode(bytes, allowMalformed: true);
  }
  throw UnsupportedError('Unsupported document type .$ext');
}

/// Read a document's text with character-offset paging.
class ReadDocumentTool extends Tool {
  @override
  String get name => 'read_document';

  @override
  String get description =>
      'Extract text from a document in the workspace (PDF, DOCX, PPTX, '
      'XLSX, ODT/ODS/ODP, TXT/MD/CSV/code) and return a slice. Use '
      'start_offset/max_chars to page through long documents fully. '
      'Prefer this over read_file for anything except plain source '
      'code. Scanned-image PDFs without a text layer return empty — '
      'say so instead of inventing contents.';

  @override
  Map<String, dynamic> get parameters => {
        'type': 'object',
        'properties': {
          'path': {
            'type': 'string',
            'description': 'Workspace-relative document path',
          },
          'start_offset': {
            'type': 'integer',
            'description': 'Character offset to start at (default 0)',
          },
          'max_chars': {
            'type': 'integer',
            'description': 'Max characters to return (default 20000, max 60000)',
          },
        },
        'required': ['path'],
      };

  @override
  ToolRisk get risk => ToolRisk.safe;

  @override
  Future<ToolResult> execute(
      Map<String, dynamic> args, ToolContext context) async {
    final path = (args['path'] as String? ?? '').trim();
    if (path.isEmpty) return ToolResult.error('Path is required.');
    final abs = _jailed(context.workspacePath, path);
    if (abs == null) {
      return ToolResult.error('Invalid path (traversal not allowed): $path');
    }
    if (!await File(abs).exists()) {
      return ToolResult.error('File not found: $path');
    }
    final ext = _extOf(path);
    final supported = _extractViaExtractor.contains(ext) ||
        _extractViaOfficeIO.contains(ext) ||
        _textExts.contains(ext);
    if (!supported) {
      return ToolResult.error(
          'Unsupported document type .$ext. Supported: pdf, docx, pptx, '
          'xlsx, odt, ods, odp, txt, md, csv, json, log, code files.');
    }
    try {
      final text = await extractDocumentText(abs);
      final total = text.length;
      if (total == 0) {
        return ToolResult(
          output:
              '$path contains no extractable text. It is likely a scanned-image '
              'document; say so honestly instead of inventing contents. '
              '(For PDFs, CubicDocuments Converter can OCR pages.)',
          success: false,
        );
      }
      final start = ((args['start_offset'] as num?)?.toInt() ?? 0)
          .clamp(0, total);
      final maxChars =
          ((args['max_chars'] as num?)?.toInt() ?? 20000).clamp(1000, 60000);
      final end = (start + maxChars).clamp(start, total);
      final slice = text.substring(start, end);
      final buf = StringBuffer()
        ..writeln(
            '$path — $total chars total, showing chars $start–$end.')
        ..write(slice);
      if (end < total) {
        buf.writeln(
            '\n[… continues at start_offset=$end …]');
      }
      return ToolResult(
          output: buf.toString(), truncated: end < total);
    } catch (e) {
      return ToolResult.error('Failed to read document $path: $e');
    }
  }
}

// ── Markdown-lite → blocks ─────────────────────────────────────────

String _inlineClean(String s) => s
    .replaceAll(RegExp(r'!\[([^\]]*)\]\([^)]*\)'), r'$1')
    .replaceAll(RegExp(r'\[([^\]]+)\]\([^)]*\)'), r'$1')
    .replaceAll('**', '')
    .replaceAll('__', '')
    .replaceAll('`', '')
    .trim();

/// Parse markdown-lite into Office blocks (headings, paragraphs,
/// list items, tables, page breaks).
List<OfficeBlock> markdownToBlocks(String markdown) {
  final blocks = <OfficeBlock>[];
  final lines = markdown.replaceAll('\r\n', '\n').split('\n');
  final para = StringBuffer();

  void flushPara() {
    final t = _inlineClean(para.toString());
    para.clear();
    if (t.isNotEmpty) {
      blocks.add(OfficeBlock(kind: BlockKind.paragraph, text: t));
    }
  }

  var i = 0;
  while (i < lines.length) {
    final line = lines[i];
    final trimmed = line.trim();
    if (trimmed.isEmpty) {
      flushPara();
      i++;
      continue;
    }
    final heading = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(trimmed);
    if (heading != null) {
      flushPara();
      blocks.add(OfficeBlock(
        kind: BlockKind.heading,
        level: heading.group(1)!.length,
        text: _inlineClean(heading.group(2)!),
      ));
      i++;
      continue;
    }
    if (trimmed == '---' || trimmed == '***') {
      flushPara();
      blocks.add(const OfficeBlock(kind: BlockKind.pageBreak));
      i++;
      continue;
    }
    if (trimmed.startsWith('|')) {
      flushPara();
      final rows = <List<String>>[];
      while (i < lines.length && lines[i].trim().startsWith('|')) {
        final cells = lines[i]
            .trim()
            .replaceAll(RegExp(r'^\||\|$'), '')
            .split('|')
            .map(_inlineClean)
            .toList();
        // Skip markdown separator rows (|---|---|).
        final isSep =
            cells.every((c) => RegExp(r'^:?-{2,}:?$').hasMatch(c));
        if (!isSep) rows.add(cells);
        i++;
      }
      if (rows.isNotEmpty) {
        blocks.add(OfficeBlock(kind: BlockKind.table, table: rows));
      }
      continue;
    }
    final bullet = RegExp(r'^[-*•]\s+(.*)$').firstMatch(trimmed) ??
        RegExp(r'^\d+[.)]\s+(.*)$').firstMatch(trimmed);
    if (bullet != null) {
      flushPara();
      blocks.add(OfficeBlock(
          kind: BlockKind.listItem, text: _inlineClean(bullet.group(1)!)));
      i++;
      continue;
    }
    if (trimmed.startsWith('> ')) {
      flushPara();
      para.write('${trimmed.substring(2)} ');
      i++;
      continue;
    }
    para.write('$trimmed ');
    i++;
  }
  flushPara();
  return blocks;
}

/// Render blocks to PDF bytes with a small classic writer: PDF 1.4,
/// classic xref table, plain `(text) Tj` lines with standard Type1
/// fonts and no font dictionaries beyond BaseFont. This exact shape
/// renders in our own PDFium viewer — Android PDFium blanks on
/// TJ-array text from package:pdf/Syncfusion output
/// (device-verified) — as well as in MuPDF/desktop viewers.
/// Latin-1 only; DOCX keeps full Unicode.
Future<Uint8List> blocksToPdf(List<OfficeBlock> blocks, String title) async {
  const pageW = 595.28;
  const pageH = 841.89;
  const margin = 40.0;
  const contentW = pageW - margin * 2;

  String esc(String s) {
    final b = StringBuffer();
    for (final rune in s.runes) {
      if (rune < 32 || rune > 255) {
        b.write('?');
      } else if (rune == 0x5C || rune == 0x28 || rune == 0x29) {
        b.write('\\${String.fromCharCode(rune)}');
      } else if (rune > 126) {
        b.write('\\${rune.toRadixString(8).padLeft(3, '0')}');
      } else {
        b.write(String.fromCharCode(rune));
      }
    }
    return b.toString();
  }

  int charsPerLine(double fontSize) =>
      ((contentW / (fontSize * 0.52)).floor()).clamp(20, 400);

  List<String> wrap(String text, double fontSize) {
    final perLine = charsPerLine(fontSize);
    final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final lines = <String>[];
    var current = '';
    for (final w in words) {
      if (current.isEmpty) {
        current = w;
      } else if (current.length + 1 + w.length <= perLine) {
        current = '$current $w';
      } else {
        lines.add(current);
        current = w;
      }
      while (current.length > perLine) {
        lines.add(current.substring(0, perLine));
        current = current.substring(perLine);
      }
    }
    if (current.isNotEmpty) lines.add(current);
    return lines.isEmpty ? [''] : lines;
  }

  // Per-page drawing state.
  final pageStreams = <String>[];
  var textOps = StringBuffer();
  var ruleOps = StringBuffer();
  var yTop = margin;
  var startedText = false;

  void flushPage() {
    final content = StringBuffer();
    if (startedText) {
      content.write(textOps.toString());
      content.write('ET\n');
    }
    content.write(ruleOps.toString());
    pageStreams.add(content.toString());
    textOps = StringBuffer();
    ruleOps = StringBuffer();
    yTop = margin;
    startedText = false;
  }

  void ensureSpace(double need) {
    if (yTop + need > pageH - margin) flushPage();
  }

  void textLine(String text, String fontRef, double size, double leading) {
    ensureSpace(leading);
    if (!startedText) {
      final baseline = pageH - yTop - size;
      textOps.write(
          'BT /$fontRef $size Tf $leading TL $margin ${baseline.toStringAsFixed(2)} Td ');
      startedText = true;
    } else {
      textOps.write('/$fontRef $size Tf $leading TL ');
    }
    textOps.write('(${esc(text)}) Tj T* ');
    yTop += leading;
  }

  void gap(double g) {
    ensureSpace(g);
    if (startedText) {
      textOps.write('$g TL T* ');
    }
    yTop += g;
  }

  void rule(double yTopLine) {
    final y = (pageH - yTopLine).toStringAsFixed(2);
    ruleOps.write(
        '0.4 w $margin $y m ${(pageW - margin).toStringAsFixed(2)} $y l S\n');
  }

  void wrappedText(String text, String fontRef, double size,
      double leading) {
    for (final line in wrap(text, size)) {
      textLine(line, fontRef, size, leading);
    }
  }

  if (blocks.isEmpty) {
    wrappedText(title, 'F2', 20, 26);
  }
  for (final b in blocks) {
    switch (b.kind) {
      case BlockKind.heading:
        final size = b.level <= 1
            ? 20.0
            : b.level == 2
                ? 16.0
                : 13.0;
        ensureSpace(60);
        gap(b.level <= 1 ? 10 : 6);
        wrappedText(b.text, 'F2', size, size + 5);
        gap(2);
      case BlockKind.listItem:
        wrappedText('- ${b.text}', 'F1', 11, 15);
      case BlockKind.table:
        if (b.table.isNotEmpty) {
          final hasHeader = b.table.length > 1 && b.table.first.length > 1;
          var startRow = 0;
          if (hasHeader) {
            ensureSpace(30);
            rule(yTop);
            textLine(b.table.first.join(' | '), 'F2', 9, 13);
            rule(yTop);
            startRow = 1;
          }
          for (var r = startRow; r < b.table.length; r++) {
            ensureSpace(15);
            textLine(b.table[r].join(' | '), 'F1', 9, 13);
            rule(yTop);
          }
          gap(4);
        }
      case BlockKind.pageBreak:
        flushPage();
      case BlockKind.image:
        break;
      case BlockKind.paragraph:
        wrappedText(b.text, 'F1', 11, 15);
        gap(2);
    }
  }
  flushPage();
  if (pageStreams.isEmpty) {
    pageStreams.add('');
  }

  // Assemble classic PDF (1.4, xref table).
  final out = BytesBuilder();
  final offsets = <int>[];
  void addObj(String body) {
    offsets.add(out.length);
    out.add(utf8.encode('${offsets.length} 0 obj\n$body\nendobj\n'));
  }

  // Object numbers: 1 Catalog, 2 Pages, 3 F1, 4 F2, then pairs.
  final pageObjNums = <int>[
    for (var i = 0; i < pageStreams.length; i++) 5 + i * 2,
  ];
  out.add(utf8.encode('%PDF-1.4\n'));
  addObj('<< /Type /Catalog /Pages 2 0 R >>');
  addObj(
      '<< /Type /Pages /Kids [${pageObjNums.map((n) => '$n 0 R').join(' ')}] /Count ${pageStreams.length} >>');
  addObj('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>');
  addObj('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>');
  for (var i = 0; i < pageStreams.length; i++) {
    final contentBytes =
        ZLibEncoder().convert(utf8.encode(pageStreams[i]));
    addObj(
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $pageW $pageH] /Contents ${6 + i * 2} 0 R /Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> >>');
    offsets.add(out.length);
    out.add(utf8.encode(
        '${offsets.length} 0 obj\n<< /Length ${contentBytes.length} /Filter /FlateDecode >>\nstream\n'));
    out.add(contentBytes);
    out.add(utf8.encode('\nendstream\nendobj\n'));
  }
  final xrefPos = out.length;
  final count = offsets.length + 1;
  final xref = StringBuffer()
    ..write('xref\n0 $count\n')
    ..write('0000000000 65535 f \n');
  for (final off in offsets) {
    xref.write('${off.toString().padLeft(10, '0')} 00000 n \n');
  }
  xref.write(
      'trailer\n<< /Size $count /Root 1 0 R >>\nstartxref\n$xrefPos\n%%EOF\n');
  out.add(utf8.encode(xref.toString()));
  return out.takeBytes();
}

/// True when the text leans on non-Latin scripts (Bengali, Devanagari,
/// CJK, Arabic…) that the PDF base fonts cannot render.
bool _hasHeavyNonLatin(String text) {
  var nonLatin = 0;
  var letters = 0;
  for (final rune in text.runes) {
    final ch = String.fromCharCode(rune);
    if (RegExp(r'[A-Za-z]').hasMatch(ch)) letters++;
    if (rune > 0x24F) nonLatin++;
  }
  return letters > 0 && nonLatin > letters * 0.3;
}

String _slugifyFile(String name) {
  var s = name
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  if (s.isEmpty) s = 'document';
  if (s.length > 60) s = s.substring(0, 60);
  return s;
}

/// Create a PDF/DOCX report file in the workspace from markdown.
class MakeDocumentTool extends Tool {
  @override
  String get name => 'make_document';

  @override
  String get description =>
      'Create a finished document file in the workspace from markdown: '
      'a polished PDF and/or Word .docx report (plus the .md source '
      'when content is given inline). Use after read_document/'
      'write_file when the user asks for a report, letter, resume or '
      'any deliverable file. Output is read back to verify the text '
      'layer. NOTE: PDF uses Latin base fonts — for Bengali/other '
      'non-Latin scripts the DOCX keeps full Unicode';

  @override
  Map<String, dynamic> get parameters => {
        'type': 'object',
        'properties': {
          'markdown': {
            'type': 'string',
            'description':
                'Markdown content (headings #, bullets -, tables |..|). Provide this OR content_path.',
          },
          'content_path': {
            'type': 'string',
            'description':
                'Workspace-relative .md/.txt file to render instead of inline markdown',
          },
          'title': {
            'type': 'string',
            'description': 'Document title (default: first heading or file name)',
          },
          'format': {
            'type': 'string',
            'enum': ['both', 'pdf', 'docx', 'md'],
            'description': 'Output format(s). Default: both (pdf + docx).',
          },
          'filename': {
            'type': 'string',
            'description':
                'Base file name without extension (default: title slug)',
          },
        },
      };

  @override
  ToolRisk get risk => ToolRisk.review;

  @override
  Future<ToolResult> execute(
      Map<String, dynamic> args, ToolContext context) async {
    final root = context.workspacePath;
    if (root.isEmpty) {
      return ToolResult.error('No project is open in the workspace.');
    }
    String markdown;
    String? sourceRel;
    final contentPath = (args['content_path'] as String? ?? '').trim();
    final inline = args['markdown'] as String? ?? '';
    if (contentPath.isNotEmpty) {
      final abs = _jailed(root, contentPath);
      if (abs == null) {
        return ToolResult.error(
            'Invalid path (traversal not allowed): $contentPath');
      }
      if (!await File(abs).exists()) {
        return ToolResult.error('Source file not found: $contentPath');
      }
      markdown = await File(abs).readAsString();
      sourceRel = contentPath;
    } else if (inline.trim().isNotEmpty) {
      markdown = inline;
    } else {
      return ToolResult.error(
          'Provide either markdown content or content_path.');
    }
    if (markdown.trim().length < 10) {
      return ToolResult.error('Content is too short to make a document.');
    }

    final titleArg = (args['title'] as String? ?? '').trim();
    final firstHeading = RegExp(r'^#\s+(.*)$', multiLine: true)
        .firstMatch(markdown)
        ?.group(1)
        ?.trim();
    final title = titleArg.isNotEmpty
        ? titleArg
        : (firstHeading?.isNotEmpty == true
            ? firstHeading!
            : (sourceRel?.split('/').last.replaceAll(
                    RegExp(r'\.(md|txt)$', caseSensitive: false), '') ??
                'Document'));
    final base = _slugifyFile(
        (args['filename'] as String? ?? '').trim().isNotEmpty
            ? (args['filename'] as String).trim()
            : title);
    final format = (args['format'] as String? ?? 'both').toLowerCase();
    final wantPdf = format == 'both' || format == 'pdf';
    final wantDocx = format == 'both' || format == 'docx';
    final wantMd = format == 'md' || inline.trim().isNotEmpty;

    String dedupe(String rel) {
      var candidate = rel;
      var n = 2;
      while (File('$root/$candidate').existsSync()) {
        final dot = candidate.lastIndexOf('.');
        candidate =
            '${candidate.substring(0, dot)}-$n${candidate.substring(dot)}';
        n++;
      }
      return candidate;
    }

    final blocks = markdownToBlocks(markdown);
    final created = <String>[];
    final notes = <String>[];

    try {
      if (wantMd) {
        final rel = dedupe('$base.md');
        await File('$root/$rel').writeAsString(markdown);
        created.add(rel);
      }
      if (wantDocx) {
        final rel = dedupe('$base.docx');
        final bytes = OfficeIO.writeDocx(blocks, title: title);
        await File('$root/$rel').writeAsBytes(bytes);
        created.add(rel);
        // Read back to verify.
        try {
          final back = await OfficeIO.read(
              DocFile(name: rel.split('/').last, bytes: bytes));
          notes.add(
              'DOCX verified: ${back.blocks.length} blocks read back (${bytes.length} bytes).');
        } catch (e) {
          notes.add('DOCX read-back check failed: $e');
        }
      }
      if (wantPdf) {
        final rel = dedupe('$base.pdf');
        final bytes = await blocksToPdf(blocks, title);
        await File('$root/$rel').writeAsBytes(bytes);
        created.add(rel);
        if (_hasHeavyNonLatin(markdown)) {
          notes.add(
              'Caveat: this text uses non-Latin script(s); the PDF base fonts may not render those glyphs correctly — the DOCX keeps full Unicode and is the safe deliverable for such content.');
        }
        // Read back the text layer to verify.
        try {
          final back = await extractDocumentText('$root/$rel');
          notes.add(
              'PDF verified: text layer reads back ${back.length} chars (${bytes.length} bytes).');
          if (back.trim().length < 20) {
            notes.add(
                'Warning: very little text read back from the PDF — check the file before delivering.');
          }
        } catch (e) {
          notes.add('PDF read-back check failed: $e');
        }
      }
    } catch (e) {
      return ToolResult.error('Document creation failed: $e');
    }

    return ToolResult(
      output:
          'Created document "$title" in the workspace:\n${created.map((r) => '- $r').join('\n')}\n${notes.join('\n')}',
      modifiedFiles: created,
    );
  }
}

/// Get all built-in document tools.
List<Tool> documentTools() => [
      ReadDocumentTool(),
      MakeDocumentTool(),
    ];
