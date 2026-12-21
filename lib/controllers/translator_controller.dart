import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../services/cloud_service.dart';
import '../services/document_extractor_service.dart';
import '../services/hive_service.dart';
import '../services/inference_service.dart';
import '../services/tts_service.dart';
import 'home_controller.dart';
import 'model_controller.dart';
import 'settings_controller.dart';

part 'translator/translator_languages.dart';
part 'translator/translator_prompt.dart';
part 'translator/translator_history.dart';
part 'translator/translator_actions.dart';

/// On-device translator state (CubicTranslator).
/// Uses the loaded local GGUF model (e.g. Qwen2.5-0.5B-Instruct) through
/// [InferenceService.generate] with a strict translation prompt — or, when
/// the app is in cloud mode (same global switch as chat, see
/// SettingsController.inferenceMode), the configured cloud provider via
/// [CloudService.sendMessage]. Model switching goes through the shared
/// `showModelSwitcherSheet`, exactly like the chat composer pill.
///
/// Split for easy handling (one responsibility per file):
///   translator_languages.dart → language catalog
///   translator_prompt.dart    → prompt builder + output cleanup + chunking
///   translator_history.dart   → history/favorites/persistence
///   translator_actions.dart   → translate/stop/swap/voice/OCR/document
class TranslatorController extends GetxController {
  static const maxInputChars = 2000;

  /// Kept for call-site compatibility (backed by translator_languages.dart).
  static List<TranslatorLanguage> get languages => translatorLanguages;
  static String labelOf(String id) => translatorLabelOf(id);

  final inputCtrl = TextEditingController();
  final inputText = ''.obs;
  final sourceId = 'auto'.obs;
  final targetId = 'en'.obs;
  final output = ''.obs;
  final translating = false.obs;
  final error = ''.obs;

  /// Script-detected source language (for source == 'auto').
  final detectedId = ''.obs;

  /// Tone chip selection ('natural' | 'formal' | 'casual' | …).
  final toneId = 'natural'.obs;

  /// Auto-translate while typing (debounced) — user-toggleable.
  final autoTranslate = true.obs;

  /// Microphone listening state for voice input.
  final isListening = false.obs;

  /// Recent translations (newest first, capped) + starred favorites.
  final history = <TranslatorHistoryItem>[].obs;
  final favorites = <TranslatorHistoryItem>[].obs;

  /// Recently used language ids for the picker shortcuts (max 5).
  final recentLangIds = <String>[].obs;

  Timer? _autoTimer;

  /// Monotonic generation id: bumping it invalidates in-flight results
  /// (stop / supersede) so stale tokens never overwrite fresh output.
  int _generationSeq = 0;

  /// True while programmatically loading an entry (suppress auto-fire).
  bool suppressAuto = false;

  final stt.SpeechToText _speech = stt.SpeechToText();
  String _voiceBaseText = '';

  InferenceService get _inference {
    try {
      return Get.find<InferenceService>();
    } catch (_) {
      throw StateError('InferenceService not registered');
    }
  }

  HiveService? get hiveSafe {
    try {
      return Get.find<HiveService>();
    } catch (_) {
      return null;
    }
  }

  SettingsController? get _settings {
    try {
      return Get.find<SettingsController>();
    } catch (_) {
      return null;
    }
  }

  CloudService? get _cloud {
    try {
      return Get.find<CloudService>();
    } catch (_) {
      return null;
    }
  }

  @override
  void onInit() {
    super.onInit();
    // Default target = device language when supported, else English.
    try {
      final code = Get.locale?.languageCode ?? '';
      if (translatorLanguages.any((l) => l.id == code)) {
        targetId.value = code;
      }
    } catch (_) {}
    loadPersistedState();
    inputCtrl.addListener(() {
      var v = inputCtrl.text;
      if (v.length > maxInputChars) {
        v = v.substring(0, maxInputChars);
        inputCtrl.value = TextEditingValue(
          text: v,
          selection: TextSelection.collapsed(offset: v.length),
        );
      }
      inputText.value = v;
      detectedId.value = detectScriptLanguageId(v) ?? '';
      if (v.trim().isEmpty) {
        output.value = '';
        error.value = '';
      }
      scheduleAutoTranslate();
    });
  }

  @override
  void onClose() {
    _autoTimer?.cancel();
    _generationSeq++;
    try {
      _speech.stop();
    } catch (_) {}
    inputCtrl.dispose();
    super.onClose();
  }

  bool get canTranslate =>
      inputText.value.trim().isNotEmpty && !translating.value;

  bool get modelReady {
    try {
      return _inference.isModelLoaded.value;
    } catch (_) {
      return false;
    }
  }

  String get loadedModelName {
    try {
      return _inference.loadedModelName.value;
    } catch (_) {
      return '';
    }
  }

  // ── Cloud / local mode (shared global switch with chat) ────────────

  bool get isCloudMode => _settings?.inferenceMode.value == 'cloud';

  bool get cloudReady {
    try {
      return _cloud?.isReadyForGeneration ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Ready in whichever mode is active.
  bool get activeModelReady => isCloudMode ? cloudReady : modelReady;

  String get activeModelName {
    if (isCloudMode) {
      final name = _settings?.selectedCloudModelName.trim() ?? '';
      return name.isEmpty ? 'Cloud model' : name;
    }
    return loadedModelName;
  }

  /// Warning when the loaded local model is likely bad at translation
  /// (code-specialist or tiny) — mirrors the model-notice guidance.
  String? get modelSuitabilityWarning {
    if (isCloudMode) return null;
    final name = loadedModelName.toLowerCase();
    if (name.isEmpty) return null;
    if (name.contains('code') ||
        name.contains('starcoder') ||
        name.contains('codellama') ||
        name.contains('deepseek-coder')) {
      return 'Code-focused model — translation quality may be poor. '
          'An all-language instruct model works better.';
    }
    if (name.contains('0.5b') || name.contains('0-5b')) {
      return 'Very small model — expect rough translations. '
          'A 1.5B+ instruct model is recommended.';
    }
    return null;
  }

  /// Source language actually used: explicit pick, else detected script,
  /// else 'auto' (the prompt asks the model to detect it).
  String get effectiveSourceId {
    if (sourceId.value != 'auto') return sourceId.value;
    return detectedId.value.isNotEmpty ? detectedId.value : 'auto';
  }

  bool get canSwap =>
      sourceId.value != 'auto' || detectedId.value.isNotEmpty;

  bool get isSameLanguage {
    final eff = effectiveSourceId;
    return eff != 'auto' && eff == targetId.value;
  }

  bool get isRtlLanguageIds =>
      translatorIsRtl(targetId.value) ||
      translatorIsRtl(effectiveSourceId);
}
