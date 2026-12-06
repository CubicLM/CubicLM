/// Brand icons + colors for the CubicWeb framework picker.
///
/// Backed by the `simple_icons` package (official Simple Icons glyph set),
/// so every supported language/framework shows its real logo.
library;

import 'package:flutter/material.dart';
import 'package:simple_icons/simple_icons.dart';

class FrameworkIcon {
  final IconData icon;
  final Color color;
  const FrameworkIcon(this.icon, this.color);
}

/// framework name (see `webFrameworks`) → brand icon + color.
const Map<String, FrameworkIcon> frameworkIcons = {
  'Single HTML': FrameworkIcon(SimpleIcons.html5, SimpleIconColors.html5),
  'HTML + CSS + JS':
      FrameworkIcon(SimpleIcons.javascript, SimpleIconColors.javascript),
  'React (Vite)': FrameworkIcon(SimpleIcons.vite, Color(0xFF646CFF)),
  'Next.js': FrameworkIcon(SimpleIcons.nextdotjs, Color(0xFF64748B)),
  'Vue 3': FrameworkIcon(SimpleIcons.vuedotjs, Color(0xFF4FC08D)),
  'SvelteKit': FrameworkIcon(SimpleIcons.svelte, Color(0xFFFF3E00)),
  'Astro': FrameworkIcon(SimpleIcons.astro, SimpleIconColors.astro),
  'Nuxt': FrameworkIcon(SimpleIcons.nuxt, SimpleIconColors.nuxt),
  'Angular': FrameworkIcon(SimpleIcons.angular, Color(0xFFDD0031)),
  'PHP': FrameworkIcon(SimpleIcons.php, SimpleIconColors.php),
  'Python (Flask)':
      FrameworkIcon(SimpleIcons.python, SimpleIconColors.python),
};
