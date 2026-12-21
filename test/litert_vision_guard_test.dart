import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/inference_litert.dart';

/// Regression: sending image/audio content to a text-only LiteRT engine
/// used to reach the native layer and abort the process (SIGSEGV
/// tombstone on device). The Dart layer must refuse before any native
/// call — these tests never touch the platform channel because the guard
/// returns first.
void main() {
  test('image on a text-only engine refuses gracefully', () async {
    final engine = LiteRtEngine();
    final result = await engine.generate(
      prompt: 'What is in this image?',
      systemPrompt: 'You are helpful.',
      maxTokens: 64,
      temperature: 0.7,
      imagePath: '/tmp/photo.jpg',
    );
    expect(result, contains('vision'));
    expect(result, startsWith('ERROR'));
  });

  test('audio input is refused (audio backend never enabled)', () async {
    final engine = LiteRtEngine();
    final result = await engine.generate(
      prompt: 'Transcribe this.',
      systemPrompt: 'You are helpful.',
      maxTokens: 64,
      temperature: 0.7,
      audioPath: '/tmp/clip.m4a',
    );
    expect(result, contains('Audio'));
    expect(result, startsWith('ERROR'));
  });

  test('plain text still reaches the native guard (no model loaded)', () async {
    final engine = LiteRtEngine();
    expect(
      () => engine.generate(
        prompt: 'hello',
        systemPrompt: 'You are helpful.',
        maxTokens: 16,
        temperature: 0.7,
      ),
      throwsA(isA<Exception>()),
    );
  });
}
