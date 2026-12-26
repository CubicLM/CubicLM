part of '../../text_processing_toolkit_service.dart';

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
