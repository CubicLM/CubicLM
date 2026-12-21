part of 'best_output_engine.dart';

/// One model's answer (or final answer) as shown to the other models.
class CouncilAnswerRef {
  final String id;
  final String name;
  final String answer;

  const CouncilAnswerRef({
    required this.id,
    required this.name,
    required this.answer,
  });
}

/// One named critique shown back to the model being critiqued.
class CouncilCritiqueRef {
  final String reviewerId;
  final String reviewerName;
  final double score;
  final String stance;
  final String comment;

  const CouncilCritiqueRef({
    required this.reviewerId,
    required this.reviewerName,
    required this.score,
    required this.stance,
    required this.comment,
  });
}

/// A single peer mark: reviewer -> target, score 0..10.
///
/// [round] is `'review'` (after first answers) or `'vote'` (final vote).
class CouncilRating {
  final String reviewerId;
  final String targetId;
  final double score;
  final String stance; // agree | partial | disagree | ''
  final String comment;
  final String round;
  final bool viaHelper;

  const CouncilRating({
    required this.reviewerId,
    required this.targetId,
    required this.score,
    this.stance = '',
    this.comment = '',
    required this.round,
    this.viaHelper = false,
  });
}

/// Aggregated peer result for one model, used for the vote-share bars.
class CouncilTally {
  final String id;

  /// Average score 0..10 from the final vote (or peer review fallback).
  final double average;

  /// [average] * 10, rounded to one decimal. Not normalized across models.
  final double percent;
  final int votes;
  final int reviews;
  final double reviewAverage;
  final bool usedReviewFallback;
  final int rank;

  const CouncilTally({
    required this.id,
    required this.average,
    required this.percent,
    required this.votes,
    required this.reviews,
    required this.reviewAverage,
    required this.usedReviewFallback,
    required this.rank,
  });
}

class CouncilRatingDraft {
  final String targetId;
  final double score;
  final String stance;
  final String comment;

  const CouncilRatingDraft({
    required this.targetId,
    required this.score,
    this.stance = '',
    this.comment = '',
  });
}

class CouncilDiscussionDraft {
  final String reply;
  final String revisedAnswer;

  const CouncilDiscussionDraft({
    required this.reply,
    required this.revisedAnswer,
  });
}

class CouncilVoteDraft {
  final List<CouncilRatingDraft> ratings;
  final String bestId;
  final String reason;

  const CouncilVoteDraft({
    required this.ratings,
    required this.bestId,
    required this.reason,
  });
}

// ── Council names ──

