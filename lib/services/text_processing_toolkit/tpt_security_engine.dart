part of '../text_processing_toolkit_service.dart';

/// Crypto & security tools: bcrypt, CryptoJS-compatible OpenSSL-format
/// encryption (AES / TripleDES / RC4 / Rabbit), password strength, HMAC,
/// RSA key generation, tokens, ULIDs, BIP39 mnemonics, TOTP and basic auth.
Future<TptResult?> _runTptSecurityTool(
  String slug,
  Map<String, dynamic> v,
  TptRuntimeData data,
  int salt,
) async {
  switch (slug) {
    case 'bcrypt':
      return _secBcrypt(v);
    case 'encrypt-decrypt':
      return _secEncryptDecrypt(v, salt);
    case 'password-strength':
      return _secPasswordStrength(v);
    case 'hmac-generator':
      return _secHmac(v);
    case 'rsa-generator':
      return _secRsa(v);
    case 'token-generator':
      return _secToken(v);
    case 'ulid-generator':
      return _secUlid(v);
    case 'bip39-generator':
      return _secBip39(v, data);
    case 'otp-generator':
      return _secOtp(v);
    case 'basic-auth':
      return _secBasicAuth(v);
    case 'pdf-signature-checker':
      return _secPdfSignature(v);
  }
  return null;
}

// ── bcrypt ───────────────────────────────────────────────────────────────

TptResult _secBcrypt(Map<String, dynamic> v) {
  final text = _s(v, 'text');
  var rounds = _i(v, 'saltRounds', 10).clamp(4, 31);
  final compareText = _s(v, 'compareString').trim();
  final compareHash = _s(v, 'compareHash').trim();
  final sb = StringBuffer();
  String? hash;
  if (text.isNotEmpty) {
    if (utf8.encode(text).length > 72) {
      throw ArgumentError('bcrypt passwords are limited to 72 bytes.');
    }
    hash = BCrypt.hashpw(text, BCrypt.gensalt(logRounds: rounds));
    sb.writeln('BCRYPT HASH (cost $rounds)');
    sb.writeln('─' * 56);
    sb.writeln(hash);
  }
  if (compareText.isNotEmpty && compareHash.isNotEmpty) {
    if (sb.isNotEmpty) sb.writeln('');
    bool ok;
    try {
      ok = BCrypt.checkpw(compareText, compareHash);
    } catch (e) {
      throw ArgumentError('Could not verify against the supplied hash: $e');
    }
    sb.writeln('VERIFICATION');
    sb.writeln('Password matches hash: ${ok ? 'YES' : 'NO'}');
  }
  if (sb.isEmpty) {
    throw ArgumentError('Enter text to hash (and optionally a text/hash pair to verify).');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: hash != null ? 'bcrypt hash generated with cost $rounds.' : 'Verification complete.',
    meta: {if (hash != null) 'hash': hash},
  );
}

// ── OpenSSL EVP_BytesToKey (CryptoJS compatible) ─────────────────────────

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

TptResult _secPasswordStrength(Map<String, dynamic> v) {
  final password = _s(v, 'input');
  if (password.isEmpty) throw ArgumentError('Enter a password to check.');
  var pool = 0;
  if (RegExp(r'[a-z]').hasMatch(password)) pool += 26;
  if (RegExp(r'[A-Z]').hasMatch(password)) pool += 26;
  if (RegExp(r'[0-9]').hasMatch(password)) pool += 10;
  if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) pool += 33;
  final length = password.runes.length;
  var entropy = pool == 0 ? 0.0 : length * math.log(pool) / math.ln2;
  final suggestions = <String>[];
  void penalize(double bits, String suggestion) {
    entropy -= bits;
    if (entropy < 0) entropy = 0;
    suggestions.add(suggestion);
  }
  const common = {
    'password', 'letmein', 'admin', 'qwerty', '123456', '12345', '111111',
    'abc123', 'password1', 'iloveyou', 'monkey', 'dragon', 'football',
    'sunshine', 'master', 'shadow', 'superman', 'welcome', 'login', 'princess',
  };
  final lower = password.toLowerCase();
  if (common.any((w) => lower.contains(w))) {
    penalize(12, 'Avoid common passwords and dictionary words.');
  }
  // Repeats / runs.
  final runes = password.runes.toList();
  var run = 1;
  var maxRun = 1;
  for (var i = 1; i < runes.length; i++) {
    if (runes[i] == runes[i - 1]) {
      run++;
      if (run > maxRun) maxRun = run;
    } else {
      run = 1;
    }
  }
  if (maxRun >= 3) penalize((maxRun - 2) * 2.0, 'Avoid repeating the same character.');
  // Sequences.
  var seqRun = 1;
  var maxSeq = 1;
  for (var i = 1; i < runes.length; i++) {
    if (runes[i] == runes[i - 1] + 1 || runes[i] == runes[i - 1] - 1) {
      seqRun++;
      if (seqRun > maxSeq) maxSeq = seqRun;
    } else {
      seqRun = 1;
    }
  }
  if (maxSeq >= 4) penalize((maxSeq - 3) * 2.0, 'Avoid keyboard/number sequences like 1234 or abcd.');
  if (RegExp(r'(19|20)\d{2}').hasMatch(password)) {
    penalize(6, 'Avoid years and dates.');
  }
  if (length < 8) suggestions.add('Use at least 8 characters (12+ is better).');
  if (!RegExp(r'[A-Z]').hasMatch(password)) suggestions.add('Add uppercase letters.');
  if (!RegExp(r'[0-9]').hasMatch(password)) suggestions.add('Add digits.');
  if (!RegExp(r'[^A-Za-z0-9]').hasMatch(password)) suggestions.add('Add a symbol such as !, #, or &.');
  if (entropy < 0) entropy = 0;
  final score = entropy < 28
      ? 0
      : entropy < 36
          ? 1
          : entropy < 60
              ? 2
              : entropy < 90
                  ? 3
                  : 4;
  const labels = ['Very weak', 'Weak', 'Fair', 'Strong', 'Excellent'];
  const guessesPerSecond = 1e10;
  final crackSeconds = entropy >= 127
      ? double.infinity
      : math.pow(2, entropy).toDouble() / guessesPerSecond / 2;
  String crackTime(double s) {
    if (!s.isFinite) return 'Essentially uncrackable';
    if (s < 1) return 'Instantly';
    if (s < 60) return '${s.toStringAsFixed(0)} seconds';
    if (s < 3600) return '${(s / 60).toStringAsFixed(1)} minutes';
    if (s < 86400) return '${(s / 3600).toStringAsFixed(1)} hours';
    if (s < 31557600) return '${(s / 86400).toStringAsFixed(1)} days';
    final years = s / 31557600;
    if (years < 1000) return '${years.toStringAsFixed(1)} years';
    if (years < 1e6) return '${(years / 1000).toStringAsFixed(1)} thousand years';
    return '${(years / 1e6).toStringAsExponential(1)} million years';
  }
  final bar = '█' * (score + 1) + '░' * (4 - score);
  final sb = StringBuffer();
  sb.writeln('PASSWORD STRENGTH — ${labels[score]} ($score/4)');
  sb.writeln('─' * 56);
  sb.writeln('Score:      $bar  ${labels[score]}');
  sb.writeln('Entropy:    ${entropy.toStringAsFixed(1)} bits (estimated)');
  sb.writeln('Length:     $length characters');
  sb.writeln('Character pool: $pool');
  sb.writeln('Est. crack time (offline, 10B guesses/s): ${crackTime(crackSeconds)}');
  if (suggestions.isNotEmpty) {
    sb.writeln('');
    sb.writeln('Suggestions:');
    for (final s in suggestions.toSet()) {
      sb.writeln('  • $s');
    }
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${labels[score]} password — ${entropy.toStringAsFixed(1)} bits of estimated entropy.',
    meta: {'score': score, 'entropy': entropy, 'crackSeconds': crackSeconds.isFinite ? crackSeconds : null},
  );
}

// ── HMAC ─────────────────────────────────────────────────────────────────

Uint8List _secHmacBytes(String algo, List<int> key, List<int> message) {
  pc.Digest Function() make;
  int blockSize;
  switch (algo) {
    case 'SHA1':
      make = () => pc.SHA1Digest();
      blockSize = 64;
      break;
    case 'SHA384':
      make = () => pc.SHA384Digest();
      blockSize = 128;
      break;
    case 'SHA512':
      make = () => pc.SHA512Digest();
      blockSize = 128;
      break;
    case 'SHA256':
    default:
      make = () => pc.SHA256Digest();
      blockSize = 64;
  }
  var k = key;
  if (k.length > blockSize) k = _tptPointyDigest(make(), k);
  final keyBlock = Uint8List(blockSize);
  keyBlock.setRange(0, k.length, k);
  final ipad = Uint8List.fromList([for (final b in keyBlock) b ^ 0x36]);
  final opad = Uint8List.fromList([for (final b in keyBlock) b ^ 0x5C]);
  final inner = _tptPointyDigest(make(), [...ipad, ...message]);
  return _tptPointyDigest(make(), [...opad, ...inner]);
}

TptResult _secHmac(Map<String, dynamic> v) {
  final text = _s(v, 'text');
  final secret = _s(v, 'secret', 'secret');
  final algo = _s(v, 'algo', 'SHA256');
  final encoding = _s(v, 'encoding', 'Hex');
  final mac = _secHmacBytes(algo, utf8.encode(secret), utf8.encode(text));
  final out = encoding == 'Base64'
      ? base64.encode(mac)
      : _bytesToHex(mac);
  return TptResult(
    output: out,
    detail: 'HMAC-$algo (${encoding == 'Base64' ? 'Base64' : 'hex'}) over ${utf8.encode(text).length} bytes.',
    meta: {'hmac': out, 'algo': algo},
  );
}

// ── RSA key generation ───────────────────────────────────────────────────

BigInt _secRandomBigInt(int bits) {
  final bytes = (bits + 7) ~/ 8;
  final buf = _randomBytes(bytes);
  var value = BigInt.zero;
  for (final b in buf) {
    value = (value << 8) | BigInt.from(b);
  }
  final excess = bytes * 8 - bits;
  if (excess > 0) value = value >> excess;
  // Force the top bit and oddness.
  value |= BigInt.one << (bits - 1);
  value |= BigInt.one;
  return value;
}

bool _secIsProbablePrime(BigInt n, int rounds) {
  if (n < BigInt.from(2)) return false;
  const smallPrimes = [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37];
  for (final p in smallPrimes) {
    final bp = BigInt.from(p);
    if (n == bp) return true;
    if (n % bp == BigInt.zero) return false;
  }
  var d = n - BigInt.one;
  var s = 0;
  while ((d & BigInt.one) == BigInt.zero) {
    d >>= 1;
    s++;
  }
  final nm1 = n - BigInt.one;
  for (var i = 0; i < rounds; i++) {
    final a = BigInt.from(2 + _secureRandom.nextInt(1000)) % (n - BigInt.from(3)) +
        BigInt.from(2);
    var x = a.modPow(d, n);
    if (x == BigInt.one || x == nm1) continue;
    var composite = true;
    for (var r = 0; r < s - 1; r++) {
      x = (x * x) % n;
      if (x == nm1) {
        composite = false;
        break;
      }
    }
    if (composite) return false;
  }
  return true;
}

BigInt _secRandomPrime(int bits) {
  while (true) {
    final candidate = _secRandomBigInt(bits);
    if (_secIsProbablePrime(candidate, 16)) return candidate;
  }
}

BigInt _secModInverse(BigInt a, BigInt m) {
  var oldR = a % m;
  var r = m;
  var oldS = BigInt.one;
  var s = BigInt.zero;
  while (!r.toString().startsWith('-') && r != BigInt.zero) {
    final q = oldR ~/ r;
    final tmpR = oldR - q * r;
    oldR = r;
    r = tmpR;
    final tmpS = oldS - q * s;
    oldS = s;
    s = tmpS;
  }
  var result = oldS % m;
  if (result < BigInt.zero) result += m;
  return result;
}

BigInt _secGcdBig(BigInt a, BigInt b) {
  var x = a.abs();
  var y = b.abs();
  while (y != BigInt.zero) {
    final t = x % y;
    x = y;
    y = t;
  }
  return x;
}

List<int> _secDerLength(int len) {
  if (len < 128) return [len];
  final bytes = <int>[];
  var v = len;
  while (v > 0) {
    bytes.insert(0, v & 0xFF);
    v >>= 8;
  }
  return [0x80 | bytes.length, ...bytes];
}

List<int> _secDerInt(BigInt value) {
  var bytes = <int>[];
  var v = value;
  if (v == BigInt.zero) bytes = [0];
  while (v > BigInt.zero) {
    bytes.insert(0, (v & BigInt.from(0xFF)).toInt());
    v >>= 8;
  }
  if (bytes.isEmpty) bytes = [0];
  if ((bytes.first & 0x80) != 0) bytes.insert(0, 0);
  return [0x02, ..._secDerLength(bytes.length), ...bytes];
}

List<int> _secDerSeq(List<int> content) =>
    [0x30, ..._secDerLength(content.length), ...content];

List<int> _secDerBitString(List<int> content) =>
    [0x03, ..._secDerLength(content.length + 1), 0, ...content];

String _secPem(String label, List<int> der) {
  final b64 = base64.encode(der);
  final lines = <String>[];
  for (var i = 0; i < b64.length; i += 64) {
    lines.add(b64.substring(i, math.min(i + 64, b64.length)));
  }
  return '-----BEGIN $label-----\n${lines.join('\n')}\n-----END $label-----';
}

TptResult _secRsa(Map<String, dynamic> v) {
  var bits = _i(v, 'bits', 1024);
  if (bits < 512 || bits > 4096) {
    throw ArgumentError('Key size must be between 512 and 4096 bits (got $bits).');
  }
  if (bits.isOdd) bits += 1;
  final e = BigInt.from(65537);
  BigInt p;
  BigInt q;
  BigInt n;
  BigInt d;
  while (true) {
    p = _secRandomPrime(bits ~/ 2);
    q = _secRandomPrime(bits - bits ~/ 2);
    if (p == q) continue;
    n = p * q;
    if (n.bitLength != bits) continue;
    final phi = (p - BigInt.one) * (q - BigInt.one);
    if (_secGcdBig(e, phi) != BigInt.one) continue;
    d = _secModInverse(e, phi);
    break;
  }
  final dP = d % (p - BigInt.one);
  final dQ = d % (q - BigInt.one);
  final qInv = _secModInverse(q, p);
  final privateDer = _secDerSeq([
    ..._secDerInt(BigInt.zero),
    ..._secDerInt(n),
    ..._secDerInt(e),
    ..._secDerInt(d),
    ..._secDerInt(p),
    ..._secDerInt(q),
    ..._secDerInt(dP),
    ..._secDerInt(dQ),
    ..._secDerInt(qInv),
  ]);
  // SPKI: SEQ { SEQ { OID rsaEncryption, NULL }, BITSTRING RSAPublicKey }
  const rsaOid = [0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x01, 0x01];
  const derNull = [0x05, 0x00];
  final publicKeySeq = _secDerSeq([..._secDerInt(n), ..._secDerInt(e)]);
  final spki = _secDerSeq([
    ..._secDerSeq([...rsaOid, ...derNull]),
    ..._secDerBitString(publicKeySeq),
  ]);
  final privatePem = _secPem('RSA PRIVATE KEY', privateDer);
  final publicPem = _secPem('PUBLIC KEY', spki);
  final sb = StringBuffer();
  sb.writeln('RSA KEY PAIR ($bits bits, e = 65537)');
  sb.writeln('─' * 56);
  sb.writeln(privatePem);
  sb.writeln('');
  sb.writeln(publicPem);
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'Generated a $bits-bit RSA key pair.',
    meta: {'bits': bits, 'modulus': n.toString(), 'exponent': '65537'},
  );
}

// ── Token / ULID / BIP39 / OTP / Basic auth ──────────────────────────────

TptResult _secToken(Map<String, dynamic> v) {
  final length = _i(v, 'length', 64).clamp(1, 4096);
  final upper = _b(v, 'upper', true);
  final lower = _b(v, 'lower', true);
  final digits = _b(v, 'digits', true);
  final symbols = _b(v, 'symbols');
  final custom = _s(v, 'custom').trim();
  final sets = <String>[
    if (upper) 'ABCDEFGHIJKLMNOPQRSTUVWXYZ',
    if (lower) 'abcdefghijklmnopqrstuvwxyz',
    if (digits) '0123456789',
    if (symbols) '!@#\$%^&*()-_=+[]{};:,.<>?',
  ];
  var alphabet = custom.isNotEmpty ? custom : sets.join();
  if (alphabet.isEmpty) {
    throw ArgumentError('Select at least one character class or provide custom characters.');
  }
  // Deduplicate the alphabet.
  alphabet = alphabet.split('').toSet().join();
  final sb = StringBuffer();
  // Guarantee one character from each selected class when possible.
  final guaranteed = <String>[
    for (final set in (custom.isNotEmpty ? <String>[] : sets))
      set[_secureRandom.nextInt(set.length)],
  ];
  for (final ch in guaranteed) {
    if (sb.length < length) sb.write(ch);
  }
  while (sb.length < length) {
    sb.write(alphabet[_secureRandom.nextInt(alphabet.length)]);
  }
  var token = sb.toString().split('').toList()..shuffle(_secureRandom);
  token = token.take(length).toList();
  // (Shuffle above preserves guaranteed characters.)
  final out = token.join();
  return TptResult(
    output: out,
    detail: 'Generated a $length-character token.',
    meta: {'length': out.length},
  );
}

const String _secCrockford = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

String _secEncodeCrockford(BigInt value, int len) {
  final chars = List.filled(len, '0');
  var v = value;
  final base = BigInt.from(32);
  for (var i = len - 1; i >= 0; i--) {
    chars[i] = _secCrockford[(v % base).toInt()];
    v ~/= base;
  }
  return chars.join();
}

TptResult _secUlid(Map<String, dynamic> v) {
  final count = _i(v, 'count', 3).clamp(1, 100);
  final format = _s(v, 'format', 'raw');
  final nowMs = DateTime.now().millisecondsSinceEpoch;
  final ulids = <String>[];
  for (var i = 0; i < count; i++) {
    final timePart = _secEncodeCrockford(BigInt.from(nowMs), 10);
    var rand = BigInt.zero;
    for (final b in _randomBytes(10)) {
      rand = (rand << 8) | BigInt.from(b);
    }
    final randPart = _secEncodeCrockford(rand, 16);
    ulids.add('$timePart$randPart');
  }
  String out;
  if (format == 'json') {
    out = const JsonEncoder.withIndent('  ').convert(ulids);
  } else {
    out = ulids.join('\n');
  }
  return TptResult(
    output: out,
    detail: 'Generated $count ULID${count == 1 ? '' : 's'}.',
    meta: {'ulids': ulids, 'count': count},
  );
}

TptResult _secBip39(Map<String, dynamic> v, TptRuntimeData data) {
  final language = _s(v, 'language', 'English');
  final words = data.wordlists[language];
  if (words == null || words.isEmpty) {
    throw ArgumentError('Wordlist for "$language" is not available.');
  }
  if (words.length != 2048) {
    throw ArgumentError('Wordlist "$language" must contain 2048 words.');
  }
  final separator = language == 'Japanese' ? '\u3000' : ' ';
  final mnemonicInput = _s(v, 'mnemonic').trim();
  final entropyInput = _s(v, 'entropy').trim();

  String mnemonicFromEntropy(List<int> entropy) {
    final hash = crypto.sha256.convert(entropy).bytes;
    final checksumBits = entropy.length * 8 ~/ 32;
    final totalBits = entropy.length * 8 + checksumBits;
    var value = BigInt.zero;
    for (final b in entropy) {
      value = (value << 8) | BigInt.from(b);
    }
    // Append checksum bits.
    var checksum = 0;
    for (var i = 0; i < checksumBits; i++) {
      final byte = hash[i >> 3];
      final bit = (byte >> (7 - (i % 8))) & 1;
      checksum = (checksum << 1) | bit;
    }
    value = (value << checksumBits) | BigInt.from(checksum);
    final wordCount = totalBits ~/ 11;
    final out = <String>[];
    var remaining = value;
    final indices = List.filled(wordCount, 0);
    for (var i = wordCount - 1; i >= 0; i--) {
      indices[i] = (remaining & BigInt.from(0x7FF)).toInt();
      remaining >>= 11;
    }
    for (final idx in indices) {
      out.add(words[idx]);
    }
    return out.join(separator);
  }

  if (mnemonicInput.isNotEmpty) {
    final parts = mnemonicInput
        .split(RegExp(r'[\s\u3000]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (!{12, 15, 18, 21, 24}.contains(parts.length)) {
      throw ArgumentError('Mnemonic must have 12, 15, 18, 21 or 24 words (got ${parts.length}).');
    }
    final wordToIndex = <String, int>{
      for (var i = 0; i < words.length; i++) words[i]: i,
    };
    var value = BigInt.zero;
    for (final w in parts) {
      final idx = wordToIndex[w];
      if (idx == null) {
        throw ArgumentError('Word "$w" is not in the $language wordlist.');
      }
      value = (value << 11) | BigInt.from(idx);
    }
    final totalBits = parts.length * 11;
    final checksumBits = totalBits ~/ 33;
    final entropyBits = totalBits - checksumBits;
    final entropyValue = value >> checksumBits;
    final entropyBytes = List.filled(entropyBits ~/ 8, 0);
    var tmp = entropyValue;
    for (var i = entropyBytes.length - 1; i >= 0; i--) {
      entropyBytes[i] = (tmp & BigInt.from(0xFF)).toInt();
      tmp >>= 8;
    }
    final expected = mnemonicFromEntropy(entropyBytes);
    if (expected != parts.join(separator)) {
      throw ArgumentError('Mnemonic checksum mismatch — the phrase is invalid.');
    }
    final entropyHex = _bytesToHex(entropyBytes);
    return TptResult(
      output: 'Mnemonic: ${parts.join(separator)}\nEntropy (hex): $entropyHex',
      detail: 'Valid $language mnemonic — ${parts.length} words recovered.',
      meta: {'entropyHex': entropyHex, 'words': parts.length, 'language': language},
    );
  }

  List<int> entropy;
  if (entropyInput.isNotEmpty) {
    final cleaned = entropyInput.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '');
    if (cleaned.length.isOdd || cleaned.length < 32 || cleaned.length > 64) {
      throw ArgumentError('Entropy hex must be 16–32 bytes (32–64 hex characters).');
    }
    entropy = _hexToBytes(cleaned);
  } else {
    entropy = _randomBytes(16);
  }
  final mnemonic = mnemonicFromEntropy(entropy);
  return TptResult(
    output: mnemonic,
    detail: 'Generated a ${mnemonic.split(separator).length}-word $language mnemonic.',
    meta: {
      'mnemonic': mnemonic,
      'entropyHex': _bytesToHex(entropy),
      'language': language,
    },
  );
}

TptResult _secOtp(Map<String, dynamic> v) {
  final secretRaw = _s(v, 'secret', 'JBSWY3DPEHPK3PXP');
  final period = _i(v, 'period', 30).clamp(1, 3600);
  final digits = _i(v, 'digits', 6).clamp(6, 8);
  final algo = _s(v, 'algo', 'SHA1');
  final label = _s(v, 'label', 'CubicLM:user@example.com');
  final cleaned = secretRaw.replaceAll(RegExp(r'[\s\-]'), '').toUpperCase();
  final secretBytes = _base32Decode(cleaned);
  if (secretBytes.isEmpty) throw ArgumentError('Enter a valid Base32 secret.');
  final counter = (DateTime.now().millisecondsSinceEpoch ~/ 1000) ~/ period;
  final counterBytes = Uint8List(8);
  var tmp = counter;
  for (var i = 7; i >= 0; i--) {
    counterBytes[i] = tmp & 0xFF;
    tmp >>= 8;
  }
  final hmacAlgo = algo == 'SHA512'
      ? 'SHA512'
      : algo == 'SHA256'
          ? 'SHA256'
          : 'SHA1';
  final mac = _secHmacBytes(hmacAlgo, secretBytes, counterBytes);
  final offset = mac.last & 0x0F;
  final binary = ((mac[offset] & 0x7F) << 24) |
      ((mac[offset + 1] & 0xFF) << 16) |
      ((mac[offset + 2] & 0xFF) << 8) |
      (mac[offset + 3] & 0xFF);
  final mod = math.pow(10, digits).toInt();
  final code = (binary % mod).toString().padLeft(digits, '0');
  final secondsRemaining = period - (DateTime.now().millisecondsSinceEpoch ~/ 1000) % period;
  final otpAuth = 'otpauth://totp/${Uri.encodeComponent(label)}?secret=${Uri.encodeComponent(cleaned)}&digits=$digits&period=$period&algorithm=$algo';
  final sb = StringBuffer();
  sb.writeln('ONE-TIME CODE');
  sb.writeln('─' * 56);
  sb.writeln('Code:             $code');
  sb.writeln('Algorithm:        HMAC-$algo, $digits digits');
  sb.writeln('Counter:          $counter (period ${period}s)');
  sb.writeln('Valid for:        ~$secondsRemaining more seconds');
  sb.writeln('');
  sb.writeln('otpauth URL:');
  sb.writeln(otpAuth);
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'TOTP code $code (valid ~${secondsRemaining}s).',
    meta: {'code': code, 'counter': counter, 'secondsRemaining': secondsRemaining},
  );
}

TptResult _secBasicAuth(Map<String, dynamic> v) {
  final username = _s(v, 'username', 'admin');
  final password = _s(v, 'password', 'secret');
  final header = base64.encode(utf8.encode('$username:$password'));
  return TptResult(
    output: 'Authorization: Basic $header\n\ncurl example:\ncurl -u "$username:$password" -H "Authorization: Basic $header" https://example.com/',
    detail: 'Basic authentication header generated.',
    meta: {'header': header},
  );
}

// ── PDF signature checker ────────────────────────────────────────────────

TptResult _secPdfSignature(Map<String, dynamic> v) {
  final file = _requireFile(v, 'file', label: 'PDF file');
  final bytes = file.bytes;
  final text = latin1.decode(bytes);
  final issues = <String>[];
  final isPdf = bytes.length >= 5 && utf8.decode(bytes.sublist(0, 5), allowMalformed: true) == '%PDF-';
  if (!isPdf) issues.add('File does not start with a %PDF- header.');
  final hasByteRange = text.contains('/ByteRange');
  final hasContents = RegExp(r'/Contents\s*<' ).hasMatch(text) || text.contains('/Contents');
  final sigFilter = RegExp(r'/Filter\s*/(\w+)').allMatches(text).map((m) => m[0]!).toList();
  final subFilter = RegExp(r'/SubFilter\s*/(\w+)').allMatches(text).map((m) => m[0]!).toList();
  final hasPerms = text.contains('/Perms');
  final hasDSS = text.contains('/DSS') || text.contains('/VRI');
  final hasDocMDP = text.contains('/DocMDP');
  final hasUR3 = text.contains('/UR3') || text.contains('/UR');
  final signed = isPdf && hasByteRange && hasContents;
  var pages = -1;
  try {
    final doc = sf.PdfDocument(inputBytes: bytes);
    try {
      pages = doc.pages.count;
    } finally {
      doc.dispose();
    }
  } catch (_) {
    issues.add('Could not parse the PDF document structure (it may be encrypted or truncated).');
  }
  final sb = StringBuffer();
  sb.writeln('PDF SIGNATURE REPORT — ${file.name}');
  sb.writeln('─' * 56);
  sb.writeln('File size:        ${bytes.length} bytes');
  if (pages >= 0) sb.writeln('Pages:            $pages');
  sb.writeln('PDF header:       ${isPdf ? 'OK' : 'MISSING'}');
  sb.writeln('/ByteRange:       ${hasByteRange ? 'present' : 'absent'}');
  sb.writeln('/Contents (sig):  ${hasContents ? 'present' : 'absent'}');
  sb.writeln('Signature filter: ${sigFilter.isEmpty ? '—' : sigFilter.join(', ')}');
  sb.writeln('SubFilter:        ${subFilter.isEmpty ? '—' : subFilter.join(', ')}');
  sb.writeln('DocMDP (certify): ${hasDocMDP ? 'present' : 'absent'}');
  sb.writeln('Perms dictionary: ${hasPerms ? 'present' : 'absent'}');
  sb.writeln('DSS / VRI (LTV):  ${hasDSS ? 'present' : 'absent'}');
  sb.writeln('Usage rights:     ${hasUR3 ? 'present' : 'absent'}');
  sb.writeln('');
  sb.writeln('Verdict: ${signed ? 'DIGITALLY SIGNED (signature dictionary detected)' : 'NO VALID SIGNATURE DICTIONARY FOUND'}');
  if (issues.isNotEmpty) {
    sb.writeln('');
    sb.writeln('Notes:');
    for (final i in issues) {
      sb.writeln('  • $i');
    }
  }
  sb.writeln('');
  sb.writeln('Note: presence of a signature dictionary does not prove the signature is cryptographically valid or trusted — verify the certificate chain in a dedicated validator.');
  return TptResult(
    output: sb.toString().trimRight(),
    detail: signed
        ? 'PDF appears to carry a digital signature.'
        : 'No digital signature dictionary detected.',
    meta: {'signed': signed, 'byteRange': hasByteRange, 'pages': pages},
  );
}
