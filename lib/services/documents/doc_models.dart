import 'dart:typed_data';

/// A file handed to a document tool.
class DocFile {
  final String name;
  final Uint8List bytes;
  const DocFile({required this.name, required this.bytes});

  String get ext {
    final i = name.lastIndexOf('.');
    return i < 0 ? '' : name.substring(i + 1).toLowerCase();
  }

  String get stem {
    final i = name.lastIndexOf('.');
    return i <= 0 ? name : name.substring(0, i);
  }

  int get size => bytes.length;
}

/// Something a tool produced.
class DocOutput {
  final String name;
  final Uint8List bytes;
  final String? mime;
  const DocOutput({required this.name, required this.bytes, this.mime});

  String get ext {
    final i = name.lastIndexOf('.');
    return i < 0 ? '' : name.substring(i + 1).toLowerCase();
  }
}

/// A human-readable failure. Tools surface [message] verbatim.
class DocException implements Exception {
  final String message;
  const DocException(this.message);
  @override
  String toString() => message;
}

String formatBytes(int n) {
  if (n < 1024) return '$n B';
  if (n < 1024 * 1024) return '${(n / 1024).toStringAsFixed(1)} KB';
  return '${(n / 1024 / 1024).toStringAsFixed(2)} MB';
}

/// Parses `1-3,5,9-` into 1-based page numbers (clamped to [max]).
Set<int> parsePageRanges(String spec, int max) {
  final out = <int>{};
  for (final raw in spec.split(',')) {
    final part = raw.trim();
    if (part.isEmpty) continue;
    final dash = part.indexOf('-');
    int a, b;
    if (dash < 0) {
      a = b = int.tryParse(part) ?? 0;
    } else {
      a = int.tryParse(part.substring(0, dash).trim()) ?? 0;
      final tail = part.substring(dash + 1).trim();
      b = tail.isEmpty ? max : (int.tryParse(tail) ?? 0);
    }
    if (a <= 0 && b <= 0) continue;
    if (a <= 0) a = b;
    if (b <= 0) b = a;
    if (a > b) {
      final t = a;
      a = b;
      b = t;
    }
    for (var p = a; p <= b; p++) {
      if (p >= 1 && p <= max) out.add(p);
    }
  }
  return out;
}
