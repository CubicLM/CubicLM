import 'dart:io';

import 'package:cubiclm/services/typing_speed_service.dart';
import 'package:cubiclm/views/typing_speed/typing_speed_meter.dart';
import 'package:cubiclm/views/typing_speed/typing_speed_presets.dart';
import 'package:cubiclm/views/typing_speed/typing_speed_track.dart';
import 'package:cubiclm/views/typing_speed_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart' hide EnginePhase;
import 'package:lucide_icons/lucide_icons.dart';

void main() {
  const passage =
      'Speed is useless without accuracy. Every wrong word costs you momentum.';

  group('analysis', () {
    test('clean typing reports full speed factor and no mistakes', () {
      final a = TypingSpeedService.analyze(
        reference: passage,
        typed: passage,
        elapsed: const Duration(seconds: 30),
      );
      expect(a.mistakes, isEmpty);
      expect(a.wrongWords, 0);
      expect(a.wrongSentences, 0);
      expect(a.speedFactor, 1.0);
      expect(a.sentencesTyped, 2);
      expect(a.sentencesTotal, 2);
      expect(a.complete, isTrue);
      expect(a.accuracy, 1.0);
      expect(a.netWpm, greaterThan(0));
      expect(a.effectiveWpm, closeTo(a.netWpm, 0.0001));
    });

    test('word still being typed is not judged', () {
      final a = TypingSpeedService.analyze(
        reference: passage,
        typed: 'Speed is usel',
        elapsed: const Duration(seconds: 5),
      );
      expect(a.judgedWords, 2);
      expect(a.mistakes, isEmpty);
    });

    test('wrong keyword is recorded with expected and typed word', () {
      final a = TypingSpeedService.analyze(
        reference: passage,
        typed: 'Speed is useless without accurasy. ',
        elapsed: const Duration(seconds: 10),
      );
      expect(a.wrongWords, 1);
      // Reference words are stored without surrounding punctuation.
      expect(a.mistakes.first.expected, 'accuracy');
      expect(a.mistakes.first.typed, 'accurasy.');
      expect(a.mistakes.first.sentenceIndex, 0);
      expect(a.speedFactor, lessThan(1.0));
    });

    test('wrong sentence drops speed and score', () {
      final clean = TypingSpeedService.analyze(
        reference: passage,
        typed: passage,
        elapsed: const Duration(seconds: 30),
      );
      final wrong = TypingSpeedService.analyze(
        reference: passage,
        typed: 'Speed is useless without accurasy. Every wrong word costs you momentum.',
        elapsed: const Duration(seconds: 30),
      );
      expect(wrong.wrongSentences, 1);
      expect(wrong.effectiveWpm, lessThan(clean.effectiveWpm));
      expect(wrong.score, lessThan(clean.score));
      expect(wrong.speedFactor, lessThan(clean.speedFactor));
    });

    test('extra words past the passage count as mistakes', () {
      final a = TypingSpeedService.analyze(
        reference: passage,
        typed: '$passage extra word ',
        elapsed: const Duration(seconds: 30),
      );
      expect(a.wrongWords, 2);
      expect(a.mistakes.last.isExtra, isTrue);
    });

    test('rates per second, millisecond and nanosecond scale correctly', () {
      final a = TypingSpeedService.analyze(
        reference: passage,
        typed: passage,
        elapsed: const Duration(seconds: 10),
      );
      expect(a.wordsPerSecond, closeTo(a.typedWords / 10, 0.0001));
      expect(a.wordsPerMillisecond, closeTo(a.wordsPerSecond / 1000, 1e-9));
      expect(a.wordsPerNanosecond, closeTo(a.wordsPerSecond / 1e9, 1e-15));
    });

    test('zero elapsed time does not divide by zero', () {
      final a = TypingSpeedService.analyze(
        reference: passage,
        typed: 'Speed',
        elapsed: Duration.zero,
      );
      expect(a.grossWpm, 0);
      expect(a.wordsPerSecond, 0);
      expect(a.wordsPerNanosecond, 0);
      expect(a.score, 0);
    });

    test('bangla passage splits on danda', () {
      final sentences = TypingSpeedService.splitSentences('আমি যাচ্ছি। তুমি আসবে।');
      expect(sentences.length, 2);
      expect(TypingSpeedService.referenceWords('আমি যাচ্ছি।').length, 2);
    });

    test('short runs are not recordable', () {
      final a = TypingSpeedService.analyze(
        reference: passage,
        typed: 'Speed is useless',
        elapsed: const Duration(seconds: 2),
      );
      expect(TypingSpeedService.isRecordable(a, const Duration(seconds: 2)),
          isFalse);
      expect(
        TypingSpeedService.isRecordable(
          TypingSpeedService.analyze(
            reference: passage,
            typed: passage,
            elapsed: const Duration(seconds: 20),
          ),
          const Duration(seconds: 20),
        ),
        isTrue,
      );
    });
  });

  group('engine ignition', () {
    test('stays idle with no typing', () {
      final e = TypingSpeedService.newIgnition();
      final t0 = DateTime(2026, 1, 1, 10);
      expect(e.tick(t0), EnginePhase.idle);
      expect(e.isRunning, isFalse);
    });

    test('warms up through READY 1 2 3 then runs', () {
      final e = TypingSpeedService.newIgnition();
      var now = DateTime(2026, 1, 1, 10);
      e.onKeystroke(now);
      expect(e.phase, EnginePhase.ready);
      final seen = <EnginePhase>[e.phase];
      for (var i = 0; i < 60 && !e.isRunning; i++) {
        for (var k = 0; k < 5; k++) {
          now = now.add(const Duration(milliseconds: 160));
          e.onKeystroke(now);
        }
        seen.add(e.tick(now));
      }
      expect(seen, containsAll(<EnginePhase>[
        EnginePhase.ready,
        EnginePhase.one,
        EnginePhase.two,
        EnginePhase.three,
      ]));
      expect(e.phase, EnginePhase.running);
      expect(e.runStart, isNotNull);
    });

    test('stopping typing during the countdown stalls the engine', () {
      final e = TypingSpeedService.newIgnition();
      var now = DateTime(2026, 1, 1, 10);
      e.onKeystroke(now);
      now = now.add(const Duration(milliseconds: 300));
      e.onKeystroke(now);
      expect(e.isWarming, isTrue);

      // Silence longer than maxIdleGap.
      now = now.add(EngineIgnition.maxIdleGap + const Duration(milliseconds: 50));
      expect(e.tick(now), EnginePhase.idle);
      expect(e.stalled, isTrue);
      expect(e.isRunning, isFalse);
      expect(e.label, 'STALLED');
    });

    test('one-key mashing cannot advance a stage', () {
      final e = TypingSpeedService.newIgnition();
      var now = DateTime(2026, 1, 1, 10);
      e.onKeystroke(now);
      now = now.add(const Duration(milliseconds: 200));
      e.onKeystroke(now);
      now = now.add(const Duration(milliseconds: 800));
      expect(e.tick(now), EnginePhase.ready);
    });

    test('stalled engine restarts warm-up on next keystroke', () {
      final e = TypingSpeedService.newIgnition();
      var now = DateTime(2026, 1, 1, 10);
      e.onKeystroke(now);
      now = now.add(EngineIgnition.maxIdleGap + const Duration(seconds: 1));
      e.tick(now);
      expect(e.stalled, isTrue);
      e.onKeystroke(now);
      expect(e.phase, EnginePhase.ready);
      expect(e.stalled, isFalse);
    });

    test('finish only applies while running', () {
      final e = TypingSpeedService.newIgnition();
      e.finish();
      expect(e.phase, EnginePhase.idle);
      e.reset();
      expect(e.phase, EnginePhase.idle);
    });
  });

  group('records', () {
    test('book derives best, lowest and past cars', () {
      final book = TypingRecordBook([
        TypingRecord(
          wpm: 40,
          accuracy: 0.9,
          score: 100,
          words: 20,
          mistakes: 1,
          preset: 'Car',
          at: DateTime(2026, 1, 1),
        ),
        TypingRecord(
          wpm: 70,
          accuracy: 0.95,
          score: 200,
          words: 30,
          mistakes: 0,
          preset: 'Car',
          at: DateTime(2026, 1, 2),
        ),
        TypingRecord(
          wpm: 55,
          accuracy: 0.92,
          score: 150,
          words: 25,
          mistakes: 2,
          preset: 'Bike',
          at: DateTime(2026, 1, 3),
        ),
      ]);
      expect(book.best!.wpm, 70);
      expect(book.lowest!.wpm, 40);
      expect(book.latest!.wpm, 55);
      expect(book.previous!.wpm, 70);
      expect(TypingRecordBook.empty.best, isNull);
    });

    test('store round-trips records and survives corrupt data', () async {
      final dir = await Directory.systemTemp.createTemp('typing_speed_test');
      addTearDown(() => dir.delete(recursive: true));
      final store = TypingSpeedStore(rootOverride: dir);

      expect((await store.load()).isEmpty, isTrue);

      await store.add(TypingRecord(
        wpm: 61.5,
        accuracy: 0.93,
        score: 180,
        words: 42,
        mistakes: 3,
        preset: 'Plane',
        at: DateTime(2026, 2, 1),
      ));
      final book = await store.load();
      expect(book.records.length, 1);
      expect(book.best!.wpm, closeTo(61.5, 0.001));
      expect(book.best!.preset, 'Plane');

      await File('${dir.path}${Platform.pathSeparator}records.json')
          .writeAsString('not json at all');
      expect((await store.load()).isEmpty, isTrue);

      await store.clear();
      expect((await store.load()).isEmpty, isTrue);
    });

    test('record decoding rejects broken entries', () {
      expect(TypingRecord.fromMap({'wpm': 'fast'}), isNull);
      expect(TypingRecord.fromMap({}), isNull);
      final ok = TypingRecord.fromMap({'wpm': 30, 'accuracy': 5});
      expect(ok, isNotNull);
      expect(ok!.accuracy, 1.0);
    });
  });

  testWidgets('meter renders speed readout', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: TypingSpeedMeter(
          wpm: 60,
          preset: TypingPreset.meter,
          caption: 'Type to start',
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('60 WPM'), findsOneWidget);
    expect(find.text('Type to start'), findsOneWidget);
  });

  testWidgets('screen renders presets, passage and typing box',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: TypingSpeedView(),
    ));
    await tester.pump();
    expect(find.text('CubicType Speed Checker'), findsOneWidget);
    expect(find.text('Analog Meter'), findsWidgets);
    expect(find.text('Car'), findsWidgets);
    expect(find.text('Bike'), findsWidgets);
    expect(find.text('Plane'), findsWidgets);
    expect(find.text('Start typing to ignite the engine'), findsOneWidget);

    // The typing box sits below the fold — scroll to it.
    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.textContaining('READY'), findsWidgets);
    // Let the periodic engine timer drain before teardown.
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('info sheet documents the engine start rule', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: TypingSpeedView(),
    ));
    await tester.pump();
    await tester.tap(find.byIcon(LucideIcons.info).first);
    // Pending timers (engine loop + track ticker while active) mean
    // pumpAndSettle is unnecessary; pump the sheet and unmount explicitly.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('Engine start'), findsWidgets);
    expect(find.textContaining('READY'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('track preview keeps overlay, hint and scene tag readable',
      (tester) async {
    Widget buildTrack(double width) => MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: width,
                height: kTrackPreviewHeight,
                child: TypingTrackView(
                  preset: TypingPreset.car,
                  racers: const [
                    TrackRacer(
                      label: 'Present',
                      shortLabel: 'NOW',
                      wpm: 0,
                      color: Color(0xFFD97757),
                      isPresent: true,
                    ),
                  ],
                  warming: true,
                  overlay: 'READY',
                  stageProgress: 0.5,
                  hint: 'Keep typing — do not stop!',
                ),
              ),
            ),
          ),
        );

    await tester.pumpWidget(buildTrack(310));
    await tester.pump();
    expect(find.text('READY'), findsOneWidget);
    expect(find.byKey(const ValueKey('typing-track-overlay')), findsOneWidget);
    expect(find.byKey(const ValueKey('typing-track-hint')), findsOneWidget);
    expect(find.text('NIGHT HIGHWAY'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Narrow previews drop the scene-tag text so the hint row has room.
    await tester.pumpWidget(buildTrack(270));
    await tester.pump();
    expect(find.byKey(const ValueKey('typing-track-scene-tag')), findsOneWidget);
    expect(find.text('NIGHT HIGHWAY'), findsNothing);
    expect(find.byKey(const ValueKey('typing-track-overlay')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Unmount so the warm-up ticker and engine timers are disposed.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  test('presets expose distinct environments and scales', () {
    expect(TypingPreset.meter.hasTrack, isFalse);
    expect(TypingPreset.car.hasTrack, isTrue);
    expect(TypingPreset.plane.displaySpeed(50),
        greaterThan(TypingPreset.bike.displaySpeed(50)));
    expect(TypingPreset.car.fraction(1000), 1.0);
  });

  group('live speed', () {
    test('reports recent speed and decays to zero when idle', () {
      final live = TypingSpeedService.newLiveSpeed();
      final t0 = DateTime(2026, 3, 1, 12);
      live.sample(t0, 0);
      live.sample(t0.add(const Duration(seconds: 1)), 15);
      live.sample(t0.add(const Duration(seconds: 2)), 30);
      // 30 chars in 2 s = 6 words / (2/60) min = 180 WPM.
      final wpm = live.wpmAt(t0.add(const Duration(seconds: 2)));
      expect(wpm, closeTo(180, 1.0));
      // Idle past the cutoff → 0.
      expect(live.wpmAt(t0.add(const Duration(seconds: 5))), 0);
      // Before any sample → 0.
      expect(TypingSpeedService.newLiveSpeed().wpmAt(t0), 0);
    });

    test('reset clears the window', () {
      final live = TypingSpeedService.newLiveSpeed();
      final t0 = DateTime(2026, 3, 1, 12);
      live.sample(t0, 0);
      live.sample(t0.add(const Duration(seconds: 1)), 20);
      expect(live.wpmAt(t0.add(const Duration(seconds: 1))), greaterThan(0));
      live.reset();
      expect(live.isEmpty, isTrue);
      expect(live.wpmAt(t0.add(const Duration(seconds: 1))), 0);
    });
  });

  group('guards', () {
    test('bulk insert (paste) is detected, normal typing is not', () {
      expect(
          TypingSpeedService.isBulkInsert('The quick', 'The quick brown fox jumps'),
          isTrue);
      expect(TypingSpeedService.isBulkInsert('The quick', 'The quick b'), isFalse);
      // Deletions are not pastes.
      expect(
          TypingSpeedService.isBulkInsert('The quick brown fox', 'The quick'),
          isFalse);
    });

    test('custom passage validation', () {
      expect(TypingSpeedService.validatePassage('too short'), isNotNull);
      expect(
        TypingSpeedService.validatePassage(
            'One two three four five six seven eight nine ten eleven twelve.'),
        isNull,
      );
    });

    test('completion requires every reference word judged, not just length',
        () {
      // Same character count as the passage but fewer real words.
      final a = TypingSpeedService.analyze(
        reference: passage,
        typed: 'Speed is useless without accuracy Every wrong word costs you momentum',
        elapsed: const Duration(seconds: 10),
      );
      expect(a.complete, isTrue);
      final b = TypingSpeedService.analyze(
        reference: passage,
        typed: 'Speed is useless without accuracy. Every wrong',
        elapsed: const Duration(seconds: 10),
      );
      expect(b.complete, isFalse);
    });
  });
}
