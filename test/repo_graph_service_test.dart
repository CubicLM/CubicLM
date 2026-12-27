import 'dart:convert';
import 'dart:typed_data';

import 'package:cubiclm/services/cubic_repo_graph_service.dart';
import 'package:cubiclm/views/cubic_repo_graph_view.dart' show buildRgPdfReport;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

RgLocalFileInput _input(String path, String content) => RgLocalFileInput(
      path: path,
      name: path.split('/').last,
      bytes: Uint8List.fromList(utf8.encode(content)),
    );

MockClient _githubMock({
  String owner = 'acme',
  String repo = 'demo',
  Map<String, String>? files,
  bool treeMain404 = false,
  bool rateLimit = false,
  bool private403 = false,
  bool repo404 = false,
  bool emptyRepo = false,
  String defaultBranch = 'main',
}) {
  final fileMap = files ??
      {
        'index.html': '''<!DOCTYPE html>
<html>
<head><link rel="stylesheet" href="/src/index.css"></head>
<body><script type="module" src="/src/main.tsx"></script></body>
</html>
''',
        'src/main.tsx': '''import React from 'react';
import App from './App';
import './index.css';
''',
        'src/App.tsx': '''import { Header } from './components/Header';
export default function App() { return <Header />; }
''',
        'src/components/Header.tsx': '''import './Header.css';
export function Header() { return <header>Hi</header>; }
''',
        'src/components/Header.css': '''header { color: #fff; }
''',
        'src/index.css': '''@import 'tailwindcss/base';
body { margin: 0; }
''',
        'package.json': '''{"name":"demo","dependencies":{"react":"^18","vite":"^5"},"devDependencies":{"typescript":"^5"}}''',
        'src/cycleA.ts': "import './cycleB';\nexport const a = 1;\n",
        'src/cycleB.ts': "import './cycleA';\nexport const b = 2;\n",
        'src/orphan.ts': "export const orphan = true;\n",
      };
  return MockClient((request) async {
    final url = request.url.toString();
    if (url.startsWith('https://api.github.com/repos/$owner/$repo/languages')) {
      return http.Response(jsonEncode({'TypeScript': 700, 'CSS': 200, 'HTML': 100}), 200);
    }
    if (url == 'https://api.github.com/repos/$owner/$repo' ||
        url == 'https://api.github.com/repos/$owner/$repo/') {
      if (rateLimit) {
        return http.Response('{}', 403, headers: {
          'x-ratelimit-remaining': '0',
          'x-ratelimit-reset': '1800000000',
        });
      }
      if (private403) return http.Response('{}', 403);
      if (repo404) return http.Response('{}', 404);
      return http.Response(
        jsonEncode({
          'name': repo,
          'full_name': '$owner/$repo',
          'description': 'A demo repository',
          'stargazers_count': 42,
          'forks_count': 7,
          'watchers_count': 42,
          'open_issues_count': 3,
          'license': {'spdx_id': 'MIT'},
          'topics': ['graph', 'codebase'],
          'language': 'TypeScript',
          'created_at': '2024-01-01T00:00:00Z',
          'updated_at': '2025-01-01T00:00:00Z',
          'size': 2048,
          'default_branch': defaultBranch,
          'fork': false,
          'homepage': 'https://example.com',
          'html_url': 'https://github.com/$owner/$repo',
          'owner': {
            'login': owner,
            'avatar_url': 'https://avatars.example.com/u/1',
          },
        }),
        200,
      );
    }
    if (url.contains('/branches/master')) {
      return http.Response('{}', 200);
    }
    if (url.contains('/git/trees/')) {
      if (treeMain404 && url.contains('/trees/main')) {
        return http.Response('{}', 404);
      }
      if (emptyRepo) {
        return http.Response(jsonEncode({'tree': []}), 200);
      }
      return http.Response(
        jsonEncode({
          'tree': [
            {'type': 'tree', 'path': 'src'},
            for (final e in fileMap.entries)
              {
                'type': 'blob',
                'path': e.key,
                'size': utf8.encode(e.value).length,
              },
            {'type': 'blob', 'path': 'logo.png', 'size': 1234},
          ],
        }),
        200,
      );
    }
    if (url.startsWith('https://raw.githubusercontent.com/$owner/$repo/')) {
      final parts = request.url.pathSegments;
      // owner, repo, branch, ...path
      final path = parts.skip(3).join('/');
      if (fileMap.containsKey(path)) {
        return http.Response(fileMap[path]!, 200);
      }
      return http.Response('', 404);
    }
    return http.Response('unexpected $url', 500);
  });
}

void main() {
  group('GitHub URL validation', () {
    test('rejects gist, blob, PR and garbage URLs', () async {
      final client = _githubMock();
      for (final input in [
        'https://gist.github.com/user/abc123',
        'https://github.com/acme/demo/blob/main/README.md',
        'https://github.com/acme/demo/pull/5',
        'https://github.com/acme/demo/issues/2',
        'not a url',
      ]) {
        await expectLater(
          CubicRepoGraphService.loadFromGitHub(input, client: client),
          throwsA(isA<RgException>()
              .having((e) => e.code, 'code', 'INVALID_URL')),
          reason: input,
        );
      }
    });

    test('accepts full URL, tree URL, and short owner/repo', () async {
      final client = _githubMock();
      final p1 = await CubicRepoGraphService.loadFromGitHub(
          'https://github.com/acme/demo', client: client);
      expect(p1.name, 'demo');
      final p2 = await CubicRepoGraphService.loadFromGitHub(
          'github.com/acme/demo.git', client: client);
      expect(p2.name, 'demo');
      final p3 = await CubicRepoGraphService.loadFromGitHub(
          'acme/demo', client: client);
      expect(p3.branch, 'main');
      final p4 = await CubicRepoGraphService.loadFromGitHub(
          'https://github.com/acme/demo/tree/dev', client: client);
      expect(p4.branch, 'dev');
    });
  });

  group('GitHub loading + errors', () {
    test('loads metadata, files, dependencies and analysis', () async {
      final progress = <double>[];
      final project = await CubicRepoGraphService.loadFromGitHub(
        'acme/demo',
        client: _githubMock(),
        onProgress: (_, pct) => progress.add(pct),
      );
      expect(progress, isNotEmpty);
      expect(progress.last, 1.0);
      expect(project.source, RgProjectSource.github);
      expect(project.description, 'A demo repository');
      expect(project.branch, 'main');
      final meta = project.repoMeta!;
      expect(meta.owner, 'acme');
      expect(meta.stars, 42);
      expect(meta.forks, 7);
      expect(meta.license, 'MIT');
      expect(meta.topics, ['graph', 'codebase']);
      expect(meta.languages['TypeScript'], 700);
      expect(meta.htmlUrl, 'https://github.com/acme/demo');

      // 10 text files fetched + 1 binary listed.
      expect(project.files.where((f) => f.isBinary).map((f) => f.path),
          contains('logo.png'));
      expect(project.files.where((f) => !f.isBinary).length, 10);

      // Entry points.
      expect(project.entryPoints, containsAll(['index.html', 'src/main.tsx']));

      // Resolved dependencies (including root-relative HTML and CSS).
      final resolved = project.dependencies
          .where((d) => d.resolved && !d.isExternal)
          .map((d) => '${d.source}->${d.target}')
          .toList();
      expect(resolved, contains('index.html->src/main.tsx'));
      expect(resolved, contains('index.html->src/index.css'));
      expect(resolved, contains('src/main.tsx->src/App.tsx'));
      expect(resolved, contains('src/App.tsx->src/components/Header.tsx'));
      expect(resolved, contains('src/components/Header.tsx->src/components/Header.css'));
      // External imports.
      final external = project.dependencies
          .where((d) => d.isExternal)
          .map((d) => d.target)
          .toSet();
      expect(external, containsAll(['react', 'tailwindcss/base']));
      // BFS order assigns 1-based numbers.
      expect(project.fileOrder['index.html'], 1);
      expect(project.fileOrder.length, project.files.length);
      // Tech stack from package.json.
      expect(project.techStack, containsAll(['React', 'Vite', 'TypeScript']));
    });

    test('maps 404, private, rate limit and empty repo errors', () async {
      await expectLater(
        CubicRepoGraphService.loadFromGitHub('acme/demo', client: _githubMock(repo404: true)),
        throwsA(isA<RgException>().having((e) => e.code, 'code', 'NOT_FOUND')),
      );
      await expectLater(
        CubicRepoGraphService.loadFromGitHub('acme/demo', client: _githubMock(private403: true)),
        throwsA(isA<RgException>().having((e) => e.code, 'code', 'PRIVATE')),
      );
      await expectLater(
        CubicRepoGraphService.loadFromGitHub('acme/demo', client: _githubMock(rateLimit: true)),
        throwsA(isA<RgException>()
            .having((e) => e.code, 'code', 'RATE_LIMIT')
            .having((e) => e.rateLimitResetMs, 'reset', 1800000000 * 1000)),
      );
      await expectLater(
        CubicRepoGraphService.loadFromGitHub('acme/demo', client: _githubMock(emptyRepo: true)),
        throwsA(isA<RgException>().having((e) => e.code, 'code', 'EMPTY')),
      );
    });

    test('falls back from main to master branch', () async {
      final project = await CubicRepoGraphService.loadFromGitHub(
        'acme/demo',
        client: _githubMock(treeMain404: true, defaultBranch: 'main'),
      );
      expect(project.branch, 'master');
      expect(project.files, isNotEmpty);
    });

    test('caps text fetches at 200 files', () async {
      final files = <String, String>{
        for (var i = 0; i < 205; i++) 'src/file$i.ts': 'export const v$i = $i;\n',
      };
      final project = await CubicRepoGraphService.loadFromGitHub(
        'acme/demo',
        client: _githubMock(files: files),
      );
      final text = project.files.where((f) => !f.isBinary).toList();
      expect(text.length, 200);
    });

    test('developer profile aggregates user, repos and events', () async {
      final client = MockClient((request) async {
        final url = request.url.toString();
        if (url.endsWith('/users/octocat')) {
          return http.Response(
            jsonEncode({
              'login': 'octocat',
              'name': 'The Octocat',
              'avatar_url': 'https://example.com/avatar.png',
              'bio': 'Mascot',
              'location': 'GitHub',
              'public_repos': 8,
              'followers': 100,
              'following': 9,
              'created_at': '2011-01-25T18:44:36Z',
              'html_url': 'https://github.com/octocat',
            }),
            200,
          );
        }
        if (url.contains('/repos')) {
          return http.Response(
            jsonEncode([
              {
                'name': 'hello-world',
                'full_name': 'octocat/hello-world',
                'description': 'My first repo',
                'language': 'Dart',
                'stargazers_count': 12,
                'forks_count': 3,
                'updated_at': '2025-02-02T00:00:00Z',
                'html_url': 'https://github.com/octocat/hello-world',
              },
              {
                'name': 'spoon-knife',
                'full_name': 'octocat/spoon-knife',
                'language': 'Dart',
                'stargazers_count': 1,
                'forks_count': 0,
              },
            ]),
            200,
          );
        }
        if (url.contains('/events')) {
          return http.Response(
            jsonEncode([
              {
                'type': 'PushEvent',
                'repo': {'name': 'octocat/hello-world'},
                'created_at': '2025-02-02T00:00:00Z',
              }
            ]),
            200,
          );
        }
        return http.Response('not found', 404);
      });
      final profile =
          await CubicRepoGraphService.fetchDeveloperProfile('octocat', client: client);
      expect(profile.login, 'octocat');
      expect(profile.name, 'The Octocat');
      expect(profile.publicRepos, 8);
      expect(profile.followers, 100);
      expect(profile.recentRepos.length, 2);
      expect(profile.languageCounts['Dart'], 2);
      expect(profile.recentEvents.single.type, 'PushEvent');
      expect(profile.recentEvents.single.repo, 'octocat/hello-world');
    });
  });

  group('Local ingestion + parsers', () {
    test('drops ignored dirs, marks binaries, resolves Dart package imports', () {
      final project = CubicRepoGraphService.loadFromFiles([
        _input('root/lib/main.dart',
            "import 'package:myapp/src/helper.dart';\nimport './models/user.dart';\nimport 'dart:io';\nvoid main() {}\n"),
        _input('root/lib/src/helper.dart', 'int help() => 1;\n'),
        _input('root/lib/models/user.dart', 'class User {}\n'),
        _input('root/node_modules/pkg/index.js', 'module.exports = 1;\n'),
        _input('root/.git/config', '[core]\n'),
        _input('root/assets/logo.png', 'binary'),
        _input('root/.gitignore', 'build/\n*.secret\n'),
        _input('root/app.secret', 'shh'),
      ], projectName: 'root');
      final paths = project.files.map((f) => f.path).toSet();
      expect(paths.contains('lib/main.dart'), isTrue);
      expect(paths.any((p) => p.contains('node_modules')), isFalse);
      expect(paths.any((p) => p.contains('.git/')), isFalse);
      expect(project.files.firstWhere((f) => f.path == 'assets/logo.png').isBinary, isTrue);
      expect(project.files.firstWhere((f) => f.path == 'app.secret').isGitignored, isTrue);
      expect(project.entryPoints, contains('lib/main.dart'));
      final resolved = project.dependencies
          .where((d) => d.resolved && !d.isExternal)
          .map((d) => '${d.source}->${d.target}')
          .toList();
      expect(resolved, contains('lib/main.dart->lib/src/helper.dart'));
      expect(resolved, contains('lib/main.dart->lib/models/user.dart'));
      // dart:io is ignored (not external, not resolved).
      expect(project.dependencies.any((d) => d.target.startsWith('dart:')), isFalse);
    });

    test('parses JS, CSS, HTML, Python, PHP, Go and Rust dependencies', () {
      final project = CubicRepoGraphService.loadFromFiles([
        _input('p/a.ts',
            "import x from './b';\nexport { y } from './c';\nconst z = require('./d');\nimport('./e');\n"),
        _input('p/b.ts', 'export default 1;\n'),
        _input('p/c.ts', 'export const y = 2;\n'),
        _input('p/d.js', 'module.exports = 3;\n'),
        _input('p/e.tsx', 'export default 5;\n'),
        _input('p/style.scss',
            "@import './base';\nbody { background: url('./bg.png'); }\n.x { background: url(data:image/png;base64,abc); }\n"),
        _input('p/base.scss', 'a { color: red; }\n'),
        _input('p/index.html',
            '<link rel="stylesheet" href="./style.scss">\n<video src="./clip.mp4"></video>\n'),
        _input('p/main.py',
            'import os\nimport requests\nfrom helper import run\nfrom .local import thing\n'),
        _input('p/helper.py', 'def run():\n    pass\n'),
        _input('p/local.py', 'thing = 1\n'),
        _input('p/app.php',
            "<?php require_once 'lib.php'; include 'inc.php'; ?>"),
        _input('p/lib.php', '<?php function f() {}'),
        _input('p/main.go', 'package main\nimport (\n  "./sub"\n)\n'),
        _input('p/main.rs', 'mod net;\nuse crate::engine::run;\n'),
      ]);
      final targets = project.dependencies
          .map((d) => '${d.source}|${d.target}|${d.type.name}|${d.resolved}|${d.isExternal}')
          .toList();
      expect(targets, contains('a.ts|b.ts|import_|true|false'));
      expect(targets, contains('a.ts|c.ts|import_|true|false'));
      expect(targets, contains('a.ts|d.js|require_|true|false'));
      expect(targets, contains('a.ts|e.tsx|require_|true|false'));
      expect(targets, contains('style.scss|base.scss|css|true|false'));
      expect(targets.any((t) => t.startsWith('style.scss|data:')), isFalse);
      expect(targets, contains('index.html|style.scss|html|true|false'));
      // Python: stdlib skipped, external flagged, local modules resolved.
      expect(targets.any((t) => t.startsWith('main.py|os|')), isFalse);
      expect(targets, contains('main.py|requests|python|false|true'));
      expect(targets, contains('main.py|helper.py|python|true|false'));
      // PHP.
      expect(targets.any((t) => t.startsWith('app.php|lib.php|php|true|')), isTrue);
      // Go / Rust.
      expect(targets.any((t) => t.startsWith('main.go|./sub|import_|')), isTrue);
      expect(targets.any((t) => t.startsWith('main.rs|./net|import_|')), isTrue);
      expect(targets.any((t) => t.startsWith('main.rs|./engine|import_|')), isTrue);
    });

    test('parses .gitignore patterns and tech stack', () {
      expect(RgParser.parseGitignore('# comment\nbuild/\n\n*.log\n!keep.log\n'),
          ['build/', '*.log', '!keep.log']);
      expect(RgParser.matchesGitignore('build/out.js', ['build/']), isTrue);
      expect(RgParser.matchesGitignore('src/main.ts', ['build/']), isFalse);
      final stack = RgParser.detectTechStack({
        'dependencies': {'react': '^18', 'axios': '^1'},
        'devDependencies': {'vitest': '^2', 'tailwindcss': '^3'},
      });
      expect(stack, containsAll(['React', 'Axios', 'Vitest', 'Tailwind']));
    });
  });

  group('Architecture analysis', () {
    test('demo project has expected findings', () {
      final project = CubicRepoGraphService.loadDemo();
      expect(project.name, 'demo-app');
      expect(project.techStack, containsAll(['React', 'Vite', 'Tailwind', 'TypeScript']));
      expect(project.entryPoints, containsAll(['index.html', 'src/main.tsx']));
      final cycles = RgAnalysis.detectCircularDeps(project.dependencies);
      expect(cycles, isNotEmpty);
      expect(
        cycles.any((c) => c.contains('src/utils/api.ts') && c.contains('src/utils/normalize.ts')),
        isTrue,
      );
      final orphans = RgAnalysis.detectOrphans(
          project.files, project.dependencies, project.entryPoints);
      expect(orphans, contains('src/utils/legacy.ts'));
      expect(orphans, isNot(contains('src/main.tsx')));
      final tests = RgAnalysis.detectTestFiles(project.files);
      expect(tests, contains('src/__tests__/format.test.ts'));
      final configs = RgAnalysis.detectConfigFiles(project.files);
      expect(configs, contains('vite.config.ts'));
      final notes = [for (final f in project.files) ...RgParser.extractNotes(f)];
      expect(notes.map((n) => n.type).toSet(),
          containsAll(['TODO', 'FIXME', 'HACK', 'NOTE']));
      final pipelines = RgAnalysis.detectCiPipelines(project.files);
      expect(pipelines, hasLength(1));
      expect(pipelines.first.name, 'CI');
      expect(pipelines.first.triggers, containsAll(['push', 'pull_request']));
      final env = RgAnalysis.extractEnvKeys(project.files);
      expect(env.single.file, '.env.example');
      expect(env.single.keys, ['API_URL']);
      final complexity = RgAnalysis.computeComplexity(project.files);
      expect(complexity, isNotEmpty);
      expect(complexity.first.score >= complexity.last.score, isTrue);
      expect(complexity.map((c) => c.file), isNot(contains('package.json')));
    });

    test('complexity score, levels and ordering', () {
      final heavy = StringBuffer();
      for (var i = 0; i < 40; i++) {
        heavy.writeln('if (x) { for (;;) { while (a) { switch(b) { case 1: break; } } } }');
      }
      final files = [
        RgFileNode.fromContent('src/heavy.ts', heavy.toString()),
        RgFileNode.fromContent('src/light.ts', 'export const a = 1;\n'),
        RgFileNode.fromContent('src/data.json', '{"a": 1}'),
      ];
      final result = RgAnalysis.computeComplexity(files);
      expect(result.map((c) => c.file), ['src/heavy.ts', 'src/light.ts']);
      expect(result.first.score, 100);
      expect(result.first.level, 'Critical');
      expect(result.last.level, 'Low');
    });

    test('env keys, duplicates and CI block triggers', () {
      final files = [
        RgFileNode.fromContent('.env',
            'API_URL=https://x.io\n# comment\nDB_HOST=localhost\n'),
        RgFileNode.fromContent('.env.local', 'SECRET_KEY=abc\n'),
        RgFileNode.fromContent('.github/workflows/release.yml',
            'name: Release\non:\n  workflow_dispatch:\n  release:\n    types: [published]\n'),
        RgFileNode.fromContent(
            'a.txt', 'x' * 120),
        RgFileNode.fromContent('b.txt', 'x' * 120),
        RgFileNode.fromContent('short.txt', 'tiny'),
      ];
      final env = RgAnalysis.extractEnvKeys(files);
      expect(env.first.file, '.env');
      expect(env.first.keys, ['API_URL', 'DB_HOST']);
      final dupes = RgAnalysis.detectDuplicates(files);
      expect(dupes['a.txt'], ['b.txt']);
      expect(dupes['b.txt'], ['a.txt']);
      expect(dupes.containsKey('short.txt'), isFalse);
      final ci = RgAnalysis.detectCiPipelines(files);
      expect(ci.single.name, 'Release');
      expect(ci.single.triggers, containsAll(['workflow_dispatch', 'release', 'types']));
    });

    test('connection stats and clusters', () {
      final project = CubicRepoGraphService.loadDemo();
      final stats = RgAnalysis.connectionStats(project);
      expect(stats.imports['src/App.tsx'], greaterThanOrEqualTo(3));
      expect(stats.usedBy['src/utils/format.ts'], greaterThanOrEqualTo(2));
      final clusters = RgAnalysis.clusters(project);
      expect(clusters, isNotEmpty);
      expect(clusters.first.connections >= clusters.last.connections, isTrue);
    });
  });

  group('Security scanner', () {
    test('detects reference+custom patterns, skips placeholders and tests', () {
      const key = 'sk-A1b2C3d4E5f6G7h8I9j0K1l2M3n4O5p6';
      final files = [
        RgFileNode.fromContent(
            'src/config.ts',
            "const apiKey = '$key';\nconst password = 'S3curePass!';\nconst aws = 'AKIAIOSFODNN7ABCDEFG';\nconst db = 'postgres://admin:secret@db.local:5432/app';\n"),
        RgFileNode.fromContent(
            'src/readme.md', 'example: sk-xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx and YOUR_API_KEY\n'),
        RgFileNode.fromContent(
            'test/client.test.ts', "const password = 'testpassword123';\n"),
        RgFileNode.fromContent('.env', 'API_KEY=realkey123456789\n'),
        RgFileNode.fromContent('.env.example', 'API_KEY=your_api_key_here\n'),
        RgFileNode.fromContent('keys/id_rsa', 'no content'),
        RgFileNode.fromContent('certs/server.pem', 'no content'),
        RgFileNode.fromContent('credentials.json', '{}'),
        RgFileNode.fromContent('src/key.pem.txt',
            '-----BEGIN RSA PRIVATE KEY-----\nMIIE...\n'),
        RgFileNode.fromContent('node_modules/pkg/leak.js', "const k = '$key';\n"),
        RgFileNode.fromContent(
            'src/token.ts',
            "const bearer = 'Bearer abcdefghijklmnopqrstuvwxyz123456';\n"),
      ];
      final issues = RgSecurity.scan(files);
      List<RgSecurityIssue> at(String file) =>
          issues.where((i) => i.file == file).toList();
      expect(at('src/config.ts').map((i) => i.secretType).toSet(),
          containsAll(['OpenAI API Key', 'Hardcoded Password', 'AWS Access Key ID', 'Database URL']));
      expect(at('src/config.ts').first.severity, isNotNull);
      // Safe example values in README are skipped.
      expect(at('src/readme.md'), isEmpty);
      // Test-like file skips generic password matches.
      expect(at('test/client.test.ts'), isEmpty);
      // Whole-file .env finding; placeholder-only file skipped.
      final envIssues = at('.env');
      expect(envIssues, hasLength(1));
      expect(envIssues.single.line, 0);
      expect(envIssues.single.secretType, contains('.env'));
      expect(at('.env.example'), isEmpty);
      expect(at('keys/id_rsa').single.secretType, 'Private key file');
      expect(at('keys/id_rsa').single.severity, RgSeverity.critical);
      expect(at('credentials.json').single.secretType, 'Sensitive credentials file');
      expect(at('certs/server.pem').single.severity, RgSeverity.warning);
      expect(at('src/key.pem.txt').map((i) => i.secretType),
          contains('RSA Private Key'));
      expect(at('node_modules/pkg/leak.js'), isEmpty);
      expect(at('src/token.ts').map((i) => i.secretType),
          contains('Generic Bearer Token'));
      // Masking never leaks the raw key.
      final openAi = at('src/config.ts').firstWhere((i) => i.secretType == 'OpenAI API Key');
      expect(openAi.match, key);
      expect(openAi.maskedMatch, isNot(contains('A1b2C3d4E5f6G7h8')));
      final prompt = RgSecurity.aiFixPrompt(openAi);
      expect(prompt, isNot(contains(key)));
      expect(prompt, contains('sk-'));
      expect(prompt, contains('config.ts'));
      final guide = RgSecurity.manualFixGuide(openAi);
      expect(guide, contains('Revoke/rotate'));
      expect(guide, contains('src/config.ts:1'));
      final envGuide = RgSecurity.manualFixGuide(envIssues.single);
      expect(envGuide, contains('.gitignore'));
    });

    test('demo project flags the fake demo secret with safe masking', () {
      final project = CubicRepoGraphService.loadDemo();
      final issues = RgSecurity.scan(project.files);
      expect(issues.any((i) => i.file == 'src/config/demo.ts'), isTrue);
      expect(
        issues
            .where((i) => i.file == 'src/config/demo.ts')
            .map((i) => i.secretType)
            .toSet(),
        containsAll(['OpenAI API Key', 'Hardcoded Password']),
      );
      final md = RgExport.markdown(project, issues: issues);
      expect(md, contains('Security scan'));
      expect(md, contains('src/config/demo.ts'));
      expect(md, isNot(contains('sk-dem0f1e2d3c4b5a69788796a5b4c3d2e1f0a9b8c7')));
      expect(md, isNot(contains('S3cureDemoPass!')));
      final json = jsonEncode(RgExport.jsonData(project, issues: issues));
      expect(json, contains('maskedMatch'));
      expect(json, isNot(contains('sk-dem0f1e2d3c4b5a69788796a5b4c3d2e1f0a9b8c7')));
    });
  });

  group('AI context prompts', () {
    test('explain prompt includes repo tree, neighbours and masked secrets', () {
      final project = CubicRepoGraphService.loadDemo();
      final appPrompt = RgAiContext.explainFile(project, 'src/App.tsx');
      expect(appPrompt.user, contains('demo-app'));
      expect(appPrompt.user, contains('src/App.tsx'));
      expect(appPrompt.user, contains('Folder tree'));
      expect(appPrompt.user, contains('src/components/Header.tsx'));
      expect(appPrompt.user, contains('Used by'));
      expect(appPrompt.user, contains('src/main.tsx'));
      expect(appPrompt.system, contains('architect'));

      final secretPrompt = RgAiContext.explainFile(project, 'src/config/demo.ts');
      // Raw secrets must never reach the model prompt.
      expect(secretPrompt.user,
          isNot(contains('sk-dem0f1e2d3c4b5a69788796a5b4c3d2e1f0a9b8c7')));
      expect(secretPrompt.user, isNot(contains('S3cureDemoPass!')));
      expect(secretPrompt.user, contains('OpenAI API Key'));
      expect(secretPrompt.user, contains('sk-d'));
    });

    test('explain prompt truncates very long files with a marker', () {
      final big = 'x' * 20000;
      final project = CubicRepoGraphService.loadFromFiles([
        _input('root/big.ts', big),
      ]);
      final prompt = RgAiContext.explainFile(project, 'big.ts');
      expect(prompt.user, contains('characters omitted'));
      expect(prompt.user.length, lessThan(20000));
    });

    test('fix prompt is masked and references file + line', () {
      final project = CubicRepoGraphService.loadDemo();
      final issues = RgSecurity.scan(project.files);
      final issue = issues.firstWhere((i) => i.secretType == 'OpenAI API Key');
      final prompt = RgAiContext.fixIssue(project, issue);
      expect(prompt.user, contains('src/config/demo.ts'));
      expect(prompt.user, contains('line 4'));
      expect(prompt.user,
          isNot(contains('sk-dem0f1e2d3c4b5a69788796a5b4c3d2e1f0a9b8c7')));
      expect(prompt.system, contains('security engineer'));
    });

    test('think tags are stripped from model answers', () {
      expect(rgStripThinkTags('<think>secret reasoning</think>Answer'),
          'Answer');
      expect(rgStripThinkTags('Plain answer'), 'Plain answer');
    });
  });

  group('Layouts', () {
    final ids = ['a', 'b', 'c', 'd', 'e'];
    final edges = [
      const RgDependency(source: 'a', target: 'b', type: RgDepType.import_, resolved: true),
      const RgDependency(source: 'b', target: 'c', type: RgDepType.import_, resolved: true),
      const RgDependency(source: 'a', target: 'd', type: RgDepType.import_, resolved: true),
    ];

    test('all layouts return a position for every id', () {
      for (final layout in RgLayouts.layoutIds) {
        final positions = RgLayouts.compute(ids, edges, layout: layout);
        expect(positions.keys.toSet(), ids.toSet(), reason: layout);
      }
    });

    test('force layout is deterministic; grid aligns columns', () {
      final p1 = RgLayouts.compute(ids, edges, layout: 'force');
      final p2 = RgLayouts.compute(ids, edges, layout: 'force');
      for (final id in ids) {
        expect(p1[id]!.x, p2[id]!.x);
        expect(p1[id]!.y, p2[id]!.y);
      }
      final grid = RgLayouts.compute(ids, edges, layout: 'grid');
      expect(grid['a']!.y, grid['c']!.y);
      expect(grid['a']!.x, 0);
      expect(grid['b']!.x, 280);
    });

    test('hierarchy and radial place roots and children sensibly', () {
      final hierarchy = RgLayouts.compute(ids, edges, layout: 'hierarchy');
      expect(hierarchy['a']!.y, 0);
      expect(hierarchy['b']!.y, 170);
      expect(hierarchy['c']!.y, 340);
      expect(hierarchy['d']!.y, 170);
      final radial = RgLayouts.compute(ids, edges, layout: 'radial');
      expect(radial['a']!.y, 0);
      expect(radial['b']!.y.abs() > 100 || radial['b']!.x.abs() > 100, isTrue);
    });

    test('circular layout radius grows with node count', () {
      final circular = RgLayouts.compute(ids, edges, layout: 'circular');
      expect(circular.values.every((p) => p.x != 0 || p.y != 0), isTrue);
      final big = RgLayouts.compute(
          List.generate(20, (i) => 'n$i'), const [], layout: 'circular');
      final r = (big['n0']!.x * big['n0']!.x + big['n0']!.y * big['n0']!.y);
      expect(r, closeTo(20 * 32 * 20 * 32, 1));
    });

    test('all shape layouts and edge styles are available', () {
      expect(RgLayouts.shapeIds.length, 13);
      expect(RgLayouts.edgeStyles.length, 5);
      for (final shape in RgLayouts.shapeIds.where((s) => s != 'auto')) {
        final positions = RgLayouts.compute(ids, edges, shape: shape);
        expect(positions.length, ids.length, reason: shape);
      }
    });
  });

  group('Exports', () {
    test('JSON, Markdown, SVG and PDF contain expected content safely', () async {
      final project = CubicRepoGraphService.loadDemo();
      final issues = RgSecurity.scan(project.files);
      final data = RgExport.jsonData(project, issues: issues);
      expect(data['name'], 'demo-app');
      expect((data['files'] as List).length, project.files.length);
      expect((data['dependencies'] as List).isNotEmpty, isTrue);
      expect((data['circularDependencies'] as List).isNotEmpty, isTrue);
      expect(data['techStack'], contains('React'));
      final json = const JsonEncoder.withIndent('  ').convert(data);
      expect(() => jsonDecode(json), returnsNormally);

      final md = RgExport.markdown(project, issues: issues);
      expect(md, contains('# demo-app — Repository Graph Report'));
      expect(md, contains('Circular dependencies'));
      expect(md, contains('Security scan'));
      expect(md, contains('General best practices'));

      final positions = RgLayouts.compute(
          project.files.where((f) => !f.isBinary).map((f) => f.path).toList(),
          project.dependencies
              .where((d) => d.resolved && !d.isExternal)
              .toList());
      final svg = RgExport.svg(project, positions,
          edgeStyle: 'bezier', issues: issues, dark: true);
      expect(svg, startsWith('<svg'));
      expect(svg, contains('</svg>'));
      expect(svg, contains('main.tsx'));
      expect(svg, contains('<path'));
      expect(svg, contains('stroke="#EF4444"'));

      final pdfBytes = await buildRgPdfReport(project, issues);
      expect(pdfBytes.length, greaterThan(500));
      expect(String.fromCharCodes(pdfBytes.sublist(0, 5)), '%PDF-');
    });
  });
}
