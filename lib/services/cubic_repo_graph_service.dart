import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

part 'repo_graph/rg_models.dart';
part 'repo_graph/rg_file_types.dart';
part 'repo_graph/rg_parser.dart';
part 'repo_graph/rg_analysis.dart';
part 'repo_graph/rg_security.dart';
part 'repo_graph/rg_github.dart';
part 'repo_graph/rg_project.dart';
part 'repo_graph/rg_layouts.dart';
part 'repo_graph/rg_export.dart';
part 'repo_graph/rg_ai.dart';

/// CubicRepository Graph — native port of the RepoGraph web app
/// (https://git2hub.vercel.app): GitHub/local-folder codebase mapping with
/// dependency parsing, architecture + security analysis, force/hierarchy/
/// radial/circular/grid layouts, code inspection and export. All logic is
/// reimplemented in Dart from the reference behaviour; no reference code
/// is copied.
class CubicRepoGraphService {
  CubicRepoGraphService._();

  /// Load a public GitHub repository from a URL (`owner/repo` also works).
  static Future<RgProjectData> loadFromGitHub(
    String input, {
    http.Client? client,
    RgProgress? onProgress,
  }) =>
      RgGithub.loadProject(input, client: client, onProgress: onProgress);

  /// Build a project from locally picked files (folder-picker equivalent).
  static RgProjectData loadFromFiles(
    List<RgLocalFileInput> inputs, {
    String? projectName,
    RgProgress? onProgress,
  }) =>
      RgProjectLoader.fromFiles(inputs,
          projectName: projectName, onProgress: onProgress);

  /// Bundled demo project (no network needed).
  static RgProjectData loadDemo() => RgDemoProject.build();

  /// Developer profile lookup (generalised from the reference profile page).
  static Future<RgDeveloperProfile> fetchDeveloperProfile(
    String username, {
    http.Client? client,
  }) =>
      RgGithub.fetchDeveloperProfile(username, client: client);
}

/// Progress callback: (message, 0..1 fraction).
typedef RgProgress = void Function(String message, double fraction);
