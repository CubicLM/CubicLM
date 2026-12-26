import 'dart:typed_data';

import 'package:cubiclm/services/text_processing_toolkit_service.dart';
import 'package:cubiclm/views/text_processing_toolkit_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart' as pdf;
import 'package:pdf/widgets.dart' as pw;

void main() {
  final fallback = TptRuntimeData.fallback;

  group('catalog completeness', () {
    test('has 165 tools in 14 categories with unique slugs', () {
      expect(tptTools.length, 165);
      expect(tptCategories.length, 14);
      final slugs = tptTools.map((t) => t.slug).toList();
      expect(slugs.toSet().length, 165, reason: 'duplicate slugs found');
      for (final tool in tptTools) {
        final keys = tool.fields.map((f) => f.key).toList();
        expect(keys.toSet().length, keys.length,
            reason: 'duplicate field keys in ${tool.slug}');
      }
    });

    test('every tool resolves through defaultsFor', () {
      for (final tool in tptTools) {
        final defaults = TextProcessingToolkitService.defaultsFor(tool.slug);
        expect(defaults.length, tool.fields.length, reason: tool.slug);
      }
    });

    test('unknown slug returns an error result, never throws', () async {
      final result = await TextProcessingToolkitService.run(
          'no-such-tool', {}, data: fallback);
      expect(result.ok, isFalse);
      expect(result.error, contains('Unknown tool'));
    });
  });

  group('representative runners', () {
    test('roman numerals round-trip', () async {
      final toRoman = await TextProcessingToolkitService.run(
          'roman-numeral', {'input': '2024', 'mode': 'n2r'},
          data: fallback);
      expect(toRoman.ok, isTrue, reason: toRoman.error);
      expect(toRoman.output, 'MMXXIV');

      final toInt = await TextProcessingToolkitService.run(
          'roman-numeral', {'input': 'MMXXIV', 'mode': 'r2n'},
          data: fallback);
      expect(toInt.output, '2024');

      final invalid = await TextProcessingToolkitService.run(
          'roman-numeral', {'input': 'IIII', 'mode': 'r2n'},
          data: fallback);
      expect(invalid.ok, isFalse);
    });

    test('math evaluator handles trig identity', () async {
      final result = await TextProcessingToolkitService.run('math-evaluator',
          {'input': 'sin(pi/4)^2 + cos(pi/4)^2', 'angleMode': 'rad'},
          data: fallback);
      expect(result.ok, isTrue, reason: result.error);
      expect(result.output, contains('= 1'));
    });

    test('algebra simplify and solve', () async {
      final simplified = await TextProcessingToolkitService.run(
          'algebra-calc',
          {'expression': '2*(x+3) - x^2', 'variable': 'x', 'operation': 'simplify'},
          data: fallback);
      expect(simplified.output, '-x^2 + 2x + 6');

      final solved = await TextProcessingToolkitService.run('algebra-calc',
          {'expression': 'x^2 - 5x + 6', 'variable': 'x', 'operation': 'solve'},
          data: fallback);
      expect(solved.output, contains('x = 2'));
      expect(solved.output, contains('x = 3'));
    });

    test('caesar cipher encodes', () async {
      final result = await TextProcessingToolkitService.run(
          'cipher',
          {
            'input': 'Hello',
            'mode': 'manual',
            'cipher': 'caesar',
            'direction': 'encode',
            'shift': 3,
          },
          data: fallback);
      expect(result.output, 'Khoor');
    });

    test('subnet calculator reports network and hosts', () async {
      final result = await TextProcessingToolkitService.run(
          'ipv4-subnet-calc', {'input': '192.168.1.0/24'},
          data: fallback);
      expect(result.output, contains('192.168.1.0'));
      expect(result.output, contains('255.255.255.0'));
      expect(result.output, contains('254'));
    });

    test('IBAN validator accepts the sample IBAN and rejects a bad one', () async {
      final good = await TextProcessingToolkitService.run(
          'iban-validator', {'input': 'DE89370400440532013000'},
          data: fallback);
      expect(good.ok, isTrue, reason: good.output);
      expect(good.output, contains('VALID IBAN'));

      final bad = await TextProcessingToolkitService.run(
          'iban-validator', {'input': 'DE89370400440532013001'},
          data: fallback);
      expect(bad.ok, isFalse);
    });

    test('AES encrypt/decrypt round-trips (CryptoJS format)', () async {
      final encrypted = await TextProcessingToolkitService.run(
          'encrypt-decrypt',
          {
            'encryptText': 'Hello CubicLM',
            'encryptSecret': 'my secret key',
            'encryptAlgo': 'AES',
            'decryptInput': '',
          },
          data: fallback,
          salt: 42);
      expect(encrypted.ok, isTrue, reason: encrypted.error);
      final cipher = encrypted.meta['ciphertext'] as String;
      expect(cipher.isNotEmpty, isTrue);

      final decrypted = await TextProcessingToolkitService.run(
          'encrypt-decrypt',
          {
            'encryptText': '',
            'decryptInput': cipher,
            'decryptSecret': 'my secret key',
            'decryptAlgo': 'AES',
          },
          data: fallback);
      expect(decrypted.output, contains('Hello CubicLM'));
    });

    test('default AES decrypt vector works', () async {
      final result = await TextProcessingToolkitService.run(
          'encrypt-decrypt', {}, data: fallback);
      expect(result.ok, isTrue, reason: result.error);
      expect(result.output, contains('DECRYPTED'));
    });

    test('bcrypt hashes and verifies', () async {
      final hashed = await TextProcessingToolkitService.run(
          'bcrypt', {'text': 'hunter2', 'saltRounds': 4},
          data: fallback);
      expect(hashed.ok, isTrue, reason: hashed.error);
      final hash = hashed.meta['hash'] as String;
      expect(hash, startsWith(r'$2a$04$'));

      final verified = await TextProcessingToolkitService.run(
          'bcrypt',
          {
            'text': '',
            'compareString': 'hunter2',
            'compareHash': hash,
          },
          data: fallback);
      expect(verified.output, contains('YES'));
    });

    test('BIP39 zero entropy gives the known mnemonic', () async {
      final result = await TextProcessingToolkitService.run('bip39-generator',
          {'language': 'English', 'entropy': '00' * 16, 'mnemonic': ''});
      expect(result.ok, isTrue, reason: result.error);
      expect(result.output, startsWith('abandon'));
      expect(result.output.split(' '), hasLength(12));
      expect(result.output, contains('about'));
    });

    test('TOTP produces a 6-digit code', () async {
      final result = await TextProcessingToolkitService.run(
          'otp-generator', {'secret': 'JBSWY3DPEHPK3PXP'},
          data: fallback);
      expect(result.meta['code'].toString(), hasLength(6));
    });

    test('QR code generation yields a PNG artifact', () async {
      final result = await TextProcessingToolkitService.run(
          'qr-code-gen', {'text': 'https://example.com', 'size': 256},
          data: fallback);
      expect(result.ok, isTrue, reason: result.error);
      final png = result.artifacts.single.bytes;
      expect(png[0], 0x89);
      expect(png[1], 0x50); // 'P'
    });

    test('barcode generation yields PNG and SVG artifacts', () async {
      final result = await TextProcessingToolkitService.run(
          'barcode-genny',
          {'type': 'code128', 'content': 'ABC123', 'size': 200},
          data: fallback);
      expect(result.ok, isTrue, reason: result.error);
      expect(result.artifacts.length, 2);
    });

    test('image converter re-encodes PNG to JPEG', () async {
      final source = img.Image(width: 8, height: 8, numChannels: 4);
      img.fill(source, color: img.ColorRgba8(255, 0, 0, 255));
      final pngBytes = img.encodePng(source);
      final result = await TextProcessingToolkitService.run(
          'image-converter',
          {
            'image': TptFileData(name: 'red.png', bytes: pngBytes),
            'targetFormat': 'jpeg',
            'quality': 80,
          },
          data: fallback);
      expect(result.ok, isTrue, reason: result.error);
      final jpeg = result.artifacts.single.bytes;
      expect(jpeg[0], 0xFF);
      expect(jpeg[1], 0xD8);
    });

    test('PDF preflight reports pages', () async {
      final doc = pw.Document();
      doc.addPage(pw.Page(
        pageFormat: pdf.PdfPageFormat.a4,
        build: (_) => pw.Text('Hello preflight'),
      ));
      final bytes = await doc.save();
      final result = await TextProcessingToolkitService.run(
          'pdf-preflight',
          {'file': TptFileData(name: 'sample.pdf', bytes: Uint8List.fromList(bytes))},
          data: fallback);
      expect(result.output, contains('Pages:'));
      expect(result.meta['pages'], 1);
    });

    test('graph calculator returns graph preview data', () async {
      final result = await TextProcessingToolkitService.run(
          'graph-calc', {'expression': 'x^2', 'showRoots': true},
          data: fallback);
      expect(result.preview?.kind, 'graph');
    });

    test('emoji picker search finds hearts', () async {
      final result = await TextProcessingToolkitService.run(
          'emoji-picker', {'search': 'heart'}, data: fallback);
      final emojis = (result.meta['emojis'] as List).cast<String>();
      expect(emojis, contains('❤️'));
    });

    test('phone formatter produces E.164', () async {
      final result = await TextProcessingToolkitService.run(
          'phone-formatter', {'input': '+14155552671', 'region': 'US'},
          data: fallback);
      expect(result.meta['e164'], '+14155552671');
    });

    test('password strength scores a strong password', () async {
      final result = await TextProcessingToolkitService.run(
          'password-strength', {'input': 'Tr0ub4dor&3xK9!mQ7'},
          data: fallback);
      expect((result.meta['score'] as int) >= 2, isTrue);
    });
  });

  group('improvements (audit fixes)', () {
    test('parser errors are friendly one-liners', () async {
      final jsonErr = await TextProcessingToolkitService.run(
          'json-minify', {'input': '{not json'}, data: fallback);
      expect(jsonErr.ok, isFalse);
      expect(jsonErr.error, contains('Invalid JSON'));
      expect(jsonErr.error, isNot(contains('\n')));

      final xmlErr = await TextProcessingToolkitService.run(
          'xml-to-json', {'input': 'not xml at all'}, data: fallback);
      expect(xmlErr.error, contains('Invalid XML'));

      final numErr = await TextProcessingToolkitService.run(
          'number-base', {'input': '12a45', 'fromBase': '10', 'toBase': '16'},
          data: fallback);
      expect(numErr.error, contains('not a valid base-10 number'));
    });

    test('bcrypt rejects malformed hashes with guidance', () async {
      final result = await TextProcessingToolkitService.run(
          'bcrypt',
          {'text': '', 'compareString': 'x', 'compareHash': 'not-a-hash'},
          data: fallback);
      expect(result.error, contains('bcrypt hash'));
    });

    test('IBAN shows country name and bank code', () async {
      final result = await TextProcessingToolkitService.run(
          'iban-validator', {'input': 'DE89370400440532013000'},
          data: fallback);
      expect(result.output, contains('Germany'));
      expect(result.output, contains('Bank code (BLZ): 37040044'));
    });

    test('MAC lookup derives EUI-64 link-local address', () async {
      final result = await TextProcessingToolkitService.run(
          'mac-lookup', {'mac': '20:37:06:12:34:56'}, data: fallback);
      expect(result.output, contains('fe80::'));
      expect(result.meta['linkLocal'], contains('fe80::'));
    });

    test('subnet calculator accepts ip + dotted mask pair', () async {
      final result = await TextProcessingToolkitService.run(
          'ipv4-subnet-calc', {'input': '192.168.1.1 255.255.255.0'},
          data: fallback);
      expect(result.output, contains('/24'));
    });

    test('text repeater refuses runaway output', () async {
      final result = await TextProcessingToolkitService.run(
          'text-repeater',
          {'input': 'abcdefghij' * 100, 'times': 100000},
          data: fallback);
      expect(result.ok, isFalse);
      expect(result.error, contains('1,000,000'));
    });

    test('slug folding handles letters NFD cannot decompose', () async {
      final result = await TextProcessingToolkitService.run(
          'slug-generator', {'input': 'Café Łódź München'},
          data: fallback);
      expect(result.output, contains('lodz'));
      expect(result.output, contains('munchen'));
      expect(result.output, contains('cafe'));
    });

    test('sort-lines natural mode orders embedded numbers', () async {
      final result = await TextProcessingToolkitService.run(
          'sort-lines',
          {'input': 'item10\nitem2\nitem1', 'mode': 'natural'},
          data: fallback);
      final lines = result.output.split('\n');
      expect(lines, ['item1', 'item2', 'item10']);
    });

    test('word frequency counts non-Latin words', () async {
      final result = await TextProcessingToolkitService.run(
          'word-frequency',
          {'text': 'বাংলা ভাষা বাংলা'},
          data: fallback);
      expect(result.output, contains('Total words: 3'));
      expect(result.output, contains('বাংলা'));
    });

    test('regex playground caps huge test text', () async {
      final result = await TextProcessingToolkitService.run(
          'regex-playground',
          {
            'pattern': r'\w+',
            'flags': 'g',
            'text': 'a' * 100001,
            'replacement': '',
          },
          data: fallback);
      expect(result.ok, isFalse);
      expect(result.error, contains('100,000'));
    });

    test('empty input gets an explanatory detail note', () async {
      final result = await TextProcessingToolkitService.run(
          'case-converter', {'input': ''}, data: fallback);
      expect(result.detail, contains('nothing to process'));
    });

    test('empty colour explains what to enter', () async {
      final result = await TextProcessingToolkitService.run(
          'contrast-checker', {'background': '', 'foreground': '#ffffff'},
          data: fallback);
      expect(result.error, contains('Enter a colour'));
    });
  });

  group('widget: browse and run', () {
    testWidgets('browse, search and run a tool from the catalog UI',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: TextProcessingToolkitView()),
      );
      await tester.pumpAndSettle();

      expect(find.text('TextProcessing Toolkit'), findsOneWidget);
      expect(find.textContaining('CORE TOOLS'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'Case Converter');
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ListTile, 'Case Converter'), findsOneWidget);

      await tester.tap(find.widgetWithText(ListTile, 'Case Converter'));
      await tester.pumpAndSettle();

      // Workbench: fill the main text field and run.
      final fields = find.byType(TextField);
      expect(fields, findsWidgets);
      await tester.ensureVisible(find.text('Run'));
      await tester.tap(find.text('Run'));
      await tester.pumpAndSettle(const Duration(seconds: 5));

      expect(find.text('OUTPUT'), findsOneWidget);
    });
  });
}
