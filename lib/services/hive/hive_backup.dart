part of '../hive_service.dart';

/// Worker for [HiveService.encryptBackupBytes] — AES over megabytes must
/// not run on the UI thread (export would look hung).
Uint8List _encryptBackupWorker(Map<String, dynamic> args) {
  final plain = args['plain'] as Uint8List;
  final key = args['key'] as Uint8List;
  final cipher = HiveAesCipher(key);
  final out = Uint8List(cipher.maxEncryptedSize(plain));
  final n = cipher.encrypt(plain, 0, plain.length, out, 0);
  return Uint8List.sublistView(out, 0, n);
}

/// Worker for [HiveService.decryptBackupBytes].
Uint8List _decryptBackupWorker(Map<String, dynamic> args) {
  final packed = args['packed'] as Uint8List;
  final key = args['key'] as Uint8List;
  final cipher = HiveAesCipher(key);
  final out = Uint8List(packed.length);
  final n = cipher.decrypt(packed, 0, packed.length, out, 0);
  return Uint8List.sublistView(out, 0, n);
}

extension HiveServiceBackup on HiveService {
  // ─── Backup crypto (AES-256-CBC, same primitive as boxes) ───

  /// Encrypts [plain] with `SHA-256(passphrase)` key. Returns
  /// `IV[16] + ciphertext` bytes (IV is prepended by HiveAesCipher).
  /// Runs on a worker isolate (may be megabytes with images included).
  Future<Uint8List> encryptBackupBytes(
      Uint8List plain, String passphrase) async {
    final key =
        Uint8List.fromList(sha256.convert(utf8.encode(passphrase)).bytes);
    return compute(_encryptBackupWorker, {'plain': plain, 'key': key});
  }

  /// Decrypts bytes from [encryptBackupBytes]. Throws on wrong passphrase
  /// (bad padding) or corrupt data — callers map to 'invalid'.
  Future<Uint8List> decryptBackupBytes(
      Uint8List packed, String passphrase) async {
    final key =
        Uint8List.fromList(sha256.convert(utf8.encode(passphrase)).bytes);
    return compute(_decryptBackupWorker, {'packed': packed, 'key': key});
  }
}
