/// Translator history / favorites / persistence (Hive).
///
/// Split from `translator_controller.dart`.
/// Contains: TranslatorHistoryItem, TranslatorControllerHistory extension
///   (load/save pair, tone, auto-translate, recent languages, history
///   and favorites CRUD).
part of '../translator_controller.dart';

/// One translation pair kept for history / favorites.
class TranslatorHistoryItem {
  final String sourceId;
  final String targetId;
  final String sourceText;
  final String translation;
  final String tone;
  final int createdAtMs;

  const TranslatorHistoryItem({
    required this.sourceId,
    required this.targetId,
    required this.sourceText,
    required this.translation,
    this.tone = 'natural',
    this.createdAtMs = 0,
  });

  /// Identity for dedup/favorite matching (same pair + texts).
  String get key => '$sourceId|$targetId|$sourceText|$translation';

  Map<String, dynamic> toMap() => {
        's': sourceId,
        't': targetId,
        'src': sourceText,
        'out': translation,
        'tone': tone,
        'ts': createdAtMs,
      };

  factory TranslatorHistoryItem.fromMap(Map<dynamic, dynamic> map) {
    String s(Object? v) => v?.toString() ?? '';
    return TranslatorHistoryItem(
      sourceId: s(map['s']),
      targetId: s(map['t']),
      sourceText: s(map['src']),
      translation: s(map['out']),
      tone: s(map['tone']).isEmpty ? 'natural' : s(map['tone']),
      createdAtMs: (map['ts'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Hive keys for translator persistence (kept local to this feature).
const _kTrSource = 'translator_source_id';
const _kTrTarget = 'translator_target_id';
const _kTrTone = 'translator_tone';
const _kTrAuto = 'translator_auto_translate';
const _kTrHistory = 'translator_history_v2';
const _kTrFavorites = 'translator_favorites_v2';
const _kTrRecentLangs = 'translator_recent_langs';

extension TranslatorControllerHistory on TranslatorController {
  // ── Loading persisted state ────────────────────────────────────────

  void loadPersistedState() {
    final hive = hiveSafe;
    if (hive == null) return;
    final src = hive.getSetting<String>(_kTrSource);
    if (src != null &&
        (src == 'auto' ||
            TranslatorController.languages.any((l) => l.id == src))) {
      sourceId.value = src;
    }
    final tgt = hive.getSetting<String>(_kTrTarget);
    if (tgt != null &&
        TranslatorController.languages.any((l) => l.id == tgt)) {
      targetId.value = tgt;
    }
    final tone = hive.getSetting<String>(_kTrTone);
    if (tone != null && translatorTones.contains(tone)) {
      toneId.value = tone;
    }
    autoTranslate.value = hive.getSetting<bool>(_kTrAuto) ?? true;
    final recent = hive.getSetting<List>(_kTrRecentLangs);
    if (recent != null) {
      recentLangIds.assignAll(
          recent.map((e) => e.toString()).where((id) => id.isNotEmpty));
    }
    history.assignAll(_readItems(_kTrHistory));
    favorites.assignAll(_readItems(_kTrFavorites));
    // Defensive: never restore a same-language pair (possible only from
    // a hand-edited/corrupt store — setters prevent it at runtime).
    if (sourceId.value != 'auto' && sourceId.value == targetId.value) {
      targetId.value = targetId.value == 'en' ? 'bn' : 'en';
    }
  }

  List<TranslatorHistoryItem> _readItems(String key) {
    final hive = hiveSafe;
    if (hive == null) return const [];
    final raw = hive.getSetting<List>(key);
    if (raw == null) return const [];
    return raw
        .whereType<Map>()
        .map(TranslatorHistoryItem.fromMap)
        .where((i) => i.sourceText.isNotEmpty && i.translation.isNotEmpty)
        .toList();
  }

  // ── Saving ─────────────────────────────────────────────────────────

  void _savePair() {
    unawaited(hiveSafe?.setSetting(_kTrSource, sourceId.value) ??
        Future.value());
    unawaited(hiveSafe?.setSetting(_kTrTarget, targetId.value) ??
        Future.value());
  }

  void _saveTone() {
    unawaited(
        hiveSafe?.setSetting(_kTrTone, toneId.value) ?? Future.value());
  }

  void _saveAuto() {
    unawaited(
        hiveSafe?.setSetting(_kTrAuto, autoTranslate.value) ?? Future.value());
  }

  void _saveHistory() {
    unawaited(hiveSafe?.setSetting(
            _kTrHistory, history.map((i) => i.toMap()).toList()) ??
        Future.value());
  }

  void _saveFavorites() {
    unawaited(hiveSafe?.setSetting(
            _kTrFavorites, favorites.map((i) => i.toMap()).toList()) ??
        Future.value());
  }

  /// Moves [id] to the front of the recent-languages list (max 5).
  void recordRecentLang(String id) {
    if (id.isEmpty || id == 'auto') return;
    recentLangIds.remove(id);
    recentLangIds.insert(0, id);
    while (recentLangIds.length > 5) {
      recentLangIds.removeLast();
    }
    unawaited(hiveSafe?.setSetting(_kTrRecentLangs, recentLangIds.toList()) ??
        Future.value());
  }

  // ── History / favorites CRUD ───────────────────────────────────────

  /// Records a completed translation (deduped, capped, newest first).
  void recordHistory(TranslatorHistoryItem item) {
    history.removeWhere((i) => i.key == item.key);
    history.insert(0, item);
    while (history.length > 50) {
      history.removeLast();
    }
    _saveHistory();
  }

  void deleteHistoryItem(TranslatorHistoryItem item) {
    history.removeWhere((i) => i.key == item.key);
    _saveHistory();
  }

  void clearHistory() {
    history.clear();
    _saveHistory();
  }

  bool isFavoriteKey(String key) => favorites.any((i) => i.key == key);

  /// Toggles [item] in favorites; returns the new favorite state.
  bool toggleFavorite(TranslatorHistoryItem item) {
    final existing = favorites.indexWhere((i) => i.key == item.key);
    if (existing >= 0) {
      favorites.removeAt(existing);
      _saveFavorites();
      return false;
    }
    favorites.insert(0, item);
    while (favorites.length > 50) {
      favorites.removeLast();
    }
    _saveFavorites();
    return true;
  }

  void deleteFavorite(TranslatorHistoryItem item) {
    favorites.removeWhere((i) => i.key == item.key);
    _saveFavorites();
  }

  /// The current input/output as a history item, or null when empty.
  TranslatorHistoryItem? currentItem() {
    final srcText = inputText.value.trim();
    final out = output.value.trim();
    if (srcText.isEmpty || out.isEmpty) return null;
    return TranslatorHistoryItem(
      sourceId: effectiveSourceId,
      targetId: targetId.value,
      sourceText: srcText,
      translation: out,
      tone: toneId.value,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
  }
}
