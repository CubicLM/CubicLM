/// CubicSlide Maker — deck persistence.
///
/// One JSON file per deck in app-private storage: topic + theme + every
/// slide (structure via [Slide.toMap], photo bytes base64 — `toMap` itself
/// never carries bytes). Decks reopen from the home gallery after an app
/// restart, mirroring CubicWeb/CubicApp project stores.
library;

import 'dart:convert';
import 'dart:io';

import 'package:get/get.dart';

import '../utils/slide_deck.dart';
import 'app_storage.dart';

/// A saved deck's metadata + full content.
class SavedSlideDeck {
  final String id;
  String name;
  DateTime updatedAt;
  String body; // 'outline' | 'direct' | 'template' | 'import' (provenance)
  String aspectName; // Fluid | Traditional (16:9) | Tall (4:3)
  SlideDeckTheme theme;
  List<Slide> slides;

  SavedSlideDeck({
    required this.id,
    required this.name,
    required this.updatedAt,
    this.body = 'outline',
    this.aspectName = 'Traditional (16:9)',
    required this.theme,
    required this.slides,
  });

  int get slideCount => slides.length;
}

class SlideDeckStore extends GetxService {
  /// Test hook: explicit root instead of the platform documents directory.
  final Directory? rootOverride;

  SlideDeckStore({this.rootOverride});

  Future<SlideDeckStore> init() async => this;

  Future<Directory> _root() async {
    Directory base;
    if (rootOverride != null) {
      base = rootOverride!;
    } else {
      await AppStorage.ensureMigrated();
      base = await AppStorage.slideDecks();
    }
    final dir = base;
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<File> _fileFor(String id) async =>
      File('${(await _root()).path}/$id.json');

  Map<String, dynamic> _encode(SavedSlideDeck d) => {
        'id': d.id,
        'name': d.name,
        'updatedAt': d.updatedAt.toIso8601String(),
        'body': d.body,
        'aspectName': d.aspectName,
        'theme': d.theme.toMap(),
        'slides': [
          for (final s in d.slides)
            {
              ...s.toMap(),
              if (s.imageBytes != null && s.imageBytes!.isNotEmpty)
                'imageBytesB64': base64Encode(s.imageBytes!),
            },
        ],
      };

  SavedSlideDeck _decode(Map<String, dynamic> json) {
    final slides = <Slide>[];
    final rawSlides = json['slides'];
    if (rawSlides is List) {
      for (final r in rawSlides.whereType<Map>()) {
        final slide = Slide.fromMap(r);
        final b64 = r['imageBytesB64'];
        if (b64 is String && b64.isNotEmpty) {
          try {
            slide.imageBytes = base64Decode(b64);
          } catch (_) {}
        }
        slides.add(slide);
      }
    }
    return SavedSlideDeck(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Untitled deck').toString(),
      updatedAt: DateTime.tryParse((json['updatedAt'] ?? '').toString()) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      body: (json['body'] ?? 'outline').toString(),
      aspectName: (json['aspectName'] ?? 'Traditional (16:9)').toString(),
      theme: json['theme'] is Map
          ? SlideDeckTheme.fromMap(Map<String, dynamic>.from(json['theme'] as Map))
          : SlideThemePresets.all.first,
      slides: slides,
    );
  }

  /// All saved decks, newest first. Corrupt files are skipped.
  Future<List<SavedSlideDeck>> listDecks() async {
    final dir = await _root();
    final out = <SavedSlideDeck>[];
    await for (final entity in dir.list()) {
      if (entity is! File || !entity.path.endsWith('.json')) continue;
      try {
        final decoded = jsonDecode(await entity.readAsString());
        if (decoded is! Map) continue;
        final deck = _decode(Map<String, dynamic>.from(decoded));
        if (deck.id.isEmpty || deck.slides.isEmpty) continue;
        out.add(deck);
      } catch (_) {
        // One broken file must not hide the other decks.
      }
    }
    out.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return out;
  }

  Future<void> save(SavedSlideDeck deck) async {
    deck.updatedAt = DateTime.now();
    final file = await _fileFor(deck.id);
    await file.writeAsString(jsonEncode(_encode(deck)));
  }

  Future<void> delete(String id) async {
    try {
      final file = await _fileFor(id);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  // ── Brand kits (user-saved custom themes) ───────────────────────────

  Future<File> _themesFile() async =>
      File('${(await _root()).path}/custom_themes.json');

  /// User-saved themes (Brand Kits), oldest first. Corrupt data → empty.
  Future<List<SlideDeckTheme>> listThemes() async {
    try {
      final file = await _themesFile();
      if (!await file.exists()) return <SlideDeckTheme>[];
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! List) return <SlideDeckTheme>[];
      return [
        for (final e in decoded.whereType<Map>())
          SlideDeckTheme.fromMap(Map<String, dynamic>.from(e)),
      ];
    } catch (_) {
      return <SlideDeckTheme>[];
    }
  }

  /// Saves [theme] by name (replaces an existing kit with the same name).
  Future<void> saveTheme(SlideDeckTheme theme) async {
    final themes = await listThemes();
    themes.removeWhere((t) => t.name == theme.name);
    themes.add(theme);
    final file = await _themesFile();
    await file.writeAsString(
        jsonEncode([for (final t in themes) t.toMap()]));
  }

  Future<void> deleteTheme(String name) async {
    final themes = await listThemes();
    themes.removeWhere((t) => t.name == name);
    final file = await _themesFile();
    await file.writeAsString(
        jsonEncode([for (final t in themes) t.toMap()]));
  }
}
