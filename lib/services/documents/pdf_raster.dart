part of 'pdf_ops.dart';

  /// Renders pages to PNG at [dpi]. [pages] are 0-based; null = all.
  Future<List<Uint8List>> _rasterPagesImpl(
    Uint8List bytes, {
    double dpi = 72,
    List<int>? pages,
    String? password,
  }) async {
    final src = password == null || password.isEmpty
        ? bytes
        : await PdfOps.unlock(bytes, password: password);
    final out = <Uint8List>[];
    await for (final r in Printing.raster(src, pages: pages, dpi: dpi)) {
      out.add(await r.toPng());
    }
    if (out.isEmpty) throw const DocException('Could not render this PDF.');
    return out;
  }

  /// PDF → one image per page.

  /// PDF → one image per page.
  Future<List<DocOutput>> _pdfToImagesImpl(
    Uint8List bytes, {
    required bool jpeg,
    int quality = 90,
    double dpi = 150,
    String? password,
    String? nameStem,
    void Function(int done, int total)? onProgress,
  }) async {
    final src = password == null || password.isEmpty
        ? bytes
        : await PdfOps.unlock(bytes, password: password);
    final total = (await PdfOps.probe(src)).$1;
    final stem = nameStem == null || nameStem.isEmpty ? 'document' : nameStem;
    final out = <DocOutput>[];
    var idx = 0;
    await for (final r in Printing.raster(src, dpi: dpi)) {
      final im = img.Image.fromBytes(
        width: r.width,
        height: r.height,
        bytes: r.pixels.buffer,
        order: img.ChannelOrder.rgba,
      );
      final data = jpeg
          ? Uint8List.fromList(img.encodeJpg(im, quality: quality))
          : await r.toPng();
      idx++;
      out.add(DocOutput(
        name: '$stem-page-$idx.${jpeg ? 'jpg' : 'png'}',
        bytes: data,
        mime: jpeg ? 'image/jpeg' : 'image/png',
      ));
      onProgress?.call(idx, total < idx ? idx : total);
    }
    if (out.isEmpty) throw const DocException('Could not render this PDF.');
    return out;
  }

  /// JPG / PNG / BMP / TIFF / GIF / WebP → one PDF.
  Future<Uint8List> _imagesToPdfImpl(
    List<DocFile> images, {
    String pageSize = 'auto',
    bool landscape = false,
    bool fit = true,
    double margin = 0,
    void Function(int done, int total)? onProgress,
  }) async {
    if (images.isEmpty) throw const DocException('Add at least one image.');
    final doc = PdfDocument();
    try {
      doc.compressionLevel = PdfCompressionLevel.normal;
      img.Image? first;
      final decoded = <img.Image?>[];
      for (final f in images) {
        img.Image? im;
        try {
          im = img.decodeImage(f.bytes);
          if (im != null) im = img.bakeOrientation(im);
        } catch (_) {}
        decoded.add(im);
        if (im != null) first ??= im;
        onProgress?.call(decoded.length, images.length);
      }
      if (first == null) {
        throw const DocException('None of these images could be read.');
      }
      final ps = _pageSize(pageSize, first, landscape);
      for (var i = 0; i < decoded.length; i++) {
        final im = decoded[i];
        final src = images[i].bytes;
        final isJpg = images[i].ext == 'jpg' || images[i].ext == 'jpeg';
        PdfBitmap bmp;
        if (im == null) {
          // Not decodable by us — hand the bytes to the PDF engine as-is.
          bmp = PdfBitmap(src);
        } else {
          var use = im;
          final longSide = im.width > im.height ? im.width : im.height;
          if (longSide > 2400) {
            final k = 2400 / longSide;
            use = img.copyResize(im,
                width: (im.width * k).round(), height: (im.height * k).round());
          }
          final resized = !identical(use, im);
          bmp = (!resized && isJpg)
              ? PdfBitmap(src)
              : PdfBitmap(_encodeForPdf(use, isJpg));
        }
        var pageDim = ps;
        if (pageSize == 'auto') {
          pageDim = Size(
            (im?.width ?? 1000).toDouble(),
            (im?.height ?? 1000).toDouble(),
          );
        }
        doc.pageSettings.size = pageDim;
        doc.pageSettings.margins = PdfOps._noMargins();
        final page = doc.pages.add();
        if (pageSize == 'auto') {
          page.graphics.drawImage(bmp, Offset.zero & pageDim);
        } else {
          final iw = (im?.width ?? pageDim.width).toDouble();
          final ih = (im?.height ?? pageDim.height).toDouble();
          final availW = pageDim.width - margin * 2;
          final availH = pageDim.height - margin * 2;
          final k = fit
              ? (availW / iw < availH / ih ? availW / iw : availH / ih)
              : (availW / iw > availH / ih ? availW / iw : availH / ih);
          final dw = iw * k;
          final dh = ih * k;
          page.graphics.drawImage(
            bmp,
            Rect.fromLTWH(
              margin + (availW - dw) / 2,
              margin + (availH - dh) / 2,
              dw,
              dh,
            ),
          );
        }
      }
      return Uint8List.fromList(await doc.save());
    } finally {
      doc.dispose();
    }
  }

  Size _pageSize(String id, img.Image first, bool landscape) {
    final Size base = switch (id) {
      'a4' => const Size(595.28, 841.89),
      'letter' => const Size(612, 792),
      'a5' => const Size(419.53, 595.28),
      _ => Size(first.width.toDouble(), first.height.toDouble()),
    };
    final portrait = base.width <= base.height;
    if (landscape && portrait) return Size(base.height, base.width);
    return base;
  }

  /// JPG / PNG / BMP / TIFF / GIF / WebP → one PDF.

  Uint8List _encodeForPdf(img.Image im, bool preferJpg) {
    if (preferJpg && !im.hasAlpha) {
      return Uint8List.fromList(img.encodeJpg(im, quality: 92));
    }
    return Uint8List.fromList(img.encodePng(im));
  }
