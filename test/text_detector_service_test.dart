import 'package:cubiclm/services/text_detector_service.dart';
import 'package:cubiclm/views/ai_text_detector/ai_text_meter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const aiText =
      "In today's fast-paced digital landscape, it is important to note that artificial intelligence plays a crucial role in modern education. Furthermore, it serves as a testament to the transformative power of technology. Moreover, educational institutions can leverage these tools to foster a seamless learning environment. Ultimately, this highlights the importance of a comprehensive approach.";

  const humanText =
      "Honestly, I didn't expect the lab to go that badly. We spent the whole morning wiring the sensors, arguing about the code, and spilling coffee on the notes. By 3 pm I was exhausted, but somehow the graph finally looked right. My partner laughed. I just wanted a sandwich.";

  test('empty text is handled safely', () {
    final r = TextDetectorService.analyzeHeuristics('   ');
    expect(r.aiProbability, 0);
    expect(r.verdict, 'No text');
    expect(r.stats.words, 0);
  });

  test('formulaic AI text scores higher than casual human text', () {
    final ai = TextDetectorService.analyzeHeuristics(aiText);
    final human = TextDetectorService.analyzeHeuristics(humanText);
    expect(ai.aiProbability, greaterThan(human.aiProbability + 20));
    expect(ai.stats.aiPhraseHits, greaterThan(0));
    expect(ai.signals, isNotEmpty);
  });

  test('stats count words and sentences', () {
    final s = TextDetectorService.statsOf('One two three. Four five!');
    expect(s.words, 5);
    expect(s.sentences, 2);
    expect(s.avgSentenceWords, closeTo(2.5, 0.01));
  });

  test('stats respect word boundaries and avoid phrase double-counting', () {
    final s = TextDetectorService.statsOf('Let us delve into the landscapes.');
    // "delve into" counts once, and "landscapes" should not match "landscape".
    expect(s.aiPhraseHits, 1);
    final t = TextDetectorService.statsOf('Furthermore, moreover, in conclusion.');
    expect(t.aiPhraseHits, 0);
    expect(t.transitionHits, 3);
  });

  test('sentence scoring flags formulaic AI sentences higher than casual ones', () {
    final r = TextDetectorService.analyzeHeuristics(aiText);
    final h = TextDetectorService.analyzeHeuristics(humanText);
    expect(r.sentences, isNotEmpty);
    expect(h.sentences, isNotEmpty);
    final maxAi = r.sentences.map((s) => s.aiScore).reduce((a, b) => a > b ? a : b);
    final maxHuman = h.sentences.map((s) => s.aiScore).reduce((a, b) => a > b ? a : b);
    expect(maxAi, greaterThan(maxHuman));
  });

  test('bangla phrases counted, danda splits sentences, label is Bangla', () {
    final s = TextDetectorService.statsOf(
        'এটি উল্লেখ করা গুরুত্বপূর্ণ যে শিক্ষা গুরুত্বপূর্ণ ভূমিকা পালন করে। আমি মনে করি এটি সত্য।');
    expect(s.aiPhraseHits, greaterThan(0));
    expect(s.sentences, 2);
    expect(s.readabilityLabel, 'Bangla text');
  });

  testWidgets('gauge shows AI and Human percentages', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: AiMeterGauge(aiPercent: 82, verdict: 'Likely AI', confidence: 80),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('AI 82%'), findsOneWidget);
    expect(find.textContaining('Human Score 18%'), findsOneWidget);
  });
}
