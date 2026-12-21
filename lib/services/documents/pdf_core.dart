part of 'pdf_ops.dart';

  /// Opens a PDF, translating Syncfusion's exceptions into readable ones.
  Future<PdfDocument> _openImpl(Uint8List bytes, {String? password}) async {
    PdfDocument doc;
    try {
      doc = PdfDocument(inputBytes: bytes, password: password);
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('password') ||
          msg.contains('encrypt') ||
          msg.contains('decrypt') ||
          msg.contains('bad user')) {
        throw DocException(password == null || password.isEmpty
            ? 'This PDF is password-protected.'
            : 'Wrong password for this PDF.');
      }
      throw const DocException('Could not open this PDF. It may be damaged.');
    }
    if (doc.pages.count == 0) {
      doc.dispose();
      throw const DocException('This PDF has no pages.');
    }
    return doc;
  }

  /// Page count + whether a password is needed.
  ///
  /// When [password] is supplied, the count is read from the decrypted
  /// document; nothing is cached for password-protected files.

  /// Page count + whether a password is needed.
  ///
  /// When [password] is supplied, the count is read from the decrypted
  /// document; nothing is cached for password-protected files.
  Future<(int, bool)> _probeImpl(Uint8List bytes, {String? password}) async {
    if (password != null && password.isNotEmpty) {
      try {
        final d = await PdfOps.open(bytes, password: password);
        final r = (d.pages.count, false);
        d.dispose();
        return r;
      } on DocException {
        return (0, true);
      }
    }
    final key = '${bytes.length}:${PdfOps._hash(bytes)}';
    final hit = PdfOps._probeCache[key];
    if (hit != null) return hit;
    try {
      final d = await PdfOps.open(bytes);
      final r = (d.pages.count, false);
      d.dispose();
      PdfOps._probeCache[key] = r;
      return r;
    } on DocException {
      return (0, true);
    }
  }

  /// Stored rotation (0/90/180/270) of every page.

  /// Stored rotation (0/90/180/270) of every page.
  Future<List<int>> _pageRotationsImpl(Uint8List bytes,
      {String? password}) async {
    final d = await PdfOps.open(bytes, password: password);
    try {
      return [
        for (var i = 0; i < d.pages.count; i++) _rotationOf(d.pages[i].rotation)
      ];
    } finally {
      d.dispose();
    }
  }

  Future<Uint8List> _mergeImpl(
    List<({Uint8List bytes, String? password})> docs, {
    void Function(int done, int total)? onProgress,
  }) async {
    if (docs.isEmpty) throw const DocException('Add at least one PDF.');
    final out = await PdfOps.open(docs.first.bytes, password: docs.first.password);
    try {
      onProgress?.call(1, docs.length);
      for (var d = 1; d < docs.length; d++) {
        final src = await PdfOps.open(docs[d].bytes, password: docs[d].password);
        try {
          for (var i = 0; i < src.pages.count; i++) {
            final page = src.pages[i];
            final size = page.size;
            final rotation = page.rotation;
            PdfTemplate tpl;
            try {
              tpl = page.createTemplate();
            } catch (_) {
              // Templates cannot carry annotations: flatten only the appended
              // page. Pages from the first document keep their annotations.
              PdfOps._stripAnnotations(page);
              tpl = page.createTemplate();
            }
            out.pageSettings.size = size;
            out.pageSettings.margins = PdfOps._noMargins();
            final np = out.pages.add();
            np.rotation = rotation;
            np.graphics.drawPdfTemplate(tpl, Offset.zero, tpl.size);
          }
        } finally {
          src.dispose();
        }
        onProgress?.call(d + 1, docs.length);
      }
      out.compressionLevel = PdfCompressionLevel.normal;
      return Uint8List.fromList(await out.save());
    } finally {
      out.dispose();
    }
  }

  /// Extracts the given 1-based pages in their original document order.
  ///
  /// Removing pages in place keeps annotations, links and form fields on the
  /// pages that remain. (The previous template-copy path flattened them.)

  /// Extracts the given 1-based pages in their original document order.
  ///
  /// Removing pages in place keeps annotations, links and form fields on the
  /// pages that remain. (The previous template-copy path flattened them.)
  Future<Uint8List> _extractPagesImpl(
    Uint8List bytes,
    List<int> pages, {
    String? password,
  }) async {
    final doc = await PdfOps.open(bytes, password: password);
    try {
      final keep = pages
          .map((p) => p - 1)
          .where((p) => p >= 0 && p < doc.pages.count)
          .toSet();
      if (keep.isEmpty) {
        throw const DocException('No pages selected.');
      }
      for (var i = doc.pages.count - 1; i >= 0; i--) {
        if (!keep.contains(i)) doc.pages.removeAt(i);
      }
      doc.compressionLevel = PdfCompressionLevel.normal;
      return Uint8List.fromList(await doc.save());
    } finally {
      doc.dispose();
    }
  }

  Future<Uint8List> _deletePagesImpl(
    Uint8List bytes,
    Set<int> remove, {
    String? password,
  }) async {
    final n = await PdfOps._pageCount(bytes, password);
    final keep = <int>[];
    for (var p = 1; p <= n; p++) {
      if (!remove.contains(p)) keep.add(p);
    }
    if (keep.isEmpty) {
      throw const DocException('You cannot delete every page.');
    }
    return PdfOps.extractPages(bytes, keep, password: password);
  }

  /// Rotates [pages] (0-based; null = all) by [degrees] clockwise.
  Future<Uint8List> _rotateImpl(
    Uint8List bytes, {
    required int degrees,
    Set<int>? pages,
    String? password,
  }) async {
    final doc = await PdfOps.open(bytes, password: password);
    try {
      const angles = [
        PdfPageRotateAngle.rotateAngle0,
        PdfPageRotateAngle.rotateAngle90,
        PdfPageRotateAngle.rotateAngle180,
        PdfPageRotateAngle.rotateAngle270,
      ];
      final add = ((degrees % 360) ~/ 90) % 4;
      for (var i = 0; i < doc.pages.count; i++) {
        if (pages != null && !pages.contains(i)) continue;
        final cur = angles.indexOf(doc.pages[i].rotation);
        doc.pages[i].rotation = angles[(cur + add) % 4];
      }
      doc.compressionLevel = PdfCompressionLevel.normal;
      return Uint8List.fromList(await doc.save());
    } finally {
      doc.dispose();
    }
  }

  // ── security ─────────────────────────────────────────────────────

  Future<Uint8List> _protectImpl(
    Uint8List bytes, {
    required String userPassword,
    String? ownerPassword,
    String? password,
    bool allowPrint = true,
    bool allowCopy = true,
    bool allowModify = true,
    bool allowAnnotate = true,
  }) async {
    if (userPassword.length < 4) {
      throw const DocException('Use a password of at least 4 characters.');
    }
    final doc = await PdfOps.open(bytes, password: password);
    try {
      doc.security.algorithm = PdfEncryptionAlgorithm.aesx256Bit;
      doc.security.userPassword = userPassword;
      doc.security.ownerPassword =
          ownerPassword?.isNotEmpty == true ? ownerPassword! : userPassword;
      final permissions = doc.security.permissions;
      final granted = <PdfPermissionsFlags>[
        if (allowPrint) PdfPermissionsFlags.print,
        if (allowCopy) PdfPermissionsFlags.copyContent,
        if (allowModify) PdfPermissionsFlags.editContent,
        if (allowAnnotate) PdfPermissionsFlags.editAnnotations,
      ];
      if (granted.isEmpty) {
        permissions.add(PdfPermissionsFlags.none);
      } else {
        for (final flag in granted) {
          permissions.add(flag);
        }
      }
      return Uint8List.fromList(await doc.save());
    } finally {
      doc.dispose();
    }
  }

  /// Rebuilds the document without its encryption.

  /// Rebuilds the document without its encryption.
  Future<Uint8List> _unlockImpl(Uint8List bytes,
      {required String password}) async {
    final n = await PdfOps._pageCount(bytes, password);
    return PdfOps._copy([
      (bytes: bytes, password: password, pages: List.generate(n, (x) => x)),
    ]);
  }

  // ── compress ────────────────────────────────────────────────────

  /// Re-encodes with best compression and optionally downsamples image streams. Never grows a file.

  /// Re-encodes with best compression and optionally downsamples image streams. Never grows a file.
  Future<({Uint8List bytes, int before, int after})> _compressImpl(
    Uint8List bytes, {
    String? password,
    int quality = 75,
    double maxDpi = 150,
  }) async {
    final doc = await PdfOps.open(bytes, password: password);
    try {
      doc.compressionLevel = PdfCompressionLevel.best;
      final out = Uint8List.fromList(await doc.save());

      // If standard compression reduced the size by > 5%, use it
      if (out.length < bytes.length * 0.95) {
        return (bytes: out, before: bytes.length, after: out.length);
      }

      // Advanced image stream compression: rasterize pages at target maxDpi and re-encode
      try {
        final compressedImages = await PdfOps.pdfToImages(
          bytes,
          jpeg: true,
          quality: quality.clamp(30, 90),
          dpi: maxDpi,
          password: password,
        );
        if (compressedImages.isNotEmpty) {
          final downsampledPdf = await PdfOps.imagesToPdf(
            compressedImages.map((o) => DocFile(name: o.name, bytes: o.bytes)).toList(),
            pageSize: 'auto',
          );
          if (downsampledPdf.length < bytes.length) {
            return (bytes: downsampledPdf, before: bytes.length, after: downsampledPdf.length);
          }
        }
      } catch (_) {}

      final best = out.length < bytes.length ? out : bytes;
      return (bytes: best, before: bytes.length, after: best.length);
    } finally {
      doc.dispose();
    }
  }

  // ── raster ──────────────────────────────────────────────────────

  /// Renders pages to PNG at [dpi]. [pages] are 0-based; null = all.

