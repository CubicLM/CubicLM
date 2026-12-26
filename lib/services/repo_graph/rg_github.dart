part of '../cubic_repo_graph_service.dart';

class _RgGitHubParts {
  final String owner;
  final String repo;
  final String? branch;
  const _RgGitHubParts(this.owner, this.repo, this.branch);
}

/// GitHub REST/raw client with progress reporting and stable error codes.
class RgGithub {
  RgGithub._();

  static const _apiBase = 'https://api.github.com';
  static const _rawBase = 'https://raw.githubusercontent.com';
  static const _maxTextFiles = 200;
  static const _maxTextFileBytes = 500 * 1024;

  static _RgGitHubParts? _parseUrl(String input) {
    final trimmed = input.trim().replaceFirst(RegExp(r'/+$'), '');
    if (trimmed.isEmpty) return null;
    final lower = trimmed.toLowerCase();
    if (lower.contains('gist.github.com')) {
      throw const RgException('INVALID_URL',
          'Gists are not supported. Use a repository URL (github.com/owner/repo).');
    }
    if (RegExp(r'github\.com/[^/]+/[^/]+/blob/', caseSensitive: false)
        .hasMatch(trimmed)) {
      throw const RgException('INVALID_URL',
          'That link points to a single file. Paste the repository root URL: github.com/owner/repo');
    }
    if (RegExp(r'github\.com/[^/]+/[^/]+/(pull|issues)/', caseSensitive: false)
        .hasMatch(trimmed)) {
      throw const RgException('INVALID_URL',
          'That is a PR/issue link. Paste the repository URL instead.');
    }
    final m = RegExp(
      r'^(?:https?://)?(?:www\.)?github\.com/([^/\s]+)/([^/\s]+?)(?:\.git)?(?:/tree/([^/\s]+)(?:/.*)?)?$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (m != null) {
      return _RgGitHubParts(m.group(1)!, m.group(2)!, m.group(3));
    }
    final short = RegExp(r'^([A-Za-z0-9_.\-]+)/([A-Za-z0-9_.\-]+)$')
        .firstMatch(trimmed);
    if (short != null) {
      return _RgGitHubParts(short.group(1)!, short.group(2)!, null);
    }
    return null;
  }

  static Map<String, String> _headers() => const {
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'CubicLM-RepoGraph',
      };

  static Future<http.Response> _get(
    http.Client client,
    String url, {
    Map<String, String>? headers,
  }) {
    return client
        .get(Uri.parse(url), headers: headers ?? _headers())
        .timeout(const Duration(seconds: 25));
  }

  static void _rateLimitOrPrivate(http.Response res, String code404) {
    if (res.statusCode == 403) {
      final remaining = res.headers['x-ratelimit-remaining'];
      final reset = res.headers['x-ratelimit-reset'];
      if (remaining == '0' && reset != null) {
        final resetMs = int.tryParse(reset);
        throw RgException(
          'RATE_LIMIT',
          'GitHub API rate limit exceeded. Wait for the reset, add a token-free retry later, or use local folder import.',
          rateLimitResetMs: resetMs != null ? resetMs * 1000 : null,
        );
      }
      throw const RgException('PRIVATE',
          'Repository is private or access is forbidden. Use local folder import instead.');
    }
    if (res.statusCode == 404) {
      throw RgException('NOT_FOUND', code404);
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw RgException('API_ERROR',
          'GitHub API error (HTTP ${res.statusCode}). Try again shortly.');
    }
  }

  static Future<bool> _branchExists(
      http.Client client, String owner, String repo, String branch) async {
    try {
      final res = await _get(
          client, '$_apiBase/repos/$owner/$repo/branches/${Uri.encodeComponent(branch)}');
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  static Future<RgProjectData> loadProject(
    String input, {
    http.Client? client,
    RgProgress? onProgress,
  }) async {
    final httpClient = client ?? http.Client();
    final ownsClient = client == null;
    void progress(String msg, double pct) => onProgress?.call(msg, pct);
    try {
      progress('Checking repository…', 0.05);
      final parsed = _parseUrl(input);
      if (parsed == null) {
        throw const RgException('INVALID_URL',
            'That does not look like a GitHub URL. Paste github.com/username/repo');
      }
      final owner = parsed.owner;
      final repo = parsed.repo;
      var branch = parsed.branch;

      final repoRes = await _get(httpClient, '$_apiBase/repos/$owner/$repo');
      _rateLimitOrPrivate(repoRes, 'Repository not found: $owner/$repo');
      final repoData = jsonDecode(repoRes.body) as Map<String, dynamic>;
      final ownerMap = repoData['owner'];
      final licenseMap = repoData['license'];
      final parentMap = repoData['parent'];
      var meta = RgRepoMeta(
        owner: (ownerMap is Map ? ownerMap['login']?.toString() : null) ?? owner,
        ownerAvatar:
            (ownerMap is Map ? ownerMap['avatar_url']?.toString() : null) ?? '',
        repoName: repoData['name']?.toString() ?? repo,
        fullName: repoData['full_name']?.toString() ?? '$owner/$repo',
        description: repoData['description']?.toString() ?? '',
        stars: (repoData['stargazers_count'] as num?)?.toInt() ?? 0,
        forks: (repoData['forks_count'] as num?)?.toInt() ?? 0,
        watchers: (repoData['watchers_count'] as num?)?.toInt() ?? 0,
        openIssues: (repoData['open_issues_count'] as num?)?.toInt() ?? 0,
        license: (licenseMap is Map
                ? (licenseMap['spdx_id'] ?? licenseMap['name'])?.toString()
                : null) ??
            'None',
        topics: ((repoData['topics'] as List?) ?? const [])
            .map((t) => t.toString())
            .toList(),
        language: repoData['language']?.toString() ?? '',
        createdAt: repoData['created_at']?.toString() ?? '',
        updatedAt: repoData['updated_at']?.toString() ?? '',
        sizeKb: (repoData['size'] as num?)?.toInt() ?? 0,
        defaultBranch: repoData['default_branch']?.toString() ?? 'main',
        isFork: repoData['fork'] == true,
        parentFullName: parentMap is Map
            ? parentMap['full_name']?.toString()
            : null,
        homepage: repoData['homepage']?.toString() ?? '',
        htmlUrl:
            repoData['html_url']?.toString() ?? 'https://github.com/$owner/$repo',
      );

      // Languages endpoint (best effort).
      try {
        final langRes =
            await _get(httpClient, '$_apiBase/repos/$owner/$repo/languages');
        if (langRes.statusCode >= 200 && langRes.statusCode < 300) {
          final decoded = jsonDecode(langRes.body);
          if (decoded is Map) {
            meta = meta.withLanguages({
              for (final e in decoded.entries)
                e.key.toString(): (e.value as num?)?.toInt() ?? 0,
            });
          }
        }
      } catch (_) {}

      branch ??= meta.defaultBranch;
      progress('Fetching file tree ($branch)…', 0.15);
      var treeRes = await _get(
          httpClient, '$_apiBase/repos/$owner/$repo/git/trees/${Uri.encodeComponent(branch)}?recursive=1');
      if (treeRes.statusCode == 404) {
        if (branch == 'main') {
          if (await _branchExists(httpClient, owner, repo, 'master')) {
            branch = 'master';
            treeRes = await _get(
                httpClient, '$_apiBase/repos/$owner/$repo/git/trees/master?recursive=1');
            if (treeRes.statusCode < 200 || treeRes.statusCode >= 300) {
              throw const RgException('NO_BRANCH', 'Could not load the repository tree (no main/master branch).');
            }
          } else {
            throw const RgException('NO_BRANCH', 'Could not find the default branch tree.');
          }
        } else {
          throw RgException('NO_BRANCH', 'Branch/tree not found: $branch');
        }
      }
      if (treeRes.statusCode < 200 || treeRes.statusCode >= 300) {
        _rateLimitOrPrivate(treeRes, 'Repository tree not found.');
      }
      final treeData = jsonDecode(treeRes.body) as Map<String, dynamic>;
      final treeItems = (treeData['tree'] as List?) ?? const [];
      final blobs = treeItems
          .whereType<Map>()
          .where((item) => item['type'] == 'blob')
          .toList();
      if (blobs.isEmpty) {
        throw const RgException('EMPTY', 'Repository has no files.');
      }

      final textBlobs = <Map>[];
      final binaryBlobs = <Map>[];
      for (final b in blobs) {
        final path = b['path']?.toString() ?? '';
        final ext = RgFileTypes.extensionOf(path);
        if (RgFileTypes.isBinaryExtension(ext)) {
          binaryBlobs.add(b);
        } else {
          textBlobs.add(b);
        }
      }
      final toFetch = textBlobs.take(_maxTextFiles).toList();
      final files = <RgFileNode>[];
      for (var i = 0; i < toFetch.length; i++) {
        final item = toFetch[i];
        final path = item['path'].toString();
        final name = path.split('/').last;
        final ext = RgFileTypes.extensionOf(name);
        final sizeHint = (item['size'] as num?)?.toInt() ?? 0;
        progress('Fetching: $path', 0.2 + (i / math.max(1, toFetch.length)) * 0.7);
        var content = '';
        if (sizeHint <= _maxTextFileBytes * 4) {
          try {
            final encodedPath = path
                .split('/')
                .map(Uri.encodeComponent)
                .join('/');
            final rawRes = await _get(
                httpClient, '$_rawBase/$owner/$repo/$branch/$encodedPath',
                headers: const {'User-Agent': 'CubicLM-RepoGraph'});
            if (rawRes.statusCode >= 200 && rawRes.statusCode < 300) {
              content = utf8.decode(rawRes.bodyBytes, allowMalformed: true);
              if (content.length > _maxTextFileBytes) {
                // Keep file but cap stored content to keep memory sane.
                content = content.substring(0, _maxTextFileBytes);
              }
            }
          } catch (_) {
            // Skip unreadable file; still list it.
          }
        }
        files.add(RgFileNode(
          path: path,
          name: name,
          content: content,
          size: sizeHint > 0 ? sizeHint : utf8.encode(content).length,
          extension: ext,
          language: RgFileTypes.languageOf(ext),
          lineCount: content.isEmpty ? 0 : content.split('\n').length,
          isEntryPoint: false,
          isBinary: false,
          isGitignored: false,
        ));
      }
      for (final b in binaryBlobs) {
        final path = b['path'].toString();
        final name = path.split('/').last;
        final ext = RgFileTypes.extensionOf(name);
        files.add(RgFileNode(
          path: path,
          name: name,
          content: '',
          size: (b['size'] as num?)?.toInt() ?? 0,
          extension: ext,
          language: RgFileTypes.languageOf(ext),
          lineCount: 0,
          isBinary: true,
        ));
      }
      progress('Analysing dependencies…', 0.95);
      final project = RgProjectLoader.buildProject(
        files: files,
        name: meta.repoName.isEmpty ? repo : meta.repoName,
        description: meta.description,
        branch: branch,
        source: RgProjectSource.github,
        repoMeta: meta,
      );
      progress('Done', 1);
      return project;
    } on RgException {
      rethrow;
    } on FormatException catch (e) {
      throw RgException('API_ERROR', 'Unexpected GitHub response: ${e.message}');
    } catch (e) {
      throw RgException('API_ERROR', 'Network/API error: $e');
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  /// Developer profile (user + recent repos + events + language mix) for
  /// any GitHub username. Mirrors the reference profile page data.
  static Future<RgDeveloperProfile> fetchDeveloperProfile(
    String username, {
    http.Client? client,
  }) async {
    final login = username.trim();
    if (login.isEmpty) {
      throw const RgException('INVALID_URL', 'Enter a GitHub username.');
    }
    final httpClient = client ?? http.Client();
    final ownsClient = client == null;
    try {
      final encoded = Uri.encodeComponent(login);
      final results = await Future.wait([
        _get(httpClient, '$_apiBase/users/$encoded'),
        _get(httpClient, '$_apiBase/users/$encoded/repos?sort=updated&per_page=12'),
        _get(httpClient, '$_apiBase/users/$encoded/events/public?per_page=12'),
      ]);
      final userRes = results[0];
      _rateLimitOrPrivate(userRes, 'GitHub user not found: $login');
      final user = jsonDecode(userRes.body) as Map<String, dynamic>;

      final repos = <RgRepoSummary>[];
      final languageCounts = <String, int>{};
      final reposRes = results[1];
      if (reposRes.statusCode >= 200 && reposRes.statusCode < 300) {
        final list = jsonDecode(reposRes.body);
        if (list is List) {
          for (final r in list.whereType<Map>()) {
            final lang = r['language']?.toString() ?? '';
            if (lang.isNotEmpty) {
              languageCounts[lang] = (languageCounts[lang] ?? 0) + 1;
            }
            repos.add(RgRepoSummary(
              name: r['name']?.toString() ?? '',
              fullName: r['full_name']?.toString() ?? '',
              description: r['description']?.toString() ?? '',
              language: lang,
              stars: (r['stargazers_count'] as num?)?.toInt() ?? 0,
              forks: (r['forks_count'] as num?)?.toInt() ?? 0,
              updatedAt: r['updated_at']?.toString() ?? '',
              htmlUrl: r['html_url']?.toString() ?? '',
            ));
          }
        }
      }

      final events = <RgEventSummary>[];
      final eventsRes = results[2];
      if (eventsRes.statusCode >= 200 && eventsRes.statusCode < 300) {
        final list = jsonDecode(eventsRes.body);
        if (list is List) {
          for (final e in list.whereType<Map>()) {
            events.add(RgEventSummary(
              type: e['type']?.toString() ?? '',
              repo: (e['repo'] is Map
                      ? (e['repo'] as Map)['name']?.toString()
                      : null) ??
                  '',
              createdAt: e['created_at']?.toString() ?? '',
            ));
          }
        }
      }

      return RgDeveloperProfile(
        login: user['login']?.toString() ?? login,
        name: user['name']?.toString() ?? '',
        avatarUrl: user['avatar_url']?.toString() ?? '',
        bio: user['bio']?.toString() ?? '',
        company: user['company']?.toString() ?? '',
        location: user['location']?.toString() ?? '',
        blog: user['blog']?.toString() ?? '',
        twitter: user['twitter_username']?.toString() ?? '',
        htmlUrl: user['html_url']?.toString() ?? '',
        publicRepos: (user['public_repos'] as num?)?.toInt() ?? 0,
        followers: (user['followers'] as num?)?.toInt() ?? 0,
        following: (user['following'] as num?)?.toInt() ?? 0,
        createdAt: user['created_at']?.toString() ?? '',
        recentRepos: repos,
        recentEvents: events,
        languageCounts: languageCounts,
      );
    } on RgException {
      rethrow;
    } finally {
      if (ownsClient) httpClient.close();
    }
  }
}
