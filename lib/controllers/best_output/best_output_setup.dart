part of '../best_output_controller.dart';

extension BestOutputSetup on BestOutputController {
  bool isPicked(String provider, String model) =>
      picks.any((p) => p.provider == provider && p.model == model);

  bool isHelper(String provider, String model) {
    final h = helperPick.value;
    return h != null && h.provider == provider && h.model == model;
  }

  void togglePick(String provider, String model) {
    if (running.value) return;
    final pick = BestOutputPick(provider: provider, model: model);
    final idx = picks.indexWhere((p) => p.id == pick.id);
    if (idx >= 0) {
      picks.removeAt(idx);
      unawaited(_saveState());
      return;
    }
    if (helperPick.value?.id == pick.id) {
      _snack('That model is the backup',
          'Remove it as backup first, or pick another helper.');
      return;
    }
    if (picks.length >= BestOutputController.maxParticipants) {
      _snack('Max $BestOutputController.maxParticipants models',
          'Remove one from the council before adding another.');
      return;
    }
    picks.add(pick);
    unawaited(_saveState());
  }

  void setHelper(BestOutputPick? pick) {
    if (running.value) return;
    if (pick != null && picks.any((p) => p.id == pick.id)) {
      _snack('Already in the council',
          'Pick a different model as the backup.');
      return;
    }
    helperPick.value = pick;
    unawaited(_saveState());
  }

  void setUseDiscussion(bool value) {
    if (running.value) return;
    useDiscussion.value = value;
    unawaited(_saveDebate());
  }

  /// Human-readable duration of the last run (empty before the first run).
  String get runDurationLabel {
    final start = startedAt.value;
    final finish = finishedAt.value;
    if (start == null || finish == null) return '';
    final diff = finish.difference(start);
    if (diff.isNegative) return '';
    if (diff.inSeconds < 60) {
      final seconds = diff.inMicroseconds / 1000000;
      return seconds < 10
          ? '${seconds.toStringAsFixed(1)}s'
          : '${seconds.toStringAsFixed(0)}s';
    }
    return '${diff.inMinutes}m ${diff.inSeconds % 60}s';
  }

  /// Clears every result of the last run (picks, helper, prompt and the
  /// debate toggle are kept).
  void clearResults() {
    if (running.value) return;
    participants.clear();
    ratings.clear();
    votes.clear();
    events.clear();
    flows.clear();
    finalText.value = '';
    finalById.value = '';
    finalByLabel.value = '';
    finalNote.value = '';
    finalDone.value = false;
    winnerId.value = '';
    startedAt.value = null;
    finishedAt.value = null;
    phase.value = 'idle';
    stepLabel.value = '';
    _eventSeq = 0;
  }

  // ── Provider / model picker data ──

  Map<String, List<String>> pickableModels() {
    final out = <String, List<String>>{};
    try {
      final cmc = Get.find<CloudModelController>();
      for (final p in cmc.orderedProviders()) {
        if (!_providerConfigured(p.id)) continue;
        final models = (cmc.modelsByProvider[p.id] ?? const <String>[])
            .where((m) => m.trim().isNotEmpty)
            .toList();
        if (models.isNotEmpty) out[p.id] = models;
      }
    } catch (_) {}
    return out;
  }

  String providerName(String id) {
    try {
      final cmc = Get.find<CloudModelController>();
      return cmc.providers
          .firstWhere((p) => p.id == id,
              orElse: () => throw StateError(''))
          .name;
    } catch (_) {
      return id;
    }
  }

  String pickLabel(BestOutputPick p) =>
      '${providerName(p.provider)} · ${p.model}';

  // ── Run ──

}
