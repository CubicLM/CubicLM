part of '../best_output_controller.dart';

extension BestOutputFinish on BestOutputController {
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

}
