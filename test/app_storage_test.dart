import 'dart:io' show Platform;

import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/app_storage.dart';

void main() {
  group('AppStorage.displayPath', () {
    test('shortens docs paths to CubicLM/...', () {
      expect(
        AppStorage.displayPath(
            '/data/user/0/com.cubiclm.app/app_flutter/CubicLM/CubicWeb Builder/agent_projects/123/index.html'),
        'CubicLM/CubicWeb Builder/agent_projects/123/index.html',
      );
      expect(
        AppStorage.displayPath(r'C:\Users\x\Documents\CubicLM\Models\a.gguf'),
        'CubicLM/Models/a.gguf',
      );
    });

    test('root itself + foreign paths pass through', () {
      expect(AppStorage.displayPath('/x/CubicLM'), 'CubicLM');
      expect(AppStorage.displayPath('/storage/emulated/0/Download/a.zip'),
          '/storage/emulated/0/Download/a.zip');
    });
  });

  group('AppStorage.healedSegment', () {
    test('splits the literal Platform.pathSeparator bug segment', () {
      expect(
        AppStorage.healedSegment(
            'CubicWeb BuilderPlatform.pathSeparatoragent_projects'),
        'CubicWeb Builder${Platform.pathSeparator}agent_projects',
      );
    });

    test('normal names are untouched', () {
      expect(AppStorage.healedSegment('CubicWeb Builder'), isNull);
      expect(AppStorage.healedSegment('agent_projects'), isNull);
      expect(AppStorage.healedSegment('Platform.pathSeparatorx'), isNull);
      expect(AppStorage.healedSegment('FooPlatform.pathSeparator'), isNull);
    });
  });

  group('AppStorage feature names', () {
    test('root name is the single app folder', () {
      expect(AppStorage.rootName, 'CubicLM');
    });
  });
}
