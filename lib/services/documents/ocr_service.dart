// ignore_for_file: depend_on_referenced_packages
import 'dart:io' show File, Platform;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';

import 'doc_models.dart';
import 'pdf_ops.dart';

/// Adds a real, invisible OCR text layer to scanned PDFs using ML Kit's
/// on-device text recognizer (Android / iOS).
class OcrService {
  OcrService._();

  static Future<bool> get available async =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// [script] is one of the ML Kit recognition scripts (latin, chinese, …).
  static Future<Uint8List> searchablePdf(
    Uint8List bytes, {
    TextRecognitionScript script = TextRecognitionScript.latin,
    double dpi = 200,
    String? password,
    List<int>? pageRange,
    void Function(int page, int total, String found)? onProgress,
  }) async {
    final result = await recognize(
      bytes,
      script: script,
      dpi: dpi,
      password: password,
      pageRange: pageRange,
      onProgress: onProgress,
    );
    return result.pdf!;
  }

  /// Runs OCR once and returns both the recognized text and, when requested,
  /// the searchable PDF. Set [buildPdf] to false for Word/Excel/text exports.
  static Future<({String text, List<String> pageTexts, Uint8List? pdf})>
      recognize(
    Uint8List bytes, {
    TextRecognitionScript script = TextRecognitionScript.latin,
    double dpi = 200,
    String? password,
    List<int>? pageRange,
    bool buildPdf = true,
    void Function(int page, int total, String found)? onProgress,
  }) async {
    var working = bytes;
    if (password != null && password.isNotEmpty) {
      working = await PdfOps.unlock(working, password: password);
    }
    final rotations = await PdfOps.pageRotations(working);
    final isMobile = !kIsWeb && (Platform.isAndroid || Platform.isIOS);

    if (!isMobile) {
      throw const DocException(
          'OCR uses ML Kit, which is available on Android and iOS. '
          'On desktop, use PDF to Word to extract existing text.');
    }

    final layers = <int, List<OcrTextBox>>{};
    final pageRotations = <int, int>{};
    final pageText = <int, String>{};
    final recognizer = TextRecognizer(script: script);
    final dir = await getTemporaryDirectory();
    final targetPages = pageRange ?? List.generate(rotations.length, (i) => i);
    final validPages = targetPages
        .where((p) => p >= 0 && p < rotations.length)
        .toList();

    try {
      for (var idx = 0; idx < validPages.length; idx++) {
        final page = validPages[idx];

        final r = await Printing.raster(
          working,
          pages: [page],
          dpi: dpi,
        ).first;
        final png = await r.toPng();
        var im = img.decodeImage(png);
        if (im == null) continue;
        final rot = rotations[page];
        if (rot != 0) {
          im = img.copyRotate(im,
              angle: rot == 270
                  ? 90
                  : rot == 90
                      ? 270
                      : 180);
        }
        final finalPng = rot == 0 ? png : Uint8List.fromList(img.encodePng(im));
        final tmp = File('${dir.path}/cubiclm_ocr_$page.png');
        await tmp.writeAsBytes(finalPng, flush: true);

        final result =
            await recognizer.processImage(InputImage.fromFilePath(tmp.path));
        final lines = <OcrTextBox>[];
        for (final block in result.blocks) {
          for (final line in block.lines) {
            final t = line.text.trim();
            if (t.isEmpty) continue;
            final b = line.boundingBox;
            lines.add((
              text: t,
              x: b.left,
              y: b.top,
              w: b.width < 2 ? 40.0 : b.width,
              h: b.height < 4 ? 14.0 : b.height,
            ));
          }
        }
        try {
          await tmp.delete();
        } catch (_) {}
        onProgress?.call(idx + 1, validPages.length, lines.length.toString());
        pageRotations[page] = rot;
        pageText[page] = lines.map((l) => l.text).join('\n');
        if (lines.isNotEmpty) layers[page] = lines;
      }

      final texts = [for (final p in validPages) pageText[p] ?? ''];
      final text = texts.join('\n\n');
      Uint8List? pdf;
      if (buildPdf) {
        var result = await PdfOps.writeOcrLayers(
          working,
          layers,
          rotations: pageRotations,
          script: script.name,
          dpi: dpi,
        );
        if (password != null && password.isNotEmpty) {
          // Keep the user's protection: OCR must not silently decrypt output.
          result = await PdfOps.protect(result, userPassword: password);
        }
        pdf = result;
      }
      return (text: text, pageTexts: texts, pdf: pdf);
    } finally {
      recognizer.close();
    }
  }
}
