import 'dart:convert';

import 'package:cubiclm/services/cubic_repo_graph_service.dart';
import 'package:cubiclm/views/cubic_repo_graph_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons/lucide_icons.dart';

Future<void> _pumpHome(WidgetTester tester) async {
  tester.view.physicalSize = const Size(420, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const MaterialApp(home: CubicRepoGraphView()));
  await tester.pump();
}

Future<void> _settle(WidgetTester tester, {int frames = 8}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _loadDemo(WidgetTester tester) async {
  await _pumpHome(tester);
  await tester.scrollUntilVisible(
      find.text('Initialize demo project'), 200,
      scrollable: find.byType(Scrollable).first);
  await tester.tap(find.text('Initialize demo project'));
  await tester.pump();
  await _settle(tester);
}

void main() {
  testWidgets('home renders ingest UI and loads the demo project',
      (tester) async {
    await _pumpHome(tester);
    expect(find.text('CubicRepository Graph'), findsOneWidget);
    expect(find.text('Surgical Codebase Mapping Engine'), findsOneWidget);
    expect(find.text('GITHUB REPOSITORY'), findsOneWidget);
    expect(find.text('demo-app'), findsNothing);

    await tester.scrollUntilVisible(
        find.text('Initialize demo project'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Initialize demo project'));
    await tester.pump();
    await _settle(tester);

    // Graph screen with project name + stats bar + mini-map.
    expect(find.text('demo-app'), findsOneWidget);
    expect(find.textContaining('files'), findsWidgets);
    expect(find.textContaining('links'), findsWidgets);
    expect(find.textContaining('security'), findsWidgets);
    expect(find.byKey(const ValueKey('rg-minimap')), findsOneWidget);

    // Guide sheet from the overflow menu.
    await tester.tap(find.byIcon(LucideIcons.moreVertical));
    await tester.pump();
    await _settle(tester, frames: 4);
    await tester.tap(find.text('System deep dive — guide'));
    await tester.pump();
    await _settle(tester);
    expect(find.textContaining('System Deep Dive'), findsWidgets);
    expect(find.text('PIPELINE STAGES'), findsOneWidget);
    expect(find.text('Ingestion & virtualization'), findsOneWidget);
  });

  testWidgets('intelligence panel shows architecture + security findings',
      (tester) async {
    await _loadDemo(tester);
    await tester.tap(find.byTooltip('Intelligence'));
    await tester.pump();
    await _settle(tester);

    expect(find.text('Intelligence'), findsOneWidget);
    expect(find.text('ARCHITECTURE ASSESSMENT'), findsOneWidget);
    expect(find.text('ENTRY POINTS'), findsOneWidget);

    // Switch to Security tab.
    await tester.tap(find.textContaining('Security ('));
    await tester.pump();
    await _settle(tester);
    expect(find.textContaining('Critical'), findsWidgets);
    expect(find.textContaining('OpenAI API Key'), findsWidgets);

    // Open an issue sheet and toggle tabs.
    await tester.tap(find.textContaining('OpenAI API Key').first);
    await tester.pump();
    await _settle(tester);
    expect(find.text('Manual Guide'), findsOneWidget);
    expect(find.text('AI Fix Prompt'), findsOneWidget);
    expect(find.text('Copy manual guide'), findsOneWidget);
    await tester.tap(find.text('AI Fix Prompt'));
    await tester.pump();
    expect(find.text('Copy AI fix prompt'), findsOneWidget);
  });

  testWidgets('customise and export sheets open with controls', (tester) async {
    await _loadDemo(tester);

    await tester.tap(find.byTooltip('Customise'));
    await tester.pump();
    await _settle(tester);
    expect(find.text('Visual Engine Parameters'), findsOneWidget);
    expect(find.text('COLOR PROTOCOL'), findsOneWidget);
    await tester.tap(find.text('Shapes'));
    await tester.pump();
    await _settle(tester);
    expect(find.textContaining('GEOMETRIC PRIMITIVES'), findsOneWidget);
    expect(find.text('Star'), findsOneWidget);
    // Close sheet.
    await tester.tap(find.byIcon(LucideIcons.x).last);
    await tester.pump();
    await _settle(tester);

    // Export via popup menu.
    await tester.tap(find.byIcon(LucideIcons.moreVertical));
    await tester.pump();
    await _settle(tester);
    await tester.tap(find.text('Export graph / report'));
    await tester.pump();
    await _settle(tester);
    expect(find.text('Export Graph'), findsOneWidget);
    expect(find.text('PNG Image'), findsOneWidget);
    expect(find.text('SVG Vector'), findsOneWidget);
    expect(find.text('JSON Data'), findsOneWidget);
    expect(find.text('Markdown Report'), findsOneWidget);
  });

  testWidgets('presentation mode hides app bar and stats overlays',
      (tester) async {
    await _loadDemo(tester);
    expect(find.byType(AppBar), findsOneWidget);
    await tester.tap(find.byIcon(LucideIcons.moreVertical));
    await tester.pump();
    await _settle(tester);
    await tester.tap(find.text('Presentation mode'));
    await tester.pump();
    await _settle(tester);
    expect(find.byType(AppBar), findsNothing);
    expect(find.byTooltip('Exit presentation'), findsOneWidget);
  });

  testWidgets('code inspector renders code, security banner and issue lines',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final project = CubicRepoGraphService.loadDemo();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: RgCodeViewSheet(
          project: project,
          initialPath: 'src/config/demo.ts',
          theme: rgThemeById('dark'),
          onOpenPath: (_, {line}) {},
        ),
      ),
    ));
    await _settle(tester, frames: 4);
    expect(find.textContaining('security issue'), findsWidgets);
    expect(find.textContaining('sessionToken'), findsWidgets);
    expect(find.textContaining('Copy code'), findsNothing); // tooltip only
    expect(find.byIcon(LucideIcons.copy), findsOneWidget);

    // Tap the highlighted sessionToken line to open the issue sheet.
    await tester.tap(find.textContaining('sessionToken').first);
    await tester.pump();
    await _settle(tester);
    expect(find.text('Manual Guide'), findsOneWidget);

    // Copy prompt button works.
    await tester.tap(find.text('AI Fix Prompt'));
    await tester.pump();
    expect(find.text('Copy AI fix prompt'), findsOneWidget);
  });

  testWidgets('GitHub URL flow loads mocked repository and surfaces errors',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final files = <String, String>{
      'main.ts': "import './util';\nconsole.log('hi');\n",
      'util.ts': 'export const u = 1;\n',
    };
    final client = MockClient((request) async {
      final url = request.url.toString();
      if (url.endsWith('/repos/acme/demo')) {
        return http.Response(
          jsonEncode({
            'name': 'demo',
            'full_name': 'acme/demo',
            'description': 'Mocked repo',
            'stargazers_count': 3,
            'forks_count': 1,
            'watchers_count': 3,
            'open_issues_count': 0,
            'license': {'spdx_id': 'MIT'},
            'topics': <String>[],
            'language': 'TypeScript',
            'created_at': '2024-01-01T00:00:00Z',
            'updated_at': '2025-01-01T00:00:00Z',
            'size': 1,
            'default_branch': 'main',
            'fork': false,
            'html_url': 'https://github.com/acme/demo',
            'owner': {'login': 'acme', 'avatar_url': ''},
          }),
          200,
        );
      }
      if (url.endsWith('/repos/acme/demo/languages')) {
        return http.Response(jsonEncode({'TypeScript': 10}), 200);
      }
      if (url.contains('/git/trees/main')) {
        return http.Response(
          jsonEncode({
            'tree': [
              for (final e in files.entries)
                {'type': 'blob', 'path': e.key, 'size': e.value.length}
            ]
          }),
          200,
        );
      }
      if (url.startsWith('https://raw.githubusercontent.com/acme/demo/main/')) {
        final path = request.url.pathSegments.skip(3).join('/');
        return http.Response(files[path] ?? '', files.containsKey(path) ? 200 : 404);
      }
      if (url.endsWith('/repos/acme/missing')) {
        return http.Response('{}', 404);
      }
      return http.Response('not found', 404);
    });

    await tester.pumpWidget(
        MaterialApp(home: CubicRepoGraphView(httpClient: client)));
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'acme/demo');
    await tester.tap(find.text('Execute — map repository'));
    // Wait for the mocked load to finish (animation repeats, so no settle).
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.text('demo').evaluate().isNotEmpty) break;
    }
    expect(find.text('demo'), findsOneWidget);
    expect(find.textContaining('2 files'), findsWidgets);

    // Go home and try a missing repo → error card with retry.
    await tester.tap(find.byIcon(LucideIcons.moreVertical));
    await tester.pump();
    await _settle(tester, frames: 4);
    await tester.tap(find.text('Load another repo'));
    await tester.pump();
    await _settle(tester, frames: 4);
    await tester.enterText(find.byType(TextField).first, 'acme/missing');
    await tester.tap(find.text('Execute — map repository'));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.textContaining('not found').evaluate().isNotEmpty) break;
    }
    expect(find.textContaining('not found'), findsWidgets);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('canvas tap selects a node and second tap opens code view',
      (tester) async {
    await _loadDemo(tester);
    // Scan the canvas for a node hit point (selection bar shows "Code").
    Offset? hit;
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    outer:
    for (var y = 140.0; y < size.height - 140; y += 26) {
      for (var x = 30.0; x < size.width - 30; x += 26) {
        await tester.tapAt(Offset(x, y));
        await tester.pump(const Duration(milliseconds: 60));
        if (find.text('More').evaluate().isNotEmpty) {
          hit = Offset(x, y);
          break outer;
        }
      }
    }
    expect(hit, isNotNull, reason: 'no canvas node responded to taps');
    // Second tap on the same node quickly (manual double-tap window).
    await tester.tapAt(hit!);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    // Code inspector sheet should be open (copy icon in its header).
    expect(find.byIcon(LucideIcons.copy), findsWidgets);
    expect(find.textContaining('lines'), findsWidgets);
  });

  testWidgets('AI sheet renders explain UI and surfaces model errors',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final project = CubicRepoGraphService.loadDemo();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: RgAiSheet(project: project, filePath: 'src/App.tsx'),
      ),
    ));
    await tester.pump();
    expect(find.text('Explain with AI'), findsOneWidget);
    expect(find.textContaining('src/App.tsx'), findsWidgets);
    expect(find.text('Ask AI'), findsOneWidget);
    await tester.tap(find.text('Ask AI'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    // No model is configured in the test harness -> friendly error banner.
    expect(find.byIcon(LucideIcons.alertTriangle), findsOneWidget);
  });

  testWidgets('AI fix sheet shows issue summary and prompt modes',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final project = CubicRepoGraphService.loadDemo();
    final issue = RgSecurity.scan(project.files)
        .firstWhere((i) => i.secretType == 'OpenAI API Key');
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: RgAiSheet(project: project, issue: issue),
      ),
    ));
    await tester.pump();
    expect(find.text('Ask AI to fix'), findsOneWidget);
    expect(find.textContaining('OpenAI API Key'), findsWidgets);
    expect(find.textContaining('src/config/demo.ts'), findsWidgets);
  });

  testWidgets('graph follows app light theme by default', (tester) async {
    await _loadDemo(tester);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    final bg = scaffold.backgroundColor;
    expect(bg, isNotNull);
    // Light app theme -> light (not the forced classic-dark) graph surface.
    expect(bg!.toARGB32(), isNot(0xFF0A0A0A));
    expect(bg.computeLuminance(), greaterThan(0.5));
  });

  testWidgets('node context sheet lists imports and used-by', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final project = CubicRepoGraphService.loadDemo();
    final file = project.fileByPath('src/App.tsx')!;
    final derived = RgDerived.build(project);
    var opened = '';
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: RgNodeContextSheet(
          file: file,
          project: project,
          derived: derived,
          onOpenCode: () {},
          onSelect: () {},
          onOpenPath: (p) => opened = p,
        ),
      ),
    ));
    await _settle(tester, frames: 4);
    expect(find.textContaining('IMPORTS'), findsOneWidget);
    expect(find.textContaining('USED BY'), findsOneWidget);
    expect(find.textContaining('src/App.tsx'), findsWidgets);
    // Tap an import chip to invoke callback.
    final importFinder = find.textContaining('→ src/components/Header.tsx');
    if (importFinder.evaluate().isNotEmpty) {
      await tester.tap(importFinder.first);
      expect(opened, 'src/components/Header.tsx');
    }
  });
}
