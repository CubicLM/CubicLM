part of '../typing_speed_service.dart';

/// Local record book for the typing race (one JSON file, app-private).
///
/// Keeps every valid run (capped) so the screen can show the best car, the
/// lowest car and the past car. Corrupt files degrade to an empty book
/// instead of throwing — a broken record must never break the tool.
class TypingSpeedStore {
  /// Test hook: explicit root instead of the platform documents directory.
  final Directory? rootOverride;

  TypingSpeedStore({this.rootOverride});

  static const int maxRecords = 200;

  Future<Directory> _root() async {
    if (rootOverride != null) {
      final dir = rootOverride!;
      if (!await dir.exists()) await dir.create(recursive: true);
      return dir;
    }
    await AppStorage.ensureMigrated();
    return AppStorage.feature('Typing Speed');
  }

  Future<File> _file() async {
    final dir = await _root();
    return File('${dir.path}${Platform.pathSeparator}records.json');
  }

  Future<TypingRecordBook> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) return TypingRecordBook.empty;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! List) return TypingRecordBook.empty;
      final out = <TypingRecord>[];
      for (final raw in decoded.whereType<Map>()) {
        final rec = TypingRecord.fromMap(Map<String, dynamic>.from(raw));
        if (rec != null) out.add(rec);
      }
      out.sort((a, b) => a.at.compareTo(b.at));
      return TypingRecordBook(out);
    } catch (_) {
      return TypingRecordBook.empty;
    }
  }

  /// Appends [record] and returns the updated book (oldest → newest).
  Future<TypingRecordBook> add(TypingRecord record) async {
    final book = await load();
    final next = <TypingRecord>[...book.records, record];
    if (next.length > maxRecords) {
      next.removeRange(0, next.length - maxRecords);
    }
    try {
      final file = await _file();
      await file.writeAsString(jsonEncode([for (final r in next) r.toMap()]));
    } catch (_) {
      // Persistence is best-effort; the in-memory book still updates.
    }
    return TypingRecordBook(next);
  }

  Future<void> clear() async {
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}
