import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart' show Color;
import 'package:get/get.dart';

import '../services/app_log_service.dart';
import '../services/cloud_service.dart';
import '../services/hive_service.dart';
import '../utils/best_output_engine.dart';
import 'cloud_model_controller.dart';

part 'best_output/best_output_calls.dart';
part 'best_output/best_output_finish.dart';
part 'best_output/best_output_models.dart';
part 'best_output/best_output_persistence.dart';
part 'best_output/best_output_rounds.dart';
part 'best_output/best_output_setup.dart';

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
