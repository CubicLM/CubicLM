part of '../../text_processing_toolkit_service.dart';

/// BIP39 Passphrase — tool implementation (bip39-generator).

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

/// Declarative fields for this tool.
List<TptField> _tptFieldsBip39Generator() => [
        _choice('language', 'Language',
            'English|Chinese simplified|Chinese traditional|Czech|French|Italian|Japanese|Korean|Portuguese|Spanish',
            def: 'English'),
        _txt('entropy', 'Entropy hex (optional, 16-32 bytes)',
            hint: 'Leave empty to generate a fresh 12-word mnemonic'),
        _mult('mnemonic', 'Mnemonic (optional)',
            hint: 'Paste a mnemonic to recover its entropy', rows: 3),
      ];
