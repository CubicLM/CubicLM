/// Full Lucide icon catalog (1191 icons, generated from the vendored
/// lucide_icons package) for the slide editor's searchable icon picker.
/// Keys are kebab-case names ('bar-chart-2'); lookup also accepts
/// compact forms ('barchart2', 'BarChart2').
library;

import 'package:flutter/widgets.dart';
import 'package:lucide_icons/lucide_icons.dart';

part 'lucide_catalog_ab.dart';
part 'lucide_catalog_cd.dart';
part 'lucide_catalog_eg.dart';
part 'lucide_catalog_hk.dart';
part 'lucide_catalog_lo.dart';
part 'lucide_catalog_pr.dart';
part 'lucide_catalog_st.dart';
part 'lucide_catalog_uz.dart';

/// Every bundled Lucide icon by kebab-case name.
final Map<String, IconData> kLucideCatalog = <String, IconData>{  'accessibility': LucideIcons.accessibility,
  ..._lucideAB,
  ..._lucideCD,
  ..._lucideEG,
  ..._lucideHK,
  ..._lucideLO,
  ..._lucidePR,
  ..._lucideST,
  ..._lucideUZ,
};

final Map<String, IconData> _lucideCompact = {
  for (final e in kLucideCatalog.entries)
    e.key.replaceAll(RegExp(r'[^a-z0-9]'), ''): e.value,
};

/// Sorted kebab-case icon names (picker search source).
final List<String> kLucideIconNames = kLucideCatalog.keys.toList()..sort();

/// Resolves any reasonable icon name spelling to its [IconData].
IconData? lucideIconByName(String name) {
  final kebab = name
      .trim()
      .replaceAll('_', '-')
      .replaceAll(' ', '-')
      .replaceAllMapped(
          RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m[1]}-${m[2]}')
      .toLowerCase();
  final direct = kLucideCatalog[kebab];
  if (direct != null) return direct;
  final compact = kebab.replaceAll(RegExp(r'[^a-z0-9]'), '');
  return _lucideCompact[compact];
}
