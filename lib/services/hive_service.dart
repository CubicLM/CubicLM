import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../core/constants.dart';
import '../utils/memory_extract.dart';
import '../utils/semantic_vectors.dart';
import 'app_log_service.dart';
import 'secure_key_store.dart';

part 'hive/hive_backup.dart';
part 'hive/hive_images.dart';
part 'hive/hive_messages.dart';
part 'hive/hive_notifications.dart';
part 'hive/hive_offline.dart';
part 'hive/hive_records.dart';
part 'hive/hive_search.dart';
part 'hive/hive_sessions.dart';
part 'hive/hive_settings.dart';

/// Timestamp-tagged message row for paged chat queries.
class _TsRow {
  final int ms;
  final Map<dynamic, dynamic> map;
  _TsRow(this.ms, this.map);
}

/// In-memory fallback that implements Hive [Box] without disk I/O.
/// Used when Hive is corrupted / storage slow — app stays usable with
/// defaults, data just won't persist until next clean launch.
class _MemoryBox implements Box<dynamic> {
  final Map<dynamic, dynamic> _map = {};
  @override
  String get name => '_memory';
  @override
  bool get isOpen => true;
  @override
  String? get path => null;
  @override
  bool get lazy => false;
  @override
  Iterable<dynamic> get keys => _map.keys;
  @override
  int get length => _map.length;
  @override
  bool get isEmpty => _map.isEmpty;
  @override
  bool get isNotEmpty => _map.isNotEmpty;
  @override
  Iterable<dynamic> get values => _map.values;
  @override
  dynamic keyAt(int index) => _map.keys.elementAt(index);
  @override
  Stream<BoxEvent> watch({dynamic key}) => const Stream.empty();
  @override
  bool containsKey(dynamic key) => _map.containsKey(key);
  @override
  dynamic get(dynamic key, {dynamic defaultValue}) =>
      _map.containsKey(key) ? _map[key] : defaultValue;
  @override
  dynamic getAt(int index) => _map.values.elementAt(index);
  @override
  Map<dynamic, dynamic> toMap() => Map<dynamic, dynamic>.from(_map);
  @override
  Iterable<dynamic> valuesBetween({dynamic startKey, dynamic endKey}) =>
      _map.entries
          .where((e) {
            if (startKey != null &&
                e.key.toString().compareTo(startKey.toString()) < 0) {
              return false;
            }
            if (endKey != null &&
                e.key.toString().compareTo(endKey.toString()) > 0) {
              return false;
            }
            return true;
          })
          .map((e) => e.value);
  @override
  Future<void> put(dynamic key, dynamic value) async {
    _map[key] = value;
  }

  @override
  Future<void> putAt(int index, dynamic value) async {
    final key = _map.keys.elementAt(index);
    _map[key] = value;
  }

  @override
  Future<void> putAll(Map<dynamic, dynamic> entries) async {
    _map.addAll(entries);
  }

  @override
  Future<int> add(dynamic value) async {
    final key = _map.length;
    _map[key] = value;
    return key;
  }

  @override
  Future<Iterable<int>> addAll(Iterable<dynamic> values) async {
    final keys = <int>[];
    for (final v in values) {
      keys.add(await add(v));
    }
    return keys;
  }

  @override
  Future<void> delete(dynamic key) async {
    _map.remove(key);
  }

  @override
  Future<void> deleteAt(int index) async {
    final key = _map.keys.elementAt(index);
    _map.remove(key);
  }

  @override
  Future<void> deleteAll(Iterable<dynamic> keys) async {
    for (final k in keys) {
      _map.remove(k);
    }
  }

  @override
  Future<void> compact() async {}

  @override
  Future<int> clear() async {
    final count = _map.length;
    _map.clear();
    return count;
  }

  @override
  Future<void> close() async {}

  @override
  Future<void> deleteFromDisk() async {
    _map.clear();
  }

  @override
  Future<void> flush() async {}
}

class HiveService extends GetxService {
  /// Gallery keeps at most this many generations — older rows (and their
  /// PNG files) are evicted on save. Prevents unbounded Hive + disk growth.
  static const int maxImageHistory = 200;

  /// Magic prefix to distinguish wrong-passphrase garbage from valid JSON.
  static const String backupMagic = 'CLM1:';

  /// Max chat sessions kept. Oldest unpinned sessions are evicted with
  /// their messages on save (pinned + recent survive).
  static const int maxSessions = 500;

  late Box _sessionsBox;
  late Box _messagesBox;
  late Box _tasksBox;
  late Box _settingsBox;
  late Box _notificationsBox;
  late Box _skillsBox;
  late Box _mcpBox;
  late Box _projectsBox;
  late Box _foldersBox;
  late Box _imageHistoryBox;
  late Box _offlinePagesBox;

  bool _isFallback = false;
  bool get isFallback => _isFallback;

  HiveAesCipher? _encryptionCipher;

  /// True when AES cipher is active for on-disk boxes.
  bool get isEncrypted => _encryptionCipher != null;

  /// Human-readable storage mode for Settings/diagnostics.
  String get storageStatus {
    if (_isFallback) return 'Memory only (disk unavailable)';
    if (_encryptionCipher != null) return 'Encrypted on disk (AES)';
    return 'On disk (not encrypted)';
  }

  Box get sessionsBox => _sessionsBox;
  Box get messagesBox => _messagesBox;
  Box get tasksBox => _tasksBox;
  Box get settingsBox => _settingsBox;
  Box get notificationsBox => _notificationsBox;
  Box get skillsBox => _skillsBox;
  Box get mcpBox => _mcpBox;
  Box get projectsBox => _projectsBox;
  Box get foldersBox => _foldersBox;
  Box get imageHistoryBox => _imageHistoryBox;
  Box get offlinePagesBox => _offlinePagesBox;

  /// Pure memory fallback — no Hive disk access.
  HiveService.fallback() {
    _isFallback = true;
    _sessionsBox = _MemoryBox();
    _messagesBox = _MemoryBox();
    _tasksBox = _MemoryBox();
    _settingsBox = _MemoryBox();
    _notificationsBox = _MemoryBox();
    _skillsBox = _MemoryBox();
    _mcpBox = _MemoryBox();
    _projectsBox = _MemoryBox();
    _foldersBox = _MemoryBox();
    _imageHistoryBox = _MemoryBox();
    _offlinePagesBox = _MemoryBox();
  }

  HiveService();

  bool _isBoxUsable(Box? b) {
    try {
      return b != null && b.isOpen;
    } catch (_) {
      return false;
    }
  }

  Future<Box> _openBoxWithFallback(String name) async {
    // Try normal open with short timeout, using encryption if available.
    try {
      return await Hive.openBox(name,
              encryptionCipher: _encryptionCipher)
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      // Encrypted open failed — might be migrating from plain-text.
      // Try to read data with no cipher, then re-encrypt.
      if (_encryptionCipher != null) {
        try {
          final plainBox =
              await Hive.openBox(name).timeout(const Duration(seconds: 3));
          if (plainBox.isNotEmpty) {
            final data = <dynamic, dynamic>{};
            for (final key in plainBox.keys) {
              data[key] = plainBox.get(key);
            }
            await plainBox.close();
            await Hive.deleteBoxFromDisk(name);
            final encryptedBox = await Hive.openBox(name,
                    encryptionCipher: _encryptionCipher)
                .timeout(const Duration(seconds: 3));
            await encryptedBox.putAll(data);
            return encryptedBox;
          }
          // Empty plain box — just close and reopen encrypted.
          await plainBox.close();
          await Hive.deleteBoxFromDisk(name);
          return await Hive.openBox(name,
                  encryptionCipher: _encryptionCipher)
              .timeout(const Duration(seconds: 3));
        } catch (_) {}
      }

      // Try delete + retry once (no encryption, fallback path).
      try {
        await Hive.deleteBoxFromDisk(name);
      } catch (_) {}
      try {
        return await Hive.openBox(name)
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        // Disk still failing — use memory.
        _isFallback = true;
        return _MemoryBox();
      }
    }
  }

  Future<HiveService> init({SecureKeyStore? secureKeyStore}) async {
    // Set up AES encryption cipher if SecureKeyStore is available.
    if (secureKeyStore != null) {
      try {
        final key = await secureKeyStore.hiveEncryptionKey();
        _encryptionCipher = HiveAesCipher(key);
      } catch (e) {
        // Encryption setup failed — proceed without encryption, but surface
        // the reason so Settings can show "not encrypted" honestly.
        _encryptionCipher = null;
        if (Get.isRegistered<AppLogService>()) {
          Get.find<AppLogService>().error(
            'Hive encryption unavailable — storage will be plaintext on disk',
            details: e,
            category: LogCategory.system,
          );
        }
      }
    }

    // Open each box individually so one corrupted box doesn't kill all 7.
    final results = await Future.wait<Box>([
      _openBoxWithFallback(AppConstants.chatSessionsBox),
      _openBoxWithFallback(AppConstants.chatMessagesBox),
      _openBoxWithFallback(AppConstants.tasksBox),
      _openBoxWithFallback(AppConstants.settingsBox),
      _openBoxWithFallback(AppConstants.notificationsBox),
      _openBoxWithFallback(AppConstants.skillsBox),
      _openBoxWithFallback(AppConstants.mcpBox),
      _openBoxWithFallback(AppConstants.projectsBox),
      _openBoxWithFallback(AppConstants.foldersBox),
      _openBoxWithFallback(AppConstants.imageHistoryBox),
      _openBoxWithFallback(AppConstants.offlinePagesBox),
    ]);
    _sessionsBox = results[0];
    _messagesBox = results[1];
    _tasksBox = results[2];
    _settingsBox = results[3];
    _notificationsBox = results[4];
    _skillsBox = results[5];
    _mcpBox = results[6];
    _projectsBox = results[7];
    _foldersBox = results[8];
    _imageHistoryBox = results[9];
    _offlinePagesBox = results[10];

    // One-time migration: prefix message keys with chatId for O(1) lookup.
    try {
      if (_isBoxUsable(_messagesBox) && _isBoxUsable(_settingsBox)) {
        final migrated = _settingsBox.get('messages_migrated_to_prefix',
                defaultValue: false) as bool? ??
            false;
        if (!migrated) {
          final keys = _messagesBox.keys.toList();
          for (final k in keys) {
            final ks = k.toString();
            if (ks.contains('/')) continue;
            final v = _messagesBox.get(k);
            if (v is Map &&
                v['chatId'] is String &&
                (v['chatId'] as String).isNotEmpty) {
              final chatId = v['chatId'] as String;
              final newKey = '$chatId/$ks';
              if (!_messagesBox.containsKey(newKey)) {
                await _messagesBox.put(newKey, v);
              }
              await _messagesBox.delete(k);
            }
          }
          await _settingsBox.put('messages_migrated_to_prefix', true);
        }
      }
    } catch (_) {}

    // Purge obsolete keys only if settings box is real Hive (memory is empty anyway).
    try {
      if (_isBoxUsable(_settingsBox)) {
        final obsoleteServerKeys = _settingsBox.keys.where((key) =>
            key is String &&
            key.startsWith('server_') &&
            key != AppConstants.keyServerApiKey &&
            key != AppConstants.keyServerUseApiKey);
        if (obsoleteServerKeys.isNotEmpty) {
          await _settingsBox.deleteAll(obsoleteServerKeys);
        }
      }
    } catch (_) {
      // Ignore — not critical.
    }
    return this;
  }
}
