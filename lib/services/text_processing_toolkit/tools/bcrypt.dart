part of '../../text_processing_toolkit_service.dart';

/// Bcrypt Hash — tool implementation (bcrypt).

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
    if (!RegExp(r'^\$2[aby]\$\d{2}\$[./A-Za-z0-9]{53}$').hasMatch(compareHash)) {
      throw ArgumentError(
          'That does not look like a bcrypt hash (expected \$2a\$\$..\$ followed by 53 characters).');
    }
    bool ok;
    try {
      ok = BCrypt.checkpw(compareText, compareHash);
    } catch (e) {
      throw ArgumentError('Could not verify against the supplied hash.');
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

/// Declarative fields for this tool.
List<TptField> _tptFieldsBcrypt() => [
        _txt('text', 'Text to hash', def: 'correct horse battery staple'),
        _num('saltRounds', 'Salt rounds', def: 10, min: 4, max: 14),
        _txt('compareString', 'Verify: plain text'),
        _txt('compareHash', 'Verify: bcrypt hash'),
      ];
