import 'dart:convert';
import 'dart:typed_data';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../services/documents/doc_models.dart';
import '../../services/documents/document_ai.dart';
import '../../services/documents/office_convert.dart';
import '../../services/documents/office_io.dart';
import '../../services/documents/ocr_service.dart';
import '../../services/documents/pdf_images.dart';
import '../../services/documents/pdf_ops.dart';
import 'doc_catalog.dart';

class DocOptions {
  String pageSpec = '1-';
  bool splitEach = false;
  int rotate = 90;
  String inputPassword = '';
  String newPassword = '';
  String ownerPassword = '';
  String pageSize = 'auto';
  bool landscape = false;
  bool fit = true;
  double margin = 0;
  bool jpeg = true;
  int quality = 90;
  double dpi = 150;
  String script = 'latin';
  String ocrOutput = 'pdf';
  bool visualPpt = false;
  String find = '';
  String replace = '';
  String metaTitle = '';
  String metaAuthor = '';
  String metaSubject = '';
  String metaKeywords = '';
  double watermarkOpacity = 0.25;
  double watermarkAngle = -45;
  String watermarkPosition = 'center';
  int watermarkFontSize = 36;
  bool allowPrint = true;
  bool allowCopy = true;
  bool allowModify = true;
  bool allowAnnotate = true;
  bool localOnly = false;
  bool redactPii = false;
  String focus = 'Give a clear, structured summary';
  String watermarkText = 'CONFIDENTIAL';
  String redactKeyword = '';
  String question = '';
  String targetLanguage = 'English';
  int compressQuality = 75;
  double compressDpi = 150;
  DocOptions();
}

/// Executes a generic converter tool. The interactive ones (Edit PDF,
/// Sign PDF, Automata Solver) have their own screens.
class DocToolRunner {
  DocToolRunner._();

  static Future<List<DocOutput>> run(
    DocToolSpec tool,
    List<DocFile> files,
    DocOptions opt, {
    void Function(String message)? onStage,
    void Function(int done, int total)? onProgress,
  }) async {
    if (files.isEmpty) throw const DocException('Choose a file first.');
    final first = files.first;
    final password = opt.inputPassword.isEmpty ? null : opt.inputPassword;
    switch (tool.id) {
      case 'merge_pdf':
        return [
          DocOutput(
            name: 'merged.pdf',
            bytes: await PdfOps.merge(
              files
                  .map((f) => (
                        bytes: f.bytes,
                        password: password,
                      ))
                  .toList(),
              onProgress: onProgress,
            ),
            mime: 'application/pdf',
          )
        ];

      case 'split_pdf':
        final probed = await PdfOps.probe(first.bytes, password: password);
        if (probed.$2) {
          throw const DocException(
              'This PDF is password-protected. Enter its password to split it.');
        }
        final n = probed.$1;
        final pages = (parsePageRanges(opt.pageSpec, n).toList()..sort());
        if (pages.isEmpty) throw const DocException('No pages selected.');
        if (opt.splitEach) {
          final out = <DocOutput>[];
          for (var i = 0; i < pages.length; i++) {
            onProgress?.call(i + 1, pages.length);
            out.add(DocOutput(
              name: '${first.stem}-page-${pages[i]}.pdf',
              bytes: await PdfOps.extractPages(first.bytes, [pages[i]],
                  password: password),
              mime: 'application/pdf',
            ));
          }
          return out;
        }
        return [
          DocOutput(
            name: '${first.stem}-extracted.pdf',
            bytes: await PdfOps.extractPages(first.bytes, pages,
                password: password),
            mime: 'application/pdf',
          )
        ];

      case 'delete_pages':
        final probed = await PdfOps.probe(first.bytes, password: password);
        if (probed.$2) {
          throw const DocException(
              'This PDF is password-protected. Enter its password to delete pages.');
        }
        final n = probed.$1;
        final remove = parsePageRanges(opt.pageSpec, n);
        if (remove.isEmpty) throw const DocException('No pages selected.');
        return [
          DocOutput(
            name: '${first.stem}-clean.pdf',
            bytes: await PdfOps.deletePages(first.bytes, remove,
                password: password),
            mime: 'application/pdf',
          )
        ];

      case 'rotate_pdf':
        final probed = await PdfOps.probe(first.bytes, password: password);
        if (probed.$2) {
          throw const DocException(
              'This PDF is password-protected. Enter its password to rotate it.');
        }
        final n = probed.$1;
        final picked =
            parsePageRanges(opt.pageSpec, n).map((p) => p - 1).toSet();
        return [
          DocOutput(
            name: '${first.stem}-rotated.pdf',
            bytes: await PdfOps.rotate(first.bytes,
                degrees: opt.rotate,
                pages:
                    opt.pageSpec.trim().isEmpty || opt.pageSpec.trim() == '1-'
                        ? null
                        : picked,
                password: password),
            mime: 'application/pdf',
          )
        ];

      case 'word_to_pdf':
      case 'excel_to_pdf':
      case 'ppt_to_pdf':
      case 'openoffice_to_pdf':
        final outputs = <DocOutput>[];
        for (var i = 0; i < files.length; i++) {
          final f = files[i];
          onStage?.call('Converting (${i + 1}/${files.length}): ${f.name}…');
          onProgress?.call(i + 1, files.length);
          final bytes = await OfficeConvert.officeToPdf(f);
          outputs.add(DocOutput(
            name: '${f.stem}.pdf',
            bytes: bytes,
            mime: 'application/pdf',
          ));
        }
        return outputs;

      case 'pdf_to_word':
        final outputs = <DocOutput>[];
        for (var i = 0; i < files.length; i++) {
          final f = files[i];
          onStage?.call('Converting (${i + 1}/${files.length}): ${f.name}…');
          onProgress?.call(i + 1, files.length);
          final doc = await OfficeConvert.pdfToDoc(f.bytes, password: password);
          outputs.add(DocOutput(
            name: '${f.stem}.docx',
            bytes: OfficeIO.writeDocx(doc.blocks, title: f.stem),
            mime:
                'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
          ));
        }
        return outputs;

      case 'pdf_to_excel':
        final outputs = <DocOutput>[];
        for (var i = 0; i < files.length; i++) {
          final f = files[i];
          onStage?.call('Extracting grid (${i + 1}/${files.length}): ${f.name}…');
          onProgress?.call(i + 1, files.length);
          final bytes = await OfficeConvert.pdfToXlsx(f.bytes, password: password);
          outputs.add(DocOutput(
            name: '${f.stem}.xlsx',
            bytes: bytes,
            mime:
                'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          ));
        }
        return outputs;

      case 'pdf_to_ppt':
        final outputs = <DocOutput>[];
        for (var i = 0; i < files.length; i++) {
          final f = files[i];
          onStage?.call('Building slides (${i + 1}/${files.length}): ${f.name}…');
          final bytes = await OfficeConvert.pdfToPptx(
            f.bytes,
            password: password,
            visualPages: opt.visualPpt,
            onProgress: (done, total) =>
                onProgress?.call(done, total * files.length),
          );
          outputs.add(DocOutput(
            name: '${f.stem}.pptx',
            bytes: bytes,
            mime:
                'application/vnd.openxmlformats-officedocument.presentationml.presentation',
          ));
          onProgress?.call(i + 1, files.length);
        }
        return outputs;

      case 'jpg_to_pdf':
        return [
          DocOutput(
            name: '${first.stem}-images.pdf',
            bytes: await PdfOps.imagesToPdf(files,
                pageSize: opt.pageSize,
                landscape: opt.landscape,
                fit: opt.fit,
                margin: opt.margin,
                onProgress: onProgress),
            mime: 'application/pdf',
          )
        ];

      case 'pdf_to_jpg':
        final outputs = <DocOutput>[];
        for (var i = 0; i < files.length; i++) {
          final f = files[i];
          onStage?.call('Rendering pages (${i + 1}/${files.length}): ${f.name}…');
          final pageImgs = await PdfOps.pdfToImages(f.bytes,
              jpeg: opt.jpeg,
              quality: opt.quality,
              dpi: opt.dpi,
              password: password,
              nameStem: f.stem);
          outputs.addAll(pageImgs);
          onProgress?.call(i + 1, files.length);
        }
        return outputs;

      case 'extract_images':
        final outputs = <DocOutput>[];
        for (var i = 0; i < files.length; i++) {
          final f = files[i];
          onStage?.call('Scanning objects (${i + 1}/${files.length}): ${f.name}…');
          final source = password == null
              ? f.bytes
              : await PdfOps.unlock(f.bytes, password: password);
          final found = await PdfImageExtractor.extract(source);
          outputs.addAll(found.map((out) => DocOutput(
                name: '${f.stem}-${out.name}',
                bytes: out.bytes,
                mime: out.mime,
              )));
          onProgress?.call(i + 1, files.length);
        }
        if (outputs.isEmpty) {
          throw const DocException('No extractable raster images were found.');
        }
        return outputs;

      case 'compress_pdf':
        final outputs = <DocOutput>[];
        for (var i = 0; i < files.length; i++) {
          final f = files[i];
          onStage?.call('Compressing (${i + 1}/${files.length}): ${f.name}…');
          final r = await PdfOps.compress(f.bytes,
              password: password,
              quality: opt.compressQuality,
              maxDpi: opt.compressDpi);
          outputs.add(DocOutput(
            name: '${f.stem}-compressed.pdf',
            bytes: r.bytes,
            mime: 'application/pdf',
          ));
          onProgress?.call(i + 1, files.length);
        }
        return outputs;

      case 'protect_pdf':
        final outputs = <DocOutput>[];
        for (var i = 0; i < files.length; i++) {
          final f = files[i];
          onStage?.call('Encrypting (${i + 1}/${files.length}): ${f.name}…');
          final bytes = await PdfOps.protect(f.bytes,
              userPassword: opt.newPassword,
              ownerPassword:
                  opt.ownerPassword.isEmpty ? null : opt.ownerPassword,
              password: password,
              allowPrint: opt.allowPrint,
              allowCopy: opt.allowCopy,
              allowModify: opt.allowModify,
              allowAnnotate: opt.allowAnnotate);
          outputs.add(DocOutput(
            name: '${f.stem}-protected.pdf',
            bytes: bytes,
            mime: 'application/pdf',
          ));
          onProgress?.call(i + 1, files.length);
        }
        return outputs;

      case 'unlock_pdf':
        final outputs = <DocOutput>[];
        for (var i = 0; i < files.length; i++) {
          final f = files[i];
          onStage?.call('Decrypting (${i + 1}/${files.length}): ${f.name}…');
          final bytes = await PdfOps.unlock(f.bytes, password: opt.inputPassword);
          outputs.add(DocOutput(
            name: '${f.stem}-unlocked.pdf',
            bytes: bytes,
            mime: 'application/pdf',
          ));
          onProgress?.call(i + 1, files.length);
        }
        return outputs;

      case 'watermark_pdf':
        final outputs = <DocOutput>[];
        for (var i = 0; i < files.length; i++) {
          final f = files[i];
          onStage?.call('Watermarking (${i + 1}/${files.length}): ${f.name}…');
          final bytes = await PdfOps.watermark(
            f.bytes,
            text: opt.watermarkText.trim().isEmpty
                ? 'CONFIDENTIAL'
                : opt.watermarkText.trim(),
            password: password,
            opacity: opt.watermarkOpacity,
            angle: opt.watermarkAngle,
            position: opt.watermarkPosition,
            fontSize: opt.watermarkFontSize,
          );
          outputs.add(DocOutput(
            name: '${f.stem}-watermarked.pdf',
            bytes: bytes,
            mime: 'application/pdf',
          ));
          onProgress?.call(i + 1, files.length);
        }
        return outputs;

      case 'pdf_redaction':
        final outputs = <DocOutput>[];
        for (var i = 0; i < files.length; i++) {
          final f = files[i];
          onStage?.call('Redacting (${i + 1}/${files.length}): ${f.name}…');
          final bytes = await PdfOps.redact(
            f.bytes,
            keyword: opt.redactKeyword.trim().isEmpty
                ? 'CONFIDENTIAL'
                : opt.redactKeyword.trim(),
            password: password,
          );
          outputs.add(DocOutput(
            name: '${f.stem}-redacted.pdf',
            bytes: bytes,
            mime: 'application/pdf',
          ));
          onProgress?.call(i + 1, files.length);
        }
        return outputs;

      case 'edit_metadata':
        final outputs = <DocOutput>[];
        for (var i = 0; i < files.length; i++) {
          final f = files[i];
          onStage?.call('Updating metadata (${i + 1}/${files.length}): ${f.name}…');
          final bytes = await PdfOps.updateMetadata(
            f.bytes,
            title: opt.metaTitle.isEmpty ? f.stem : opt.metaTitle,
            author: opt.metaAuthor.isEmpty ? 'CubicLM' : opt.metaAuthor,
            subject: opt.metaSubject.isEmpty ? 'Converted Document' : opt.metaSubject,
            keywords:
                opt.metaKeywords.isEmpty ? 'CubicDocuments, PDF' : opt.metaKeywords,
            password: password,
          );
          outputs.add(DocOutput(
            name: '${f.stem}-metadata.pdf',
            bytes: bytes,
            mime: 'application/pdf',
          ));
          onProgress?.call(i + 1, files.length);
        }
        return outputs;

      case 'pdf_to_svg':
        final outputs = <DocOutput>[];
        for (var i = 0; i < files.length; i++) {
          final f = files[i];
          onStage?.call('Exporting SVG (${i + 1}/${files.length}): ${f.name}…');
          final svgs = await PdfOps.pdfToSvg(f.bytes, password: password);
          outputs.addAll(svgs);
          onProgress?.call(i + 1, files.length);
        }
        return outputs;

      case 'ocr_pdf':
        final outputs = <DocOutput>[];
        for (var i = 0; i < files.length; i++) {
          final f = files[i];
          onStage?.call('OCR (${i + 1}/${files.length}): ${f.name}…');
          final probed = await PdfOps.probe(f.bytes, password: password);
          if (probed.$2) {
            throw const DocException(
                'This PDF is password-protected. Enter its password to OCR it.');
          }
          final n = probed.$1;
          final range = opt.pageSpec.trim().isEmpty
              ? null
              : parsePageRanges(opt.pageSpec, n)
                  .map((p) => p - 1)
                  .toList();
          void progress(int p, int t, String lines) {
            onStage?.call('${f.name} — Page $p/$t ($lines lines found)');
          }
          if (opt.ocrOutput == 'pdf') {
            final bytes = await OcrService.searchablePdf(f.bytes,
                script: _script(opt.script),
                dpi: opt.dpi,
                password: password,
                pageRange: range,
                onProgress: progress);
            outputs.add(DocOutput(
              name: '${f.stem}-searchable.pdf',
              bytes: bytes,
              mime: 'application/pdf',
            ));
          } else {
            final result = await OcrService.recognize(f.bytes,
                script: _script(opt.script),
                dpi: opt.dpi,
                password: password,
                pageRange: range,
                buildPdf: false,
                onProgress: progress);
            if (result.text.trim().isEmpty) {
              throw DocException('No text was recognized in ${f.name}.');
            }
            switch (opt.ocrOutput) {
              case 'docx':
                final blocks = <OfficeBlock>[];
                for (var p = 0; p < result.pageTexts.length; p++) {
                  blocks.add(OfficeBlock(
                      kind: BlockKind.heading,
                      text: 'Page ${p + 1}',
                      level: 2));
                  blocks.add(OfficeBlock(
                      kind: BlockKind.paragraph,
                      text: result.pageTexts[p].isEmpty
                          ? '(no text recognized)'
                          : result.pageTexts[p]));
                }
                outputs.add(DocOutput(
                  name: '${f.stem}-ocr.docx',
                  bytes: OfficeIO.writeDocx(blocks, title: f.stem),
                  mime:
                      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
                ));
              case 'xlsx':
                final rows = <List<String>>[
                  ['Page', 'Text'],
                  for (var p = 0; p < result.pageTexts.length; p++)
                    for (final line in result.pageTexts[p].split('\n'))
                      if (line.trim().isNotEmpty) ['${p + 1}', line],
                ];
                outputs.add(DocOutput(
                  name: '${f.stem}-ocr.xlsx',
                  bytes: OfficeIO.writeXlsx({'OCR': rows}),
                  mime:
                      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
                ));
              default:
                final text = StringBuffer('# ${f.stem}\n');
                for (var p = 0; p < result.pageTexts.length; p++) {
                  text.write('\n## Page ${p + 1}\n\n${result.pageTexts[p]}\n');
                }
                outputs.add(DocOutput(
                  name: '${f.stem}-ocr.txt',
                  bytes: Uint8List.fromList(utf8.encode(text.toString())),
                  mime: 'text/plain',
                ));
            }
          }
          onProgress?.call(i + 1, files.length);
        }
        return outputs;

      case 'ai_summary':
        final outputs = <DocOutput>[];
        for (var i = 0; i < files.length; i++) {
          final f = files[i];
          onStage?.call('Reading (${i + 1}/${files.length}): ${f.name}…');
          final text = await _textOf(f, password);
          final summary = await DocumentAi.summarize(
            text,
            focus: opt.focus,
            localOnly: opt.localOnly,
            redactPii: opt.redactPii,
            onProgress: onStage,
          );
          outputs.add(DocOutput(
            name: '${f.stem}-summary.md',
            bytes: Uint8List.fromList(
                utf8.encode('# ${f.stem}\n\n$summary\n')),
            mime: 'text/markdown',
          ));
          onProgress?.call(i + 1, files.length);
        }
        return outputs;

      case 'ai_entity_extraction':
        onStage?.call('Extracting entities…');
        final text = await _textOf(first, password);
        final jsonResult = await DocumentAi.extractEntities(text,
            localOnly: opt.localOnly,
            redactPii: opt.redactPii,
            onProgress: onStage);
        return [
          DocOutput(
            name: '${first.stem}-entities.json',
            bytes: Uint8List.fromList(utf8.encode(jsonResult)),
            mime: 'application/json',
          )
        ];

      case 'pdf_compare':
        if (files.length < 2) {
          throw const DocException('Choose at least 2 PDF files to compare.');
        }
        onStage?.call('Comparing documents…');
        final diffReport = await PdfOps.compare(files[0].bytes, files[1].bytes, password1: password, password2: password);
        return [
          DocOutput(
            name: '${files[0].stem}-vs-${files[1].stem}-diff.md',
            bytes: Uint8List.fromList(utf8.encode(diffReport)),
            mime: 'text/markdown',
          )
        ];

      case 'doc_qa':
        onStage?.call('Reading document…');
        final text = await _textOf(first, password);
        final question =
            opt.question.trim().isEmpty ? 'Summarize key points' : opt.question.trim();
        final answer = await DocumentAi.chatWithDoc(
          text,
          question: question,
          localOnly: opt.localOnly,
          redactPii: opt.redactPii,
          onProgress: onStage,
        );
        return [
          DocOutput(
            name: '${first.stem}-qa.md',
            bytes: Uint8List.fromList(
                utf8.encode('# Q&A: ${first.stem}\n\n**Q:** $question\n\n$answer\n')),
            mime: 'text/markdown',
          )
        ];

      case 'translate_doc':
        final outputs = <DocOutput>[];
        for (var i = 0; i < files.length; i++) {
          final f = files[i];
          onStage?.call('Translating (${i + 1}/${files.length}): ${f.name}…');
          final text = await _textOf(f, password);
          final translated = await DocumentAi.translateDoc(
            text,
            targetLanguage: opt.targetLanguage.trim().isEmpty
                ? 'English'
                : opt.targetLanguage.trim(),
            localOnly: opt.localOnly,
            redactPii: opt.redactPii,
            onProgress: onStage,
          );
          outputs.add(DocOutput(
            name: '${f.stem}-translated.md',
            bytes: Uint8List.fromList(
                utf8.encode('# ${f.stem} (Translated)\n\n$translated\n')),
            mime: 'text/markdown',
          ));
          onProgress?.call(i + 1, files.length);
        }
        return outputs;

      case 'flatten_pdf':
        onStage?.call('Flattening pages…');
        return [
          DocOutput(
            name: '${first.stem}-flattened.pdf',
            bytes: await PdfOps.flatten(first.bytes, password: password),
            mime: 'application/pdf',
          )
        ];

      case 'verify_signature':
        onStage?.call('Checking signature objects…');
        final count = PdfOps.signatureCount(first.bytes);
        final report = count == 0
            ? '# Signature Check\n\nNo signature object was found in this PDF.'
            : '# Signature Check\n\nFound $count signature object(s).\n\n'
                'This is a presence check only. It does not validate the '
                'certificate or detect tampering.';
        return [
          DocOutput(
            name: '${first.stem}-signature-check.md',
            bytes: Uint8List.fromList(utf8.encode(report)),
            mime: 'text/markdown',
          )
        ];

      case 'replace_text':
        onStage?.call('Replacing text…');
        return [
          DocOutput(
            name: '${first.stem}-replaced.pdf',
            bytes: await PdfOps.replaceTextLines(
              first.bytes,
              find: opt.find,
              replace: opt.replace,
              password: password,
            ),
            mime: 'application/pdf',
          )
        ];

      default:
        throw DocException('${tool.title} has a dedicated screen.');
    }
  }

  static TextRecognitionScript _script(String s) => switch (s.toLowerCase()) {
        'chinese' => TextRecognitionScript.chinese,
        'devanagari' => TextRecognitionScript.devanagiri,
        'japanese' => TextRecognitionScript.japanese,
        'korean' => TextRecognitionScript.korean,
        _ => TextRecognitionScript.latin,
      };

  static Future<String> _textOf(DocFile f, String? password) async {
    final ext = f.ext;
    if (ext == 'pdf') return PdfOps.extractText(f.bytes, password: password);
    if (['txt', 'md', 'json', 'csv'].contains(ext)) {
      return utf8.decode(f.bytes, allowMalformed: true);
    }
    final doc = await OfficeIO.read(f);
    return doc.toPlainText();
  }
}
