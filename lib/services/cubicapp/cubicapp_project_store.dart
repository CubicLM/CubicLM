/// CubicApp Builder — project persistence.
///
/// Every generated/starter Android project is stored as one JSON document in
/// app-private storage, so leaving the builder never loses work and the
/// template gallery can offer recent projects (same idea as CubicWeb).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:get/get.dart';

import '../app_storage.dart';

/// One saved Android project (identity + every source file).
class CubicAppProject {
  final String id;
  String name;
  String appId;
  String templateId;
  DateTime updatedAt;
  Map<String, String> files;

  CubicAppProject({
    required this.id,
    required this.name,
    required this.appId,
    required this.templateId,
    required this.updatedAt,
    required this.files,
  });

  int get fileCount => files.length;

  String? get mainActivityPath {
    for (final path in files.keys) {
      if (path.endsWith('/MainActivity.kt') ||
          path.endsWith('MainActivity.java')) {
        return path;
      }
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'appId': appId,
        'templateId': templateId,
        'updatedAt': updatedAt.toIso8601String(),
        'files': files,
      };

  static CubicAppProject fromJson(Map<String, dynamic> json) {
    final rawFiles = json['files'];
    final files = <String, String>{};
    if (rawFiles is Map) {
      for (final entry in rawFiles.entries) {
        files[entry.key.toString()] = entry.value?.toString() ?? '';
      }
    }
    return CubicAppProject(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Android App').toString(),
      appId: (json['appId'] ?? 'com.cubicapp.app').toString(),
      templateId: (json['templateId'] ?? 'blank').toString(),
      updatedAt: DateTime.tryParse((json['updatedAt'] ?? '').toString()) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      files: files,
    );
  }
}

class CubicAppProjectStore extends GetxService {
  /// Test hook: when set, projects are read/written here instead of the
  /// platform documents directory.
  final Directory? rootOverride;

  CubicAppProjectStore({this.rootOverride});

  Future<CubicAppProjectStore> init() async => this;

  Future<Directory> _root() async {
    Directory base;
    if (rootOverride != null) {
      base = rootOverride!;
    } else {
      await AppStorage.ensureMigrated();
      base = await AppStorage.cubicAppProjects();
    }
    final dir = base;
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<File> _fileFor(String id) async =>
      File('${(await _root()).path}/$id.json');

  /// All saved projects, newest first. Corrupt files are skipped.
  Future<List<CubicAppProject>> listProjects() async {
    final dir = await _root();
    final out = <CubicAppProject>[];
    await for (final entity in dir.list()) {
      if (entity is! File || !entity.path.endsWith('.json')) continue;
      try {
        final decoded = jsonDecode(await entity.readAsString());
        if (decoded is! Map) continue;
        final project =
            CubicAppProject.fromJson(Map<String, dynamic>.from(decoded));
        if (project.id.isEmpty) continue;
        out.add(project);
      } catch (_) {
        // A single broken file must not hide the other projects.
      }
    }
    out.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return out;
  }

  Future<void> save(CubicAppProject project) async {
    project.updatedAt = DateTime.now();
    final file = await _fileFor(project.id);
    await file.writeAsString(jsonEncode(project.toJson()));
  }

  Future<void> delete(String id) async {
    try {
      final file = await _fileFor(id);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  /// True when [id] is already taken (used to keep applicationIds unique).
  Future<bool> exists(String id) async => (await _fileFor(id)).exists();
}
