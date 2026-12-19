import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart' show Color;
import 'package:get/get.dart';

import '../services/app_log_service.dart';
import '../services/cloud_service.dart';
import '../services/hive_service.dart';
import '../utils/best_output_engine.dart';
import 'cloud_model_controller.dart';

/// One selected council model: explicit cloud provider + model id.
class BestOutputPick {
  final String provider;
  final String model;

  const BestOutputPick({required this.provider, required this.model});

  String get id => '$provider::$model';

  Map<String, String> toMap() => {'provider': provider, 'model': model};

  static BestOutputPick? fromMap(Map raw) {
    final provider = (raw['provider'] ?? '').toString().trim();
    final model = (raw['model'] ?? '').toString().trim();
    if (provider.isEmpty || model.isEmpty) return null;
    return BestOutputPick(provider: provider, model: model);
  }

  @override
  bool operator ==(Object other) => other is BestOutputPick && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Live state of one council participant across all rounds.
class CouncilParticipant {
  final BestOutputPick pick;
  final String name;
  final Color color;
  final String helperName;

  /// idle | writing | reading | thinking | ready | error | stopped
  final status = 'idle'.obs;
  final answer = ''.obs;
  final finalAnswer = ''.obs;

  /// Debate-round response to critics.
  final reply = ''.obs;

  /// True when [finalAnswer] was revised after the debate round.
  final revised = false.obs;
  final usedHelper = false.obs;
  final error = ''.obs;

  late BestOutputPick activePick;

  CouncilParticipant({
    required this.pick,
    required this.name,
    required this.color,
    required this.helperName,
  }) : activePick = pick;

  String get id => pick.id;
  bool get hasAnswer => answer.value.trim().isNotEmpty;
  bool get hasFinal => finalAnswer.value.trim().isNotEmpty;
  bool get isBusy => const {
        'writing',
        'reading',
        'thinking',
        'voting',
      }.contains(status.value);
}

/// An animated edge on the council wire.
class CouncilFlow {
  final String fromId;
  final String toId;

  /// reading | critique | reply | vote | synthesis
  final String kind;

  const CouncilFlow({
    required this.fromId,
    required this.toId,
    required this.kind,
  });

  String get key => '$fromId>$toId:$kind';
}

/// One entry in the live debate log.
class CouncilEvent {
  final int seq;
  final DateTime at;
  final String kind;
  final String text;
  final String fromId;
  final String toId;

  const CouncilEvent({
    required this.seq,
    required this.at,
    required this.kind,
    required this.text,
    this.fromId = '',
    this.toId = '',
  });
}

class _CouncilStopped implements Exception {
  const _CouncilStopped();
}

/// Test seams for [BestOutputController] — production uses CloudService.
typedef BestOutputProviderCheck = bool Function(String provider);

typedef BestOutputStreamCall = Stream<String> Function({
  required String provider,
  required String model,
  required List<Map<String, String>> messages,
  double? temperature,
  int? maxTokens,
});

typedef BestOutputPause = Future<void> Function(int milliseconds);

/// "Best Artificial Output" council: every selected cloud model answers the prompt,
/// reads and rates every other answer, debates and revises, votes on the
/// final answers, and the top-rated model merges the best points into the
/// final consensus answer.
///
/// A user-chosen backup model silently takes over any model that errors:
/// it finishes that step and continues as the same participant for every
/// following step, so the council still finishes even if a provider is
/// offline.
class BestOutputController extends GetxController {
  static const int maxParticipants = 4;
  static const int minParticipants = 2;

  static const List<Color> councilPalette = [
    Color(0xFF6366F1), // indigo
    Color(0xFF0EA5E9), // sky
    Color(0xFF10B981), // emerald
    Color(0xFFF59E0B), // amber
    Color(0xFFEC4899), // pink
    Color(0xFF8B5CF6), // violet
    Color(0xFF14B8A6), // teal
    Color(0xFFF97316), // orange
  ];

  static const _picksKey = 'best_output_picks_v1';
  static const _helperKey = 'best_output_helper_v1';
  static const _debateKey = 'best_output_debate_v1';

  final picks = <BestOutputPick>[].obs;
  final helperPick = Rxn<BestOutputPick>();
  final prompt = ''.obs;

  /// Debate round (models reply to critics and may revise) — default on.
  final useDiscussion = true.obs;

  final running = false.obs;

  /// idle | answers | review | discussion | vote | finalizing | done | stopped
  final phase = 'idle'.obs;
  final stepLabel = ''.obs;

  final participants = <CouncilParticipant>[].obs;
  final ratings = <CouncilRating>[].obs;
  final votes = <CouncilTally>[].obs;
  final events = <CouncilEvent>[].obs;
  final flows = <CouncilFlow>[].obs;

  final finalText = ''.obs;
  final finalById = ''.obs;
  final finalByLabel = ''.obs;
  final finalNote = ''.obs;
  final finalDone = false.obs;
  final winnerId = ''.obs;

  final startedAt = Rxn<DateTime>();
  final finishedAt = Rxn<DateTime>();

  bool _stopped = false;
  int _eventSeq = 0;
  Completer<void>? _stopSignal;

  final BestOutputProviderCheck? _providerCheckOverride;
  final BestOutputStreamCall? _streamOverride;
  final BestOutputPause? _pauseOverride;

  BestOutputController({
    BestOutputProviderCheck? providerCheck,
    BestOutputStreamCall? streamCall,
    BestOutputPause? pause,
  })  : _providerCheckOverride = providerCheck,
        _streamOverride = streamCall,
        _pauseOverride = pause;

  bool _providerConfigured(String provider) {
    final check = _providerCheckOverride;
    if (check != null) return check(provider);
    return Get.find<CloudService>().isProviderConfigured(provider);
  }

  @override
  void onInit() {
    super.onInit();
    _restore();
  }

  // ── Persistence ──

  void _restore() {
    try {
      final hive = Get.find<HiveService>();
      final rawPicks = hive.getSetting<String>(_picksKey) ?? '';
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
            if (loaded.length >= maxParticipants) break;
          }
          picks.assignAll(loaded);
        }
      }
      final rawHelper = hive.getSetting<String>(_helperKey) ?? '';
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
      final savedDebate = hive.getSetting<bool>(_debateKey);
      if (savedDebate != null) useDiscussion.value = savedDebate;
    } catch (_) {}
  }

  Future<void> _saveState() async {
    try {
      final hive = Get.find<HiveService>();
      await hive.setSetting(
          _picksKey, jsonEncode([for (final p in picks) p.toMap()]));
      final h = helperPick.value;
      await hive.setSetting(
          _helperKey, h == null ? '' : jsonEncode(h.toMap()));
    } catch (_) {}
  }

  Future<void> _saveDebate() async {
    try {
      await Get.find<HiveService>()
          .setSetting(_debateKey, useDiscussion.value);
    } catch (_) {}
  }

  // ── Selection ──

  bool get canRun =>
      !running.value &&
      picks.length >= minParticipants &&
      helperPick.value != null &&
      !picks.any((p) => p.id == helperPick.value!.id) &&
      prompt.value.trim().isNotEmpty;

  String? get runBlockReason {
    if (running.value) return null;
    if (picks.length < minParticipants) {
      return 'Add at least $minParticipants models to the council.';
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
    if (picks.length >= maxParticipants) {
      _snack('Max $maxParticipants models',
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

  Future<void> run() async {
    if (!canRun) return;
    final badPick = picks.where((p) => !_providerConfigured(p.provider));
    if (badPick.isNotEmpty) {
      _snack('Provider not configured',
          '${providerName(badPick.first.provider)} has no saved API key.');
      return;
    }
    final helper = helperPick.value!;
    if (!_providerConfigured(helper.provider)) {
      _snack('Backup not configured',
          '${providerName(helper.provider)} has no saved API key.');
      return;
    }

    running.value = true;
    _stopped = false;
    _stopSignal = Completer<void>();
    _eventSeq = 0;
    final t0 = DateTime.now();
    startedAt.value = t0;
    finishedAt.value = null;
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

    final snapshot = List<BestOutputPick>.from(picks);
    final names = uniqueCouncilNames(
        snapshot.map((p) => councilBaseName(p.provider, p.model)).toList());
    final helperName = helperDisplayName;
    participants.assignAll([
      for (var i = 0; i < snapshot.length; i++)
        CouncilParticipant(
          pick: snapshot[i],
          name: names[i],
          color: councilPalette[i % councilPalette.length],
          helperName: helperName,
        ),
    ]);
    _setPhase(
        'answers',
        snapshot.length == 1
            ? 'Round 1 · Independent answer'
            : 'Round 1 · Independent answers');
    _addEvent('info',
        'Council of ${snapshot.length} models started. Backup: $helperName.');

    try {
      await _answerRound();
      if (_stopped) throw const _CouncilStopped();
      _setPhase('review', 'Round 2 · Peer review');
      await _reviewRound();
      if (_stopped) throw const _CouncilStopped();
      if (useDiscussion.value) {
        _setPhase('discussion', 'Round 3 · Debate & revise');
        await _discussionRound();
        if (_stopped) throw const _CouncilStopped();
      }
      _setPhase(
        'vote',
        useDiscussion.value
            ? 'Round 4 · Final vote'
            : 'Round 3 · Final vote',
      );
      await _voteRound();
      if (_stopped) throw const _CouncilStopped();
      _tallyAndChooseWinner();
      _setPhase('finalizing', 'Final · Consensus answer');
      await _synthesisRound();
    } on _CouncilStopped {
      // User pressed stop — state was already updated.
    } catch (e) {
      final msg = _shortError(e);
      _addEvent('error', 'Council ended early: $msg');
      _logWarning('Best Artificial Output council failed', e);
    } finally {
      flows.clear();
      for (final p in participants) {
        if (!p.isBusy) continue;
        if (_stopped) {
          p.status.value = 'stopped';
        } else {
          p.status.value = p.hasFinal ? 'ready' : 'error';
        }
      }
      if (_stopped && !finalDone.value) {
        finalText.value = '';
      }
      running.value = false;
      finishedAt.value = DateTime.now();
      phase.value = _stopped ? 'stopped' : 'done';
      stepLabel.value = _stopped ? 'Stopped' : 'Complete';
    }
  }

  Future<void> _answerRound() async {
    await Future.wait(participants.map(_answerOne));
    if (_stopped) return;
    final ok = participants.where((p) => p.hasAnswer).length;
    _addEvent('info',
        '$ok of ${participants.length} models answered. Every model now reads every other answer.');
  }

  Future<void> _answerOne(CouncilParticipant p) async {
    p.status.value = 'writing';
    _addEvent('writing', '${p.name} is writing an answer…', fromId: p.id);
    final buf = StringBuffer();
    try {
      await _callWithFallback(
        p,
        system: (active, viaHelper) =>
            '${_identity(p, viaHelper: viaHelper)}\n\n${councilAnswerRole(participants.length)}',
        user: buildAnswerUser(prompt.value),
        maxTokens: 1400,
        temperature: 0.5,
        onToken: (chunk) {
          buf.write(chunk);
          p.answer.value = buf.toString();
        },
        onReset: () {
          buf.clear();
          p.answer.value = '';
        },
      );
      final out = buf.toString().trim();
      if (out.isEmpty) throw Exception('Empty answer.');
      p.answer.value = out;
      p.finalAnswer.value = out;
      p.status.value = 'ready';
      _addEvent('answer',
          '${p.name} finished its answer (${out.length} chars).',
          fromId: p.id);
    } catch (e) {
      if (_stopped || e is _CouncilStopped) {
        p.status.value = 'stopped';
        rethrow;
      }
      p.status.value = 'error';
      p.error.value = _shortError(e);
      _addEvent('error', '${p.name} could not answer: ${p.error.value}',
          fromId: p.id);
      _logWarning('${p.name} answer failed', e);
    }
  }

  Future<void> _reviewRound() async {
    final reviewers = participants.where((p) => p.hasAnswer).toList();
    for (final r in reviewers) {
      if (_stopped) throw const _CouncilStopped();
      final targets = reviewers.where((t) => t.id != r.id).toList();
      if (targets.isEmpty) {
        _addEvent('info', '${r.name} has no other answers to review.');
        continue;
      }
      r.status.value = 'reading';
      flows.assignAll([
        for (final t in targets)
          CouncilFlow(fromId: t.id, toId: r.id, kind: 'reading'),
      ]);
      _addEvent('reading', '${r.name} is reading ${_nameList(targets)}…',
          fromId: r.id);
      try {
        final alias = _aliasMap(targets);
        final validIds = targets.map((t) => t.id).toSet();
        final user = buildReviewUser(
          question: prompt.value,
          selfName: r.name,
          selfId: r.id,
          answers: [
            for (final t in targets)
              CouncilAnswerRef(
                id: t.id,
                name: t.name,
                answer: t.answer.value,
              ),
          ],
        );
        final raw = await _callJson(
          r,
          role: councilReviewRole(participants.length),
          user: user,
          maxTokens: 1200,
          temperature: 0.2,
          isValid: (raw) => parseReviewRatings(
            raw,
            idByAlias: alias,
            validIds: validIds,
          ).isNotEmpty,
        );
        final drafts = parseReviewRatings(
          raw,
          idByAlias: alias,
          validIds: validIds,
        );
        if (drafts.isEmpty) {
          throw Exception('No parseable ratings in the review reply.');
        }
        for (final d in drafts) {
          ratings.add(CouncilRating(
            reviewerId: r.id,
            targetId: d.targetId,
            score: d.score,
            stance: d.stance,
            comment: d.comment,
            round: 'review',
            viaHelper: r.usedHelper.value,
          ));
          final targetName =
              participants.where((x) => x.id == d.targetId).firstOrNull?.name ??
                  d.targetId;
          final snippet = clipText(d.comment, 120);
          _addEvent(
            'rating',
            '${r.name} → $targetName: ${d.score.toStringAsFixed(1)}/10'
            '${snippet.isEmpty ? '' : ' — $snippet'}',
            fromId: r.id,
            toId: d.targetId,
          );
        }
        r.status.value = 'ready';
        _addEvent('rating',
            '${r.name} rated ${drafts.length} answers and wrote named critiques.',
            fromId: r.id);
      } catch (e) {
        if (_stopped || e is _CouncilStopped) rethrow;
        r.status.value = 'ready';
        _addEvent('error',
            '${r.name} could not finish peer review: ${_shortError(e)}',
            fromId: r.id);
        _logWarning('${r.name} review failed', e);
      } finally {
        flows.clear();
      }
      if (_stopped) throw const _CouncilStopped();
      await _pause(220);
    }
  }

  Future<void> _discussionRound() async {
    for (final p in participants.where((p) => p.hasAnswer).toList()) {
      if (_stopped) throw const _CouncilStopped();
      final critiques = ratings
          .where((r) =>
              r.round == 'review' &&
              r.targetId == p.id &&
              r.reviewerId != p.id)
          .toList();
      if (critiques.isEmpty) {
        _addEvent('info',
            '${p.name} received no critiques — keeping its answer.');
        continue;
      }
      final critics = <CouncilParticipant>[];
      for (final c in critiques) {
        final rv = participants
            .where((x) => x.id == c.reviewerId)
            .firstOrNull;
        if (rv != null && !critics.any((x) => x.id == rv.id)) {
          critics.add(rv);
        }
      }
      p.status.value = 'reading';
      flows.assignAll([
        for (final c in critics)
          CouncilFlow(fromId: c.id, toId: p.id, kind: 'critique'),
      ]);
      _addEvent('critique',
          '${p.name} is reading critiques from ${_nameList(critics)}…',
          fromId: p.id);
      try {
        final user = buildDiscussionUser(
          question: prompt.value,
          selfName: p.name,
          selfId: p.id,
          ownAnswer: p.answer.value,
          critiques: [
            for (final c in critiques)
              CouncilCritiqueRef(
                reviewerId: c.reviewerId,
                reviewerName: participants
                    .firstWhere((x) => x.id == c.reviewerId)
                    .name,
                score: c.score,
                stance: c.stance,
                comment: c.comment,
              ),
          ],
          allReviewRatings:
              ratings.where((r) => r.round == 'review').toList(),
          namesById: {for (final x in participants) x.id: x.name},
        );
        final raw = await _callJson(
          p,
          role: councilDiscussionRole(participants.length),
          user: user,
          maxTokens: 1300,
          temperature: 0.3,
          isValid: (raw) =>
              parseDiscussion(raw, currentAnswer: p.answer.value) != null,
        );
        final draft = parseDiscussion(raw, currentAnswer: p.answer.value);
        if (draft == null) {
          throw Exception('No usable debate reply.');
        }
        p.reply.value = draft.reply;
        final changed = draft.revisedAnswer.isNotEmpty &&
            draft.revisedAnswer.trim() != p.answer.value.trim();
        if (changed) {
          p.revised.value = true;
          p.finalAnswer.value = draft.revisedAnswer;
        }
        if (critics.isNotEmpty) {
          p.status.value = 'writing';
          flows.assignAll([
            for (final c in critics)
              CouncilFlow(fromId: p.id, toId: c.id, kind: 'reply'),
          ]);
          _addEvent(
            'reply',
            '${changed ? '${p.name} replied to ${_nameList(critics)} and revised its answer' : '${p.name} defended its answer against ${_nameList(critics)}'}'
            '${draft.reply.trim().isEmpty ? '.' : ': “${clipText(draft.reply, 140)}”'}',
            fromId: p.id,
          );
          await _pause(360);
        }
        p.status.value = 'ready';
      } catch (e) {
        if (_stopped || e is _CouncilStopped) rethrow;
        p.status.value = 'ready';
        _addEvent('error',
            '${p.name} could not finish the debate reply: ${_shortError(e)}',
            fromId: p.id);
        _logWarning('${p.name} debate failed', e);
      } finally {
        flows.clear();
      }
      if (_stopped) throw const _CouncilStopped();
      await _pause(180);
    }
  }

  Future<void> _voteRound() async {
    final voters = participants.where((p) => p.hasFinal).toList();
    if (voters.length < 2) {
      _addEvent('info', 'Not enough final answers for a peer vote.');
      return;
    }
    for (final v in voters) {
      if (_stopped) throw const _CouncilStopped();
      final targets = voters.where((t) => t.id != v.id).toList();
      if (targets.isEmpty) continue;
      v.status.value = 'reading';
      flows.assignAll([
        for (final t in targets)
          CouncilFlow(fromId: t.id, toId: v.id, kind: 'vote'),
      ]);
      _addEvent('vote', '${v.name} is scoring the other final answers…',
          fromId: v.id);
      try {
        final alias = _aliasMap(targets);
        final validIds = targets.map((t) => t.id).toSet();
        final user = buildVoteUser(
          question: prompt.value,
          selfName: v.name,
          selfId: v.id,
          answers: [
            for (final t in voters)
              CouncilAnswerRef(
                id: t.id,
                name: t.name,
                answer: t.finalAnswer.value,
              ),
          ],
          previousRatings: ratings.where((r) => r.round == 'review').toList(),
          debateRepliesById: {
            for (final x in participants)
              if (x.reply.value.trim().isNotEmpty) x.id: x.reply.value,
          },
        );
        final raw = await _callJson(
          v,
          role: councilVoteRole(voters.length),
          user: user,
          maxTokens: 800,
          temperature: 0.1,
          isValid: (raw) {
            final d = parseVote(
              raw,
              idByAlias: alias,
              validIds: validIds,
            );
            return d != null && d.ratings.isNotEmpty;
          },
        );
        final draft = parseVote(raw, idByAlias: alias, validIds: validIds);
        if (draft == null || draft.ratings.isEmpty) {
          throw Exception('No parseable vote scores in the reply.');
        }
        for (final d in draft.ratings) {
          ratings.add(CouncilRating(
            reviewerId: v.id,
            targetId: d.targetId,
            score: d.score,
            stance: '',
            comment: d.comment,
            round: 'vote',
            viaHelper: v.usedHelper.value,
          ));
          final targetName =
              participants.where((x) => x.id == d.targetId).firstOrNull?.name ??
                  d.targetId;
          final snippet = clipText(d.comment, 120);
          _addEvent(
            'vote',
            '${v.name} → $targetName: ${d.score.toStringAsFixed(1)}/10'
            '${snippet.isEmpty ? '' : ' — $snippet'}',
            fromId: v.id,
            toId: d.targetId,
          );
        }
        final bestName = draft.bestId.isEmpty
            ? ''
            : targets
                .firstWhere((t) => t.id == draft.bestId,
                    orElse: () => targets.first)
                .name;
        v.status.value = 'ready';
        _addEvent(
          'vote',
          bestName.isEmpty
              ? '${v.name} scored ${draft.ratings.length} final answers.'
              : '${v.name} voted $bestName as best and scored ${draft.ratings.length} answers.',
          fromId: v.id,
        );
      } catch (e) {
        if (_stopped || e is _CouncilStopped) rethrow;
        v.status.value = 'ready';
        _addEvent('error',
            '${v.name} could not finish voting: ${_shortError(e)}',
            fromId: v.id);
        _logWarning('${v.name} vote failed', e);
      } finally {
        flows.clear();
      }
      if (_stopped) throw const _CouncilStopped();
      await _pause(180);
    }
  }

  void _tallyAndChooseWinner() {
    final ids = participants.map((p) => p.id).toList();
    final allRatings = ratings.toList();
    final tallies = tallyCouncilVotes(
      ids: ids,
      voteRatings: allRatings,
      reviewRatings: allRatings,
    );
    votes.assignAll(tallies);

    final withAnswer = participants.where((p) => p.hasFinal).toList();
    if (withAnswer.isEmpty) {
      winnerId.value = '';
      finalText.value = '';
      finalNote.value = 'No model produced an answer.';
      _addEvent('error', 'No model produced a usable answer.');
      return;
    }
    String? winner;
    CouncilTally? top;
    for (final t in tallies) {
      if (t.percent <= 0) continue;
      final ok = withAnswer.any((p) => p.id == t.id);
      if (!ok) continue;
      winner = t.id;
      top = t;
      break;
    }
    if (winner == null) {
      withAnswer.sort((a, b) =>
          b.finalAnswer.value.length.compareTo(a.finalAnswer.value.length));
      winner = withAnswer.first.id;
    }
    winnerId.value = winner;
    final winnerPart = participants.firstWhere((p) => p.id == winner);
    finalText.value = winnerPart.finalAnswer.value;
    finalById.value = winnerPart.id;
    finalByLabel.value = winnerPart.name;
    finalNote.value = 'Council pick from peer votes.';
    finalDone.value = false;
    if (top != null) {
      _addEvent('vote',
          'Council verdict: ${winnerPart.name} leads with ${top.percent.toStringAsFixed(1)}%.');
    } else {
      _addEvent('info',
          'No peer ratings were available — choosing the most complete answer.');
    }
  }

  Future<void> _synthesisRound() async {
    final answered = participants.where((p) => p.hasFinal).toList();
    if (answered.isEmpty) {
      finalDone.value = false;
      finalNote.value = 'No model produced an answer.';
      _addEvent('error', 'Nothing to synthesize — no model produced an answer.');
      return;
    }
    var winner = participants.where((p) => p.id == winnerId.value).firstOrNull;
    if (winner == null || !winner.hasFinal) {
      winner = answered.first;
      winnerId.value = winner.id;
    }
    final target = winner;
    flows.assignAll([
      for (final p in answered)
        if (p.id != target.id)
          CouncilFlow(fromId: p.id, toId: target.id, kind: 'synthesis'),
    ]);
    target.status.value = 'thinking';
    finalText.value = '';
    finalById.value = target.id;
    finalByLabel.value = target.name;
    finalNote.value =
        '${target.name} is merging the council\'s strongest points into the final answer…';
    finalDone.value = false;
    _addEvent('final',
        'Council votes are in — ${target.name} is writing the final consensus answer…',
        fromId: target.id);

    final buf = StringBuffer();
    try {
      await _callWithFallback(
        target,
        system: (active, viaHelper) =>
            '${_identity(target, viaHelper: viaHelper)}\n\n${councilSynthesisRole()}',
        user: buildSynthesisUser(
          question: prompt.value,
          answers: [
            for (final p in answered)
              CouncilAnswerRef(
                id: p.id,
                name: p.name,
                answer: p.finalAnswer.value,
              ),
          ],
          tallies: votes.toList(),
          voteRatings: ratings.where((r) => r.round == 'vote').toList(),
          reviewRatings: ratings.where((r) => r.round == 'review').toList(),
          debateRepliesById: {
            for (final x in participants)
              if (x.reply.value.trim().isNotEmpty) x.id: x.reply.value,
          },
          namesById: {for (final p in participants) p.id: p.name},
        ),
        maxTokens: 2000,
        temperature: 0.3,
        onToken: (chunk) {
          buf.write(chunk);
          finalText.value = buf.toString();
        },
        onReset: () {
          buf.clear();
          finalText.value = '';
        },
      );
      final out = buf.toString().trim();
      if (out.isEmpty) throw Exception('Empty final answer.');
      finalText.value = out;
      finalById.value = target.id;
      finalByLabel.value = target.name +
          (target.usedHelper.value ? ' (backup: ${target.helperName})' : '');
      finalNote.value =
          'Synthesized by ${target.name} from every model\'s answer, critiques, debate replies and votes.';
      finalDone.value = true;
      target.status.value = 'ready';
      _addEvent('final', 'Final consensus answer is ready.',
          fromId: target.id);
    } catch (e) {
      if (_stopped || e is _CouncilStopped) rethrow;
      _finalFallback(target);
      _logWarning('Synthesis failed', e);
    } finally {
      flows.clear();
    }
  }

  void _finalFallback(CouncilParticipant winner) {
    finalText.value = winner.finalAnswer.value;
    finalById.value = winner.id;
    finalByLabel.value = winner.name +
        (winner.usedHelper.value ? ' (backup: ${winner.helperName})' : '');
    finalNote.value =
        'Synthesis was unavailable — showing the council\'s top-rated answer.';
    finalDone.value = true;
    winner.status.value = 'ready';
    _addEvent('error',
        'Synthesis failed — showing ${winner.name}\'s top-rated answer instead.',
        fromId: winner.id);
  }

  // ── Calls + fallback ──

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

  void stop() {
    if (!running.value) return;
    _stopped = true;
    _signalStop();
    flows.clear();
    _addEvent('info', 'Stop requested — cancelling the council…');
    for (final p in participants) {
      if (p.isBusy) p.status.value = 'stopped';
    }
  }

  void _signalStop() {
    final signal = _stopSignal;
    if (signal != null && !signal.isCompleted) signal.complete();
  }

  @override
  void onClose() {
    _stopped = true;
    _signalStop();
    super.onClose();
  }
}
