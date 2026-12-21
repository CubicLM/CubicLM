part of 'best_output_engine.dart';

double _mean(Iterable<double> values) {
  var sum = 0.0;
  var n = 0;
  for (final v in values) {
    sum += v;
    n++;
  }
  return n == 0 ? 0.0 : sum / n;
}

/// Aggregate peer marks into per-model percentages.
///
/// * Final-vote ratings win. If a model received no final votes, its peer
///   review average is used (flagged with [CouncilTally.usedReviewFallback]).
/// * Percentage = average score × 10, rounded to one decimal. Percentages
///   are per-model ratings, NOT normalized to 100% across the council.
/// * Sorted best first; equal percentages share a competition rank.
List<CouncilTally> tallyCouncilVotes({
  required List<String> ids,
  required List<CouncilRating> voteRatings,
  required List<CouncilRating> reviewRatings,
}) {
  final rows = <String, ({
    double average,
    double percent,
    int votes,
    int reviews,
    double reviewAverage,
    bool usedReviewFallback,
  })>{};
  for (final id in ids) {
    final voteByReviewer = <String, CouncilRating>{};
    for (final r in voteRatings) {
      if (r.round == 'vote' && r.targetId == id && r.reviewerId != id) {
        voteByReviewer.putIfAbsent(r.reviewerId, () => r);
      }
    }
    final reviewByReviewer = <String, CouncilRating>{};
    for (final r in reviewRatings) {
      if (r.round == 'review' && r.targetId == id && r.reviewerId != id) {
        reviewByReviewer.putIfAbsent(r.reviewerId, () => r);
      }
    }
    final vList = voteByReviewer.values.toList();
    final rList = reviewByReviewer.values.toList();
    final reviewAverage = _mean(rList.map((r) => r.score));
    final usedReviewFallback = vList.isEmpty && rList.isNotEmpty;
    final average = vList.isNotEmpty
        ? _mean(vList.map((r) => r.score))
        : (rList.isNotEmpty ? reviewAverage : 0.0);
    final percent = double.parse((average * 10).toStringAsFixed(1));
    rows[id] = (
      average: average,
      percent: percent,
      votes: vList.length,
      reviews: rList.length,
      reviewAverage: reviewAverage,
      usedReviewFallback: usedReviewFallback,
    );
  }
  final orderIndex = <String, int>{
    for (var i = 0; i < ids.length; i++) ids[i]: i,
  };
  final sorted = ids.toList()
    ..sort((a, b) {
      final ra = rows[a]!;
      final rb = rows[b]!;
      final c = rb.percent.compareTo(ra.percent);
      if (c != 0) return c;
      final c2 = rb.reviewAverage.compareTo(ra.reviewAverage);
      if (c2 != 0) return c2;
      final c3 = rb.votes.compareTo(ra.votes);
      if (c3 != 0) return c3;
      return (orderIndex[a] ?? 0).compareTo(orderIndex[b] ?? 0);
    });
  final out = <CouncilTally>[];
  double? prevPercent;
  var rank = 0;
  for (var i = 0; i < sorted.length; i++) {
    final id = sorted[i];
    final row = rows[id]!;
    if (prevPercent == null || row.percent != prevPercent) {
      rank = i + 1;
      prevPercent = row.percent;
    }
    out.add(CouncilTally(
      id: id,
      average: row.average,
      percent: row.percent,
      votes: row.votes,
      reviews: row.reviews,
      reviewAverage: row.reviewAverage,
      usedReviewFallback: row.usedReviewFallback,
      rank: rank,
    ));
  }
  return out;
}
