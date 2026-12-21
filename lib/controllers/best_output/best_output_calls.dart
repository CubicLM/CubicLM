part of '../best_output_controller.dart';

extension BestOutputCalls on BestOutputController {
  String _identity(CouncilParticipant p, {required bool viaHelper}) {
    if (viaHelper) {
      return 'You are ${p.helperName}, the backup model for ${p.name} '
          '(${p.id}) in this council. ${p.name} is offline, so you are '
          'stepping in and continuing its work. Speak and decide as ${p.name}.';
    }
    return 'You are ${p.name} (${p.id}), one of ${participants.length} AI '
        'models in this council.';
  }

  Future<String> _callJson(
    CouncilParticipant p, {
    required String role,
    required String user,
    required int maxTokens,
    required double temperature,
    required bool Function(String raw) isValid,
  }) async {
    Future<(String, bool)> tryCall() async {
      var raw = '';
      for (var attempt = 0; attempt < 2; attempt++) {
        final promptText = attempt == 0
            ? user
            : '$user\n\nYour previous reply was not valid JSON for this task. '
                'Return ONLY one valid JSON object with no markdown fences and '
                'no extra text.';
        raw = await _callWithFallback(
          p,
          system: (active, viaHelper) =>
              '${_identity(p, viaHelper: viaHelper)}\n\n$role',
          user: promptText,
          maxTokens: maxTokens,
          temperature: temperature,
        );
        if (isValid(raw)) return (raw, true);
      }
      return (raw, false);
    }

    final first = await tryCall();
    if (first.$2) return first.$1;
    final helper = helperPick.value;
    if (helper != null && p.activePick.id != helper.id) {
      p.usedHelper.value = true;
      p.activePick = helper;
      _logWarning(
        '${p.name} returned an unusable reply — switching to backup ${p.helperName}',
        Exception('Invalid JSON reply'),
      );
      _addEvent(
        'helper',
        '${p.name} returned an unusable reply — backup ${p.helperName} is stepping in now and will continue this work.',
        fromId: p.id,
      );
      final second = await tryCall();
      return second.$1;
    }
    return first.$1;
  }

  Future<String> _callWithFallback(
    CouncilParticipant p, {
    required String Function(BestOutputPick active, bool viaHelper) system,
    required String user,
    required int maxTokens,
    required double temperature,
    void Function(String)? onToken,
    void Function()? onReset,
  }) async {
    Future<String> attempt(BestOutputPick pick, bool viaHelper) {
      return _stream(
        pick,
        [
          {'role': 'system', 'content': system(pick, viaHelper)},
          {'role': 'user', 'content': user},
        ],
        maxTokens: maxTokens,
        temperature: temperature,
        onToken: onToken,
      );
    }

    final viaHelperFirst = p.activePick.id != p.pick.id;
    try {
      return await attempt(p.activePick, viaHelperFirst);
    } catch (e) {
      if (_stopped || e is _CouncilStopped) rethrow;
      final helper = helperPick.value;
      if (helper == null || p.activePick.id == helper.id) rethrow;
      _logWarning(
          '${p.name} failed — switching to backup ${p.helperName}', e);
      p.usedHelper.value = true;
      p.activePick = helper;
      onReset?.call();
      _addEvent(
        'helper',
        '${p.name} failed — backup ${p.helperName} is stepping in now and will continue this work.',
        fromId: p.id,
      );
      try {
        return await attempt(helper, true);
      } catch (e2) {
        if (_stopped || e2 is _CouncilStopped) rethrow;
        _addEvent(
          'error',
          'Backup ${p.helperName} also failed for ${p.name}.',
          fromId: p.id,
        );
        rethrow;
      }
    }
  }

  Future<String> _stream(
    BestOutputPick pick,
    List<Map<String, String>> messages, {
    required int maxTokens,
    required double temperature,
    void Function(String)? onToken,
  }) async {
    final override = _streamOverride;
    final Stream<String> source;
    if (override != null) {
      source = override(
        provider: pick.provider,
        model: pick.model,
        messages: messages,
        temperature: temperature,
        maxTokens: maxTokens,
      );
    } else {
      source = Get.find<CloudService>().streamMessageAs(
        providerId: pick.provider,
        model: pick.model,
        messages: messages,
        temperature: temperature,
        maxTokens: maxTokens,
      );
    }
    if (_stopped) throw const _CouncilStopped();
    final buf = StringBuffer();
    final done = Completer<String>();
    late final StreamSubscription<String> sub;
    sub = source.listen(
      (chunk) {
        if (_stopped) {
          if (!done.isCompleted) {
            done.completeError(const _CouncilStopped());
          }
          return;
        }
        buf.write(chunk);
        onToken?.call(chunk);
      },
      onError: (Object e, StackTrace st) {
        if (!done.isCompleted) done.completeError(e, st);
      },
      onDone: () {
        if (!done.isCompleted) done.complete(buf.toString());
      },
    );
    try {
      final stopSignal = _stopSignal;
      final out = stopSignal == null
          ? await done.future
          : await Future.any<String>([
              done.future,
              stopSignal.future.then<String>(
                (_) => throw const _CouncilStopped(),
              ),
            ]);
      if (_stopped) throw const _CouncilStopped();
      if (out.trim().isEmpty) {
        throw Exception(
            'Empty response from ${pick.provider}:${pick.model}.');
      }
      return out;
    } finally {
      // Do not await cancellation: a hung provider stream may never ack it,
      // and Stop must return immediately.
      unawaited(sub.cancel());
    }
  }

  // ── Helpers ──

  Map<String, String> _aliasMap(List<CouncilParticipant> targets) {
    final out = <String, String>{};
    void add(String alias, String id) {
      final key = alias.trim().toLowerCase();
      if (key.isNotEmpty) out.putIfAbsent(key, () => id);
    }

    for (final t in targets) {
      final pretty = prettifyModelName(t.pick.model);
      add(t.id, t.id);
      add(t.name, t.id);
      add(pretty, t.id);
      add(councilBaseName(t.pick.provider, t.pick.model), t.id);
      add(t.pick.model, t.id);
      final slash = t.pick.model.lastIndexOf('/');
      if (slash >= 0 && slash < t.pick.model.length - 1) {
        add(t.pick.model.substring(slash + 1), t.id);
      }
    }
    return out;
  }

  String _nameList(List<CouncilParticipant> list) {
    final names = list.map((e) => e.name).toList();
    if (names.isEmpty) return '';
    if (names.length == 1) return names.first;
    if (names.length == 2) return '${names[0]} and ${names[1]}';
    return '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
  }

  void _setPhase(String nextPhase, String label) {
    phase.value = nextPhase;
    stepLabel.value = label;
  }

  void _addEvent(String kind, String text,
      {String fromId = '', String toId = ''}) {
    _eventSeq++;
    events.insert(
      0,
      CouncilEvent(
        seq: _eventSeq,
        at: DateTime.now(),
        kind: kind,
        text: text,
        fromId: fromId,
        toId: toId,
      ),
    );
    if (events.length > 120) {
      events.removeRange(120, events.length);
    }
  }

  void _snack(String title, String message) {
    try {
      Get.snackbar(
        title,
        message,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 2),
      );
    } catch (_) {}
  }

  String _shortError(Object e) {
    var s = e.toString();
    if (s.startsWith('Exception: ')) s = s.substring('Exception: '.length);
    final flat = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return flat.length > 180 ? '${flat.substring(0, 180)}…' : flat;
  }

  void _logWarning(String message, Object error) {
    try {
      Get.find<AppLogService>().warning(
        'Best Artificial Output: $message',
        details: '$error',
        category: LogCategory.cloud,
      );
    } catch (_) {}
  }

  Future<void> _pause(int ms) async {
    final override = _pauseOverride;
    if (override != null) {
      await override(ms);
      return;
    }
    if (ms <= 0) return;
    await Future.delayed(Duration(milliseconds: ms));
  }

}
