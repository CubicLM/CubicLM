part of '../cubic_repo_graph_service.dart';

/// One file in the mapped project.
class RgFileNode {
  final String path;
  final String name;
  final String content;
  final int size;
  final String extension;
  final String language;
  final int lineCount;
  bool isEntryPoint;
  final bool isBinary;
  final bool isGitignored;

  RgFileNode({
    required this.path,
    required this.name,
    this.content = '',
    this.size = 0,
    this.extension = '',
    this.language = 'Other',
    this.lineCount = 0,
    this.isEntryPoint = false,
    this.isBinary = false,
    this.isGitignored = false,
  });

  String get folderPath {
    final i = path.lastIndexOf('/');
    return i >= 0 ? path.substring(0, i) : '';
  }

  factory RgFileNode.fromContent(String path, String content,
      {bool isEntryPoint = false}) {
    final name = path.split('/').last;
    final ext = RgFileTypes.extensionOf(name);
    return RgFileNode(
      path: path,
      name: name,
      content: content,
      size: utf8.encode(content).length,
      extension: ext,
      language: RgFileTypes.languageOf(ext),
      lineCount: content.isEmpty ? 0 : content.split('\n').length,
      isEntryPoint: isEntryPoint,
    );
  }
}

enum RgDepType { import_, require_, html, css, dynamic_, python, php }

/// One parsed dependency edge.
class RgDependency {
  final String source;
  final String target;
  final RgDepType type;
  final int line;
  final String raw;
  final bool resolved;
  final bool isExternal;

  const RgDependency({
    required this.source,
    required this.target,
    required this.type,
    this.line = 0,
    this.raw = '',
    this.resolved = false,
    this.isExternal = false,
  });
}

/// GitHub repository metadata (best-effort fields).
class RgRepoMeta {
  final String owner;
  final String ownerAvatar;
  final String repoName;
  final String fullName;
  final String description;
  final int stars;
  final int forks;
  final int watchers;
  final int openIssues;
  final String license;
  final List<String> topics;
  final String language;
  final String createdAt;
  final String updatedAt;
  final int sizeKb;
  final String defaultBranch;
  final bool isFork;
  final String? parentFullName;
  final String homepage;
  final String htmlUrl;
  final Map<String, int> languages;

  const RgRepoMeta({
    this.owner = '',
    this.ownerAvatar = '',
    this.repoName = '',
    this.fullName = '',
    this.description = '',
    this.stars = 0,
    this.forks = 0,
    this.watchers = 0,
    this.openIssues = 0,
    this.license = 'None',
    this.topics = const [],
    this.language = '',
    this.createdAt = '',
    this.updatedAt = '',
    this.sizeKb = 0,
    this.defaultBranch = 'main',
    this.isFork = false,
    this.parentFullName,
    this.homepage = '',
    this.htmlUrl = '',
    this.languages = const {},
  });

  RgRepoMeta withLanguages(Map<String, int> langs) => RgRepoMeta(
        owner: owner,
        ownerAvatar: ownerAvatar,
        repoName: repoName,
        fullName: fullName,
        description: description,
        stars: stars,
        forks: forks,
        watchers: watchers,
        openIssues: openIssues,
        license: license,
        topics: topics,
        language: language,
        createdAt: createdAt,
        updatedAt: updatedAt,
        sizeKb: sizeKb,
        defaultBranch: defaultBranch,
        isFork: isFork,
        parentFullName: parentFullName,
        homepage: homepage,
        htmlUrl: htmlUrl,
        languages: langs,
      );
}

enum RgProjectSource { github, local }

/// A fully analysed project ready to render.
class RgProjectData {
  final String name;
  final String description;
  final String branch;
  final RgProjectSource source;
  final List<RgFileNode> files;
  final List<RgDependency> dependencies;
  final List<String> gitignorePatterns;
  final Map<String, dynamic>? packageJson;
  final List<String> techStack;
  final List<String> entryPoints;
  final RgRepoMeta? repoMeta;

  /// BFS reading order from entry points (1-based), like the reference.
  final Map<String, int> fileOrder;

  const RgProjectData({
    required this.name,
    this.description = '',
    this.branch = '',
    this.source = RgProjectSource.local,
    required this.files,
    this.dependencies = const [],
    this.gitignorePatterns = const [],
    this.packageJson,
    this.techStack = const [],
    this.entryPoints = const [],
    this.repoMeta,
    this.fileOrder = const {},
  });

  RgFileNode? fileByPath(String path) {
    for (final f in files) {
      if (f.path == path) return f;
    }
    return null;
  }

  int get totalLines =>
      files.fold<int>(0, (sum, f) => sum + f.lineCount);

  List<RgDependency> depsFrom(String path) =>
      dependencies.where((d) => d.source == path).toList();

  List<RgDependency> depsTo(String path) => dependencies
      .where((d) => d.target == path && d.resolved && !d.isExternal)
      .toList();
}

/// A file picked on-device for local ingestion.
class RgLocalFileInput {
  /// Path relative to the picked root, `/`-separated (folder name stripped
  /// by the picker layer, matching the web folder-drop behaviour).
  final String path;
  final String name;
  final List<int> bytes;
  const RgLocalFileInput({
    required this.path,
    required this.name,
    required this.bytes,
  });
}

class RgCodeNote {
  final String type; // TODO | FIXME | HACK | NOTE | XXX
  final String text;
  final String file;
  final int line;
  const RgCodeNote({
    required this.type,
    required this.text,
    required this.file,
    required this.line,
  });
}

class RgComplexity {
  final String file;
  final int score;
  final String level; // Low | Medium | High | Critical
  const RgComplexity({
    required this.file,
    required this.score,
    required this.level,
  });
}

class RgCiPipeline {
  final String file;
  final String name;
  final List<String> triggers;
  const RgCiPipeline({
    required this.file,
    required this.name,
    this.triggers = const [],
  });
}

enum RgSeverity { critical, high, warning, info }

extension RgSeverityX on RgSeverity {
  String get label => switch (this) {
        RgSeverity.critical => 'Critical',
        RgSeverity.high => 'High',
        RgSeverity.warning => 'Warning',
        RgSeverity.info => 'Info',
      };
}

class RgSecurityIssue {
  final String file;
  final int line; // 1-based; 0 = whole-file issue
  final String secretType;
  final RgSeverity severity;

  /// Raw matched text (kept in memory only; never exported — exports use
  /// [maskedMatch] via type/file/line).
  final String match;
  final String contentLine;
  const RgSecurityIssue({
    required this.file,
    required this.line,
    required this.secretType,
    required this.severity,
    this.match = '',
    this.contentLine = '',
  });

  String get maskedMatch => RgSecurity.maskSecret(match);
}

class RgPoint {
  final double x;
  final double y;
  const RgPoint(this.x, this.y);
  @override
  String toString() => '($x, $y)';
}

/// Error with a stable machine code (mirrors the reference error states).
class RgException implements Exception {
  final String code; // RATE_LIMIT | PRIVATE | NOT_FOUND | API_ERROR | NO_BRANCH | EMPTY | INVALID_URL
  final String message;
  final int? rateLimitResetMs;
  const RgException(this.code, this.message, {this.rateLimitResetMs});
  @override
  String toString() => message;
}

class RgDeveloperProfile {
  final String login;
  final String name;
  final String avatarUrl;
  final String bio;
  final String company;
  final String location;
  final String blog;
  final String twitter;
  final String htmlUrl;
  final int publicRepos;
  final int followers;
  final int following;
  final String createdAt;
  final List<RgRepoSummary> recentRepos;
  final List<RgEventSummary> recentEvents;
  final Map<String, int> languageCounts;

  const RgDeveloperProfile({
    this.login = '',
    this.name = '',
    this.avatarUrl = '',
    this.bio = '',
    this.company = '',
    this.location = '',
    this.blog = '',
    this.twitter = '',
    this.htmlUrl = '',
    this.publicRepos = 0,
    this.followers = 0,
    this.following = 0,
    this.createdAt = '',
    this.recentRepos = const [],
    this.recentEvents = const [],
    this.languageCounts = const {},
  });
}

class RgRepoSummary {
  final String name;
  final String fullName;
  final String description;
  final String language;
  final int stars;
  final int forks;
  final String updatedAt;
  final String htmlUrl;
  const RgRepoSummary({
    this.name = '',
    this.fullName = '',
    this.description = '',
    this.language = '',
    this.stars = 0,
    this.forks = 0,
    this.updatedAt = '',
    this.htmlUrl = '',
  });
}

class RgEventSummary {
  final String type;
  final String repo;
  final String createdAt;
  const RgEventSummary({
    this.type = '',
    this.repo = '',
    this.createdAt = '',
  });
}
