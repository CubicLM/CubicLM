part of 'pdf_ops.dart';

  /// Maps display pixels (a render at [dpi] of the page as shown) to PDF
  /// points in the page's stored (unrotated) space.
  Offset _toPagePointImpl(
      double dx, double dy, Size page, int rotation, double dpi) {
    final x = dx * 72 / dpi;
    final y = dy * 72 / dpi;
    switch (rotation) {
      case 90:
        return Offset(y, page.height - x); // shown rotated clockwise
      case 180:
        return Offset(page.width - x, page.height - y);
      case 270:
        return Offset(page.width - y, x);
      default:
        return Offset(x, y);
    }
  }

  /// Inverse of [toPagePoint]: page points back to display pixels.

  /// Inverse of [toPagePoint]: page points back to display pixels.
  Offset _toDisplayPointImpl(
      double px, double py, Size page, int rotation, double dpi) {
    final s = dpi / 72;
    return switch (rotation) {
      90 => Offset(py * s, (page.height - px) * s),
      180 => Offset((page.width - px) * s, (page.height - py) * s),
      270 => Offset((page.width - py) * s, px * s),
      _ => Offset(px * s, py * s),
    };
  }

  /// Maps a page-space rectangle to display pixels, including rotation.

  /// Maps a page-space rectangle to display pixels, including rotation.
  Rect _toDisplayRectImpl(
      Rect rect, Size page, int rotation, double dpi) {
    final corners = [
      PdfOps.toDisplayPoint(rect.left, rect.top, page, rotation, dpi),
      PdfOps.toDisplayPoint(rect.right, rect.top, page, rotation, dpi),
      PdfOps.toDisplayPoint(rect.right, rect.bottom, page, rotation, dpi),
      PdfOps.toDisplayPoint(rect.left, rect.bottom, page, rotation, dpi),
    ];
    var left = corners.first.dx;
    var right = corners.first.dx;
    var top = corners.first.dy;
    var bottom = corners.first.dy;
    for (final p in corners.skip(1)) {
      if (p.dx < left) left = p.dx;
      if (p.dx > right) right = p.dx;
      if (p.dy < top) top = p.dy;
      if (p.dy > bottom) bottom = p.dy;
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  int _rotationOf(PdfPageRotateAngle a) => switch (a) {
        PdfPageRotateAngle.rotateAngle90 => 90,
        PdfPageRotateAngle.rotateAngle180 => 180,
        PdfPageRotateAngle.rotateAngle270 => 270,
        _ => 0,
      };

