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
  String focus = 'Give a clear, structured summary';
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
        onStage?.call('Reading ${first.ext.toUpperCase()}…');
        return [
          DocOutput(
            name: '${first.stem}.pdf',
            bytes:
                await OfficeConvert.officeToPdf(first, onProgress: onProgress),
            mime: 'application/pdf',
          )
        ];

      case 'pdf_to_word':
        onStage?.call('Extracting text…');
        final doc =
            await OfficeConvert.pdfToDoc(first.bytes, password: password);
        return [
          DocOutput(
            name: '${first.stem}.docx',
            bytes: OfficeIO.writeDocx(doc.blocks, title: first.stem),
            mime:
                'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
          )
        ];

      case 'pdf_to_excel':
        onStage?.call('Detecting columns…');
        return [
          DocOutput(
            name: '${first.stem}.xlsx',
            bytes:
                await OfficeConvert.pdfToXlsx(first.bytes, password: password),
            mime:
                'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          )
        ];

      case 'pdf_to_ppt':
        onStage?.call('Building slides…');
        return [
          DocOutput(
            name: '${first.stem}.pptx',
            bytes: await OfficeConvert.pdfToPptx(first.bytes,
                password: password, onProgress: onProgress),
            mime:
                'application/vnd.openxmlformats-officedocument.presentationml.presentation',
          )
        ];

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
        onStage?.call('Rendering pages…');
        return PdfOps.pdfToImages(first.bytes,
            jpeg: opt.jpeg,
            quality: opt.quality,
            dpi: opt.dpi,
            password: password,
            nameStem: first.stem,
            onProgress: onProgress);

      case 'extract_images':
        onStage?.call('Scanning PDF objects…');
        final source = password == null
            ? first.bytes
            : await PdfOps.unlock(first.bytes, password: password);
        final found = await PdfImageExtractor.extract(source,
            onProgress: (a, b) => onProgress?.call(a, b));
        if (found.isEmpty) {
          throw const DocException('No extractable raster images were found.');
        }
        return found;

      case 'compress_pdf':
        final r = await PdfOps.compress(first.bytes, password: password);
        return [
          DocOutput(
            name: '${first.stem}-compressed.pdf',
            bytes: r.bytes,
            mime: 'application/pdf',
          )
        ];

      case 'protect_pdf':
        return [
          DocOutput(
            name: '${first.stem}-protected.pdf',
            bytes: await PdfOps.protect(first.bytes,
                userPassword: opt.newPassword,
                ownerPassword:
                    opt.ownerPassword.isEmpty ? null : opt.ownerPassword,
                password: password),
            mime: 'application/pdf',
          )
        ];

      case 'unlock_pdf':
        return [
          DocOutput(
            name: '${first.stem}-unlocked.pdf',
            bytes:
                await PdfOps.unlock(first.bytes, password: opt.inputPassword),
            mime: 'application/pdf',
          )
        ];

      case 'ocr_pdf':
        onStage?.call('Running on-device OCR…');
        if (password != null) {
          onStage?.call(
              'Note: the OCR output is decrypted. Use Protect PDF afterwards if needed.');
        }
        return [
          DocOutput(
            name: '${first.stem}-searchable.pdf',
            bytes: await OcrService.searchablePdf(first.bytes,
                script: _script(opt.script),
                dpi: opt.dpi,
                password: password, onProgress: (p, t, lines) {
              onStage?.call('Page $p/$t — $lines lines found');
              onProgress?.call(p, t);
            }),
            mime: 'application/pdf',
          )
        ];

      case 'ai_summary':
        onStage?.call('Reading document…');
        final text = await _textOf(first, password);
        final summary = await DocumentAi.summarize(
          text,
          focus: opt.focus,
          onProgress: onStage,
        );
        return [
          DocOutput(
            name: '${first.stem}-summary.md',
            bytes: Uint8List.fromList(
                utf8.encode('# ${first.stem}\n\n$summary\n')),
            mime: 'text/markdown',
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
