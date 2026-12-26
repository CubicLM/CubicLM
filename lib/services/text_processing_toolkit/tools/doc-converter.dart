part of '../../text_processing_toolkit_service.dart';

/// Document Converter — tool implementation (doc-converter).

String _tptMarkdownToHtml(String md) {
  String esc(String s) => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
  var html = esc(md.replaceAll('\r\n', '\n'));
  // Fenced code blocks first, protecting their content.
  final codeBlocks = <String>[];
  html = html.replaceAllMapped(RegExp(r'```([^\n]*)\n([\s\S]*?)```'), (m) {
    final lang = m[1]!.trim();
    final cls = lang.isEmpty ? '' : ' class="language-${esc(lang)}"';
    codeBlocks.add('<pre><code$cls>${m[2]!}</code></pre>');
    return '\u0000CODE${codeBlocks.length - 1}\u0000';
  });
  html = html
      .replaceAllMapped(RegExp(r'^###### (.*)$', multiLine: true), (m) => '<h6>${m[1]}</h6>')
      .replaceAllMapped(RegExp(r'^##### (.*)$', multiLine: true), (m) => '<h5>${m[1]}</h5>')
      .replaceAllMapped(RegExp(r'^#### (.*)$', multiLine: true), (m) => '<h4>${m[1]}</h4>')
      .replaceAllMapped(RegExp(r'^### (.*)$', multiLine: true), (m) => '<h3>${m[1]}</h3>')
      .replaceAllMapped(RegExp(r'^## (.*)$', multiLine: true), (m) => '<h2>${m[1]}</h2>')
      .replaceAllMapped(RegExp(r'^# (.*)$', multiLine: true), (m) => '<h1>${m[1]}</h1>');
  html = html
      .replaceAllMapped(RegExp(r'`([^`]+)`'), (m) => '<code>${m[1]}</code>')
      .replaceAllMapped(RegExp(r'\*\*([^*]+)\*\*'), (m) => '<strong>${m[1]}</strong>')
      .replaceAllMapped(RegExp(r'__([^_]+)__'), (m) => '<strong>${m[1]}</strong>')
      .replaceAllMapped(RegExp(r'(?<!\*)\*([^*\n]+)\*(?!\*)'), (m) => '<em>${m[1]}</em>')
      .replaceAllMapped(RegExp(r'(?<!_)_([^_\n]+)_(?!_)'), (m) => '<em>${m[1]}</em>')
      .replaceAllMapped(RegExp(r'!\[([^\]]*)\]\(([^)\s]+)\)'), (m) => '<img alt="${m[1]}" src="${m[2]}">')
      .replaceAllMapped(RegExp(r'\[([^\]]+)\]\(([^)\s]+)\)'), (m) => '<a href="${m[2]}">${m[1]}</a>')
      .replaceAllMapped(RegExp(r'^(?:- |\* |\+ )(.*)$', multiLine: true), (m) => '<li>${m[1]}</li>')
      .replaceAllMapped(RegExp(r'^\d+\. (.*)$', multiLine: true), (m) => '<li>${m[1]}</li>');
  html = html.replaceAllMapped(RegExp(r'(?:<li>[\s\S]*?</li>\n?)+'), (m) {
    final body = m[0]!.replaceAll('\n', '');
    return '<ul>$body</ul>\n';
  });
  html = html.replaceAllMapped(RegExp(r'^---$', multiLine: true), (_) => '<hr>');
  // Wrap loose lines in paragraphs.
  final lines = html.split('\n');
  final out = <String>[];
  final buf = <String>[];
  bool isBlock(String l) =>
      RegExp(r'^\s*<(h[1-6]|ul|ol|li|pre|blockquote|hr|table|p|div|img)\b', caseSensitive: false)
          .hasMatch(l) ||
      RegExp(r'^\u0000CODE\d+\u0000$').hasMatch(l);
  void flushParagraph() {
    if (buf.isEmpty) return;
    final text = buf.map((l) => l.trim()).where((l) => l.isNotEmpty).join(' ');
    if (text.isNotEmpty) out.add('<p>$text</p>');
    buf.clear();
  }

  for (final line in lines) {
    if (line.trim().isEmpty) {
      flushParagraph();
      out.add('');
    } else if (isBlock(line)) {
      flushParagraph();
      out.add(line.trim());
    } else if (line.startsWith('> ')) {
      flushParagraph();
      out.add('<blockquote>${line.substring(2)}</blockquote>');
    } else {
      buf.add(line);
    }
  }
  flushParagraph();
  var result = out.join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
  for (var i = 0; i < codeBlocks.length; i++) {
    result = result.replaceAll('\u0000CODE$i\u0000', codeBlocks[i]);
  }
  return result;
}

String _tptHtmlToMarkdown(String html) {
  var s = html.replaceAll('\r\n', '\n');
  s = s
      .replaceAllMapped(RegExp(r'<h1[^>]*>([\s\S]*?)</h1>', caseSensitive: false), (m) => '# ${m[1]}\n')
      .replaceAllMapped(RegExp(r'<h2[^>]*>([\s\S]*?)</h2>', caseSensitive: false), (m) => '## ${m[1]}\n')
      .replaceAllMapped(RegExp(r'<h3[^>]*>([\s\S]*?)</h3>', caseSensitive: false), (m) => '### ${m[1]}\n')
      .replaceAllMapped(RegExp(r'<h4[^>]*>([\s\S]*?)</h4>', caseSensitive: false), (m) => '#### ${m[1]}\n')
      .replaceAllMapped(RegExp(r'<h5[^>]*>([\s\S]*?)</h5>', caseSensitive: false), (m) => '##### ${m[1]}\n')
      .replaceAllMapped(RegExp(r'<h6[^>]*>([\s\S]*?)</h6>', caseSensitive: false), (m) => '###### ${m[1]}\n')
      .replaceAllMapped(RegExp(r'<(?:strong|b)[^>]*>([\s\S]*?)</(?:strong|b)>', caseSensitive: false), (m) => '**${m[1]}**')
      .replaceAllMapped(RegExp(r'<(?:em|i)[^>]*>([\s\S]*?)</(?:em|i)>', caseSensitive: false), (m) => '*${m[1]}*')
      .replaceAllMapped(RegExp(r'<code[^>]*>([\s\S]*?)</code>', caseSensitive: false), (m) => '`${m[1]}`')
      .replaceAllMapped(RegExp(r'<pre[^>]*>([\s\S]*?)</pre>', caseSensitive: false), (m) => '```\n${m[1]}\n```\n')
      .replaceAllMapped(RegExp(r'<img[^>]*alt="([^"]*)"[^>]*src="([^"]*)"[^>]*>', caseSensitive: false), (m) => '![${m[1]}](${m[2]})')
      .replaceAllMapped(RegExp(r'<img[^>]*src="([^"]*)"[^>]*alt="([^"]*)"[^>]*>', caseSensitive: false), (m) => '![${m[2]}](${m[1]})')
      .replaceAllMapped(RegExp(r'<a[^>]*href="([^"]*)"[^>]*>([\s\S]*?)</a>', caseSensitive: false), (m) => '[${m[2]}](${m[1]})')
      .replaceAllMapped(RegExp(r'<li[^>]*>([\s\S]*?)</li>', caseSensitive: false), (m) => '- ${m[1]}\n')
      .replaceAllMapped(RegExp(r'</?(?:ul|ol|p)[^>]*>', caseSensitive: false), (_) => '\n')
      .replaceAllMapped(RegExp(r'<br\s*/?>\s*', caseSensitive: false), (_) => '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '');
  s = _htmlUnescape(s);
  s = s.replaceAll(RegExp(r'[ \t]+\n'), '\n').replaceAll(RegExp(r'\n{3,}'), '\n\n');
  return s.trim();
}

// ── Slug / keyword density ────────────────────────────────────────────────

String _tptLatexToHtml(String latex) {
  var s = latex;
  // Remove comments.
  s = s.replaceAllMapped(RegExp(r'(?<!\\)%.*$', multiLine: true), (_) => '');
  // Drop preamble up to \begin{document}.
  final bodyStart = s.indexOf(r'\begin{document}');
  if (bodyStart >= 0) {
    s = s.substring(bodyStart + r'\begin{document}'.length);
  }
  final bodyEnd = s.indexOf(r'\end{document}');
  if (bodyEnd >= 0) s = s.substring(0, bodyEnd);
  s = s
      .replaceAllMapped(RegExp(r'\\section\*?\{([^{}]*)\}'), (m) => '\n<h2>${m[1]}</h2>\n')
      .replaceAllMapped(RegExp(r'\\subsection\*?\{([^{}]*)\}'), (m) => '\n<h3>${m[1]}</h3>\n')
      .replaceAllMapped(RegExp(r'\\subsubsection\*?\{([^{}]*)\}'), (m) => '\n<h4>${m[1]}</h4>\n')
      .replaceAllMapped(RegExp(r'\\textbf\{([^{}]*)\}'), (m) => '<strong>${m[1]}</strong>')
      .replaceAllMapped(RegExp(r'\\textit\{([^{}]*)\}'), (m) => '<em>${m[1]}</em>')
      .replaceAllMapped(RegExp(r'\\emph\{([^{}]*)\}'), (m) => '<em>${m[1]}</em>')
      .replaceAllMapped(RegExp(r'\\texttt\{([^{}]*)\}'), (m) => '<code>${m[1]}</code>')
      .replaceAllMapped(RegExp(r'\\underline\{([^{}]*)\}'), (m) => '<u>${m[1]}</u>')
      .replaceAllMapped(RegExp(r'\\href\{([^{}]*)\}\{([^{}]*)\}'), (m) => '<a href="${m[1]}">${m[2]}</a>')
      .replaceAllMapped(RegExp(r'\\includegraphics(?:\[[^\]]*\])?\{([^{}]*)\}'), (m) => '<img src="${m[1]}" alt="">')
      .replaceAll(RegExp(r'\\item\s*'), '\n<li>')
      .replaceAll(RegExp(r'\\begin\{itemize\}'), '<ul>')
      .replaceAll(RegExp(r'\\end\{itemize\}'), '</ul>')
      .replaceAll(RegExp(r'\\begin\{enumerate\}'), '<ol>')
      .replaceAll(RegExp(r'\\end\{enumerate\}'), '</ol>')
      .replaceAll(RegExp(r'\\begin\{[^}]*\}'), '')
      .replaceAll(RegExp(r'\\end\{[^}]*\}'), '')
      .replaceAll(r'\\', '\n')
      .replaceAll(r'\,', ' ')
      .replaceAll('~', '\u00A0')
      .replaceAllMapped(RegExp(r'\\([%$&#_{}])'), (m) => m[1]!);
  // Escape stray HTML-sensitive text while preserving tags we inserted.
  final placeholders = <String>[];
  s = s.replaceAllMapped(RegExp(r'<[^>]+>'), (m) {
    placeholders.add(m[0]!);
    return '\u0000${placeholders.length - 1}\u0000';
  });
  s = s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
  for (var i = 0; i < placeholders.length; i++) {
    s = s.replaceAll('\u0000$i\u0000', placeholders[i]);
  }
  s = s.replaceAllMapped(RegExp(r'<li>([\s\S]*?)(?=\n<li>|\n</[ou]l>|$)'), (m) {
    return '<li>${m[1]!.trim()}</li>';
  });
  final blocks = s
      .split(RegExp(r'\n\s*\n'))
      .map((b) => b.trim())
      .where((b) => b.isNotEmpty)
      .map((b) {
    if (RegExp(r'^<(h[1-6]|ul|ol|li|p|div|blockquote|pre|table)\b').hasMatch(b)) {
      return b;
    }
    return '<p>${b.replaceAll('\n', ' ')}</p>';
  }).join('\n');
  return blocks;
}

String _tptPlainTextToHtml(String text) {
  final paras = text
      .replaceAll('\r\n', '\n')
      .split(RegExp(r'\n\s*\n'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .map((p) => '<p>${_htmlEscape(p).replaceAll('\n', '<br>')}</p>')
      .join('\n');
  return paras;
}

String _tptAddTocToHtml(String html) {
  final toc = StringBuffer('<nav class="toc">\n');
  final headings = <String>[];
  var n = 0;
  final withIds = html.replaceAllMapped(
    RegExp(r'<(h[1-3])>([\s\S]*?)</\1>', caseSensitive: false),
    (m) {
      final level = int.parse(m[1]!.substring(1));
      final label = _stripHtmlTags(m[2]!);
      final id = 'toc-${++n}';
      headings.add(
        '  <a class="toc-h$level" href="#$id">${_htmlEscape(label)}</a>',
      );
      return '<${m[1]} id="$id">${m[2]}</${m[1]}>';
    },
  );
  if (headings.isEmpty) return withIds;
  toc.writeln(headings.join('\n'));
  toc.writeln('</nav>');
  return '${toc.toString()}$withIds';
}

String _tptWrapHtmlDocument(String body, {String title = 'Document'}) {
  final hasBody = RegExp(r'<body[\s>]', caseSensitive: false).hasMatch(body);
  final content = hasBody ? body : '<body>\n$body\n</body>';
  if (RegExp(r'<!DOCTYPE|<html', caseSensitive: false).hasMatch(body)) {
    if (body.contains('<head') || body.contains('<html')) return body;
  }
  return '<!DOCTYPE html>\n<html lang="en">\n<head>\n<meta charset="utf-8">\n'
      '<meta name="viewport" content="width=device-width, initial-scale=1">\n'
      '<title>${_htmlEscape(title)}</title>\n</head>\n$content\n</html>';
}

Uint8List _tptDocxFromPlainText(String text, {String title = 'Document'}) {
  String esc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
  final lines = text.replaceAll('\r\n', '\n').split('\n');
  final paras = StringBuffer();
  for (final line in lines) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) {
      paras.writeln('<w:p/>');
      continue;
    }
    final isHeading = line.startsWith('#');
    final heading = isHeading
        ? trimmed.replaceFirst(RegExp(r'^#+\s*'), '')
        : trimmed;
    paras.writeln(
      '<w:p>${isHeading ? '<w:pPr><w:pStyle w:val="Heading1"/></w:pPr>' : ''}'
      '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/></w:rPr>'
      '<w:t xml:space="preserve">${esc(heading)}</w:t></w:r></w:p>',
    );
  }
  final documentXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:body>${paras.toString()}<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
      '<w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440"/>'
      '</w:sectPr></w:body></w:document>';
  const contentTypes = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
      '</Types>';
  const rels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
      '</Relationships>';
  const docRels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"/>';
  return _makeZip({
    '[Content_Types].xml': _textBytes(contentTypes),
    '_rels/.rels': _textBytes(rels),
    'word/document.xml': _textBytes(documentXml),
    'word/_rels/document.xml.rels': _textBytes(docRels),
  });
}

String _tptDocxToText(List<int> bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  final doc = archive.files.firstWhere(
    (f) => f.name == 'word/document.xml',
    orElse: () => throw ArgumentError('Invalid DOCX: word/document.xml missing.'),
  );
  final xml = utf8.decode(doc.content as List<int>, allowMalformed: true);
  final parsed = XmlDocument.parse(xml);
  final sb = StringBuffer();
  for (final p in parsed.descendants.whereType<XmlElement>()) {
    if (p.name.local == 'p') {
      final texts = p.descendants
          .whereType<XmlElement>()
          .where((e) => e.name.local == 't')
          .map((e) => e.innerText)
          .join();
      if (texts.isNotEmpty) sb.writeln(texts);
    }
  }
  return sb.toString().trim();
}

String _tptPdfExtractText(List<int> bytes) {
  sf.PdfDocument? doc;
  try {
    doc = sf.PdfDocument(inputBytes: bytes);
    return sf.PdfTextExtractor(doc).extractText();
  } finally {
    try {
      doc?.dispose();
    } catch (_) {}
  }
}

Future<Uint8List> _tptTextToPdfBytes(String text) async {
  final doc = pw.Document();
  final lines = text.replaceAll('\r\n', '\n').split('\n');
  doc.addPage(
    pw.MultiPage(
      pageFormat: pdf.PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      build: (context) {
        final widgets = <pw.Widget>[];
        for (final line in lines) {
          final isHeading = line.startsWith('#');
          final content = line.replaceFirst(RegExp(r'^#+\s*'), '').trim();
          if (content.isEmpty) {
            widgets.add(pw.SizedBox(height: 8));
          } else if (isHeading) {
            widgets.add(
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 6, top: 4),
                child: pw.Text(
                  content,
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            );
          } else {
            widgets.add(
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 4),
                child: pw.Text(content, style: const pw.TextStyle(fontSize: 11)),
              ),
            );
          }
        }
        if (widgets.isEmpty) {
          widgets.add(pw.Text('(empty document)'));
        }
        return widgets;
      },
    ),
  );
  return doc.save();
}

Future<TptResult> _tptDocConverter(Map<String, dynamic> v) async {
  final inputFormatSel = _s(v, 'inputFormat', 'auto');
  final outputFormat = _s(v, 'outputFormat', 'html');
  final standalone = _b(v, 'standalone', true);
  final toc = _b(v, 'toc');
  final file = _f(v, 'file');
  var text = _s(v, 'input');

  var inputFormat = inputFormatSel;
  String? ext;
  if (file != null && file.bytes.isNotEmpty) {
    final name = file.name;
    final dot = name.lastIndexOf('.');
    if (dot >= 0) ext = name.substring(dot + 1).toLowerCase();
    if (inputFormat == 'auto' && ext != null) {
      const extMap = {
        'md': 'markdown', 'markdown': 'markdown', 'html': 'html',
        'htm': 'html', 'tex': 'latex', 'latex': 'latex', 'txt': 'text',
        'pdf': 'pdf', 'text': 'text', 'docx': 'docx',
      };
      inputFormat = extMap[ext] ?? inputFormat;
    }
    final bytes = file.bytes;
    final isPdf = inputFormat == 'pdf' ||
        (bytes.length >= 4 &&
            bytes[0] == 0x25 &&
            bytes[1] == 0x50 &&
            bytes[2] == 0x44 &&
            bytes[3] == 0x46);
    final isZip = bytes.length >= 2 && bytes[0] == 0x50 && bytes[1] == 0x4B;
    try {
      if (isPdf) {
        inputFormat = 'pdf';
        text = _tptPdfExtractText(bytes);
      } else if (isZip && (ext == 'docx' || inputFormat == 'docx')) {
        text = _tptDocxToText(bytes);
        inputFormat = 'docx';
      } else if (text.trim().isEmpty) {
        text = utf8.decode(bytes, allowMalformed: true);
      }
    } on ArgumentError {
      rethrow;
    } catch (e) {
      throw ArgumentError('Could not read ${file.name}: $e');
    }
  }

  if (inputFormat == 'auto') {
    final t = text.trimLeft();
    if (RegExp(r'^%PDF-').hasMatch(t)) {
      inputFormat = 'pdf';
    } else if (RegExp(r'^<!doctype html|^<html[\s>]|<body[\s>]|<p[\s>]',
            caseSensitive: false)
        .hasMatch(t)) {
      inputFormat = 'html';
    } else if (RegExp(r'^\\documentclass|^\\begin\{document\}|\\section\{',
            multiLine: true)
        .hasMatch(t)) {
      inputFormat = 'latex';
    } else if (RegExp(r'^#{1,6}\s|^\s*[-*+]\s|\*\*[^*]+\*\*|\[[^\]]+\]\([^)]+\)',
            multiLine: true)
        .hasMatch(t)) {
      inputFormat = 'markdown';
    } else {
      inputFormat = 'text';
    }
  }

  if (inputFormat == 'pdf' && file == null) {
    throw ArgumentError('Choose a PDF file to extract text from.');
  }
  if (inputFormat == 'docx' && file == null) {
    throw ArgumentError('Choose a DOCX file to convert.');
  }
  if (text.trim().isEmpty && (file == null || file.bytes.isEmpty)) {
    throw ArgumentError('Please choose a file or paste text to convert.');
  }

  // Build an HTML representation as the hub format.
  late String htmlBody;
  switch (inputFormat) {
    case 'markdown':
      htmlBody = _tptMarkdownToHtml(text);
    case 'html':
      htmlBody = text;
    case 'latex':
      htmlBody = _tptLatexToHtml(text);
    case 'pdf':
    case 'docx':
    case 'text':
    default:
      htmlBody = _tptPlainTextToHtml(text);
  }

  if (toc) htmlBody = _tptAddTocToHtml(htmlBody);

  String plainText() {
    if (inputFormat == 'text' || inputFormat == 'pdf' || inputFormat == 'docx') {
      return text.trim();
    }
    if (inputFormat == 'markdown' && outputFormat == 'markdown') {
      return text;
    }
    return _stripHtmlTags(htmlBody);
  }

  final titleMatch = RegExp(r'<h1[^>]*>([\s\S]*?)</h1>', caseSensitive: false)
      .firstMatch(htmlBody);
  final title = titleMatch != null
      ? _stripHtmlTags(titleMatch[1]!)
      : (file != null ? _fileNameBase(file) : 'Document');

  switch (outputFormat) {
    case 'html':
      final out = standalone ? _tptWrapHtmlDocument(htmlBody, title: title) : htmlBody;
      return TptResult(
        output: out,
        detail:
            'Converted ${inputFormat.toUpperCase()} → HTML (${utf8.encode(out).length} bytes${standalone ? ', standalone' : ''}).',
        meta: {'inputFormat': inputFormat, 'outputFormat': 'html'},
      );
    case 'markdown':
      final md = inputFormat == 'markdown'
          ? text
          : _tptHtmlToMarkdown(htmlBody);
      return TptResult(
        output: md,
        detail:
            'Converted ${inputFormat.toUpperCase()} → Markdown (${md.split('\n').length} lines).',
        meta: {'inputFormat': inputFormat, 'outputFormat': 'markdown'},
      );
    case 'text':
      final out = plainText();
      return TptResult(
        output: out,
        detail: 'Converted ${inputFormat.toUpperCase()} → plain text.',
        meta: {'inputFormat': inputFormat, 'outputFormat': 'text'},
      );
    case 'pdf':
      final body = inputFormat == 'markdown'
          ? text
          : (inputFormat == 'html'
              ? _tptHtmlToMarkdown(htmlBody)
              : (_stripHtmlTags(htmlBody)));
      final bytes = await _tptTextToPdfBytes(body.trim());
      final name = _withExtension(file != null ? _fileNameBase(file) : 'output', 'pdf');
      return TptResult(
        output: 'Generated $name (${bytes.length} bytes) from $inputFormat input.',
        detail: 'Converted ${inputFormat.toUpperCase()} → PDF ($name).',
        artifacts: [TptArtifact(name: name, bytes: bytes, mime: 'application/pdf')],
        meta: {'inputFormat': inputFormat, 'outputFormat': 'pdf', 'size': bytes.length},
      );
    case 'docx':
      final mdLike = inputFormat == 'markdown'
          ? text
          : (inputFormat == 'html' ? _tptHtmlToMarkdown(htmlBody) : plainText());
      final xmlText = mdLike
          .split('\n')
          .map((l) {
        final trimmed = l.trim();
        if (trimmed.isEmpty) return '';
        final mdHeading = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(trimmed);
        if (mdHeading != null) return '# ${mdHeading[2]}';
        return trimmed.replaceAll(RegExp(r'\*\*([^*]+)\*\*'), r'$1');
      }).join('\n');
      final bytes = _tptDocxFromPlainText(xmlText, title: title);
      final name = _withExtension(file != null ? _fileNameBase(file) : 'output', 'docx');
      return TptResult(
        output: 'Generated $name (${bytes.length} bytes) from $inputFormat input.',
        detail: 'Converted ${inputFormat.toUpperCase()} → DOCX ($name).',
        artifacts: [
          TptArtifact(
            name: name,
            bytes: bytes,
            mime:
                'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
          ),
        ],
        meta: {'inputFormat': inputFormat, 'outputFormat': 'docx', 'size': bytes.length},
      );
  }
  throw ArgumentError('Unsupported output format: $outputFormat');
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsDocConverter() => [
        _choice('inputFormat', 'Input format',
            'auto|markdown|html|latex|text|pdf', def: 'auto'),
        _choice('outputFormat', 'Output format',
            'html|markdown|text|pdf|docx', def: 'html'),
        _file('file', 'Input file (optional)'),
        _mult('input', 'Input text',
            def: '# Hello\n\nThis is **markdown** with a list:\n\n- One\n- Two'),
        _bool('standalone', 'Standalone HTML document', def: true),
        _bool('toc', 'Include table of contents'),
      ];
