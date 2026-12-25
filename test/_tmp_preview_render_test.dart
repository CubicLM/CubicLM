import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cubiclm/theme/design_tokens.dart';
import 'package:cubiclm/views/typing_speed/typing_speed_presets.dart';
import 'package:cubiclm/views/typing_speed/typing_speed_track.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _racers = [
  TrackRacer(label: 'Present', shortLabel: 'NOW', wpm: 0, color: Color(0xFFD97757), isPresent: true),
  TrackRacer(label: 'Past', shortLabel: 'PAST', wpm: 48, color: Color(0xFF60A5FA)),
  TrackRacer(label: 'Lowest', shortLabel: 'LOW', wpm: 24, color: Color(0xFFFF5A5F)),
  TrackRacer(label: 'Best', shortLabel: 'BEST', wpm: 76, color: Color(0xFF34D399)),
];

Future<void> _loadFont() async {
  const weights = [
    FontWeight.w400,
    FontWeight.w600,
    FontWeight.w700,
    FontWeight.w800,
    FontWeight.w900,
  ];
  final files = {
    FontWeight.w400: r'C:\Windows\Fonts\segoeui.ttf',
    FontWeight.w600: r'C:\Windows\Fonts\seguisb.ttf',
    FontWeight.w700: r'C:\Windows\Fonts\segoeuib.ttf',
    FontWeight.w800: r'C:\Windows\Fonts\segoeuib.ttf',
    FontWeight.w900: r'C:\Windows\Fonts\segoeuib.ttf',
  };
  for (final w in weights) {
    final family = appFont(fontSize: 12, fontWeight: w).fontFamily;
    if (family == null) continue;
    final f = File(files[w]!);
    if (!f.existsSync()) continue;
    final bytes = Uint8List.fromList(await f.readAsBytes());
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
}

Future<void> _shot(
  WidgetTester tester,
  String name, {
  required TypingPreset preset,
  double width = 310,
  bool warming = false,
  bool running = false,
  String overlay = '',
  double progress = 0,
  String hint = 'Start typing to ignite the engine',
  List<TrackRacer> racers = _racers,
}) async {
  final key = GlobalKey();
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      backgroundColor: const Color(0xFFF5F1EA),
      body: Center(
        child: RepaintBoundary(
          key: key,
          child: SizedBox(
            width: width,
            height: 268,
            child: TypingTrackView(
              preset: preset,
              racers: racers,
              warming: warming,
              running: running,
              overlay: overlay,
              stageProgress: progress,
              hint: hint,
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.pump();
  final exception = tester.takeException();
  if (exception != null) {
    // ignore: avoid_print
    print('EXCEPTION in $name: $exception');
  }
  if (warming || running) {
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory(
        r'C:\Users\HP 840G5-i7\AppData\Local\Temp\opencode\typing_preview');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    File('${dir.path}${Platform.pathSeparator}$name.png')
        .writeAsBytesSync(data!.buffer.asUint8List());
  });
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

final _fastRacers = [
  const TrackRacer(label: 'Present', shortLabel: 'NOW', wpm: 62, color: Color(0xFFD97757), isPresent: true),
  const TrackRacer(label: 'Past', shortLabel: 'PAST', wpm: 48, color: Color(0xFF60A5FA)),
  const TrackRacer(label: 'Lowest', shortLabel: 'LOW', wpm: 24, color: Color(0xFFFF5A5F)),
  const TrackRacer(label: 'Best', shortLabel: 'BEST', wpm: 76, color: Color(0xFF34D399)),
];

final _planeRacers = [
  const TrackRacer(label: 'Present', shortLabel: 'NOW', wpm: 96, color: Color(0xFFD97757), isPresent: true),
  const TrackRacer(label: 'Past', shortLabel: 'PAST', wpm: 48, color: Color(0xFF60A5FA)),
  const TrackRacer(label: 'Lowest', shortLabel: 'LOW', wpm: 24, color: Color(0xFFFF5A5F)),
  const TrackRacer(label: 'Best', shortLabel: 'BEST', wpm: 76, color: Color(0xFF34D399)),
];

void main() {
  testWidgets('render preview shots', (tester) async {
    await tester.runAsync(_loadFont);
    await _shot(tester, 'w310_car_idle', preset: TypingPreset.car);
    await _shot(tester, 'w310_bike_idle', preset: TypingPreset.bike);
    await _shot(tester, 'w310_plane_idle', preset: TypingPreset.plane);
    await _shot(
      tester,
      'w310_car_warm',
      preset: TypingPreset.car,
      warming: true,
      overlay: 'READY',
      progress: 0.62,
      hint: 'Keep typing — do not stop!',
    );
    await _shot(
      tester,
      'w310_bike_warm',
      preset: TypingPreset.bike,
      warming: true,
      overlay: '2',
      progress: 0.35,
      hint: 'Keep typing — do not stop!',
    );
    await _shot(
      tester,
      'w310_plane_warm',
      preset: TypingPreset.plane,
      warming: true,
      overlay: '3',
      progress: 0.8,
      hint: 'Keep typing — do not stop!',
    );
    await _shot(
      tester,
      'w310_bike_run',
      preset: TypingPreset.bike,
      running: true,
      overlay: 'GO!',
      hint: 'Type the passage above',
      racers: _fastRacers,
    );
    await _shot(
      tester,
      'w310_plane_run',
      preset: TypingPreset.plane,
      running: true,
      hint: 'Type the passage above',
      racers: _planeRacers,
    );
    await _shot(
      tester,
      'w310_car_stalled',
      preset: TypingPreset.car,
      overlay: 'STALLED',
      hint: 'Keep typing to ignite again',
    );
    await _shot(
      tester,
      'w310_plane_finish',
      preset: TypingPreset.plane,
      overlay: 'FINISH',
      hint: 'Tap New race to run again',
      racers: _planeRacers,
    );
    await _shot(tester, 'w270_car_idle', preset: TypingPreset.car, width: 270);
    await _shot(
      tester,
      'w270_car_warm',
      preset: TypingPreset.car,
      width: 270,
      warming: true,
      overlay: 'READY',
      progress: 0.62,
      hint: 'Keep typing — do not stop!',
    );
    await _shot(
      tester,
      'w270_car_stalled',
      preset: TypingPreset.car,
      width: 270,
      overlay: 'STALLED',
      hint: 'Keep typing to ignite again',
    );
    await _shot(tester, 'w270_plane_idle', preset: TypingPreset.plane, width: 270);
    await _shot(tester, 'w270_bike_idle', preset: TypingPreset.bike, width: 270);
  });
}
