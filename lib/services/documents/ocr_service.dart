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
    void Function(int page, int total, String found)? onProgress,
  }) async {
    if (!await available) {
      throw const DocException(
          'OCR runs on-device with ML Kit, which is available on Android and iOS. '
          'On desktop, use the PDF to Word tool to export text, then run OCR elsewhere.');
    }
    var working = bytes;
    if (password != null && password.isNotEmpty) {
      // PDFium cannot rasterize an encrypted file: work on a decrypted copy.
      working = await PdfOps.unlock(working, password: password);
    }
    final rotations = await PdfOps.pageRotations(working);
    final layers = <int, List<OcrTextBox>>{};
    final pageRotations = <int, int>{};
    final recognizer = TextRecognizer(script: script);
    final dir = await getTemporaryDirectory();
    try {
      for (var page = 0; page < rotations.length; page++) {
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
          // Raster is the *displayed* page; OCR the stored orientation so
          // text boxes line up with the page's own coordinate system.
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
        onProgress?.call(page + 1, rotations.length, lines.length.toString());
        pageRotations[page] = rot;
        if (lines.isNotEmpty) layers[page] = lines;
      }
      // One open/save cycle for the whole document instead of re-serializing
      // the PDF once per page (quadratic on long scans).
      return await PdfOps.writeOcrLayers(
        working,
        layers,
        rotations: pageRotations,
        dpi: dpi,
      );
    } finally {
      recognizer.close();
    }
  }
}
