part of '../../text_processing_toolkit_service.dart';

/// Encrypt/Decrypt — tool implementation (encrypt-decrypt).

Uint8List _secEvpBytesToKey(List<int> password, List<int> salt, int totalLen) {
  final out = <int>[];
  var prev = <int>[];
  while (out.length < totalLen) {
    final input = <int>[...prev, ...password, ...salt];
    prev = crypto.md5.convert(input).bytes;
    out.addAll(prev);
  }
  return Uint8List.fromList(out.sublist(0, totalLen));
}

Uint8List _secPkcs7Pad(List<int> data, int blockSize) {
  final padLen = blockSize - (data.length % blockSize);
  return Uint8List.fromList([...data, ...List.filled(padLen, padLen)]);
}

Uint8List _secPkcs7Unpad(List<int> data, int blockSize) {
  if (data.isEmpty || data.length % blockSize != 0) {
    throw ArgumentError('Invalid ciphertext length.');
  }
  final padLen = data.last;
  if (padLen < 1 || padLen > blockSize) {
    throw ArgumentError('Invalid padding — wrong secret or corrupted ciphertext.');
  }
  for (var i = data.length - padLen; i < data.length; i++) {
    if (data[i] != padLen) {
      throw ArgumentError('Invalid padding — wrong secret or corrupted ciphertext.');
    }
  }
  return Uint8List.fromList(data.sublist(0, data.length - padLen));
}

Uint8List _secBlockEncrypt(
  pc.BlockCipher engine,
  List<int> key,
  List<int> iv,
  List<int> data,
  bool encrypt,
) {
  final cbc = pc.CBCBlockCipher(engine);
  cbc.init(encrypt, pc.ParametersWithIV<pc.KeyParameter>(
    pc.KeyParameter(Uint8List.fromList(key)),
    Uint8List.fromList(iv),
  ));
  final out = Uint8List(data.length);
  final input = Uint8List.fromList(data);
  final blockSize = cbc.blockSize;
  for (var offset = 0; offset + blockSize <= input.length; offset += blockSize) {
    cbc.processBlock(input, offset, out, offset);
  }
  return out;
}

Uint8List _secOpenSslEncryptBytes(
  String algo,
  List<int> plaintext,
  String secret,
  int saltSeed,
) {
  final salt = saltSeed != 0
      ? Uint8List.fromList(
          crypto.md5.convert(utf8.encode('cubiclm-salt-$saltSeed')).bytes.sublist(0, 8))
      : _randomBytes(8);
  final password = utf8.encode(secret);
  switch (algo) {
    case 'AES':
      final derived = _secEvpBytesToKey(password, salt, 48);
      final key = derived.sublist(0, 32);
      final iv = derived.sublist(32, 48);
      final padded = _secPkcs7Pad(plaintext, 16);
      final cipher =
          _secBlockEncrypt(pc.AESEngine(), key, iv, padded, true);
      return Uint8List.fromList([...utf8.encode('Salted__'), ...salt, ...cipher]);
    case 'TripleDES':
      final derived = _secEvpBytesToKey(password, salt, 32);
      final key = derived.sublist(0, 24);
      final iv = derived.sublist(24, 32);
      final padded = _secPkcs7Pad(plaintext, 8);
      final cipher =
          _secBlockEncrypt(pc.DESedeEngine(), key, iv, padded, true);
      return Uint8List.fromList([...utf8.encode('Salted__'), ...salt, ...cipher]);
    case 'RC4':
      final key = _secEvpBytesToKey(password, salt, 32);
      final rc4 = pc.RC4Engine()..init(true, pc.KeyParameter(Uint8List.fromList(key)));
      final out = Uint8List(plaintext.length);
      rc4.processBytes(Uint8List.fromList(plaintext), 0, plaintext.length, out, 0);
      return Uint8List.fromList([...utf8.encode('Salted__'), ...salt, ...out]);
    case 'Rabbit':
      final derived = _secEvpBytesToKey(password, salt, 24);
      final key = derived.sublist(0, 16);
      final iv = derived.sublist(16, 24);
      final out = _secRabbitXor(key, iv, plaintext);
      return Uint8List.fromList([...utf8.encode('Salted__'), ...salt, ...out]);
    default:
      throw ArgumentError('Unsupported algorithm: $algo');
  }
}

Uint8List _secOpenSslDecryptBytes(
  String algo,
  List<int> payload,
  String secret,
) {
  if (payload.length < 16) {
    throw ArgumentError('Ciphertext is too short (expected OpenSSL Salted__ format).');
  }
  final header = utf8.decode(payload.sublist(0, 8), allowMalformed: true);
  if (header != 'Salted__') {
    throw ArgumentError('Ciphertext is not in OpenSSL "Salted__" format.');
  }
  final salt = payload.sublist(8, 16);
  final cipherBytes = payload.sublist(16);
  final password = utf8.encode(secret);
  switch (algo) {
    case 'AES':
      final derived = _secEvpBytesToKey(password, salt, 48);
      final plain = _secBlockEncrypt(
          pc.AESEngine(), derived.sublist(0, 32), derived.sublist(32, 48), cipherBytes, false);
      return _secPkcs7Unpad(plain, 16);
    case 'TripleDES':
      final derived = _secEvpBytesToKey(password, salt, 32);
      final plain = _secBlockEncrypt(
          pc.DESedeEngine(), derived.sublist(0, 24), derived.sublist(24, 32), cipherBytes, false);
      return _secPkcs7Unpad(plain, 8);
    case 'RC4':
      final key = _secEvpBytesToKey(password, salt, 32);
      final rc4 = pc.RC4Engine()..init(true, pc.KeyParameter(Uint8List.fromList(key)));
      final out = Uint8List(cipherBytes.length);
      rc4.processBytes(Uint8List.fromList(cipherBytes), 0, cipherBytes.length, out, 0);
      return out;
    case 'Rabbit':
      final derived = _secEvpBytesToKey(password, salt, 24);
      return _secRabbitXor(
          derived.sublist(0, 16), derived.sublist(16, 24), cipherBytes);
    default:
      throw ArgumentError('Unsupported algorithm: $algo');
  }
}

/// Rabbit stream cipher (RFC 4503). [key] 16 bytes, [iv] 8 bytes.

Uint8List _secRabbitXor(List<int> key, List<int> iv, List<int> data) {
  int be16(int i) => (key[i] << 8) | key[i + 1];
  // K0 = last two bytes ... K7 = first two bytes (big-endian subkeys).
  final ks = List.generate(8, (i) => be16(14 - 2 * i));
  final x = List<int>.filled(8, 0);
  final c = List<int>.filled(8, 0);
  for (var j = 0; j < 8; j++) {
    if (j.isEven) {
      x[j] = (ks[(j + 1) % 8] << 16) | ks[j];
      c[j] = (ks[(j + 4) % 8] << 16) | ks[(j + 5) % 8];
    } else {
      x[j] = (ks[(j + 5) % 8] << 16) | ks[(j + 4) % 8];
      c[j] = (ks[j] << 16) | ks[(j + 1) % 8];
    }
  }
  int carry = 0;
  const aConsts = [
    0x4D34D34D, 0xD34D34D3, 0x34D34D34, 0x4D34D34D,
    0xD34D34D3, 0x34D34D34, 0x4D34D34D, 0xD34D34D3,
  ];
  int rotl(int v, int n) => ((v << n) | (v >> (32 - n))) & 0xFFFFFFFF;
  void nextState() {
    for (var j = 0; j < 8; j++) {
      final temp = c[j] + aConsts[j] + carry;
      carry = temp >> 32;
      c[j] = temp & 0xFFFFFFFF;
    }
    final g = List<int>.filled(8, 0);
    for (var j = 0; j < 8; j++) {
      final sum = (x[j] + c[j]) & 0xFFFFFFFF;
      final square = sum * sum; // Dart int is 64-bit: exact for 32-bit operands.
      g[j] = ((square & 0xFFFFFFFF) ^ ((square >> 32) & 0xFFFFFFFF)) & 0xFFFFFFFF;
    }
    final nx = List<int>.filled(8, 0);
    nx[0] = (g[0] + rotl(g[7], 16) + rotl(g[6], 16)) & 0xFFFFFFFF;
    nx[1] = (g[1] + rotl(g[0], 8) + g[7]) & 0xFFFFFFFF;
    nx[2] = (g[2] + rotl(g[1], 16) + rotl(g[0], 16)) & 0xFFFFFFFF;
    nx[3] = (g[3] + rotl(g[2], 8) + g[1]) & 0xFFFFFFFF;
    nx[4] = (g[4] + rotl(g[3], 16) + rotl(g[2], 16)) & 0xFFFFFFFF;
    nx[5] = (g[5] + rotl(g[4], 8) + g[3]) & 0xFFFFFFFF;
    nx[6] = (g[6] + rotl(g[5], 16) + rotl(g[4], 16)) & 0xFFFFFFFF;
    nx[7] = (g[7] + rotl(g[6], 8) + g[5]) & 0xFFFFFFFF;
    x.setAll(0, nx);
  }

  for (var i = 0; i < 4; i++) {
    nextState();
  }
  for (var j = 0; j < 8; j++) {
    c[j] ^= x[(j + 4) % 8];
  }
  if (iv.length == 8) {
    int be32(int offset) =>
        (iv[offset] << 24) | (iv[offset + 1] << 16) | (iv[offset + 2] << 8) | iv[offset + 3];
    final iv63_48 = (iv[0] << 8) | iv[1];
    final iv47_32 = (iv[2] << 8) | iv[3];
    final iv31_16 = (iv[4] << 8) | iv[5];
    final iv15_0 = (iv[6] << 8) | iv[7];
    final masks = [
      be32(4),
      (iv63_48 << 16) | iv31_16,
      be32(0),
      (iv47_32 << 16) | iv15_0,
    ];
    for (var j = 0; j < 8; j++) {
      c[j] ^= masks[j % 4];
    }
    for (var i = 0; i < 4; i++) {
      nextState();
    }
  }
  final out = Uint8List(data.length);
  var offset = 0;
  while (offset < data.length) {
    nextState();
    final words = <int>[
      ((x[0] & 0xFFFF) ^ ((x[5] >> 16) & 0xFFFF)),
      (((x[0] >> 16) & 0xFFFF) ^ (x[3] & 0xFFFF)),
      ((x[2] & 0xFFFF) ^ ((x[7] >> 16) & 0xFFFF)),
      (((x[2] >> 16) & 0xFFFF) ^ (x[5] & 0xFFFF)),
      ((x[4] & 0xFFFF) ^ ((x[1] >> 16) & 0xFFFF)),
      (((x[4] >> 16) & 0xFFFF) ^ (x[7] & 0xFFFF)),
      ((x[6] & 0xFFFF) ^ ((x[3] >> 16) & 0xFFFF)),
      (((x[6] >> 16) & 0xFFFF) ^ (x[1] & 0xFFFF)),
    ];
    // words[0] is S[15..0] (lowest) → emit big-endian, highest word first.
    final block = <int>[];
    for (final w in words.reversed) {
      block.add((w >> 8) & 0xFF);
      block.add(w & 0xFF);
    }
    final take = math.min(16, data.length - offset);
    for (var i = 0; i < take; i++) {
      out[offset + i] = data[offset + i] ^ block[i];
    }
    offset += take;
  }
  return out;
}

TptResult _secEncryptDecrypt(Map<String, dynamic> v, int saltSeed) {
  final encryptText = _s(v, 'encryptText');
  final encryptSecret = _s(v, 'encryptSecret', 'my secret key');
  final encryptAlgo = _s(v, 'encryptAlgo', 'AES');
  final decryptInput = _s(v, 'decryptInput').trim();
  final decryptSecret = _s(v, 'decryptSecret', 'my secret key');
  final decryptAlgo = _s(v, 'decryptAlgo', 'AES');
  final sb = StringBuffer();
  String? encrypted;
  if (encryptText.isNotEmpty) {
    final bytes = _secOpenSslEncryptBytes(
        encryptAlgo, utf8.encode(encryptText), encryptSecret, saltSeed);
    encrypted = base64.encode(bytes);
    sb.writeln('ENCRYPTED ($encryptAlgo, OpenSSL/CryptoJS format)');
    sb.writeln('─' * 56);
    sb.writeln(encrypted);
  }
  if (decryptInput.isNotEmpty) {
    if (sb.isNotEmpty) sb.writeln('');
    List<int> payload;
    try {
      payload = _decodeBase64Any(decryptInput);
    } catch (_) {
      throw ArgumentError('Ciphertext is not valid Base64.');
    }
    final plainBytes = _secOpenSslDecryptBytes(decryptAlgo, payload, decryptSecret);
    final plain = utf8.decode(plainBytes, allowMalformed: true);
    sb.writeln('DECRYPTED ($decryptAlgo)');
    sb.writeln('─' * 56);
    sb.writeln(plain);
  }
  if (sb.isEmpty) {
    throw ArgumentError('Enter text to encrypt and/or ciphertext to decrypt.');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: [
      if (encrypted != null) 'Encrypted with $encryptAlgo.',
      if (decryptInput.isNotEmpty) 'Decrypted with $decryptAlgo.',
    ].join(' '),
    meta: {if (encrypted != null) 'ciphertext': encrypted},
  );
}

// ── Password strength ────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsEncryptDecrypt() => [
        _mult('encryptText', 'Text to encrypt',
            def: 'Lorem ipsum dolor sit amet', rows: 3),
        _txt('encryptSecret', 'Secret key', def: 'my secret key'),
        _choice('encryptAlgo', 'Encryption algorithm', 'AES|TripleDES|RC4|Rabbit',
            def: 'AES'),
        _mult('decryptInput', 'Ciphertext to decrypt',
            def:
                'U2FsdGVkX1/EC3+6P5dbbkZ3e1kQ5o2yzuU0NHTjmrKnLBEwreV489Kr0DIB+uBs',
            rows: 3),
        _txt('decryptSecret', 'Decrypt secret key', def: 'my secret key'),
        _choice('decryptAlgo', 'Decryption algorithm', 'AES|TripleDES|RC4|Rabbit',
            def: 'AES'),
      ];
