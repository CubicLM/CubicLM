part of '../../text_processing_toolkit_service.dart';

/// RSA Key Generator — tool implementation (rsa-generator).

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

/// Declarative fields for this tool.
List<TptField> _tptFieldsRsaGenerator() => [
        _num('bits', 'Key size (bits)', def: 1024, min: 256, max: 8192),
      ];
