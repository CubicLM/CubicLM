import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/controllers/best_output_controller.dart';
import 'package:cubiclm/utils/best_output_engine.dart';

CouncilRating _mark(
  String reviewer,
  String target,
  double score, {
  String round = 'vote',
  String comment = '',
  String stance = '',
  bool viaHelper = false,
}) =>
    CouncilRating(
      reviewerId: reviewer,
      targetId: target,
      score: score,
      round: round,
      comment: comment,
      stance: stance,
      viaHelper: viaHelper,
    );

void main() {
  group('council names', () {
    test('friendly brand names from provider + model ids', () {
      expect(councilBaseName('openrouter', 'openai/gpt-4o'), 'ChatGPT 4o');
      expect(councilBaseName('openai', 'gpt-4.1-mini'), 'ChatGPT 4.1 Mini');
      expect(
          councilBaseName('openrouter', 'google/gemini-2.5-flash'),
          'Gemini 2.5 Flash');
      expect(councilBaseName('openai', 'o3-mini'), 'O3 Mini');
      expect(
        councilBaseName('openrouter', 'deepseek/deepseek-v4.1-flash'),
        'DeepSeek V4.1 Flash',
      );
      expect(councilBaseName('zai', 'glm-4.6'), 'GLM 4.6');
      expect(
          councilBaseName('openrouter', 'z-ai/glm-4.6-flash'), 'GLM 4.6 Flash');
      expect(
        councilBaseName('openrouter', 'anthropic/claude-3.5-sonnet'),
        'Claude 3.5 Sonnet',
      );
      expect(
        councilBaseName('openrouter', 'meta-llama/llama-3.3-70b-instruct:free'),
        'Llama 3.3 70b Instruct',
      );
      expect(councilBaseName('mistral', 'mistral-large-latest'),
          'Mistral Large');
    });

    test('provider fallback brand for first-party models', () {
      expect(councilBaseName('google', 'gemma-3-27b-it'), 'Gemma 3 27b It');
      expect(councilBaseName('anthropic', 'some-custom-model'),
          'Claude Some Custom Model');
    });

    test('prettify strips suffixes and keeps version dots', () {
      expect(prettifyModelName('gemini-2.5-pro-preview'), 'Gemini 2.5 Pro');
      expect(prettifyModelName('deepseek-chat:free'), 'DeepSeek Chat');
      expect(
          prettifyModelName('meta-llama/llama-3.3-70b-instruct:free'),
          'Llama 3.3 70b Instruct');
    });

    test('uniqueCouncilNames disambiguates duplicates in order', () {
      final names = uniqueCouncilNames([
        'ChatGPT 4o',
        'Gemini 2.5 Pro',
        'ChatGPT 4o',
        '',
        'chatgpt 4o',
      ]);
      expect(names, [
        'ChatGPT 4o',
        'Gemini 2.5 Pro',
        'ChatGPT 4o 2',
        'Model 4',
        'chatgpt 4o 3',
      ]);
    });
  });

  group('prompt builders', () {
    test('review prompt includes names, ids, and JSON shape', () {
      final user = buildReviewUser(
        question: 'Why is the sky blue?',
        selfName: 'Claude 3.5 Sonnet',
        selfId: 'm2',
        answers: const [
          CouncilAnswerRef(
            id: 'm1',
            name: 'ChatGPT 4o',
            answer: 'Rayleigh scattering.',
          ),
          CouncilAnswerRef(
            id: 'm3',
            name: 'GLM 4.6',
            answer: 'Shorter wavelengths scatter more.',
          ),
        ],
      );
      expect(user, contains('Why is the sky blue?'));
      expect(user, contains('[m1] ChatGPT 4o:'));
      expect(user, contains('[m3] GLM 4.6:'));
      expect(user, contains('You are Claude 3.5 Sonnet (m2). Rate every other'));
      expect(user, contains('"ratings"'));
      expect(user, contains('Use only these model ids: m1, m3.'));
    });

    test('debate prompt includes named critiques and revised answer shape', () {
      final user = buildDiscussionUser(
        question: 'Why is the sky blue?',
        selfName: 'ChatGPT 4o',
        selfId: 'm1',
        ownAnswer: 'Rayleigh scattering.',
        critiques: const [
          CouncilCritiqueRef(
            reviewerId: 'm2',
            reviewerName: 'Claude 3.5 Sonnet',
            score: 7.0,
            stance: 'partial',
            comment: 'You did not explain wavelength dependence.',
          ),
        ],
      );
      expect(user, contains('Claude 3.5 Sonnet [m2] scored it 7.0/10, partial'));
      expect(user, contains('wavelength dependence'));
      expect(user, contains('Respond as ChatGPT 4o (m1).'));
      expect(user, contains('"revised_answer"'));
    });

    test('discussion and vote prompts show the full peer marking board', () {
      const names = {
        'm1': 'ChatGPT 4o',
        'm2': 'Gemini 2.5 Pro',
        'm3': 'GLM 4.6',
      };
      final board = [
        _mark('m2', 'm1', 7.0,
            round: 'review',
            stance: 'partial',
            comment: 'ChatGPT lacks a concrete example.'),
        _mark('m1', 'm2', 8.0,
            round: 'review',
            stance: 'agree',
            comment: 'Gemini explains scattering well.'),
        _mark('m3', 'm1', 4.0,
            round: 'review',
            stance: 'disagree',
            comment: 'ChatGPT misses the wavelength point.'),
      ];

      final discussion = buildDiscussionUser(
        question: 'Why is the sky blue?',
        selfName: 'ChatGPT 4o',
        selfId: 'm1',
        ownAnswer: 'Rayleigh scattering.',
        critiques: const [
          CouncilCritiqueRef(
            reviewerId: 'm2',
            reviewerName: 'Gemini 2.5 Pro',
            score: 7.0,
            stance: 'partial',
            comment: 'ChatGPT lacks a concrete example.',
          ),
        ],
        allReviewRatings: board,
        namesById: names,
      );
      expect(discussion, contains('FULL PEER MARKING BOARD'));
      expect(discussion,
          contains('- Gemini 2.5 Pro rated ChatGPT 4o 7.0/10 (partial):'));
      expect(discussion,
          contains('- ChatGPT 4o rated Gemini 2.5 Pro 8.0/10 (agree):'));
      expect(discussion,
          contains('- GLM 4.6 rated ChatGPT 4o 4.0/10 (disagree):'));

      final vote = buildVoteUser(
        question: 'Why is the sky blue?',
        selfName: 'Gemini 2.5 Pro',
        selfId: 'm2',
        answers: const [
          CouncilAnswerRef(id: 'm1', name: 'ChatGPT 4o', answer: 'A'),
          CouncilAnswerRef(id: 'm2', name: 'Gemini 2.5 Pro', answer: 'B'),
          CouncilAnswerRef(id: 'm3', name: 'GLM 4.6', answer: 'C'),
        ],
        previousRatings: board,
        debateRepliesById: const {
          'm1': 'ChatGPT 4o added the missing example.',
        },
      );
      expect(vote, contains('EARLIER PEER MARKINGS'));
      expect(vote, contains('- GLM 4.6 rated ChatGPT 4o 4.0/10 (disagree):'));
      expect(vote, contains('DEBATE REPLIES:'));
      expect(vote,
          contains('- ChatGPT 4o: ChatGPT 4o added the missing example.'));
    });

    test('vote prompt marks self and asks for best model id', () {
      final user = buildVoteUser(
        question: 'Q',
        selfName: 'Gemini 2.5 Pro',
        selfId: 'm2',
        answers: const [
          CouncilAnswerRef(id: 'm1', name: 'ChatGPT 4o', answer: 'A'),
          CouncilAnswerRef(id: 'm2', name: 'Gemini 2.5 Pro', answer: 'B'),
          CouncilAnswerRef(id: 'm3', name: 'GLM 4.6', answer: 'C'),
        ],
      );
      expect(user, contains('[m2] Gemini 2.5 Pro (you — do NOT score yourself):'));
      expect(user, contains('[m1] ChatGPT 4o:'));
      expect(user, contains('Rate EVERY other model listed above'));
      expect(user, contains('"best":"<id>"'));
    });

    test('synthesis prompt merges answers, scores, votes and critiques', () {
      final user = buildSynthesisUser(
        question: 'Why is the sky blue?',
        answers: const [
          CouncilAnswerRef(
            id: 'm1',
            name: 'ChatGPT 4o',
            answer: 'Rayleigh scattering of sunlight.',
          ),
          CouncilAnswerRef(
            id: 'm2',
            name: 'Gemini 2.5 Pro',
            answer: 'Blue light scatters more in air.',
          ),
        ],
        tallies: const [
          CouncilTally(
            id: 'm1',
            average: 7.83,
            percent: 78.3,
            votes: 2,
            reviews: 2,
            reviewAverage: 7.5,
            usedReviewFallback: false,
            rank: 1,
          ),
          CouncilTally(
            id: 'm2',
            average: 2.29,
            percent: 22.9,
            votes: 2,
            reviews: 2,
            reviewAverage: 2.0,
            usedReviewFallback: false,
            rank: 2,
          ),
        ],
        voteRatings: [
          _mark('m2', 'm1', 8.0,
              round: 'vote', comment: 'Clearest explanation of scattering.'),
        ],
        reviewRatings: [
          _mark('m2', 'm1', 7.0,
              round: 'review',
              stance: 'partial',
              comment: 'Missing the sunset detail.'),
        ],
        debateRepliesById: const {
          'm1': 'ChatGPT 4o defended scattering and added the sunset detail.',
        },
        namesById: const {'m1': 'ChatGPT 4o', 'm2': 'Gemini 2.5 Pro'},
      );
      expect(user, contains('[m1] ChatGPT 4o — council score 78.3%:'));
      expect(user, contains('[m2] Gemini 2.5 Pro — council score 22.9%:'));
      expect(user, contains('Rayleigh scattering of sunlight.'));
      expect(user, contains('PEER VOTE COMMENTS:'));
      expect(user, contains('Gemini 2.5 Pro rated ChatGPT 4o 8.0/10'));
      expect(user, contains('PEER REVIEW CRITIQUES TO RESOLVE:'));
      expect(user, contains('Missing the sunset detail.'));
      expect(user, contains('DEBATE REPLIES TO RESOLVE:'));
      expect(user, contains('ChatGPT 4o defended scattering'));
      expect(user, contains('do not mention any model, score, vote or the council'));
    });

    test('long peer-visible text keeps beginning, conclusion, marks omission',
        () {
      final longText =
          'START_MARKER ${'x' * 3000} MIDDLE_MARKER ${'y' * 3000} END_MARKER';
      final clipped = clipMiddle(longText, 1000);
      expect(clipped.length, lessThanOrEqualTo(1000));
      expect(clipped, contains('START_MARKER'));
      expect(clipped, contains('END_MARKER'));
      expect(clipped, contains('[middle omitted for length]'));
      expect(clipped, isNot(contains('MIDDLE_MARKER')));

      expect(peerAnswerBudget(2, totalBudget: 20000, cap: 8000), 8000);
      expect(peerAnswerBudget(3, totalBudget: 20000, cap: 8000), 6666);
      expect(peerAnswerBudget(4, totalBudget: 20000, cap: 8000), 5000);
      expect(peerAnswerBudget(4, totalBudget: 24000, cap: 8000), 6000);

      final promptLong =
          'START_MARKER ${'x' * 4500} MIDDLE_MARKER ${'y' * 4500} END_MARKER';
      final user = buildReviewUser(
        question: 'Q',
        selfName: 'Reviewer',
        selfId: 'm2',
        answers: [
          CouncilAnswerRef(id: 'm1', name: 'ChatGPT 4o', answer: promptLong),
          const CouncilAnswerRef(id: 'm3', name: 'GLM 4.6', answer: 'Short.'),
          const CouncilAnswerRef(id: 'm4', name: 'DeepSeek V4.1 Flash', answer: 'Short.'),
        ],
      );
      expect(user, contains('START_MARKER'));
      expect(user, contains('END_MARKER'));
      expect(user, isNot(contains('MIDDLE_MARKER')));
    });
  });

  group('tolerant JSON', () {
    test('extracts fenced, trailing-comma and prose-wrapped objects', () {
      final fenced = extractJsonObject(
        'Here is the JSON:\n```json\n{"score": 8.5, "text": "use {x} safely",}\n```\nDone.',
      );
      expect(fenced, isNotNull);
      expect(fenced!['score'], 8.5);
      expect(fenced['text'], 'use {x} safely');

      final prose = extractJsonObject('use {x} then {"ok": true} thanks');
      expect(prose, isNotNull);
      expect(prose!['ok'], true);

      expect(extractJsonObject('no json here'), isNull);
      expect(extractJsonObject('{"broken": [1, 2'), isNull);
    });

    test('extracts a top-level array as ratings', () {
      final map = extractJsonObject('[{"model":"m1","score":8}]');
      expect(map, isNotNull);
      expect(map!['ratings'], isA<List>());
    });
  });

  group('parseReviewRatings', () {
    test('parses fenced JSON, strips trailing commas, drops bad ids and dups',
        () {
      const raw = '''
```json
{"ratings":[
  {"model":"m1","score":"8.5/10","stance":"Strongly disagree","critique":"OK"},
  {"model":"m9","score":9},
  {"model":"m1","score":3,"critique":"duplicate"},
  {"model":"[m2]","score":"7.2/10","stance":"partially agree","comment":"Partial"},
  {"model":"m2","score":null}
],}
```''';
      final drafts = parseReviewRatings(
        raw,
        idByAlias: const {'m1': 'm1', 'm2': 'm2'},
        validIds: const {'m1', 'm2'},
      );
      expect(drafts.length, 2);
      expect(drafts[0].targetId, 'm1');
      expect(drafts[0].score, 8.5);
      expect(drafts[0].stance, 'disagree');
      expect(drafts[0].comment, 'OK');
      expect(drafts[1].targetId, 'm2');
      expect(drafts[1].score, 7.2);
      expect(drafts[1].stance, 'partial');
      expect(drafts[1].comment, 'Partial');
    });

    test('resolves display names and Model-prefixed ids through aliases', () {
      final drafts = parseReviewRatings(
        '{"ratings":[{"model":"ChatGPT 4o","score":9,"critique":"Great"},'
        '{"model":"Model m2","score":6}]}',
        idByAlias: const {
          'm1': 'm1',
          'chatgpt 4o': 'm1',
          'm2': 'm2',
        },
        validIds: const {'m1', 'm2'},
      );
      expect(drafts.map((d) => d.targetId), ['m1', 'm2']);
      expect(drafts[0].score, 9);
      expect(drafts[1].score, 6);
    });

    test('supports map-keyed ratings and clamps scores to 0..10', () {
      final drafts = parseReviewRatings(
        '{"ratings":{"m1":{"score":12,"critique":"Too high"},'
        '"m2":{"rating":"7.0","review":"Okay"}}}',
        idByAlias: const {'m1': 'm1', 'm2': 'm2'},
        validIds: const {'m1', 'm2'},
      );
      expect(drafts.length, 2);
      expect(drafts[0].score, 10.0);
      expect(drafts[0].comment, 'Too high');
      expect(drafts[1].score, 7.0);
      expect(drafts[1].comment, 'Okay');
    });

    test('salvages ratings from truncated malformed JSON', () {
      final drafts = parseReviewRatings(
        '{"ratings":[{"model":"m1","score":8.4,"critique":"Good but missing',
        idByAlias: const {'m1': 'm1'},
        validIds: const {'m1'},
      );
      expect(drafts.length, 1);
      expect(drafts[0].targetId, 'm1');
      expect(drafts[0].score, 8.4);
    });

    test('returns empty when nothing valid is present', () {
      expect(
        parseReviewRatings(
          'no json at all',
          idByAlias: const {'m1': 'm1'},
          validIds: const {'m1'},
        ),
        isEmpty,
      );
    });
  });

  group('parseDiscussion', () {
    test('parses reply and fenced revised answer', () {
      final draft = parseDiscussion(
        '```json\n{"reply":"Gemini, I added an example.",'
        '"revised_answer":"```markdown\\n# Better answer\\nWith example.\\n```"}\n```',
        currentAnswer: 'Old answer',
      );
      expect(draft, isNotNull);
      expect(draft!.reply, 'Gemini, I added an example.');
      expect(draft.revisedAnswer, '# Better answer\nWith example.');
    });

    test('treats no-change replies, none and same answer as no revision', () {
      for (final revised in [
        'No changes needed.',
        'none',
        'null',
        'Old answer',
        '',
      ]) {
        final draft = parseDiscussion(
          '{"reply":"My answer stands.","revised_answer":"$revised"}',
          currentAnswer: 'Old answer',
        );
        expect(draft, isNotNull, reason: 'revised=$revised');
        expect(draft!.reply, 'My answer stands.');
        expect(draft.revisedAnswer, isEmpty, reason: 'revised=$revised');
      }
    });

    test('falls back to plain-text reply and rejects empty output', () {
      final plain = parseDiscussion('Gemini, I disagree with your critique.');
      expect(plain, isNotNull);
      expect(plain!.reply, 'Gemini, I disagree with your critique.');
      expect(plain.revisedAnswer, isEmpty);

      expect(parseDiscussion('   '), isNull);
      expect(
        parseDiscussion('{"reply":"","revised_answer":"No changes needed."}'),
        isNull,
      );
    });
  });

  group('parseVote', () {
    const aliases = {
      'm1': 'm1',
      'm2': 'm2',
      'gemini 2.5 pro': 'm2',
    };

    test('parses ratings, best alias and reason; drops self/unknown', () {
      final draft = parseVote(
        '{"ratings":['
        '{"model":"Gemini 2.5 Pro","score":9,"comment":"Strong final answer."},'
        '{"model":"m1","score":8},'
        '{"model":"m9","score":10},'
        '{"model":"m2","score":4}'
        '],"best":"Gemini 2.5 Pro","reason":"Most complete."}',
        idByAlias: aliases,
        validIds: const {'m2'},
      );
      expect(draft, isNotNull);
      expect(draft!.ratings.length, 1);
      expect(draft.ratings.first.targetId, 'm2');
      expect(draft.ratings.first.score, 9.0);
      expect(draft.ratings.first.comment, 'Strong final answer.');
      expect(draft.bestId, 'm2');
      expect(draft.reason, 'Most complete.');
    });

    test('returns null when there is no JSON', () {
      expect(
        parseVote(
          'Gemini is best.',
          idByAlias: aliases,
          validIds: const {'m2'},
        ),
        isNull,
      );
    });
  });

  group('tallyCouncilVotes', () {
    test('averages final-vote marks, percent = avg × 10, never normalized', () {
      final ids = ['a', 'b', 'c'];
      final voteRatings = [
        _mark('b', 'a', 9.0),
        _mark('b', 'c', 5.0),
        _mark('c', 'a', 8.0),
        _mark('c', 'b', 7.5),
        _mark('a', 'b', 8.5),
        _mark('a', 'c', 6.0),
      ];
      final reviewRatings = [
        _mark('b', 'a', 5.0, round: 'review'),
        _mark('c', 'a', 6.0, round: 'review'),
        _mark('a', 'b', 7.0, round: 'review'),
      ];
      final tallies = tallyCouncilVotes(
        ids: ids,
        voteRatings: voteRatings,
        reviewRatings: reviewRatings,
      );
      expect(tallies.map((t) => t.id), ['a', 'b', 'c']);
      expect(tallies[0].average, 8.5);
      expect(tallies[0].percent, 85.0);
      expect(tallies[0].votes, 2);
      expect(tallies[0].reviews, 2);
      expect(tallies[0].usedReviewFallback, isFalse);
      expect(tallies[0].rank, 1);

      expect(tallies[1].percent, 80.0);
      expect(tallies[1].rank, 2);
      expect(tallies[2].percent, 55.0);
      expect(tallies[2].rank, 3);
      // Sum is 220%, proving percentages are not normalized to 100%.
      expect(tallies.fold<double>(0, (s, t) => s + t.percent), 220.0);
    });

    test('falls back to peer-review average when a model gets no final votes',
        () {
      final tallies = tallyCouncilVotes(
        ids: ['a', 'b'],
        voteRatings: [
          _mark('b', 'a', 9.0),
          _mark('b', 'a', 2.0), // duplicate reviewer is ignored
          _mark('a', 'a', 10.0), // self-rating is ignored
          _mark('a', 'b', 1.0, round: 'review'), // wrong round ignored
        ],
        reviewRatings: [
          _mark('b', 'a', 5.0, round: 'review'),
          _mark('a', 'b', 7.5, round: 'review'),
        ],
      );
      expect(tallies[0].id, 'a');
      expect(tallies[0].percent, 90.0);
      expect(tallies[0].votes, 1);
      expect(tallies[0].reviews, 1);
      expect(tallies[0].reviewAverage, 5.0);
      expect(tallies[0].usedReviewFallback, isFalse);

      expect(tallies[1].id, 'b');
      expect(tallies[1].percent, 75.0);
      expect(tallies[1].votes, 0);
      expect(tallies[1].reviews, 1);
      expect(tallies[1].average, 7.5);
      expect(tallies[1].usedReviewFallback, isTrue);
    });

    test('rounds percentage to one decimal and shares ranks on ties', () {
      final single = tallyCouncilVotes(
        ids: ['x'],
        voteRatings: [_mark('r', 'x', 7.83)],
        reviewRatings: const [],
      );
      expect(single.single.percent, 78.3);

      final tied = tallyCouncilVotes(
        ids: ['a', 'b', 'c'],
        voteRatings: [
          _mark('b', 'a', 7.0),
          _mark('c', 'a', 7.0),
          _mark('a', 'b', 7.0),
          _mark('c', 'b', 7.0),
          _mark('a', 'c', 5.0),
          _mark('b', 'c', 5.0),
        ],
        reviewRatings: const [],
      );
      expect(tied.map((t) => t.id), ['a', 'b', 'c']);
      expect(tied[0].percent, 70.0);
      expect(tied[1].percent, 70.0);
      expect(tied[0].rank, 1);
      expect(tied[1].rank, 1);
      expect(tied[2].percent, 50.0);
      expect(tied[2].rank, 3);
    });

    test('empty ratings produce zero percentages without throwing', () {
      final tallies = tallyCouncilVotes(
        ids: ['a', 'b'],
        voteRatings: const [],
        reviewRatings: const [],
      );
      expect(tallies.length, 2);
      expect(tallies.every((t) => t.percent == 0 && t.average == 0), isTrue);
    });
  });

  // ── Controller end-to-end with a fake cloud stream ──

  group('BestOutputController run', () {
    test('backup finishes an offline model’s current and all later steps',
        () async {
      final fake = _FakeCloud(failProvider: 'openai');
      final c = _controller(fake);
      _seed(c);

      await c.run();

      expect(c.running.value, isFalse);
      expect(c.phase.value, 'done');
      expect(c.stepLabel.value, 'Complete');
      expect(c.finishedAt.value, isNotNull);

      final a = c.participants[0];
      final b = c.participants[1];
      expect(a.id, _a);
      expect(b.id, _b);
      expect(a.name, 'ChatGPT 4o');
      expect(b.name, 'Gemini 2.5 Pro');
      expect(c.helperDisplayName, 'Claude 3.5 Sonnet');

      // Primary openai failed once; the helper carried A through answers,
      // review, debate, vote and final synthesis.
      final openaiCalls =
          fake.calls.where((e) => e.startsWith('openai|')).toList();
      final anthropicCalls =
          fake.calls.where((e) => e.startsWith('anthropic|')).toList();
      final googleCalls =
          fake.calls.where((e) => e.startsWith('google|')).toList();
      expect(openaiCalls, ['openai|answer|$_a']);
      expect(googleCalls.map((e) => e.split('|')[1]),
          unorderedEquals(['answer', 'review', 'discussion', 'vote']));
      expect(
        anthropicCalls.map((e) => e.split('|')[1]),
        unorderedEquals(
            ['answer', 'review', 'discussion', 'vote', 'synthesis']),
      );

      expect(a.usedHelper.value, isTrue);
      expect(a.activePick.provider, 'anthropic');
      expect(b.usedHelper.value, isFalse);
      expect(b.activePick.provider, 'google');
      expect(a.answer.value, contains('Answer part one for $_a.'));
      expect(a.finalAnswer.value, a.answer.value);
      expect(a.revised.value, isFalse);
      expect(b.revised.value, isTrue);
      expect(b.finalAnswer.value,
          'Revised answer for $_b with the missing example.');

      // Helper takeover is visible in the activity feed.
      final helperEvents =
          c.events.where((e) => e.kind == 'helper').toList();
      expect(helperEvents, isNotEmpty);
      expect(
        helperEvents.any((e) =>
            e.text.contains('ChatGPT 4o failed') &&
            e.text.contains('Claude 3.5 Sonnet')),
        isTrue,
      );
      expect(c.events.where((e) => e.kind == 'error'), isEmpty);

      // Every peer-review and vote mark from A is flagged viaHelper.
      expect(c.ratings.length, 4);
      final aMarks = c.ratings.where((r) => r.reviewerId == _a);
      expect(aMarks.length, 2);
      expect(aMarks.every((r) => r.viaHelper), isTrue);
      final bMarks = c.ratings.where((r) => r.reviewerId == _b);
      expect(bMarks.length, 2);
      expect(bMarks.every((r) => !r.viaHelper), isTrue);

      // Peer vote shares: A 9.5 -> 95.0%, B 8.0 -> 80.0% (not normalized).
      expect(c.winnerId.value, _a);
      expect(c.votes.length, 2);
      expect(c.votes[0].id, _a);
      expect(c.votes[0].percent, 95.0);
      expect(c.votes[0].rank, 1);
      expect(c.votes[0].votes, 1);
      expect(c.votes[1].id, _b);
      expect(c.votes[1].percent, 80.0);
      expect(c.votes[1].rank, 2);

      expect(c.finalById.value, _a);
      expect(c.finalByLabel.value, 'ChatGPT 4o (backup: Claude 3.5 Sonnet)');
      expect(c.finalText.value, '# Consensus\nMerged final answer for $_a.');
      expect(c.finalDone.value, isTrue);
      expect(c.finalNote.value, contains('Synthesized by ChatGPT 4o'));
    });

    test('backup also takes over when a model returns unusable JSON', () async {
      final fake = _FakeCloud(invalidReviewProvider: 'openai');
      final c = _controller(fake);
      _seed(c);

      await c.run();

      expect(c.phase.value, 'done');
      final a = c.participants[0];
      final b = c.participants[1];

      // OpenAI answered fine, then returned invalid review JSON twice;
      // the helper took over from the review step onward.
      final openaiCalls =
          fake.calls.where((e) => e.startsWith('openai|')).toList();
      expect(openaiCalls, [
        'openai|answer|$_a',
        'openai|review|$_a',
        'openai|review|$_a',
      ]);
      final anthropicCalls =
          fake.calls.where((e) => e.startsWith('anthropic|')).toList();
      expect(
        anthropicCalls.map((e) => e.split('|')[1]),
        unorderedEquals(['review', 'discussion', 'vote', 'synthesis']),
      );
      expect(
        fake.calls
            .where((e) => e.startsWith('google|'))
            .map((e) => e.split('|')[1]),
        unorderedEquals(['answer', 'review', 'discussion', 'vote']),
      );

      expect(a.usedHelper.value, isTrue);
      expect(a.activePick.provider, 'anthropic');
      expect(b.usedHelper.value, isFalse);

      final helperEvents =
          c.events.where((e) => e.kind == 'helper').toList();
      expect(
        helperEvents.any((e) =>
            e.text.contains('ChatGPT 4o returned an unusable reply') &&
            e.text.contains('Claude 3.5 Sonnet')),
        isTrue,
      );
      expect(c.events.where((e) => e.kind == 'error'), isEmpty);

      expect(c.ratings.length, 4);
      expect(c.ratings.where((r) => r.reviewerId == _a).every((r) => r.viaHelper),
          isTrue);

      expect(c.winnerId.value, _a);
      expect(c.votes[0].percent, 95.0);
      expect(c.votes[1].percent, 80.0);
      expect(c.finalById.value, _a);
      expect(c.finalByLabel.value, 'ChatGPT 4o (backup: Claude 3.5 Sonnet)');
      expect(c.finalText.value, '# Consensus\nMerged final answer for $_a.');
      expect(c.finalDone.value, isTrue);
    });

    test('clearResults resets run output but keeps setup selections', () async {
      final fake = _FakeCloud();
      final c = _controller(fake);
      _seed(c);

      await c.run();
      expect(c.participants, isNotEmpty);
      expect(c.runDurationLabel, isNotEmpty);

      c.clearResults();

      expect(c.participants, isEmpty);
      expect(c.ratings, isEmpty);
      expect(c.votes, isEmpty);
      expect(c.events, isEmpty);
      expect(c.flows, isEmpty);
      expect(c.finalText.value, isEmpty);
      expect(c.finalDone.value, isFalse);
      expect(c.winnerId.value, isEmpty);
      expect(c.phase.value, 'idle');
      expect(c.stepLabel.value, isEmpty);
      expect(c.startedAt.value, isNull);
      expect(c.finishedAt.value, isNull);
      expect(c.runDurationLabel, isEmpty);
      expect(c.picks.length, 2);
      expect(c.helperPick.value, isNotNull);
      expect(c.prompt.value, 'Explain why the sky is blue.');
      expect(c.canRun, isTrue);
    });

    test('stop cancels a hung stream immediately', () async {
      final fake = _FakeCloud(hangProvider: 'google');
      final c = _controller(fake);
      _seed(c);

      final runFuture = c.run();
      await fake.hangStarted.future.timeout(const Duration(seconds: 2));
      c.stop();
      await runFuture.timeout(const Duration(seconds: 2));

      expect(c.running.value, isFalse);
      expect(c.phase.value, 'stopped');
      expect(c.stepLabel.value, 'Stopped');
      expect(c.participants[1].status.value, 'stopped');
      expect(c.runDurationLabel, isNotEmpty);
    });
  });
}

BestOutputController _controller(_FakeCloud fake) {
  return BestOutputController(
    providerCheck: (_) => true,
    streamCall: fake.stream,
    pause: (_) async {},
  );
}

void _seed(BestOutputController c) {
  c.picks
    ..clear()
    ..addAll(const [
      BestOutputPick(provider: 'openai', model: 'gpt-4o'),
      BestOutputPick(provider: 'google', model: 'gemini-2.5-pro'),
    ]);
  c.helperPick.value =
      const BestOutputPick(provider: 'anthropic', model: 'claude-3.5-sonnet');
  c.prompt.value = 'Explain why the sky is blue.';
  expect(c.canRun, isTrue);
}

const String _a = 'openai::gpt-4o';
const String _b = 'google::gemini-2.5-pro';

class _FakeCloud {
  final String? failProvider;
  final String? invalidReviewProvider;
  final String? hangProvider;
  final List<String> calls = [];
  final Completer<void> hangStarted = Completer<void>();

  _FakeCloud({
    this.failProvider,
    this.invalidReviewProvider,
    this.hangProvider,
  });

  Stream<String> stream({
    required String provider,
    required String model,
    required List<Map<String, String>> messages,
    double? temperature,
    int? maxTokens,
  }) async* {
    final sys = messages.firstWhere((m) => m['role'] == 'system')['content'] ?? '';
    final phase = _phaseOf(sys);
    final who = _whoOf(sys);
    calls.add('$provider|$phase|$who');

    if (failProvider == provider) {
      throw Exception('Provider $provider is offline (401).');
    }

    if (hangProvider == provider && phase == 'answer') {
      if (!hangStarted.isCompleted) hangStarted.complete();
      await Completer<void>().future;
    }

    if (phase == 'answer') {
      yield 'Answer part one for $who. ';
      yield 'Part two for $who.';
      return;
    }
    if (phase == 'review') {
      if (invalidReviewProvider == provider) {
        yield 'Honestly both answers seem pretty good to me!';
        return;
      }
      final target = who == _a ? _b : _a;
      final score = who == _a ? 8.0 : 7.0;
      final critique = who == _a
          ? 'Gemini, your answer is clear and complete.'
          : 'ChatGPT, your answer lacks a concrete example.';
      yield '```json\n{"ratings":[{"model":"$target","score":$score,'
          '"stance":"agree","critique":"$critique"}]}\n```';
      return;
    }
    if (phase == 'discussion') {
      final revised = who == _b;
      final reply = who == _a
          ? 'Gemini, your critique is noted but my answer stands.'
          : 'ChatGPT, I added the missing concrete example.';
      final revisedText = revised
          ? 'Revised answer for $who with the missing example.'
          : '';
      yield '{"reply":"$reply","revised_answer":"$revisedText"}';
      return;
    }
    if (phase == 'vote') {
      final target = who == _a ? _b : _a;
      final score = who == _a ? 8.0 : 9.5;
      final best = who == _a ? _b : _a;
      yield '{"ratings":[{"model":"$target","score":$score,'
          '"comment":"$target is strong."}],"best":"$best",'
          '"reason":"Best overall."}';
      return;
    }
    if (phase == 'synthesis') {
      yield '# Consensus\n';
      yield 'Merged final answer for $who.';
      return;
    }
    throw StateError('Unhandled phase $phase');
  }

  String _phaseOf(String sys) {
    if (sys.contains('highest-rated model in a council')) return 'synthesis';
    if (sys.contains('live council debate')) return 'discussion';
    if (sys.contains('casting the final vote')) return 'vote';
    if (sys.contains('exacting peer reviewer')) return 'review';
    if (sys.contains('peer-review council')) return 'answer';
    return 'unknown';
  }

  String _whoOf(String sys) {
    final backup = RegExp(r'backup model for .*? \(([^)]+)\) in this council')
        .firstMatch(sys);
    if (backup != null) return backup.group(1)!;
    final primary = RegExp(r'You are .*? \(([^)]+)\), one of').firstMatch(sys);
    if (primary != null) return primary.group(1)!;
    return '';
  }
}
