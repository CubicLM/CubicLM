import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Minimal GGUF header reader for KV-cache sizing.
///
/// Reads only the metadata key/values needed for the estimate
/// (`<arch>.block_count`, `.attention.head_count_kv`,
/// `.attention.key_length` / `.value_length`, `.embedding_length`,
/// `.attention.head_count`) and stops as soon as they are found —
/// it never scans tensor data. Returns null on any parse problem
/// (not GGUF, truncated, v1 format) so callers fall back to the
/// flat heuristic.
class GgufKvDims {
  final int layers;
  final int kvHeads;
  final int headDim;

  const GgufKvDims({
    required this.layers,
    required this.kvHeads,
    required this.headDim,
  });

  /// FP16 KV cache: per token, per layer: K and V tensors of
  /// kvHeads × headDim elements × 2 bytes each = ×4 total.
  int get bytesPerToken => layers * kvHeads * headDim * 4;

  @override
  String toString() =>
      'GgufKvDims(layers: $layers, kvHeads: $kvHeads, headDim: $headDim)';
}

Future<GgufKvDims?> readGgufKvDims(String path) async {
  RandomAccessFile? raf;
  try {
    final file = File(path);
    if (!await file.exists()) return null;
    raf = await file.open();
    final r = _Reader(raf);
    final magic = await r.bytes(4);
    if (magic.length < 4 ||
        magic[0] != 0x47 || // G
        magic[1] != 0x47 || // G
        magic[2] != 0x55 || // U
        magic[3] != 0x46) {
      // F
      return null;
    }
    final version = await r.u32();
    if (version < 2) return null; // v1 layout differs; unsupported.
    await r.u64(); // tensor count
    final kvCount = await r.u64();
    if (kvCount <= 0 || kvCount > 100000) return null;

    int? layers;
    int? kvHeads;
    int? headCount;
    int? keyLength;
    int? valueLength;
    int? embeddingLength;

    bool complete() =>
        layers != null &&
        kvHeads != null &&
        (keyLength != null || valueLength != null || embeddingLength != null);

    for (var i = 0; i < kvCount && !complete(); i++) {
      final key = await r.ggufString();
      final type = await r.u8();
      final wanted = key.endsWith('.block_count') ||
          key.endsWith('.attention.head_count_kv') ||
          key.endsWith('.attention.head_count') ||
          key.endsWith('.attention.key_length') ||
          key.endsWith('.attention.value_length') ||
          key.endsWith('.embedding_length');
      final v = await r.value(type, read: wanted);
      if (!wanted || v is! num) continue;
      if (key.endsWith('.block_count')) {
        layers = v.toInt();
      } else if (key.endsWith('.attention.head_count_kv')) {
        kvHeads = v.toInt();
      } else if (key.endsWith('.attention.head_count')) {
        headCount = v.toInt();
      } else if (key.endsWith('.attention.key_length')) {
        keyLength = v.toInt();
      } else if (key.endsWith('.attention.value_length')) {
        valueLength = v.toInt();
      } else if (key.endsWith('.embedding_length')) {
        embeddingLength = v.toInt();
      }
    }
    if (layers == null || kvHeads == null) return null;
    final headDim = keyLength ??
        valueLength ??
        ((embeddingLength != null && headCount != null && headCount > 0)
            ? embeddingLength ~/ headCount
            : null);
    if (headDim == null || headDim <= 0) return null;
    if (layers <= 0 || kvHeads <= 0) return null;
    return GgufKvDims(layers: layers, kvHeads: kvHeads, headDim: headDim);
  } catch (_) {
    return null;
  } finally {
    try {
      await raf?.close();
    } catch (_) {}
  }
}

/// Buffered little-endian reader over a RandomAccessFile.
class _Reader {
  final RandomAccessFile _raf;
  final List<int> _buf = [];
  var _pos = 0;

  _Reader(this._raf);

  Future<void> _fill(int n) async {
    while (_buf.length - _pos < n) {
      final chunk = await _raf.read(65536);
      if (chunk.isEmpty) throw const FormatException('eof');
      if (_pos > 0) {
        _buf.removeRange(0, _pos);
        _pos = 0;
      }
      _buf.addAll(chunk);
    }
  }

  Future<List<int>> bytes(int n) async {
    if (n <= 0) return const [];
    await _fill(n);
    final out = _buf.sublist(_pos, _pos + n);
    _pos += n;
    return out;
  }

  Future<void> skip(int n) async {
    await _fill(n);
    _pos += n;
  }

  int _uint(List<int> b) {
    var v = 0;
    for (var i = b.length - 1; i >= 0; i--) {
      v = (v << 8) | b[i];
    }
    return v;
  }

  Future<int> u8() async => (await bytes(1))[0];
  Future<int> u16() async => _uint(await bytes(2));
  Future<int> u32() async => _uint(await bytes(4));
  Future<int> u64() async => _uint(await bytes(8));

  Future<num> _number(int type) async {
    switch (type) {
      case 0: // UINT8
        return u8();
      case 1: // INT8
        final v = await u8();
        return v >= 128 ? v - 256 : v;
      case 2: // UINT16
        return u16();
      case 3: // INT16
        final v = await u16();
        return v >= 32768 ? v - 65536 : v;
      case 4: // UINT32
        return u32();
      case 5: // INT32
        final v = await u32();
        return v >= 0x80000000 ? v - 0x100000000 : v;
      case 6: // FLOAT32
        final b = await bytes(4);
        return ByteData.sublistView(Uint8List.fromList(b)).getFloat32(0);
      case 7: // BOOL
        return u8();
      case 10: // UINT64
        return u64();
      case 11: // INT64
        final v = await u64();
        return v; // magnitudes used here are small; sign bit untracked.
      case 12: // FLOAT64
        final b = await bytes(8);
        return ByteData.sublistView(Uint8List.fromList(b)).getFloat64(0);
      default:
        throw FormatException('numeric read for type $type');
    }
  }

  static int? _fixedSize(int type) {
    switch (type) {
      case 0:
      case 1:
      case 7:
        return 1;
      case 2:
      case 3:
        return 2;
      case 4:
      case 5:
      case 6:
        return 4;
      case 10:
      case 11:
      case 12:
        return 8;
      default:
        return null; // STRING(8) / ARRAY(9): variable.
    }
  }

  Future<String> ggufString() async {
    final len = await u64();
    if (len < 0 || len > 1 << 20) throw const FormatException('bad string');
    final b = await bytes(len);
    return utf8.decode(b, allowMalformed: true);
  }

  /// Reads (or skips) one GGUF value. With [read] false numbers are
  /// skipped by size, strings by length, arrays by element count —
  /// except string arrays, whose elements are individually skipped.
  Future<Object?> value(int type, {required bool read}) async {
    if (type == 8) {
      // STRING
      final len = await u64();
      if (len < 0 || len > 1 << 26) {
        throw const FormatException('bad string len');
      }
      final b = await bytes(len);
      return read ? utf8.decode(b, allowMalformed: true) : null;
    }
    if (type == 9) {
      // ARRAY
      final elemType = await u32();
      final count = await u64();
      if (count < 0 || count > 1 << 31) {
        throw const FormatException('bad array len');
      }
      if (elemType == 8) {
        for (var i = 0; i < count; i++) {
          final len = await u64();
          if (len < 0 || len > 1 << 26) {
            throw const FormatException('bad string len');
          }
          await skip(len);
        }
        return null;
      }
      final size = _fixedSize(elemType);
      if (size == null) throw FormatException('bad elem type $elemType');
      if (!read) {
        await skip(size * count);
        return null;
      }
      final vals = <num>[];
      for (var i = 0; i < count; i++) {
        vals.add(await _number(elemType));
      }
      return vals;
    }
    final size = _fixedSize(type);
    if (size == null) throw FormatException('unknown type $type');
    if (!read) {
      await skip(size);
      return null;
    }
    return _number(type);
  }
}
