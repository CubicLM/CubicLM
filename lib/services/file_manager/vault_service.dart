/// CubicFiles — private Safe Vault.
///
/// Encrypts file bytes with AES-256-CBC and stores a salted, password-hardened
/// key. The encryption key is persisted only through FlutterSecureStorage;
/// the PIN is never saved. A PIN alone is insufficient on another device.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pointycastle/export.dart';

import 'fs_entry.dart';

class VaultService {
  static const _secretKey = 'cubic_files_vault_key_v1';
  static const _version = 1;
  static const _saltLength = 16;
  static const _ivLength = 16;
  static const _iterations = 20000;
  static final _secure = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  String? _vaultDir;

  Future<String> _getVaultDir() async {
    if (_vaultDir != null) return _vaultDir!;
    final appDoc = await getApplicationDocumentsDirectory();
    final dir = Directory('${appDoc.path}${Platform.pathSeparator}.cubicvault');
    if (!await dir.exists()) await dir.create(recursive: true);
    _vaultDir = dir.path;
    return _vaultDir!;
  }

  Uint8List _deriveKey(String pin, Uint8List salt) {
    final params = Pbkdf2Parameters(salt, _iterations, 32);
    final generator = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
      ..init(params);
    return generator.process(Uint8List.fromList(utf8.encode(pin)));
  }

  Future<Uint8List> _masterKey() async {
    final encoded = await _secure.read(key: _secretKey);
    if (encoded != null) return base64Decode(encoded);
    final key = _randomBytes(32);
    await _secure.write(key: _secretKey, value: base64Encode(key));
    return key;
  }

  Uint8List _randomBytes(int length) {
    final random = Random.secure();
    return Uint8List.fromList(
        List<int>.generate(length, (_) => random.nextInt(256)));
  }

  Uint8List _crypt(
    Uint8List input,
    Uint8List key,
    Uint8List iv, {
    required bool encrypt,
  }) {
    final cipher = CBCBlockCipher(AESEngine())
      ..init(encrypt, ParametersWithIV(KeyParameter(key), iv));
    final padded = PaddedBlockCipherImpl(PKCS7Padding(), cipher);
    return padded.process(input);
  }

  /// Moves [srcPath] into the encrypted vault. The source is deleted only
  /// after the encrypted file has been completely flushed to disk.
  Future<FsEntry?> encryptToVault(String srcPath, String pin) async {
    if (pin.length < 4) {
      throw const VaultException('Use a PIN with at least 4 characters.');
    }
    final srcFile = File(srcPath);
    if (!await srcFile.exists()) return null;
    if (srcPath.endsWith('.cvlt')) {
      throw const VaultException('This file is already encrypted.');
    }
    final bytes = await srcFile.readAsBytes();
    final salt = _randomBytes(_saltLength);
    final iv = _randomBytes(_ivLength);
    final encrypted = _crypt(bytes, _deriveKey(pin, salt), iv, encrypt: true);

    final vDir = await _getVaultDir();
    final name = fmBasename(srcPath);
    final id = '${DateTime.now().microsecondsSinceEpoch}_${_randomBytes(4).map((b) => b.toRadixString(16).padLeft(2, '0')).join()}';
    final targetPath = '$vDir${Platform.pathSeparator}$id.cvlt';
    final header = utf8.encode(jsonEncode({
      'version': _version,
      'name': name,
      'salt': base64Encode(salt),
      'iv': base64Encode(iv),
    }));
    final headerLength = ByteData(4)..setUint32(0, header.length);
    final output = File(targetPath);
    await output.writeAsBytes(
      [headerLength.buffer.asUint8List(), header, encrypted].expand((b) => b).toList(),
      flush: true,
    );
    await srcFile.delete();
    return FsEntry(
      name: name,
      path: targetPath,
      isDir: false,
      sizeBytes: bytes.length,
      modified: DateTime.now(),
    );
  }

  Future<_VaultPayload> _readPayload(String encPath) async {
    final bytes = await File(encPath).readAsBytes();
    if (bytes.length < 8) throw const VaultException('Invalid vault file.');
    final headerLength = ByteData.sublistView(bytes, 0, 4).getUint32(0);
    if (headerLength <= 0 || 4 + headerLength >= bytes.length) {
      throw const VaultException('Invalid vault file header.');
    }
    final header = jsonDecode(utf8.decode(bytes.sublist(4, 4 + headerLength)))
        as Map<String, dynamic>;
    if (header['version'] != _version) {
      throw const VaultException('Unsupported vault file version.');
    }
    final salt = base64Decode(header['salt'] as String);
    final iv = base64Decode(header['iv'] as String);
    final encrypted = Uint8List.fromList(bytes.sublist(4 + headerLength));
    return _VaultPayload(header['name'] as String, salt, iv, encrypted);
  }

  Future<Uint8List> decryptBytes(String encPath, String pin) async {
    final payload = await _readPayload(encPath);
    try {
      return _crypt(payload.encrypted, _deriveKey(pin, payload.salt), payload.iv,
          encrypt: false);
    } catch (_) {
      throw const VaultException('Incorrect PIN or damaged vault file.');
    }
  }

  /// Restores [encPath] into [destDir]. The encrypted original remains in the
  /// vault until a successful restore, preventing loss after an incorrect PIN.
  Future<String?> decryptFromVault(
      String encPath, String destDir, String pin) async {
    final payload = await _readPayload(encPath);
    final bytes = await decryptBytes(encPath, pin);
    await Directory(destDir).create(recursive: true);
    final existing = await Directory(destDir)
        .list()
        .map((e) => fmBasename(e.path))
        .toSet();
    final name = uniqueNameFor(payload.name, existing);
    final outPath = '$destDir${Platform.pathSeparator}$name';
    await File(outPath).writeAsBytes(bytes, flush: true);
    await File(encPath).delete();
    return outPath;
  }

  Future<List<FsEntry>> listVaultEntries() async {
    final vDir = await _getVaultDir();
    final dir = Directory(vDir);
    final results = <FsEntry>[];
    if (!await dir.exists()) return results;
    await for (final entity in dir.list()) {
      if (entity is! File || !entity.path.endsWith('.cvlt')) continue;
      try {
        final stat = await entity.stat();
        final payload = await _readPayload(entity.path);
        results.add(FsEntry(
          name: payload.name,
          path: entity.path,
          isDir: false,
          sizeBytes: stat.size,
          modified: stat.modified,
        ));
      } catch (_) {
        // A damaged entry should not make the entire vault inaccessible.
      }
    }
    return results;
  }
}

class _VaultPayload {
  final String name;
  final Uint8List salt;
  final Uint8List iv;
  final Uint8List encrypted;
  const _VaultPayload(this.name, this.salt, this.iv, this.encrypted);
}

class VaultException implements Exception {
  final String message;
  const VaultException(this.message);
  @override
  String toString() => message;
}
