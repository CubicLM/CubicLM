import 'package:cubiclm/services/text_detector_service.dart';
import 'package:cubiclm/views/ai_text_meter.dart';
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

  testWidgets('gauge shows AI and Human percentages', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: AiMeterGauge(aiPercent: 82, verdict: 'Likely AI', confidence: 80),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('AI 82%'), findsOneWidget);
    expect(find.textContaining('Human 18%'), findsOneWidget);
  });
}
