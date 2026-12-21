import 'package:flutter/material.dart';

part 'web_templates/web_templates_dashboard.dart';
part 'web_templates/web_templates_frameworks.dart';
part 'web_templates/web_templates_portfolio.dart';
part 'web_templates/web_templates_restaurant.dart';
part 'web_templates/web_templates_startup.dart';

/// Built-in starter sites for CubicWeb Builder.
///
/// These are real, self-contained projects (HTML/CSS/JS, no CDN) that work
/// offline and preview immediately — the builder is useful even before an AI
/// model is connected. AI follow-ups then operate on these files like any
/// other project.
class WebStarterTemplate {
  const WebStarterTemplate({
    required this.id,
    required this.name,
    required this.tagline,
    required this.prompt,
    required this.icon,
    required this.accent,
    required this.buildFiles,
    this.framework = 'Single HTML',
  });

  final String id;
  final String name;
  final String tagline;
  final String prompt;
  final IconData icon;
  final Color accent;
  final Map<String, String> Function(String projectName) buildFiles;

  /// Builder framework this starter belongs to (drives AI prompts and
  /// preview routing for follow-up edits).
  final String framework;
}

final List<WebStarterTemplate> webTemplates = [
  const WebStarterTemplate(
    id: 'blank',
    name: 'Blank Scratch',
    tagline: 'Empty project — your ideas, your structure, from zero',
    prompt:
        'Build a complete website from scratch based on my description in chat.',
    icon: Icons.fiber_new_rounded,
    accent: Color(0xFF0D9488),
    buildFiles: _blankFiles,
  ),
  const WebStarterTemplate(
    id: 'startup',
    name: 'Startup landing',
    tagline: 'Dark gradient hero, stats, features & contact form',
    prompt:
        'Build a modern startup landing page with a dark gradient hero, product features, metrics and a working contact form.',
    icon: Icons.rocket_launch_rounded,
    accent: Color(0xFF7C5CFF),
    buildFiles: _startupFiles,
  ),
  const WebStarterTemplate(
    id: 'portfolio',
    name: 'Portfolio',
    tagline: 'Editorial typography, project grid & theme toggle',
    prompt:
        'Build a minimal designer portfolio with large typography, a project grid, an about section and a light/dark theme toggle.',
    icon: Icons.palette_outlined,
    accent: Color(0xFFE86A33),
    buildFiles: _portfolioFiles,
  ),
  const WebStarterTemplate(
    id: 'restaurant',
    name: 'Restaurant',
    tagline: 'Warm menu layout, gallery & reservation form',
    prompt:
        'Build a cozy restaurant website with a menu, gallery, opening hours and a working table reservation form.',
    icon: Icons.restaurant_rounded,
    accent: Color(0xFFB45309),
    buildFiles: _restaurantFiles,
  ),
  const WebStarterTemplate(
    id: 'dashboard',
    name: 'SaaS dashboard',
    tagline: 'Sidebar app shell, KPI cards & CSS bar chart',
    prompt:
        'Build a SaaS analytics dashboard with a sidebar, KPI cards, a revenue bar chart, recent activity and a responsive mobile layout.',
    icon: Icons.insights_rounded,
    accent: Color(0xFF0EA5E9),
    buildFiles: _dashboardFiles,
  ),
  const WebStarterTemplate(
    id: 'react',
    name: 'React Components',
    tagline: 'React 18 + Vite · hooks state · component composition',
    prompt:
        'Extend this React components demo: add routing-free views, more hooks (useEffect data, useMemo), and use the existing component structure.',
    icon: Icons.science_rounded,
    accent: Color(0xFF61DAFB),
    framework: 'React (Vite)',
    buildFiles: _reactFiles,
  ),
  const WebStarterTemplate(
    id: 'vue',
    name: 'Vue Shop',
    tagline: 'Vue 3 + Vite · reactivity · computed · v-for lists',
    prompt:
        'Extend this Vue shop demo: add category filtering with computed, cart totals, and keep the reactive state pattern.',
    icon: Icons.shopping_bag_rounded,
    accent: Color(0xFF41B883),
    framework: 'Vue 3',
    buildFiles: _vueFiles,
  ),
  const WebStarterTemplate(
    id: 'nextjs',
    name: 'Next.js App',
    tagline: 'Next.js App Router · server + client components',
    prompt:
        'Extend this Next.js App Router starter: add a new route segment, server-rendered data, and keep client components minimal.',
    icon: Icons.web_rounded,
    accent: Color(0xFF111827),
    framework: 'Next.js',
    buildFiles: _nextFiles,
  ),
  const WebStarterTemplate(
    id: 'sveltekit',
    name: 'SvelteKit Counter',
    tagline: 'SvelteKit · reactive declarations · each blocks',
    prompt:
        'Extend this SvelteKit starter: add load functions, form actions, and more routes using Svelte reactivity.',
    icon: Icons.bolt_rounded,
    accent: Color(0xFFFF3E00),
    framework: 'SvelteKit',
    buildFiles: _svelteFiles,
  ),
  const WebStarterTemplate(
    id: 'astro',
    name: 'Astro Cards',
    tagline: 'Astro islands · frontmatter data · component slots',
    prompt:
        'Extend this Astro starter: add more content collections-style data, pages, and keep islands over hydration.',
    icon: Icons.auto_awesome_rounded,
    accent: Color(0xFFFF5D01),
    framework: 'Astro',
    buildFiles: _astroFiles,
  ),
  const WebStarterTemplate(
    id: 'nuxt',
    name: 'Nuxt App',
    tagline: 'Nuxt 3 · script setup · ref/computed composition',
    prompt:
        'Extend this Nuxt app: add pages and composables, use script setup with ref/computed throughout.',
    icon: Icons.straighten_rounded,
    accent: Color(0xFF00DC82),
    framework: 'Nuxt',
    buildFiles: _nuxtFiles,
  ),
  const WebStarterTemplate(
    id: 'angular',
    name: 'Angular Todo',
    tagline: 'Angular standalone · components · template bindings',
    prompt:
        'Extend this Angular standalone starter: add services, routing-free views, and keep TypeScript component patterns.',
    icon: Icons.code_rounded,
    accent: Color(0xFFDD0031),
    framework: 'Angular',
    buildFiles: _angularFiles,
  ),
  const WebStarterTemplate(
    id: 'php',
    name: 'PHP Catalog',
    tagline: 'PHP server-rendered · loops · search filter · escaping',
    prompt:
        'Extend this PHP catalog: add category filtering, product detail pages, and keep server-rendered HTML with proper escaping.',
    icon: Icons.storage_rounded,
    accent: Color(0xFF777BB4),
    framework: 'PHP',
    buildFiles: _phpFiles,
  ),
  const WebStarterTemplate(
    id: 'flask',
    name: 'Flask Shop',
    tagline: 'Python Flask · Jinja templates · routes',
    prompt:
        'Extend this Flask shop: add routes for product details and cart, keep Jinja templates and render_template_string data flow.',
    icon: Icons.science_outlined,
    accent: Color(0xFF3776AB),
    framework: 'Python (Flask)',
    buildFiles: _flaskFiles,
  ),
];

String _readme(String name, String stack) => '''# $name

Starter project generated by CubicWeb Builder ($stack).

Open the entry file (see the Files tab) in a browser, or keep editing
it with AI in CubicWeb Builder. Ask AI to extend it in the same stack —
components, routes and patterns included.
''';

Map<String, String> _blankFiles(String name) => {
      'index.html': _blankHtml.replaceAll('{{NAME}}', name),
      'styles.css': _blankCss,
      'app.js': _blankJs,
      'README.md': _readme(name, 'HTML + CSS + JS'),
    };

