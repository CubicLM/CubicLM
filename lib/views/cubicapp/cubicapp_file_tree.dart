/// CubicApp Builder — file explorer tree model.
///
/// Kept separate from the view so the tree can be unit-tested: the previous
/// implementation built its root with a `const` constructor, whose child list
/// is unmodifiable, so opening the Files tab threw (a grey screen in release
/// builds) as soon as a project had files.
library;

class CubicAppFileNode {
  final String name;
  final String path;
  final bool isDir;
  final List<CubicAppFileNode> children;

  CubicAppFileNode({
    required this.name,
    required this.path,
    required this.isDir,
    List<CubicAppFileNode>? children,
  }) : children = children ?? <CubicAppFileNode>[];
}

/// Builds a folder tree from project-relative [paths], directories first and
/// then A–Z at every level. All lists are growable.
CubicAppFileNode buildCubicAppFileTree(Iterable<String> paths) {
  final root = CubicAppFileNode(name: '', path: '', isDir: true);
  for (final path in paths) {
    final parts = path.split('/').where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) continue;
    var current = root;
    var currentPath = '';
    for (var i = 0; i < parts.length; i++) {
      final name = parts[i];
      currentPath = currentPath.isEmpty ? name : '$currentPath/$name';
      final isLast = i == parts.length - 1;
      CubicAppFileNode? existing;
      for (final node in current.children) {
        if (node.name == name) {
          existing = node;
          break;
        }
      }
      if (existing == null) {
        existing = CubicAppFileNode(
            name: name, path: currentPath, isDir: !isLast);
        current.children.add(existing);
        current.children.sort((a, b) {
          if (a.isDir != b.isDir) return a.isDir ? -1 : 1;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
      }
      current = existing;
    }
  }
  return root;
}
