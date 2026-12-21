import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import '../controllers/settings_controller.dart';
import '../services/app_log_service.dart';
import '../services/cloud_service.dart';
import '../services/cubicdata/controller.dart';
import '../services/cubicdata/models.dart';
import '../services/document_extractor_service.dart';
import '../services/inference_service.dart';
import '../services/local_image_service.dart';
import '../services/documents/pdf_ops.dart';
import '../services/slide_deck_store.dart';
import '../services/stock_image_service.dart';
import '../services/web_fetch_service.dart';
import '../utils/app_snackbar.dart';
import '../utils/export_file.dart';
import '../utils/prompt_export.dart';
import '../utils/slide_deck.dart';
import '../utils/slide_pptx.dart';
import '../utils/slide_pdf.dart';
import '../utils/slide_design.dart';

part 'slides/slide_deck_generate.dart';
part 'slides/slide_deck_edit.dart';
part 'slides/slide_deck_export.dart';

/// Slide Maker: AI generates a structured deck from a topic.
class SlideDeckController extends GetxController {
  static const styles = [
    'Professional',
    'Playful',
    'Minimal',
    'Story-like',
    'Academic',
    'Creative',
    'Data-driven',
    'Pitch Deck',
  ];
  static const visualStyles = [
    'Professional',
    'Photorealistic',
    'Flat Vector',
    '3D Glossy',
    'Minimalist',
    'Cyberpunk',
    'Hand-drawn',
    'Vintage',
  ];
  static const minSlides = 3;
  static const maxSlides = 20;

  final topic = ''.obs;
  final style = 'Professional'.obs;
  final visualStyle = 'Professional'.obs;
  final audience = ''.obs;
  final slideCount = 6.obs;
  final slides = <Slide>[].obs;
  final outline = <SlideOutline>[].obs;
  final theme = SlideDeckTheme(
    name: 'Modern Terracotta',
    primaryColor: '#d97757',
    secondaryColor: '#4ade80',
    backgroundColor: '#14141c',
    textColor: '#f2f0ea',
    accentColor: '#d97757',
    fontHeading: 'Plus Jakarta Sans',
    fontBody: 'Plus Jakarta Sans',
  ).obs;

  /// Canvas size (Gamma Page Setup parity): Fluid = auto-height docs/web
  /// with a 16:9 slide canvas, Traditional = fixed 16:9, Tall = fixed 4:3.
  /// Chosen BEFORE generation; exports follow the same size.
  static const aspectOptions = ['Fluid', 'Traditional (16:9)', 'Tall (4:3)'];
  final aspectName = 'Traditional (16:9)'.obs;
  RxDouble get aspect =>
      aspectName.value == 'Tall (4:3)' ? _aspect43 : _aspect169;
  final _aspect169 = (16 / 9).obs;
  final _aspect43 = (4 / 3).obs;

  /// How much text each card carries (Gamma "Amount of text"). Drives both
  /// the generation prompts and the design-pass budgets/audit thresholds.
  static const textAmounts = ['Minimal', 'Concise', 'Detailed', 'Extensive'];
  final textAmount = 'Concise'.obs;

  /// Image resolution strategy: auto (stock → SD → designed placeholder),
  /// ai (SD only), none (no imagery).
  static const imageModes = ['Auto', 'AI image', 'None'];
  final imageMode = 'Auto'.obs;

  /// Gamma-style staged generation progress ("Card 3 of 8…").
  final genStage = ''.obs;

  final generating = false.obs;
  final showingOutline = false.obs;
  final useResearch = false.obs;
  final selectedDataSheetId = RxnString();
  final sourceFile = Rxn<File>();
  final inputImage = Rxn<File>();
  final stockImageBusyIndex = (-1).obs;

  final regenIndex = (-1).obs; // -1 = whole deck, else slide index
  final imageBusyIndex = (-1).obs;
  final lastError = RxnString();

  // ── Persistence (recent decks survive restarts) ─────────────────────
  final recentDecks = <SavedSlideDeck>[].obs;

  /// User-saved Brand Kits (custom themes with palette, fonts, logo).
  final customThemes = <SlideDeckTheme>[].obs;

  /// Linked CSV file for the imported chart slide (refresh re-reads it).
  final csvChartPath = RxnString();
  int _csvChartIndex = -1;
  String? _deckId;
  String _deckBody = 'outline';
  Worker? _persistWorker;

  SlideDeckStore get _deckStore => Get.isRegistered<SlideDeckStore>()
      ? Get.find<SlideDeckStore>()
      : Get.put(SlideDeckStore());

  @override
  void onInit() {
    super.onInit();
    _loadRecentDecks();
    _loadCustomThemes();
    // Debounced autosave: generation, edits, restyles and image fills all
    // land on disk ~1s after the last change (crash-safe partial decks).
    _persistWorker = debounce(slides, (_) => _persistDeck(),
        time: const Duration(milliseconds: 900));
  }

  @override
  void onClose() {
    _persistWorker?.dispose();
    super.onClose();
  }

  Future<void> _loadRecentDecks() async {
    try {
      recentDecks.assignAll(await _deckStore.listDecks());
    } catch (_) {}
  }

  Future<void> _loadCustomThemes() async {
    try {
      customThemes.assignAll(await _deckStore.listThemes());
    } catch (_) {}
  }

  /// Saves the current look (palette + fonts + tokens + logo) as a named
  /// Brand Kit that survives restarts.
  Future<void> saveCurrentThemeAsBrandKit(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final kit = theme.value.copyWith(name: trimmed);
    try {
      await _deckStore.saveTheme(kit);
      customThemes.removeWhere((t) => t.name == trimmed);
      customThemes.add(kit);
    } catch (_) {}
  }

  /// Applies a Brand Kit; when the kit carries no logo, the current
  /// deck logo survives (same rule as theme presets).
  void applyBrandTheme(SlideDeckTheme kit) {
    theme.value = kit.logoBytes == null
        ? kit.copyWith(logoBytes: theme.value.logoBytes)
        : kit;
  }

  Future<void> deleteBrandTheme(String name) async {
    await _deckStore.deleteTheme(name);
    customThemes.removeWhere((t) => t.name == name);
  }

  Future<void> _persistDeck() async {
    if (slides.isEmpty) return;
    final id = _deckId ??=
        'deck_${DateTime.now().millisecondsSinceEpoch}';
    final deck = SavedSlideDeck(
      id: id,
      name: _deckTitle,
      updatedAt: DateTime.now(),
      body: _deckBody,
      aspectName: aspectName.value,
      theme: theme.value,
      slides: slides.toList(),
    );
    try {
      await _deckStore.save(deck);
      recentDecks.removeWhere((e) => e.id == id);
      recentDecks.insert(0, deck);
    } catch (_) {}
  }

  bool get hasDeck => slides.isNotEmpty;

  void setCount(int v) {
    slideCount.value = v.clamp(minSlides, maxSlides);
  }

  void setSourceFile(File? f) {
    sourceFile.value = f;
  }

  void setAspect(String name) {
    if (SlideDeckController.aspectOptions.contains(name)) {
      aspectName.value = name;
    }
  }



  static const templates = SlideDeckControllerTemplates.templates;

}
