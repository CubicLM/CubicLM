part of '../best_output_controller.dart';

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
