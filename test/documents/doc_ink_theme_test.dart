import 'package:cubiclm/views/documents/doc_catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('DocInk follows light theme via extension', (tester) async {
    Color? seenBg;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          brightness: Brightness.light,
          extensions: const [DocInk.light],
        ),
        home: Builder(
          builder: (context) {
            seenBg = DocInk.of(context).bg;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(seenBg, DocInk.light.bg);
    expect(seenBg, isNot(DocInk.dark.bg));
  });

  testWidgets('DocInk follows dark theme via extension', (tester) async {
    Color? seenBg;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          brightness: Brightness.dark,
          extensions: const [DocInk.dark],
        ),
        home: Builder(
          builder: (context) {
            seenBg = DocInk.of(context).bg;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(seenBg, DocInk.dark.bg);
  });

  testWidgets('DocInk falls back to brightness without extension',
      (tester) async {
    Color? seenBg;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.light),
        home: Builder(
          builder: (context) {
            seenBg = DocInk.of(context).bg;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(seenBg, DocInk.light.bg);
  });
}
