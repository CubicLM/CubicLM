import 'package:cubiclm/services/cubic_dns_service.dart';
import 'package:cubiclm/views/cubic_dns_benchmark_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons/lucide_icons.dart';

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(420, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const MaterialApp(home: CubicDnsBenchmarkView()));
  await tester.pump();
}

Future<void> _settle(WidgetTester tester, {int frames = 6}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('home renders catalogue, ticker and benchmark controls',
      (tester) async {
    await _pump(tester);
    expect(find.text('CubicDNS Benchmark'), findsOneWidget);
    expect(find.text('Run benchmark'), findsOneWidget);
    expect(find.textContaining('nodes'), findsWidgets);
    expect(find.text('Grid'), findsOneWidget);
    expect(find.text('Leaders'), findsOneWidget);
    expect(find.text('Charts'), findsOneWidget);
    expect(find.text('Map'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(-220, 0));
    await tester.pump();
    expect(find.text('Profile'), findsWidgets);
    // First provider cards are visible.
    expect(find.text('Cloudflare'), findsWidgets);
  });

  testWidgets('filters expand and restrict the grid', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Filters'));
    await tester.pump();
    await _settle(tester);
    expect(find.text('Capability matrix'), findsOneWidget);
    expect(find.text('Ad Blocking'), findsOneWidget);
    expect(find.text('All Regions'), findsOneWidget);

    await tester.tap(find.text('Ad Blocking'));
    await tester.pump();
    await _settle(tester);
    expect(find.textContaining('Filters (1)'), findsOneWidget);

    // Turn the capability filter back off so Cloudflare (non-blocking)
    // is included again, then search.
    await tester.tap(find.textContaining('Ad Blocking').first);
    await tester.pump();
    await _settle(tester);
    final searchField = find.byType(TextField).first;
    await tester.tap(searchField);
    await tester.pump();
    await tester.enterText(searchField, 'cloudflare');
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    for (var i = 0;
        i < 10 && find.textContaining('Cloudflare').evaluate().isEmpty;
        i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -1200));
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.textContaining('Cloudflare'), findsWidgets);
  });

  testWidgets('provider details sheet shows endpoints and copy actions',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final provider = dnsProviders.firstWhere((p) => p.id == 'cf-std');
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: DnsDetailsSheet(
          provider: provider,
          result: const DnsTestResult(
            providerId: 'cf-std',
            minLatency: 8,
            avgLatency: 12,
            maxLatency: 20,
            successRate: 100,
            reliability: 100,
            score: 95,
            status: DnsResultStatus.complete,
            samples: [10, 12, 14],
          ),
          isTesting: false,
          onTest: () {},
        ),
      ),
    ));
    await tester.pump();
    expect(find.text('Cloudflare'), findsWidgets);
    expect(find.textContaining('Security'), findsWidgets);
    await tester.scrollUntilVisible(find.text('Test now'), 120,
        scrollable: find.byType(Scrollable).first);
    await tester.pump();
    expect(find.text('Test now'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Copy Private DNS'), 120,
        scrollable: find.byType(Scrollable).first);
    await tester.pump();
    expect(find.text('Copy Private DNS'), findsOneWidget);
    for (var i = 0;
        i < 10 && find.textContaining('LATENCY SAMPLES').evaluate().isEmpty;
        i++) {
      await tester.drag(find.byType(ListView).first, const Offset(0, 400));
      await tester.pump(const Duration(milliseconds: 250));
    }
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.textContaining('LATENCY SAMPLES'), findsOneWidget);
  });

  testWidgets('export sheet is empty-state safe without results',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: DnsExportSheet(providers: [], results: {}),
      ),
    ));
    await tester.pump();
    expect(find.text('Export Results'), findsOneWidget);
    expect(find.textContaining('Run the benchmark first'), findsOneWidget);
    expect(find.byIcon(LucideIcons.download), findsOneWidget);
  });

  testWidgets('charts and map tabs show empty-state prompts',
      (tester) async {
    await _pump(tester);
    await tester.ensureVisible(find.text('Charts'));
    await tester.tap(find.text('Charts'));
    await tester.pump();
    await _settle(tester);
    expect(find.text('Run the benchmark to see charts.'), findsOneWidget);

    await tester.ensureVisible(find.text('Map'));
    await tester.tap(find.text('Map'));
    await tester.pump();
    await _settle(tester);
    expect(find.text('Spatial node matrix'), findsOneWidget);
    expect(find.text('Sub 100ms'), findsOneWidget);
  });

  testWidgets('no overflow at device size with filters open', (tester) async {
    // Redmi K20 Pro logical size: 1080x2340 @ DPR 2.75. The filters panel
    // plus the progress card must fit without a RenderFlex overflow.
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: CubicDnsBenchmarkView()));
    await tester.pump();
    await tester.tap(find.text('Filters'));
    await tester.pump();
    await _settle(tester);
    await tester.tap(find.text('Asia'));
    await tester.pump();
    await _settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('63 / 294 nodes'), findsOneWidget);
  });
}
