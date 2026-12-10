import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/file_manager/trash_service.dart';

void main() {
  late Directory tmp;
  late Directory trashRoot;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('cubic_fm_trash_');
    trashRoot = Directory('${tmp.path}/bin');
  });

  tearDown(() async {
    if (tmp.existsSync()) await tmp.delete(recursive: true);
  });

  test('moveToTrash removes source and restore brings it back', () async {
    final service = TrashService(rootOverride: trashRoot);
    final source = File('${tmp.path}/note.txt');
    await source.writeAsString('hello trash');

    final item = await service.moveToTrash(source.path);
    expect(item, isNotNull);
    expect(source.existsSync(), isFalse);
    expect(File(item!.trashPath).existsSync(), isTrue);
    expect(service.items.length, 1);

    final err = await service.restore(item);
    expect(err, isNull);
    expect(source.existsSync(), isTrue);
    expect(await source.readAsString(), 'hello trash');
    expect(service.items.isEmpty, isTrue);
  });

  test('restore is name-conflict safe', () async {
    final service = TrashService(rootOverride: trashRoot);
    final source = File('${tmp.path}/note.txt');
    await source.writeAsString('first');
    final item = await service.moveToTrash(source.path);
    await source.writeAsString('second occupant');

    final err = await service.restore(item!);
    expect(err, isNull);
    expect(await source.readAsString(), 'second occupant');
    expect(await File('${tmp.path}/note (1).txt').readAsString(), 'first');
  });

  test('deleteForever and emptyAll erase payloads', () async {
    final service = TrashService(rootOverride: trashRoot);
    final a = File('${tmp.path}/a.txt')..writeAsStringSync('a');
    final b = File('${tmp.path}/b.txt')..writeAsStringSync('b');
    final itemA = await service.moveToTrash(a.path);
    await service.moveToTrash(b.path);

    await service.deleteForever(itemA!);
    expect(File(itemA.trashPath).existsSync(), isFalse);
    expect(service.items.length, 1);

    await service.emptyAll();
    expect(service.items.isEmpty, isTrue);
    expect(trashRoot.listSync().whereType<File>().isEmpty, isTrue);
  });
}
