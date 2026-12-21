part of '../best_output_controller.dart';

extension BestOutputRounds on BestOutputController {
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
          color: BestOutputController.councilPalette[i % BestOutputController.councilPalette.length],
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

}
