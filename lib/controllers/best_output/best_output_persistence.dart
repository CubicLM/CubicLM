part of '../best_output_controller.dart';

extension BestOutputPersistence on BestOutputController {
  void _restore() {
    try {
      final hive = Get.find<HiveService>();
      final rawPicks = hive.getSetting<String>(BestOutputController._picksKey) ?? '';
      if (rawPicks.trim().isNotEmpty) {
        final decoded = jsonDecode(rawPicks);
        if (decoded is List) {
          final loaded = <BestOutputPick>[];
          for (final item in decoded) {
            if (item is! Map) continue;
            final pick = BestOutputPick.fromMap(item);
            if (pick == null) continue;
            if (!_providerConfigured(pick.provider)) continue;
            if (loaded.any((p) => p.id == pick.id)) continue;
            loaded.add(pick);
            if (loaded.length >= BestOutputController.maxParticipants) break;
          }
          picks.assignAll(loaded);
        }
      }
      final rawHelper = hive.getSetting<String>(BestOutputController._helperKey) ?? '';
      if (rawHelper.trim().isNotEmpty) {
        final decoded = jsonDecode(rawHelper);
        if (decoded is Map) {
          final h = BestOutputPick.fromMap(decoded);
          if (h != null &&
              _providerConfigured(h.provider) &&
              !picks.any((p) => p.id == h.id)) {
            helperPick.value = h;
          }
        }
      }
      final savedDebate = hive.getSetting<bool>(BestOutputController._debateKey);
      if (savedDebate != null) useDiscussion.value = savedDebate;
    } catch (_) {}
  }

  Future<void> _saveState() async {
    try {
      final hive = Get.find<HiveService>();
      await hive.setSetting(
          BestOutputController._picksKey, jsonEncode([for (final p in picks) p.toMap()]));
      final h = helperPick.value;
      await hive.setSetting(
          BestOutputController._helperKey, h == null ? '' : jsonEncode(h.toMap()));
    } catch (_) {}
  }

  Future<void> _saveDebate() async {
    try {
      await Get.find<HiveService>()
          .setSetting(BestOutputController._debateKey, useDiscussion.value);
    } catch (_) {}
  }

  // ── Selection ──

  bool get canRun =>
      !running.value &&
      picks.length >= BestOutputController.minParticipants &&
      helperPick.value != null &&
      !picks.any((p) => p.id == helperPick.value!.id) &&
      prompt.value.trim().isNotEmpty;

  String? get runBlockReason {
    if (running.value) return null;
    if (picks.length < BestOutputController.minParticipants) {
      return 'Add at least $BestOutputController.minParticipants models to the council.';
    }
    if (helperPick.value == null) {
      return 'Choose a backup model (helper) for offline fallback.';
    }
    if (prompt.value.trim().isEmpty) return 'Write a prompt for the council.';
    return null;
  }

  /// Council display names for the current picks (order matches [picks]).
  Map<String, String> get pickNames {
    final bases =
        picks.map((p) => councilBaseName(p.provider, p.model)).toList();
    final names = uniqueCouncilNames(bases);
    return {
      for (var i = 0; i < picks.length; i++) picks[i].id: names[i],
    };
  }

  /// Friendly name for the selected backup model.
  String get helperDisplayName {
    final h = helperPick.value;
    if (h == null) return '';
    final base = councilBaseName(h.provider, h.model);
    final taken =
        pickNames.values.map((e) => e.toLowerCase()).toSet();
    return taken.contains(base.toLowerCase()) ? '$base Backup' : base;
  }

}
