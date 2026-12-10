/// CubicFiles — collision-safe batch rename planning and execution.
library;

import 'dart:io';

import 'fs_entry.dart';

class BatchRenamePlan {
  final String oldPath;
  final String newPath;
  const BatchRenamePlan(this.oldPath, this.newPath);
}

String batchRenameName(
  String source, {
  required String prefix,
  required String suffix,
  required String find,
  required String replace,
  required int? index,
}) {
  final dot = source.lastIndexOf('.');
  final extension = dot > 0 ? source.substring(dot) : '';
  var stem = dot > 0 ? source.substring(0, dot) : source;
  if (find.isNotEmpty) stem = stem.replaceAll(find, replace);
  final counter = index == null ? '' : index.toString().padLeft(3, '0');
  return '$prefix$stem$suffix$counter$extension';
}

Future<List<BatchRenamePlan>> planBatchRename(
  List<String> paths, {
  String prefix = '',
  String suffix = '',
  String find = '',
  String replace = '',
  bool addIndex = true,
  int startIndex = 1,
}) async {
  final reserved = <String, Set<String>>{};
  for (final path in paths) {
    final parent = File(path).parent;
    if (!await parent.exists()) throw StateError('Folder not found: $parent');
    reserved[parent.path] = await parent
        .list(followLinks: false)
        .map((e) => fmBasename(e.path).toLowerCase())
        .toSet();
  }
  final plans = <BatchRenamePlan>[];
  final targets = <String>{};
  for (var i = 0; i < paths.length; i++) {
    final source = paths[i];
    final parent = File(source).parent;
    final name = batchRenameName(
      fmBasename(source),
      prefix: prefix,
      suffix: suffix,
      find: find,
      replace: replace,
      index: addIndex ? startIndex + i : null,
    );
    if (name.isEmpty || name.contains('/') || name.contains('\\')) {
      throw const FormatException('The rename pattern produces an invalid name.');
    }
    final target = '${parent.path}${Platform.pathSeparator}$name';
    final key = target.toLowerCase();
    if (!targets.add(key)) {
      throw StateError('Multiple files would be named "$name".');
    }
    if (key != source.toLowerCase() &&
        reserved[parent.path]!.contains(name.toLowerCase())) {
      throw StateError('A file named "$name" already exists.');
    }
    if (target != source) plans.add(BatchRenamePlan(source, target));
  }
  return plans;
}

Future<int> executeBatchRename(List<BatchRenamePlan> plans) async {
  var count = 0;
  for (final plan in plans) {
    final type = await FileSystemEntity.type(plan.oldPath, followLinks: false);
    if (type == FileSystemEntityType.file) {
      await File(plan.oldPath).rename(plan.newPath);
    } else if (type == FileSystemEntityType.directory) {
      await Directory(plan.oldPath).rename(plan.newPath);
    } else {
      throw StateError('Source not found: ${plan.oldPath}');
    }
    count++;
  }
  return count;
}
