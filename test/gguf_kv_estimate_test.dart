import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cubiclm/services/device_info_service.dart';
import 'package:cubiclm/services/gguf_kv_estimate.dart';
import 'package:flutter_test/flutter_test.dart';

void _u32(BytesBuilder b, int v) =>
    b.add((ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List());
void _u64(BytesBuilder b, int v) =>
    b.add((ByteData(8)..setUint64(0, v, Endian.little)).buffer.asUint8List());
void _str(BytesBuilder b, String s) {
  final bytes = utf8.encode(s);
  _u64(b, bytes.length);
  b.add(bytes);
}

void _kvU32(BytesBuilder b, String key, int v) {
  _str(b, key);
  b.addByte(4); // UINT32
  _u32(b, v);
}

/// Synthetic GGUF v3 header: dims + a skippable int array first,
/// then the arch scalars the parser needs.
List<int> _header() {
  final b = BytesBuilder();
  b.add(ascii.encode('GGUF'));
  _u32(b, 3); // version
  _u64(b, 0); // tensor count
  _u64(b, 5); // kv count
  // probe.array: UINT32 array [7, 8, 9] — parser must skip it.
  _str(b, 'probe.array');
  b.addByte(9); // ARRAY
  _u32(b, 4); // elem UINT32
  _u64(b, 3);
  _u32(b, 7);
  _u32(b, 8);
  _u32(b, 9);
  _kvU32(b, 'llama.block_count', 28);
  _kvU32(b, 'llama.attention.head_count_kv', 4);
  _kvU32(b, 'llama.attention.key_length', 128);
  // Trailing entry the parser should not need to reach.
  _str(b, 'general.name');
  b.addByte(8); // STRING
  _str(b, 'test-model');
  return b.toBytes();
}

void main() {
  group('GGUF KV dims', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('ggufkv'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('reads layers/kvHeads/headDim past a skipped array', () async {
      final f = File('${dir.path}/m.gguf')..writeAsBytesSync(_header());
      final dims = await readGgufKvDims(f.path);
      expect(dims, isNotNull);
      expect(dims!.layers, 28);
      expect(dims.kvHeads, 4);
      expect(dims.headDim, 128);
      // FP16 K+V: 28 layers × 4 kvHeads × 128 × 4 bytes.
      expect(dims.bytesPerToken, 28 * 4 * 128 * 4);
    });

    test('non-GGUF and missing files return null', () async {
      final f = File('${dir.path}/x.bin')
        ..writeAsBytesSync(ascii.encode('NOPE123456'));
      expect(await readGgufKvDims(f.path), isNull);
      expect(await readGgufKvDims('${dir.path}/missing.gguf'), isNull);
    });

    test('service estimate honors measured per-token bytes', () {
      final dev = DeviceInfoService();
      expect(dev.estimatedKvBytes(2048), 2048 * 2560);
      expect(
        dev.estimatedKvBytes(2048, kvBytesPerToken: 28 * 4 * 128 * 4),
        2048 * 28 * 4 * 128 * 4,
      );
    });
  });
}
