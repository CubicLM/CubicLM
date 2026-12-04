// ignore_for_file: depend_on_referenced_packages
import 'dart:io' as io;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:image/image.dart' as img;

import 'doc_models.dart';

/// Pulls embedded images out of a PDF by reading its object structure
/// directly (the PDF library has no image-export API).
class PdfImageExtractor {
  PdfImageExtractor._();

  static Future<List<DocOutput>> extract(
    Uint8List bytes, {
    int minSize = 24,
    void Function(int found, int scanned)? onProgress,
  }) async {
    if (bytes.length < 8 ||
        !String.fromCharCodes(bytes.sublist(0, 5)).contains('%PDF')) {
      throw const DocException('This is not a PDF file.');
    }
    final src = String.fromCharCodes(bytes);
    final objRe = RegExp(r'(\d+)\s+(\d+)\s+obj\b');
    final out = <DocOutput>[];
    var scanned = 0;
    for (final m in objRe.allMatches(src)) {
      scanned++;
      if (scanned % 200 == 0) onProgress?.call(out.length, scanned);
      final body = m.end;
      final endObj = src.indexOf('endobj', body);
      final limit = endObj < 0 ? src.length : endObj;
      final streamRe = RegExp(r'stream\r?\n');
      final sm = streamRe.firstMatch(src.substring(body, limit));
      if (sm == null) continue;
      final dict = src.substring(body, body + sm.start);
      if (!RegExp(r'/Subtype\s*/Image\b').hasMatch(dict)) continue;
      if (RegExp(r'/ImageMask\s+true').hasMatch(dict)) continue;
      final w = _int(dict, 'Width');
      final h = _int(dict, 'Height');
      if (w == null || h == null || w < minSize || h < minSize) continue;

      final dataStart = body + sm.end;
      final data = _streamData(src, bytes, dict, dataStart, limit);
      if (data == null || data.isEmpty) continue;

      final filters = _filters(dict);
      try {
        final decoded = _applyFilters(data, filters);
        final result = _toImage(decoded, w, h, dict, src, bytes);
        if (result != null) {
          out.add(DocOutput(
            name: 'image-${out.length + 1}.${result.$2}',
            bytes: result.$1,
            mime: result.$2 == 'jpg' ? 'image/jpeg' : 'image/png',
          ));
        }
      } catch (_) {
        // Unsupported encoding — skip this image.
      }
    }
    return out;
  }

  static int? _int(String s, String key) {
    final m = RegExp('/$key\\s+(\\d+)').firstMatch(s);
    return m == null ? null : int.tryParse(m.group(1)!);
  }

  static List<String> _filters(String dict) {
    final arr = RegExp(r'/Filter\s*\[([^\]]*)\]').firstMatch(dict);
    if (arr != null) {
      return RegExp(r'/(\w+)')
          .allMatches(arr.group(1)!)
          .map((m) => m.group(1)!)
          .toList();
    }
    final one = RegExp(r'/Filter\s*/(\w+)').firstMatch(dict);
    return one == null ? const [] : [one.group(1)!];
  }

  /// Locates the stream bytes, resolving an indirect /Length when needed.
  static Uint8List? _streamData(
      String src, Uint8List bytes, String dict, int start, int limit) {
    var len = _int(dict, 'Length');
    if (len == null) {
      final m = RegExp(r'/Length\s+(\d+)\s+(\d+)\s+R').firstMatch(dict);
      if (m != null) {
        final ref = RegExp('${m.group(1)}\\s+${m.group(2)}\\s+obj\\s+(\\d+)')
            .firstMatch(src);
        if (ref != null) len = int.tryParse(ref.group(1)!);
      }
    }
    if (len == null || len <= 0 || start + len > bytes.length) {
      final end = src.indexOf('endstream', start);
      if (end < 0 || end <= start) return null;
      var e = end;
      // Strip the EOL that precedes 'endstream'.
      if (e > start && bytes[e - 1] == 10) e--;
      if (e > start && bytes[e - 1] == 13) e--;
      len = e - start;
    }
    if (len <= 0 || start + len > bytes.length) return null;
    return Uint8List.sublistView(bytes, start, start + len);
  }

  static Uint8List _applyFilters(Uint8List data, List<String> filters) {
    var cur = data;
    for (final f in filters) {
      switch (f) {
        case 'FlateDecode':
        case 'Fl':
          try {
            cur = Uint8List.fromList(const ZLibDecoder().decodeBytes(cur));
          } catch (_) {
            // Some writers emit a bare deflate stream (no zlib header).
            cur = Uint8List.fromList(io.ZLibDecoder(raw: true).convert(cur));
          }
        case 'ASCIIHexDecode':
        case 'AHx':
          cur = _asciiHex(cur);
        case 'ASCII85Decode':
        case 'A85':
          cur = _ascii85(cur);
        case 'DCTDecode':
        case 'DCT':
        case 'JPXDecode':
        case 'CCITTFaxDecode':
        case 'CCF':
        case 'JBIG2Decode':
          // Terminal formats — nothing more to unwrap.
          return cur;
        default:
          throw FormatException('unsupported filter $f');
      }
    }
    return cur;
  }

  static Uint8List _asciiHex(Uint8List d) {
    final out = BytesBuilder();
    var hi = -1;
    for (final b in d) {
      if (b == 0x3e) break; // '>'
      final v = b >= 0x30 && b <= 0x39
          ? b - 0x30
          : b >= 0x41 && b <= 0x46
              ? b - 0x37
              : b >= 0x61 && b <= 0x66
                  ? b - 0x57
                  : -1;
      if (v < 0) continue;
      if (hi < 0) {
        hi = v;
      } else {
        out.addByte((hi << 4) | v);
        hi = -1;
      }
    }
    if (hi >= 0) out.addByte(hi << 4);
    return out.toBytes();
  }

  static Uint8List _ascii85(Uint8List d) {
    final out = BytesBuilder();
    var group = <int>[];
    for (var i = 0; i < d.length; i++) {
      final b = d[i];
      if (b == 0x7e && i + 1 < d.length && d[i + 1] == 0x3e) break; // '~>'
      if (b == 0x20 || b == 0x09 || b == 0x0a || b == 0x0d) continue;
      if (b == 0x7a && group.isEmpty) {
        out.add([0, 0, 0, 0]);
        continue;
      }
      if (b < 0x21 || b > 0x75) break;
      group.add(b - 0x21);
      if (group.length == 5) {
        _a85Group(out, group);
        group = <int>[];
      }
    }
    if (group.isNotEmpty) _a85Group(out, group);
    return out.toBytes();
  }

  static void _a85Group(BytesBuilder out, List<int> g) {
    var n = 0;
    for (var i = 0; i < 5; i++) {
      n = n * 85 + (i < g.length ? g[i] : 84);
    }
    final full = [n >> 24 & 0xff, n >> 16 & 0xff, n >> 8 & 0xff, n & 0xff];
    out.add(full.sublist(0, g.length - 1));
  }

  /// Decoded pixels → PNG (or the original JPEG when already one).
  static (Uint8List, String)? _toImage(
      Uint8List data, int w, int h, String dict, String src, Uint8List bytes) {
    final filters = _filters(dict);
    if (filters.contains('DCTDecode') || filters.contains('DCT')) {
      return (data, 'jpg');
    }
    if (filters.contains('JPXDecode')) {
      final im = img.JpegDecoder().decode(data) ?? img.decodeJpg(data);
      if (im == null) return null;
      return (Uint8List.fromList(img.encodePng(im)), 'png');
    }
    // Fax-encoded scans need a full G3/G4 decoder; skipped for now.
    if (filters.contains('CCITTFaxDecode') || filters.contains('CCF')) {
      return null;
    }
    if (filters.contains('JBIG2Decode')) return null;

    final bpc = _int(dict, 'BitsPerComponent') ?? 8;
    var cs = _colorSpace(dict, src);
    final invert = RegExp(r'/Decode\s*\[\s*1\s+0\s*\]').hasMatch(dict);

    Uint8List? rgba;
    if (cs == 'Gray') {
      rgba = _gray(data, w, h, bpc, invert);
    } else if (cs == 'RGB') {
      rgba = bpc == 8 ? _rgb(data, w, h) : _wide(data, w, h, bpc, 3);
    } else if (cs == 'CMYK') {
      rgba = _cmyk(data, w, h);
    } else if (cs.startsWith('Indexed:')) {
      rgba = _indexed(data, w, h, bpc, cs.substring(8), src, bytes);
    }
    if (rgba == null) return null;
    final im = img.Image.fromBytes(
        width: w, height: h, bytes: rgba.buffer, order: img.ChannelOrder.rgba);
    return (Uint8List.fromList(img.encodePng(im)), 'png');
  }

  static String _colorSpace(String dict, String src) {
    final cs = RegExp(r'/ColorSpace\s*(\[[^\]]*\]|/\w+|\d+\s+\d+\s+R)')
        .firstMatch(dict);
    var v = cs?.group(1)?.trim() ?? '/DeviceGray';
    if (RegExp(r'^\d+\s+\d+\s+R$').hasMatch(v)) {
      final m =
          RegExp('${v.replaceAll(RegExp(r'\\s+'), r'\\s+')}\\s+obj\\s*(<<)?')
              .firstMatch(src);
      final body = m == null
          ? ''
          : src.substring(m.end, (m.end + 400).clamp(0, src.length));
      if (body.contains('/ICCBased')) {
        final n = _int(body, 'N');
        return n == 1
            ? 'Gray'
            : n == 4
                ? 'CMYK'
                : 'RGB';
      }
      if (body.contains('/Indexed')) return 'Indexed:${_paletteOf(body, src)}';
      return body.contains('/DeviceGray') ? 'Gray' : 'RGB';
    }
    if (v.startsWith('/DeviceGray') ||
        v.startsWith('/G') ||
        v.startsWith('/CalGray')) {
      return 'Gray';
    }
    if (v.startsWith('/DeviceCMYK') || v.startsWith('/CMYK')) return 'CMYK';
    if (v.startsWith('/ICCBased')) return 'RGB';
    if (v.startsWith('[/Indexed') || v.startsWith('[ /Indexed')) {
      final open = v.indexOf('[');
      final depth = <int>[];
      var closeAt = -1;
      for (var i = open; i < v.length; i++) {
        if (v[i] == '[') {
          depth.add(i);
        } else if (v[i] == ']') {
          depth.removeLast();
          if (depth.isEmpty) {
            closeAt = i;
            break;
          }
        }
      }
      final inner = v.substring(open, closeAt < 0 ? v.length : closeAt + 1);
      return 'Indexed:${_paletteOf(inner, src)}';
    }
    return 'RGB';
  }

  /// Resolves an Indexed palette: inline hex or an indirect stream.
  static String _paletteOf(String text, String src) {
    final hex = RegExp(r'<([0-9A-Fa-f\s]+)>').firstMatch(text);
    if (hex != null) {
      final clean = hex.group(1)!.replaceAll(RegExp(r'\\s+'), '');
      return 'hex:$clean';
    }
    return 'none';
  }

  static Uint8List? _gray(Uint8List d, int w, int h, int bpc, bool invert) {
    final out = Uint8List(w * h * 4);
    if (bpc == 8) {
      final n = d.length < w * h ? d.length : w * h;
      for (var i = 0; i < n; i++) {
        var v = d[i];
        if (invert) v = 255 - v;
        out[i * 4] = v;
        out[i * 4 + 1] = v;
        out[i * 4 + 2] = v;
        out[i * 4 + 3] = 255;
      }
    } else if (bpc == 1) {
      final rowBytes = (w + 7) ~/ 8;
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final idx = y * rowBytes + (x >> 3);
          if (idx >= d.length) break;
          var bit = (d[idx] >> (7 - (x & 7))) & 1;
          if (invert) bit = 1 - bit;
          final v = bit * 255;
          final o = (y * w + x) * 4;
          out[o] = v;
          out[o + 1] = v;
          out[o + 2] = v;
          out[o + 3] = 255;
        }
      }
    } else {
      return _wide(d, w, h, bpc, 1);
    }
    return out;
  }

  static Uint8List _rgb(Uint8List d, int w, int h) {
    final out = Uint8List(w * h * 4);
    final n = d.length ~/ 3 < w * h ? d.length ~/ 3 : w * h;
    for (var i = 0; i < n; i++) {
      final o = i * 4;
      out[o] = d[i * 3];
      out[o + 1] = d[i * 3 + 1];
      out[o + 2] = d[i * 3 + 2];
      out[o + 3] = 255;
    }
    return out;
  }

  static Uint8List _cmyk(Uint8List d, int w, int h) {
    final out = Uint8List(w * h * 4);
    final n = d.length ~/ 4 < w * h ? d.length ~/ 4 : w * h;
    for (var i = 0; i < n; i++) {
      final c = d[i * 4] / 255;
      final m = d[i * 4 + 1] / 255;
      final y = d[i * 4 + 2] / 255;
      final k = d[i * 4 + 3] / 255;
      final o = i * 4;
      out[o] = (255 * (1 - c) * (1 - k)).round();
      out[o + 1] = (255 * (1 - m) * (1 - k)).round();
      out[o + 2] = (255 * (1 - y) * (1 - k)).round();
      out[o + 3] = 255;
    }
    return out;
  }

  static Uint8List? _indexed(Uint8List d, int w, int h, int bpc, String spec,
      String src, Uint8List bytes) {
    if (!spec.startsWith('hex:')) return null;
    final hex = spec.substring(4);
    final pal = Uint8List(hex.length ~/ 2);
    for (var i = 0; i < pal.length; i++) {
      pal[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
    }
    final out = Uint8List(w * h * 4);
    final step = (pal.length / 256).round().clamp(1, 4);
    for (var i = 0; i < w * h; i++) {
      int idx;
      if (bpc == 8) {
        if (i >= d.length) break;
        idx = d[i];
      } else if (bpc == 1) {
        final byte = d[i >> 3];
        idx = (byte >> (7 - (i & 7))) & 1;
      } else if (bpc == 4) {
        final byte = d[i >> 1];
        idx = (i & 1) == 0 ? byte >> 4 : byte & 0x0f;
      } else {
        return null;
      }
      final p = idx * step;
      final o = i * 4;
      out[o] = p + 0 < pal.length ? pal[p] : 0;
      out[o + 1] = p + 1 < pal.length ? pal[p + 1] : out[o];
      out[o + 2] = p + 2 < pal.length ? pal[p + 2] : out[o];
      out[o + 3] = 255;
    }
    return out;
  }

  static Uint8List _wide(Uint8List d, int w, int h, int bpc, int comps) {
    final out = Uint8List(w * h * 4);
    final bpp = comps * bpc ~/ 8;
    for (var i = 0; i < w * h; i++) {
      final o = i * 4;
      final s = i * bpp;
      if (s + bpp > d.length) break;
      for (var c = 0; c < 3; c++) {
        out[o + c] = comps == 1 ? d[s] : d[s + c];
      }
      out[o + 3] = 255;
    }
    return out;
  }
}
