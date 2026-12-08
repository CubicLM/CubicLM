import 'package:flutter/material.dart';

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

Map<String, String> _startupFiles(String name) => {
      'index.html': _startupHtml.replaceAll('{{NAME}}', name),
      'README.md': _readme(name, 'Single HTML'),
    };

Map<String, String> _portfolioFiles(String name) => {
      'index.html': _portfolioHtml.replaceAll('{{NAME}}', name),
      'README.md': _readme(name, 'Single HTML'),
    };

Map<String, String> _restaurantFiles(String name) => {
      'index.html': _restaurantHtml.replaceAll('{{NAME}}', name),
      'README.md': _readme(name, 'Single HTML'),
    };

Map<String, String> _dashboardFiles(String name) => {
      'index.html': _dashboardHtml.replaceAll('{{NAME}}', name),
      'README.md': _readme(name, 'Single HTML'),
    };

const _startupHtml = r'''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{{NAME}}</title>
<meta name="description" content="{{NAME}} — build faster, ship smarter.">
<style>
  :root { --bg:#080812; --card:#12121f; --line:rgba(255,255,255,.09);
    --text:#f4f4ff; --muted:#9a9ab8; --accent:#7c5cff; --accent2:#22d3ee; }
  * { box-sizing:border-box; margin:0; padding:0; }
  html { scroll-behavior:smooth; }
  body { background:var(--bg); color:var(--text);
    font-family:"Segoe UI",system-ui,-apple-system,sans-serif; line-height:1.6; overflow-x:hidden; }
  a { color:inherit; text-decoration:none; }
  .wrap { width:min(1120px,92vw); margin:0 auto; }
  .orb { position:fixed; border-radius:50%; filter:blur(90px); opacity:.5; z-index:0; pointer-events:none; }
  .orb.a { width:420px; height:420px; background:#5b2bff; top:-140px; right:-80px; }
  .orb.b { width:360px; height:360px; background:#0891b2; bottom:-160px; left:-100px; opacity:.35; }
  header { position:sticky; top:0; z-index:20; backdrop-filter:blur(14px);
    background:rgba(8,8,18,.72); border-bottom:1px solid var(--line); }
  nav { display:flex; align-items:center; justify-content:space-between; height:68px; }
  .logo { display:flex; align-items:center; gap:10px; font-weight:800; letter-spacing:-.02em; }
  .logo i { width:30px; height:30px; border-radius:9px; display:grid; place-items:center;
    background:linear-gradient(135deg,var(--accent),var(--accent2)); font-style:normal; font-size:15px; }
  .links { display:flex; gap:28px; font-size:14px; color:var(--muted); }
  .links a:hover { color:var(--text); }
  .btn { display:inline-flex; align-items:center; justify-content:center; gap:8px;
    border-radius:12px; padding:12px 20px; font-weight:700; font-size:14px;
    border:1px solid transparent; cursor:pointer; transition:.2s transform,.2s box-shadow; }
  .btn:hover { transform:translateY(-2px); }
  .btn.primary { background:linear-gradient(135deg,var(--accent),#a78bfa); color:#fff;
    box-shadow:0 12px 34px rgba(124,92,255,.35); }
  .btn.ghost { border-color:var(--line); color:var(--text); background:rgba(255,255,255,.03); }
  .menu-btn { display:none; background:none; border:0; color:var(--text); font-size:24px; cursor:pointer; }
  main { position:relative; z-index:1; }
  .hero { padding:96px 0 72px; display:grid; grid-template-columns:1.15fr .85fr; gap:56px; align-items:center; }
  .badge { display:inline-flex; align-items:center; gap:8px; padding:7px 12px; border-radius:999px;
    border:1px solid var(--line); background:rgba(255,255,255,.04); font-size:12px; color:var(--muted); }
  .badge b { color:var(--accent2); }
  h1 { font-size:clamp(38px,6vw,68px); line-height:1.04; letter-spacing:-.045em; margin:22px 0 20px; }
  h1 span { background:linear-gradient(100deg,#a78bfa,#22d3ee); -webkit-background-clip:text; background-clip:text; color:transparent; }
  .lead { color:var(--muted); font-size:17px; max-width:520px; }
  .cta { display:flex; gap:12px; margin-top:30px; flex-wrap:wrap; }
  .stats { display:flex; gap:34px; margin-top:44px; }
  .stats b { display:block; font-size:26px; letter-spacing:-.03em; }
  .stats span { font-size:12px; color:var(--muted); text-transform:uppercase; letter-spacing:.12em; }
  .panel { background:linear-gradient(180deg,rgba(255,255,255,.07),rgba(255,255,255,.02));
    border:1px solid var(--line); border-radius:24px; padding:22px; box-shadow:0 30px 80px rgba(0,0,0,.45); }
  .panel-top { display:flex; gap:6px; margin-bottom:18px; }
  .panel-top i { width:9px; height:9px; border-radius:50%; background:rgba(255,255,255,.18); }
  .chart { display:flex; align-items:flex-end; gap:10px; height:170px; padding:12px 8px 0;
    border-bottom:1px solid var(--line); }
  .chart span { flex:1; border-radius:6px 6px 0 0; background:linear-gradient(180deg,var(--accent),rgba(124,92,255,.15));
    animation:grow 1.1s ease both; }
  @keyframes grow { from { height:0 !important; } }
  .rows { margin-top:16px; display:grid; gap:10px; }
  .row { display:flex; justify-content:space-between; font-size:13px; color:var(--muted); }
  .row b { color:var(--text); }
  section { padding:72px 0; }
  .section-head { max-width:620px; margin-bottom:36px; }
  .eyebrow { font-size:12px; letter-spacing:.16em; text-transform:uppercase; color:var(--accent2); font-weight:700; }
  h2 { font-size:clamp(28px,4vw,42px); letter-spacing:-.035em; margin-top:10px; }
  .section-head p { color:var(--muted); margin-top:12px; }
  .grid { display:grid; grid-template-columns:repeat(3,1fr); gap:18px; }
  .card { background:var(--card); border:1px solid var(--line); border-radius:18px; padding:24px;
    transition:.25s transform,.25s border-color; }
  .card:hover { transform:translateY(-4px); border-color:rgba(124,92,255,.55); }
  .ic { width:42px; height:42px; border-radius:12px; display:grid; place-items:center; font-size:19px;
    background:rgba(124,92,255,.14); margin-bottom:16px; }
  .card h3 { font-size:17px; margin-bottom:8px; }
  .card p { color:var(--muted); font-size:14px; }
  .contact { display:grid; grid-template-columns:1fr 1fr; gap:48px; align-items:start;
    background:var(--card); border:1px solid var(--line); border-radius:26px; padding:40px; }
  form { display:grid; gap:12px; }
  input, textarea { width:100%; background:rgba(255,255,255,.04); border:1px solid var(--line);
    border-radius:12px; padding:13px 14px; color:var(--text); font:inherit; font-size:14px; }
  input:focus, textarea:focus { outline:none; border-color:var(--accent); }
  textarea { min-height:110px; resize:vertical; }
  .form-note { font-size:13px; color:var(--accent2); min-height:20px; }
  footer { border-top:1px solid var(--line); padding:28px 0; color:var(--muted); font-size:13px;
    display:flex; justify-content:space-between; gap:16px; flex-wrap:wrap; }
  @media (max-width:860px) {
    .hero { grid-template-columns:1fr; padding:64px 0 40px; }
    .grid { grid-template-columns:1fr; }
    .contact { grid-template-columns:1fr; padding:26px; }
    .menu-btn { display:block; }
    .links { position:absolute; top:68px; left:0; right:0; display:none; flex-direction:column;
      gap:0; background:#0d0d19; border-bottom:1px solid var(--line); padding:8px 4vw 16px; }
    .links.open { display:flex; }
    .links a { padding:12px 0; border-bottom:1px solid var(--line); }
    .stats { gap:22px; }
  }
</style>
</head>
<body>
<div class="orb a"></div><div class="orb b"></div>
<header>
  <nav class="wrap">
    <a class="logo" href="#top"><i>◆</i>{{NAME}}</a>
    <div class="links" id="links">
      <a href="#features">Features</a>
      <a href="#metrics">Metrics</a>
      <a href="#contact">Contact</a>
    </div>
    <div style="display:flex;align-items:center;gap:10px">
      <a class="btn primary" href="#contact">Get started</a>
      <button class="menu-btn" id="menuBtn" aria-label="Toggle menu">☰</button>
    </div>
  </nav>
</header>
<main id="top">
  <section class="hero wrap">
    <div>
      <span class="badge"><b>NEW</b> AI-native workflow is live</span>
      <h1>Ship your next big idea <span>10× faster.</span></h1>
      <p class="lead">{{NAME}} gives your team one calm place to plan, build and launch —
        without the tool sprawl. Start free, scale when you’re ready.</p>
      <div class="cta">
        <a class="btn primary" href="#contact">Start free →</a>
        <a class="btn ghost" href="#features">See features</a>
      </div>
      <div class="stats">
        <div><b>12k+</b><span>Teams</span></div>
        <div><b>99.99%</b><span>Uptime</span></div>
        <div><b>4.9/5</b><span>Rating</span></div>
      </div>
    </div>
    <div class="panel" aria-hidden="true">
      <div class="panel-top"><i></i><i></i><i></i></div>
      <div class="chart">
        <span style="height:38%"></span><span style="height:56%"></span><span style="height:44%"></span>
        <span style="height:72%"></span><span style="height:63%"></span><span style="height:88%"></span>
        <span style="height:78%"></span><span style="height:100%"></span>
      </div>
      <div class="rows">
        <div class="row"><span>Monthly growth</span><b>+38.4%</b></div>
        <div class="row"><span>Active workspaces</span><b>1,284</b></div>
        <div class="row"><span>Deploys this week</span><b>342</b></div>
      </div>
    </div>
  </section>

  <section id="features" class="wrap">
    <div class="section-head">
      <div class="eyebrow">Why {{NAME}}</div>
      <h2>Everything you need. Nothing you don’t.</h2>
      <p>Purpose-built blocks that keep your team moving from first sketch to production.</p>
    </div>
    <div class="grid">
      <article class="card"><div class="ic">⚡</div><h3>Instant previews</h3>
        <p>Every change renders live on device. No build queues, no waiting.</p></article>
      <article class="card"><div class="ic">🧠</div><h3>AI that ships</h3>
        <p>Generate, refactor and repair code with full project context.</p></article>
      <article class="card"><div class="ic">🔒</div><h3>Private by default</h3>
        <p>Your files stay on your device until you choose to deploy them.</p></article>
    </div>
  </section>

  <section id="metrics" class="wrap">
    <div class="section-head">
      <div class="eyebrow">Built for speed</div>
      <h2>Less overhead. More launches.</h2>
    </div>
    <div class="grid">
      <article class="card"><div class="ic">🚀</div><h3>One-click deploy</h3>
        <p>Publish static output to any host with a single action.</p></article>
      <article class="card"><div class="ic">📦</div><h3>Portable projects</h3>
        <p>Plain files, standard web APIs. Export ZIP and own everything.</p></article>
      <article class="card"><div class="ic">📈</div><h3>Built-in analytics</h3>
        <p>Know what shipped and what changed, right inside the workspace.</p></article>
    </div>
  </section>

  <section id="contact" class="wrap">
    <div class="contact">
      <div>
        <div class="eyebrow">Get started</div>
        <h2 style="margin-bottom:12px">Let’s build something.</h2>
        <p style="color:var(--muted)">Tell us what you’re working on and we’ll get back
          within one business day.</p>
        <p style="margin-top:24px;color:var(--muted);font-size:14px">hello@{{NAME}}.app<br>+1 (555) 014-2026</p>
      </div>
      <form id="contactForm">
        <input id="name" placeholder="Your name" required>
        <input id="email" type="email" placeholder="you@company.com" required>
        <textarea id="message" placeholder="What are you building?" required></textarea>
        <button class="btn primary" type="submit">Send message</button>
        <div class="form-note" id="note" role="status"></div>
      </form>
    </div>
  </section>
</main>
<footer class="wrap">
  <span>© <span id="year"></span> {{NAME}}. All rights reserved.</span>
  <span>Made with CubicWeb Builder</span>
</footer>
<script>
  const menuBtn = document.getElementById('menuBtn');
  const links = document.getElementById('links');
  menuBtn.addEventListener('click', () => links.classList.toggle('open'));
  links.querySelectorAll('a').forEach(a => a.addEventListener('click', () => links.classList.remove('open')));
  document.getElementById('contactForm').addEventListener('submit', (e) => {
    e.preventDefault();
    const note = document.getElementById('note');
    const name = document.getElementById('name').value.trim();
    note.textContent = 'Thanks' + (name ? ', ' + name.split(' ')[0] : '') + '! Your message is queued.';
    e.target.reset();
  });
  document.getElementById('year').textContent = new Date().getFullYear();
</script>
</body>
</html>''';

const _portfolioHtml = r'''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{{NAME}} — Portfolio</title>
<style>
  :root { --bg:#f6f3ee; --ink:#151412; --muted:#6b675f; --line:#dcd6cc;
    --card:#fffdf9; --accent:#e86a33; }
  body.dark { --bg:#131311; --ink:#f4f1ea; --muted:#a6a199; --line:#2c2b27;
    --card:#1b1a17; --accent:#ff8f5c; }
  * { box-sizing:border-box; margin:0; padding:0; }
  html { scroll-behavior:smooth; }
  body { background:var(--bg); color:var(--ink); transition:background .25s,color .25s;
    font-family:"Segoe UI",system-ui,-apple-system,sans-serif; line-height:1.6; }
  a { color:inherit; text-decoration:none; }
  .wrap { width:min(1080px,92vw); margin:0 auto; }
  header { border-bottom:1px solid var(--line); position:sticky; top:0; z-index:10;
    background:color-mix(in srgb,var(--bg) 86%,transparent); backdrop-filter:blur(12px); }
  nav { height:70px; display:flex; align-items:center; justify-content:space-between; }
  .brand { font-weight:800; letter-spacing:-.03em; font-size:17px; }
  .brand em { color:var(--accent); font-style:normal; }
  .nav-links { display:flex; gap:26px; font-size:14px; color:var(--muted); }
  .nav-links a:hover { color:var(--ink); }
  .theme-btn { border:1px solid var(--line); background:var(--card); color:var(--ink);
    width:38px; height:38px; border-radius:50%; cursor:pointer; font-size:16px; }
  .hero { padding:96px 0 72px; display:grid; grid-template-columns:1.2fr .8fr; gap:40px; align-items:end; }
  .kicker { font-size:12px; letter-spacing:.18em; text-transform:uppercase; color:var(--accent); font-weight:800; }
  h1 { font-size:clamp(44px,8vw,86px); line-height:.98; letter-spacing:-.055em; margin:16px 0 24px; }
  h1 span { color:var(--accent); }
  .lead { color:var(--muted); max-width:560px; font-size:17px; }
  .hero-side { border-left:1px solid var(--line); padding-left:28px; font-size:14px; color:var(--muted); }
  .hero-side b { display:block; color:var(--ink); font-size:15px; margin-bottom:4px; }
  .hero-side p + p { margin-top:18px; }
  .actions { display:flex; gap:12px; margin-top:32px; flex-wrap:wrap; }
  .btn { display:inline-flex; align-items:center; gap:8px; padding:12px 20px; border-radius:999px;
    font-size:14px; font-weight:700; border:1px solid var(--line); cursor:pointer; }
  .btn.solid { background:var(--ink); color:var(--bg); border-color:var(--ink); }
  section { padding:64px 0; border-top:1px solid var(--line); }
  .section-title { display:flex; justify-content:space-between; align-items:baseline; gap:16px; margin-bottom:30px; }
  h2 { font-size:clamp(26px,4vw,38px); letter-spacing:-.04em; }
  .section-title span { font-size:13px; color:var(--muted); }
  .projects { display:grid; grid-template-columns:1fr 1fr; gap:18px; }
  .project { background:var(--card); border:1px solid var(--line); border-radius:20px; overflow:hidden;
    transition:.25s transform,.25s box-shadow; }
  .project:hover { transform:translateY(-5px); box-shadow:0 20px 50px rgba(0,0,0,.08); }
  .thumb { height:190px; display:grid; place-items:center; font-size:42px; color:#fff; }
  .p1 { background:linear-gradient(135deg,#e86a33,#f5b26b); }
  .p2 { background:linear-gradient(135deg,#1d4ed8,#38bdf8); }
  .p3 { background:linear-gradient(135deg,#0f766e,#2dd4bf); }
  .p4 { background:linear-gradient(135deg,#6d28d9,#c084fc); }
  .project-body { padding:20px; }
  .project-body h3 { font-size:17px; letter-spacing:-.02em; }
  .project-body p { color:var(--muted); font-size:13.5px; margin-top:6px; }
  .tags { display:flex; gap:6px; flex-wrap:wrap; margin-top:14px; }
  .tag { font-size:11px; padding:4px 9px; border:1px solid var(--line); border-radius:999px; color:var(--muted); }
  .about { display:grid; grid-template-columns:1fr 1fr; gap:48px; }
  .about p { color:var(--muted); margin-bottom:14px; }
  .facts { display:grid; grid-template-columns:1fr 1fr; gap:16px; }
  .fact { border:1px solid var(--line); background:var(--card); border-radius:16px; padding:18px; }
  .fact b { display:block; font-size:24px; letter-spacing:-.03em; }
  .fact span { font-size:12px; color:var(--muted); text-transform:uppercase; letter-spacing:.12em; }
  .contact { display:flex; justify-content:space-between; align-items:center; gap:24px; flex-wrap:wrap; }
  .contact h2 { margin-bottom:8px; }
  .contact p { color:var(--muted); }
  footer { padding:26px 0; border-top:1px solid var(--line); color:var(--muted); font-size:12.5px;
    display:flex; justify-content:space-between; flex-wrap:wrap; gap:10px; }
  @media (max-width:820px) {
    .hero { grid-template-columns:1fr; padding:64px 0 40px; }
    .hero-side { border-left:0; border-top:1px solid var(--line); padding:20px 0 0; display:grid;
      grid-template-columns:1fr 1fr; gap:14px; }
    .projects, .about { grid-template-columns:1fr; }
    .nav-links { display:none; }
    .thumb { height:150px; }
  }
</style>
</head>
<body>
<header>
  <nav class="wrap">
    <a class="brand" href="#top">{{NAME}}<em>.</em></a>
    <div class="nav-links">
      <a href="#work">Work</a><a href="#about">About</a><a href="#contact">Contact</a>
    </div>
    <button class="theme-btn" id="themeBtn" aria-label="Toggle theme">◐</button>
  </nav>
</header>
<main class="wrap" id="top">
  <section class="hero" style="border-top:0">
    <div>
      <div class="kicker">Designer &amp; builder</div>
      <h1>Interfaces with <span>intent.</span></h1>
      <p class="lead">I’m {{NAME}} — I design and ship calm, useful digital products.
        Currently exploring the space where AI meets craft.</p>
      <div class="actions">
        <a class="btn solid" href="#work">View work</a>
        <a class="btn" href="#contact">Let’s talk</a>
      </div>
    </div>
    <div class="hero-side">
      <p><b>Based in</b>Dhaka · working worldwide</p>
      <p><b>Focus</b>Product design, design systems, front-end</p>
      <p><b>Status</b>Open for select projects</p>
    </div>
  </section>

  <section id="work">
    <div class="section-title"><h2>Selected work</h2><span>2024 — 2026</span></div>
    <div class="projects">
      <article class="project">
        <div class="thumb p1">✦</div>
        <div class="project-body"><h3>Northstar Finance</h3>
          <p>A calmer way to see cash flow. Product design and design system.</p>
          <div class="tags"><span class="tag">Fintech</span><span class="tag">Design system</span></div>
        </div>
      </article>
      <article class="project">
        <div class="thumb p2">◈</div>
        <div class="project-body"><h3>Atlas Analytics</h3>
          <p>From dashboard sprawl to one focused daily view.</p>
          <div class="tags"><span class="tag">SaaS</span><span class="tag">UX</span></div>
        </div>
      </article>
      <article class="project">
        <div class="thumb p3">◇</div>
        <div class="project-body"><h3>Fern Studio</h3>
          <p>Brand and site for an independent architecture studio.</p>
          <div class="tags"><span class="tag">Branding</span><span class="tag">Web</span></div>
        </div>
      </article>
      <article class="project">
        <div class="thumb p4">✧</div>
        <div class="project-body"><h3>Orbit Notes</h3>
          <p>A local-first writing app for people who think in fragments.</p>
          <div class="tags"><span class="tag">Mobile</span><span class="tag">Prototype</span></div>
        </div>
      </article>
    </div>
  </section>

  <section id="about" class="about">
    <div>
      <h2 style="margin-bottom:18px">About</h2>
      <p>For the past eight years I’ve helped teams turn fuzzy ideas into products
        people actually use. I care about typography, motion and the quiet details.</p>
      <p>Previously at a handful of startups and one very large bank. Now independent.</p>
    </div>
    <div class="facts">
      <div class="fact"><b>8+</b><span>Years</span></div>
      <div class="fact"><b>34</b><span>Products</span></div>
      <div class="fact"><b>12</b><span>Awards</span></div>
      <div class="fact"><b>∞</b><span>Curiosity</span></div>
    </div>
  </section>

  <section id="contact" class="contact">
    <div><h2>Have something in mind?</h2><p>The best projects start with a short conversation.</p></div>
    <a class="btn solid" href="mailto:hello@{{NAME}}.dev">hello@{{NAME}}.dev</a>
  </section>
</main>
<footer class="wrap"><span>© <span id="year"></span> {{NAME}}</span><span>Built with CubicWeb Builder</span></footer>
<script>
  const btn = document.getElementById('themeBtn');
  const saved = localStorage.getItem('portfolio-theme');
  if (saved === 'dark') document.body.classList.add('dark');
  btn.textContent = document.body.classList.contains('dark') ? '☀' : '◐';
  btn.addEventListener('click', () => {
    document.body.classList.toggle('dark');
    const dark = document.body.classList.contains('dark');
    btn.textContent = dark ? '☀' : '◐';
    localStorage.setItem('portfolio-theme', dark ? 'dark' : 'light');
  });
  document.getElementById('year').textContent = new Date().getFullYear();
</script>
</body>
</html>''';

const _restaurantHtml = r'''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{{NAME}} — Kitchen &amp; Table</title>
<style>
  :root { --cream:#fbf6ee; --paper:#fffdf8; --ink:#2a2118; --muted:#7d7163;
    --line:#e8dece; --accent:#b45309; --accent-soft:#f4e3cc; }
  * { box-sizing:border-box; margin:0; padding:0; }
  html { scroll-behavior:smooth; }
  body { background:var(--cream); color:var(--ink); line-height:1.65;
    font-family:Georgia,"Times New Roman",serif; }
  a { color:inherit; text-decoration:none; }
  .sans { font-family:"Segoe UI",system-ui,sans-serif; }
  .wrap { width:min(1080px,92vw); margin:0 auto; }
  header { position:sticky; top:0; z-index:10; background:rgba(251,246,238,.9);
    backdrop-filter:blur(10px); border-bottom:1px solid var(--line); }
  nav { height:74px; display:flex; align-items:center; justify-content:space-between; }
  .logo { font-size:21px; letter-spacing:-.02em; }
  .logo span { color:var(--accent); }
  .links { display:flex; gap:28px; font-size:13px; letter-spacing:.12em; text-transform:uppercase; }
  .links a:hover { color:var(--accent); }
  .book { font-family:"Segoe UI",system-ui,sans-serif; background:var(--ink); color:#fff;
    padding:11px 18px; border-radius:999px; font-size:13px; font-weight:700; border:0; cursor:pointer; }
  .hero { padding:76px 0 56px; display:grid; grid-template-columns:1fr .9fr; gap:52px; align-items:center; }
  .eyebrow { font-size:12px; letter-spacing:.22em; text-transform:uppercase; color:var(--accent);
    font-family:"Segoe UI",system-ui,sans-serif; font-weight:700; }
  h1 { font-size:clamp(42px,7vw,76px); line-height:.98; letter-spacing:-.04em; margin:16px 0 20px; font-weight:400; }
  h1 em { font-style:italic; color:var(--accent); }
  .lead { color:var(--muted); font-size:16.5px; max-width:470px; }
  .hours { margin-top:30px; display:flex; gap:26px; flex-wrap:wrap; font-family:"Segoe UI",system-ui,sans-serif;
    font-size:13px; color:var(--muted); }
  .hours b { display:block; color:var(--ink); font-size:14px; }
  .hero-art { aspect-ratio:4/5; border-radius:220px 220px 24px 24px; position:relative; overflow:hidden;
    background:linear-gradient(160deg,#d9a066,#8b4a2b 60%,#42210f); box-shadow:0 30px 70px rgba(66,33,15,.25); }
  .hero-art::before { content:"🍲"; position:absolute; inset:0; display:grid; place-items:center; font-size:120px;
    filter:drop-shadow(0 18px 30px rgba(0,0,0,.35)); }
  .hero-art::after { content:"SINCE 2014"; position:absolute; bottom:22px; left:0; right:0; text-align:center;
    font-family:"Segoe UI",system-ui,sans-serif; font-size:11px; letter-spacing:.3em; color:rgba(255,255,255,.8); }
  section { padding:72px 0; border-top:1px solid var(--line); }
  .section-head { text-align:center; margin-bottom:38px; }
  h2 { font-size:clamp(30px,4vw,44px); letter-spacing:-.03em; font-weight:400; margin-top:8px; }
  .section-head p { color:var(--muted); margin-top:10px; }
  .menu { display:grid; grid-template-columns:1fr 1fr; gap:0 52px; }
  .dish { display:flex; justify-content:space-between; gap:18px; padding:18px 0; border-bottom:1px dashed var(--line); }
  .dish h3 { font-size:17px; font-weight:600; }
  .dish p { color:var(--muted); font-size:13.5px; margin-top:4px; max-width:360px; }
  .price { color:var(--accent); font-family:"Segoe UI",system-ui,sans-serif; font-weight:700; white-space:nowrap; }
  .gallery { display:grid; grid-template-columns:repeat(3,1fr); gap:14px; }
  .shot { aspect-ratio:1; border-radius:16px; display:grid; place-items:center; font-size:52px;
    background:var(--accent-soft); transition:.25s transform; }
  .shot:nth-child(2) { background:#e8f0e3; }
  .shot:nth-child(3) { background:#fde8e0; }
  .shot:hover { transform:scale(1.03); }
  .reserve { display:grid; grid-template-columns:1fr 1fr; gap:48px; align-items:start; }
  .reserve h2 { margin-bottom:12px; }
  .reserve p { color:var(--muted); }
  form { background:var(--paper); border:1px solid var(--line); border-radius:22px; padding:26px;
    display:grid; gap:12px; font-family:"Segoe UI",system-ui,sans-serif; }
  .fields { display:grid; grid-template-columns:1fr 1fr; gap:12px; }
  label { font-size:11px; letter-spacing:.1em; text-transform:uppercase; color:var(--muted); font-weight:700; }
  input, select, textarea { width:100%; margin-top:5px; border:1px solid var(--line); border-radius:10px;
    padding:11px 12px; font:inherit; font-size:14px; background:var(--cream); color:var(--ink); }
  input:focus, select:focus { outline:none; border-color:var(--accent); }
  .submit { background:var(--accent); color:#fff; border:0; border-radius:10px; padding:13px;
    font-weight:700; font-size:14px; cursor:pointer; margin-top:6px; }
  .note { min-height:20px; font-size:13px; color:#15803d; }
  footer { padding:30px 0; border-top:1px solid var(--line); display:flex; justify-content:space-between;
    gap:16px; flex-wrap:wrap; color:var(--muted); font-family:"Segoe UI",system-ui,sans-serif; font-size:12.5px; }
  @media (max-width:840px) {
    .hero { grid-template-columns:1fr; padding:52px 0 36px; }
    .hero-art { max-height:380px; }
    .menu, .reserve { grid-template-columns:1fr; gap:20px; }
    .links { display:none; }
    .gallery { grid-template-columns:1fr 1fr; }
    .fields { grid-template-columns:1fr; }
  }
</style>
</head>
<body>
<header>
  <nav class="wrap">
    <a class="logo" href="#top">{{NAME}} <span>·</span></a>
    <div class="links"><a href="#menu">Menu</a><a href="#gallery">Gallery</a><a href="#reserve">Reserve</a></div>
    <a class="book" href="#reserve">Book a table</a>
  </nav>
</header>
<main class="wrap" id="top">
  <section class="hero" style="border-top:0">
    <div>
      <div class="eyebrow">Kitchen &amp; table</div>
      <h1>Slow food,<br><em>warm rooms.</em></h1>
      <p class="lead">Seasonal plates, natural wine and long conversations. {{NAME}} is a
        neighbourhood kitchen built around the people who sit at our tables.</p>
      <div class="hours">
        <div><b>Tue — Thu</b>5pm – 10pm</div>
        <div><b>Fri — Sun</b>12pm – 11pm</div>
        <div><b>Monday</b>Closed</div>
      </div>
    </div>
    <div class="hero-art" aria-hidden="true"></div>
  </section>

  <section id="menu">
    <div class="section-head"><div class="eyebrow">This week</div><h2>On the menu</h2>
      <p>Small plates for sharing. Changes with the market.</p></div>
    <div class="menu">
      <div>
        <div class="dish"><div><h3>Charred sourdough</h3><p>Cultured butter, sea salt, olive oil</p></div><div class="price">$8</div></div>
        <div class="dish"><div><h3>Smoked beet tartare</h3><p>Horseradish cream, dill, rye crisp</p></div><div class="price">$14</div></div>
        <div class="dish"><div><h3>Brown butter gnocchi</h3><p>Sage, hazelnut, aged parmesan</p></div><div class="price">$21</div></div>
      </div>
      <div>
        <div class="dish"><div><h3>Cast-iron chicken</h3><p>Preserved lemon, greens, pan jus</p></div><div class="price">$28</div></div>
        <div class="dish"><div><h3>Market fish</h3><p>Fennel, blood orange, chilli oil</p></div><div class="price">$26</div></div>
        <div class="dish"><div><h3>Olive oil cake</h3><p>Whipped mascarpone, honey</p></div><div class="price">$11</div></div>
      </div>
    </div>
  </section>

  <section id="gallery">
    <div class="section-head"><div class="eyebrow">The room</div><h2>Evenings here</h2></div>
    <div class="gallery"><div class="shot">🕯️</div><div class="shot">🥂</div><div class="shot">🍽️</div></div>
  </section>

  <section id="reserve" class="reserve">
    <div>
      <div class="eyebrow">Reservations</div>
      <h2>Save your seat.</h2>
      <p>We hold a few walk-in seats at the bar every night. For groups of six or more,
        send us a note and we’ll take care of it.</p>
      <p style="margin-top:20px">hello@{{NAME}}.kitchen<br>+1 (555) 018-2014</p>
    </div>
    <form id="resForm">
      <div class="fields">
        <div><label for="rname">Name</label><input id="rname" required></div>
        <div><label for="rphone">Phone</label><input id="rphone" required></div>
      </div>
      <div class="fields">
        <div><label for="rdate">Date</label><input id="rdate" type="date" required></div>
        <div><label for="rguests">Guests</label>
          <select id="rguests"><option>2</option><option>3</option><option>4</option><option>5</option><option>6+</option></select></div>
      </div>
      <label for="rnotes" style="margin-top:4px">Notes</label>
      <textarea id="rnotes" rows="3" placeholder="Allergies, occasions, seating preference…"></textarea>
      <button class="submit" type="submit">Request table</button>
      <div class="note" id="rnote" role="status"></div>
    </form>
  </section>
</main>
<footer class="wrap"><span>© <span id="year"></span> {{NAME}}</span><span>Built with CubicWeb Builder</span></footer>
<script>
  document.getElementById('resForm').addEventListener('submit', (e) => {
    e.preventDefault();
    const name = document.getElementById('rname').value.trim().split(' ')[0];
    document.getElementById('rnote').textContent =
      'Thank you' + (name ? ', ' + name : '') + ' — we’ll confirm your table shortly.';
    e.target.reset();
  });
  document.getElementById('year').textContent = new Date().getFullYear();
</script>
</body>
</html>''';

const _dashboardHtml = r'''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{{NAME}} — Dashboard</title>
<style>
  :root { --bg:#f4f7fb; --panel:#ffffff; --ink:#0f172a; --muted:#64748b;
    --line:#e2e8f0; --accent:#0ea5e9; --accent-ink:#0369a1; --good:#16a34a; --bad:#dc2626; }
  * { box-sizing:border-box; margin:0; padding:0; }
  body { background:var(--bg); color:var(--ink); line-height:1.55;
    font-family:"Segoe UI",system-ui,-apple-system,sans-serif; }
  a { color:inherit; text-decoration:none; }
  .shell { display:grid; grid-template-columns:248px 1fr; min-height:100vh; }
  aside { background:#0b1220; color:#cbd5e1; padding:22px 16px; display:flex; flex-direction:column; gap:8px;
    position:sticky; top:0; height:100vh; overflow:auto; }
  .brand { display:flex; align-items:center; gap:10px; font-weight:800; color:#fff; padding:6px 10px 22px;
    letter-spacing:-.02em; }
  .brand i { width:30px; height:30px; border-radius:9px; background:linear-gradient(135deg,#0ea5e9,#22d3ee);
    display:grid; place-items:center; font-style:normal; color:#04121f; font-size:15px; }
  .side-label { font-size:10px; text-transform:uppercase; letter-spacing:.16em; color:#64748b;
    padding:16px 10px 6px; }
  .nav-item { display:flex; align-items:center; gap:10px; padding:10px 10px; border-radius:10px;
    font-size:13.5px; color:#cbd5e1; }
  .nav-item:hover { background:rgba(255,255,255,.05); color:#fff; }
  .nav-item.active { background:rgba(14,165,233,.16); color:#7dd3fc; font-weight:700; }
  .nav-item span:first-child { width:18px; text-align:center; }
  .aside-bottom { margin-top:auto; border-top:1px solid rgba(255,255,255,.08); padding-top:14px;
    display:flex; align-items:center; gap:10px; font-size:12.5px; }
  .avatar { width:32px; height:32px; border-radius:50%; background:linear-gradient(135deg,#38bdf8,#818cf8);
    display:grid; place-items:center; color:#0b1220; font-weight:800; font-size:12px; }
  main { min-width:0; padding:24px 28px 36px; }
  .topbar { display:flex; align-items:center; justify-content:space-between; gap:16px; margin-bottom:24px; }
  .topbar h1 { font-size:22px; letter-spacing:-.03em; }
  .topbar p { color:var(--muted); font-size:13px; }
  .top-actions { display:flex; align-items:center; gap:10px; }
  .search { display:flex; align-items:center; gap:8px; background:var(--panel); border:1px solid var(--line);
    border-radius:10px; padding:9px 12px; font-size:13px; color:var(--muted); min-width:200px; }
  .search input { border:0; outline:0; font:inherit; font-size:13px; width:100%; background:transparent; }
  .primary { background:var(--accent); color:#fff; border:0; border-radius:10px; padding:10px 15px;
    font-size:13px; font-weight:700; cursor:pointer; }
  .kpis { display:grid; grid-template-columns:repeat(4,1fr); gap:14px; margin-bottom:18px; }
  .kpi { background:var(--panel); border:1px solid var(--line); border-radius:14px; padding:17px; }
  .kpi span { font-size:11.5px; text-transform:uppercase; letter-spacing:.09em; color:var(--muted); font-weight:700; }
  .kpi b { display:block; font-size:26px; letter-spacing:-.04em; margin:7px 0 3px; }
  .delta { font-size:12px; font-weight:700; }
  .delta.up { color:var(--good); } .delta.down { color:var(--bad); }
  .panels { display:grid; grid-template-columns:1.65fr 1fr; gap:16px; }
  .card { background:var(--panel); border:1px solid var(--line); border-radius:14px; padding:19px; }
  .card-head { display:flex; justify-content:space-between; align-items:baseline; gap:10px; margin-bottom:16px; }
  .card-head h2 { font-size:15.5px; letter-spacing:-.02em; }
  .card-head span { font-size:12px; color:var(--muted); }
  .chart { display:flex; align-items:flex-end; gap:9px; height:216px; border-bottom:1px solid var(--line);
    padding:0 4px; }
  .bar { flex:1; border-radius:5px 5px 0 0; background:linear-gradient(180deg,#38bdf8,#0ea5e9 70%,#0284c7);
    opacity:.9; animation:grow 1s ease both; position:relative; }
  .bar:hover { opacity:1; }
  @keyframes grow { from { height:0 !important; } }
  .axis { display:flex; justify-content:space-between; font-size:10.5px; color:var(--muted); margin-top:8px; }
  .activity { display:grid; gap:13px; }
  .item { display:flex; gap:10px; }
  .dot { width:8px; height:8px; border-radius:50%; background:var(--accent); margin-top:6px; flex:none; }
  .item p { font-size:13px; }
  .item span { font-size:11.5px; color:var(--muted); }
  .table { width:100%; border-collapse:collapse; font-size:13px; }
  .table th { text-align:left; font-size:10.5px; text-transform:uppercase; letter-spacing:.09em;
    color:var(--muted); padding:0 8px 10px 0; border-bottom:1px solid var(--line); }
  .table td { padding:11px 8px 11px 0; border-bottom:1px solid var(--line); }
  .table tr:last-child td { border-bottom:0; }
  .pill { font-size:11px; font-weight:700; padding:3px 8px; border-radius:999px; background:#dcfce7; color:#15803d; }
  .pill.warn { background:#fef3c7; color:#a16207; }
  .below { margin-top:16px; }
  @media (max-width:1000px) { .kpis { grid-template-columns:1fr 1fr; } .panels { grid-template-columns:1fr; } }
  @media (max-width:760px) {
    .shell { grid-template-columns:1fr; }
    aside { position:static; height:auto; flex-direction:row; align-items:center; flex-wrap:wrap; padding:12px; }
    .brand { padding:0 10px 0 0; } .side-label, .aside-bottom, .nav-item span:last-child { display:none; }
    .nav-item { padding:9px; } main { padding:18px 16px 28px; }
    .search { display:none; } .topbar { margin-bottom:18px; }
  }
</style>
</head>
<body>
<div class="shell">
  <aside>
    <div class="brand"><i>◉</i>{{NAME}}</div>
    <div class="side-label">Workspace</div>
    <a class="nav-item active" href="#"><span>▦</span><span>Overview</span></a>
    <a class="nav-item" href="#"><span>◔</span><span>Analytics</span></a>
    <a class="nav-item" href="#"><span>▤</span><span>Reports</span></a>
    <a class="nav-item" href="#"><span>☰</span><span>Customers</span></a>
    <div class="side-label">Manage</div>
    <a class="nav-item" href="#"><span>⌁</span><span>Integrations</span></a>
    <a class="nav-item" href="#"><span>⚙</span><span>Settings</span></a>
    <div class="aside-bottom"><div class="avatar">NX</div><div><b style="color:#fff">Nadia Xu</b><br>Admin</div></div>
  </aside>
  <main>
    <div class="topbar">
      <div><h1>Overview</h1><p>Here’s what happened in the last 30 days.</p></div>
      <div class="top-actions">
        <label class="search">⌕<input placeholder="Search…" aria-label="Search"></label>
        <button class="primary" id="exportBtn">Export</button>
      </div>
    </div>
    <div class="kpis">
      <div class="kpi"><span>Revenue</span><b>$128.4k</b><div class="delta up">↑ 18.2% vs last month</div></div>
      <div class="kpi"><span>Active users</span><b>24,918</b><div class="delta up">↑ 6.4% vs last month</div></div>
      <div class="kpi"><span>Conversion</span><b>3.82%</b><div class="delta down">↓ 0.3% vs last month</div></div>
      <div class="kpi"><span>Churn</span><b>1.24%</b><div class="delta up">↓ 0.1% better</div></div>
    </div>
    <div class="panels">
      <div class="card">
        <div class="card-head"><h2>Revenue</h2><span>Last 12 weeks</span></div>
        <div class="chart">
          <div class="bar" style="height:38%"></div><div class="bar" style="height:52%"></div>
          <div class="bar" style="height:46%"></div><div class="bar" style="height:64%"></div>
          <div class="bar" style="height:58%"></div><div class="bar" style="height:76%"></div>
          <div class="bar" style="height:69%"></div><div class="bar" style="height:84%"></div>
          <div class="bar" style="height:78%"></div><div class="bar" style="height:92%"></div>
          <div class="bar" style="height:86%"></div><div class="bar" style="height:100%"></div>
        </div>
        <div class="axis"><span>Sep</span><span>Oct</span><span>Nov</span><span>Dec</span></div>
      </div>
      <div class="card">
        <div class="card-head"><h2>Recent activity</h2><span>Live</span></div>
        <div class="activity">
          <div class="item"><i class="dot"></i><div><p>Upgraded to Pro — annual</p><span>2 minutes ago</span></div></div>
          <div class="item"><i class="dot" style="background:#8b5cf6"></i><div><p>New workspace created</p><span>18 minutes ago</span></div></div>
          <div class="item"><i class="dot" style="background:#f59e0b"></i><div><p>Payment retry succeeded</p><span>42 minutes ago</span></div></div>
          <div class="item"><i class="dot" style="background:#22c55e"></i><div><p>Enterprise trial started</p><span>1 hour ago</span></div></div>
          <div class="item"><i class="dot" style="background:#ef4444"></i><div><p>Refund issued — duplicate</p><span>2 hours ago</span></div></div>
        </div>
      </div>
    </div>
    <div class="card below">
      <div class="card-head"><h2>Top customers</h2><span>By revenue</span></div>
      <table class="table">
        <thead><tr><th>Customer</th><th>Plan</th><th>MRR</th><th>Status</th></tr></thead>
        <tbody>
          <tr><td>Northwind Labs</td><td>Enterprise</td><td>$4,200</td><td><span class="pill">Active</span></td></tr>
          <tr><td>Atlas Studio</td><td>Pro</td><td>$1,890</td><td><span class="pill">Active</span></td></tr>
          <tr><td>Fern &amp; Co.</td><td>Pro</td><td>$1,240</td><td><span class="pill warn">Past due</span></td></tr>
          <tr><td>Orbit Notes</td><td>Starter</td><td>$490</td><td><span class="pill">Active</span></td></tr>
        </tbody>
      </table>
    </div>
  </main>
</div>
<script>
  document.getElementById('exportBtn').addEventListener('click', (e) => {
    const rows = [['customer','plan','mrr','status']];
    document.querySelectorAll('.table tbody tr').forEach(tr => {
      rows.push([...tr.children].map(td => td.textContent.trim()));
    });
    const csv = rows.map(r => r.map(v => '"' + v.replaceAll('"','""') + '"').join(',')).join('\n');
    const a = document.createElement('a');
    a.href = URL.createObjectURL(new Blob([csv], {type:'text/csv'}));
    a.download = 'customers.csv';
    a.click();
    URL.revokeObjectURL(a.href);
    e.target.textContent = 'Exported ✓';
    setTimeout(() => e.target.textContent = 'Export', 1600);
  });
</script>
</body>
</html>''';

// ── Framework showcase starters ──────────────────────────────────────
// Each is a small but REAL demo of its framework's component/design
// patterns (not empty shells): open it, preview it, then ask AI to
// extend it in the same stack.
Map<String, String> _nextFiles(String name) => {
      'package.json': _nextPackageJson,
      'app/layout.jsx': _nextLayout.replaceAll('{{NAME}}', name),
      'app/page.jsx': _nextPage.replaceAll('{{NAME}}', name),
      'app/Counter.jsx': _nextCounter,
      'app/globals.css': _nextCss,
      'README.md': _readme(name, 'Next.js — App Router'),
    };

Map<String, String> _svelteFiles(String name) => {
      'package.json': _sveltePackageJson,
      'svelte.config.js': _svelteConfig,
      'vite.config.js': _viteConfig,
      'src/app.html': _svelteAppHtml.replaceAll('{{NAME}}', name),
      'src/routes/+page.svelte': _sveltePage.replaceAll('{{NAME}}', name),
      'README.md': _readme(name, 'SvelteKit'),
    };

Map<String, String> _astroFiles(String name) => {
      'package.json': _astroPackageJson,
      'astro.config.mjs': _astroConfig,
      'src/pages/index.astro': _astroPage.replaceAll('{{NAME}}', name),
      'src/components/Card.astro': _astroCard,
      'README.md': _readme(name, 'Astro'),
    };

Map<String, String> _nuxtFiles(String name) => {
      'package.json': _nuxtPackageJson,
      'nuxt.config.js': _nuxtConfig,
      'app.vue': _nuxtApp.replaceAll('{{NAME}}', name),
      'README.md': _readme(name, 'Nuxt 3'),
    };

Map<String, String> _angularFiles(String name) => {
      'package.json': _angularPackageJson,
      'angular.json': _angularJson,
      'src/index.html': _angularIndex.replaceAll('{{NAME}}', name),
      'src/main.ts': _angularMain,
      'src/app/app.component.ts': _angularComponent.replaceAll('{{NAME}}', name),
      'tsconfig.json': _angularTsconfig,
      'tsconfig.app.json': _angularTsconfigApp,
      'README.md': _readme(name, 'Angular — standalone components'),
    };

Map<String, String> _phpFiles(String name) => {
      'index.php': _phpIndex.replaceAll('{{NAME}}', name),
      'styles.css': _phpCss,
      'README.md': _readme(name, 'PHP — server-rendered'),
    };

Map<String, String> _flaskFiles(String name) => {
      'app.py': _flaskApp.replaceAll('{{NAME}}', name),
      'requirements.txt': 'flask>=3.0\n',
      'README.md': _readme(name, 'Python (Flask) — Jinja render_template_string'),
    };

Map<String, String> _reactFiles(String name) => {
      'package.json': _reactPackageJson,
      'vite.config.js': _reactViteConfig,
      'index.html': _reactIndexHtml.replaceAll('{{NAME}}', name),
      'src/main.jsx': _reactMainJsx,
      'src/App.jsx': _reactAppJsx.replaceAll('{{NAME}}', name),
      'src/components/Counter.jsx': _reactCounterJsx,
      'src/components/TaskItem.jsx': _reactTaskItemJsx,
      'src/App.css': _reactCss,
      'README.md': _readme(name, 'React (Vite)'),
    };

Map<String, String> _vueFiles(String name) => {
      'package.json': _vuePackageJson,
      'vite.config.js': _vueViteConfig,
      'index.html': _vueIndexHtml.replaceAll('{{NAME}}', name),
      'src/main.js': _vueMainJs,
      'src/App.vue': _vueAppVue.replaceAll('{{NAME}}', name),
      'src/components/ProductCard.vue': _vueProductCardVue,
      'src/styles.css': _vueCss,
      'README.md': _readme(name, 'Vue 3 (Vite)'),
    };

const _reactPackageJson = r'''{
  "name": "cubicweb-react-starter",
  "private": true,
  "type": "module",
  "scripts": {
    "dev": "vite",
    "build": "vite build",
    "preview": "vite preview"
  },
  "dependencies": {
    "react": "^18.3.1",
    "react-dom": "^18.3.1"
  },
  "devDependencies": {
    "@vitejs/plugin-react": "^4.3.1",
    "vite": "^5.4.0"
  }
}
''';

const _reactViteConfig = r'''import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

export default defineConfig({
  plugins: [react()],
});
''';

const _reactIndexHtml = r'''<!DOCTYPE html>
<html lang="en">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>{{NAME}}</title>
  </head>
  <body>
    <div id="root"></div>
    <script type="module" src="/src/main.jsx"></script>
  </body>
</html>
''';

const _reactMainJsx = r'''import React from 'react';
import { createRoot } from 'react-dom/client';
import App from './App.jsx';

createRoot(document.getElementById('root')).render(
  <React.StrictMode>
    <App />
  </React.StrictMode>
);
''';

const _reactAppJsx = r'''import { useMemo, useState } from 'react';
import Counter from './components/Counter.jsx';
import TaskItem from './components/TaskItem.jsx';
import './App.css';

export default function App() {
  const [tasks, setTasks] = useState([
    { id: 1, text: 'Learn React components', done: true },
    { id: 2, text: 'Try useState hooks', done: false },
    { id: 3, text: 'Ship it', done: false },
  ]);
  const [draft, setDraft] = useState('');

  const remaining = useMemo(
    () => tasks.filter((t) => !t.done).length,
    [tasks]
  );

  function addTask() {
    if (!draft.trim()) return;
    setTasks([...tasks, { id: Date.now(), text: draft.trim(), done: false }]);
    setDraft('');
  }

  function toggleTask(id) {
    setTasks(tasks.map((t) => (t.id === id ? { ...t, done: !t.done } : t)));
  }

  function deleteTask(id) {
    setTasks(tasks.filter((t) => t.id !== id));
  }

  return (
    <main className="wrap">
      <h1>{{NAME}} — React demo</h1>
      <Counter />
      <p>{remaining} task(s) left</p>
      <div className="row">
        <input
          value={draft}
          onChange={(e) => setDraft(e.target.value)}
          onKeyDown={(e) => e.key === 'Enter' && addTask()}
          placeholder="New task"
        />
        <button onClick={addTask}>Add</button>
      </div>
      <ul>
        {tasks.map((task) => (
          <TaskItem
            key={task.id}
            task={task}
            onToggle={() => toggleTask(task.id)}
            onDelete={() => deleteTask(task.id)}
          />
        ))}
      </ul>
    </main>
  );
}
''';

const _reactCounterJsx = r'''import { useState } from 'react';

export default function Counter() {
  const [count, setCount] = useState(0);
  return (
    <p>
      Counter: <strong>{count}</strong>{' '}
      <button onClick={() => setCount(count + 1)}>+1</button>{' '}
      <button onClick={() => setCount(0)}>Reset</button>
    </p>
  );
}
''';

const _reactTaskItemJsx = r'''export default function TaskItem({ task, onToggle, onDelete }) {
  return (
    <li>
      <label className={task.done ? 'done' : ''}>
        <input type="checkbox" checked={task.done} onChange={onToggle} />
        {task.text}
      </label>
      <button className="ghost" onClick={onDelete}>
        Delete
      </button>
    </li>
  );
}
''';

const _reactCss = r'''body {
  font-family: system-ui, sans-serif;
  margin: 0;
  background: #0b1220;
  color: #e2e8f0;
}
.wrap { max-width: 760px; margin: 0 auto; padding: 32px 20px; }
.row { display: flex; gap: 8px; }
button {
  background: #61dafb;
  color: #082f49;
  border: 0;
  border-radius: 8px;
  padding: 8px 14px;
  font-weight: 700;
  cursor: pointer;
}
button.ghost {
  background: transparent;
  color: #f87171;
  border: 1px solid #f87171;
  margin-left: 10px;
}
input {
  padding: 8px 10px;
  border-radius: 8px;
  border: 1px solid #334155;
  background: #0f172a;
  color: #e2e8f0;
}
.done { text-decoration: line-through; opacity: 0.55; }
''';

const _vuePackageJson = r'''{
  "name": "cubicweb-vue-starter",
  "private": true,
  "type": "module",
  "scripts": {
    "dev": "vite",
    "build": "vite build",
    "preview": "vite preview"
  },
  "dependencies": {
    "vue": "^3.4.38"
  },
  "devDependencies": {
    "@vitejs/plugin-vue": "^5.1.0",
    "vite": "^5.4.0"
  }
}
''';

const _vueViteConfig = r'''import { defineConfig } from 'vite';
import vue from '@vitejs/plugin-vue';

export default defineConfig({
  plugins: [vue()],
});
''';

const _vueIndexHtml = r'''<!DOCTYPE html>
<html lang="en">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>{{NAME}}</title>
  </head>
  <body>
    <div id="app"></div>
    <script type="module" src="/src/main.js"></script>
  </body>
</html>
''';

const _vueMainJs = r'''import { createApp } from 'vue';
import App from './App.vue';
import './styles.css';

createApp(App).mount('#app');
''';

const _vueAppVue = r'''<script setup>
import { ref, computed } from 'vue';
import ProductCard from './components/ProductCard.vue';

const filter = ref('All');
const cart = ref([]);
const products = ref([
  { name: 'Espresso', category: 'Coffee', price: 3 },
  { name: 'Cappuccino', category: 'Coffee', price: 5 },
  { name: 'Croissant', category: 'Bakery', price: 4 },
  { name: 'Oat Latte', category: 'Coffee', price: 6 },
  { name: 'Blueberry Muffin', category: 'Bakery', price: 4 },
]);

const categories = computed(() => [
  'All',
  ...new Set(products.value.map((p) => p.category)),
]);
const visible = computed(() =>
  filter.value === 'All'
    ? products.value
    : products.value.filter((p) => p.category === filter.value)
);
const cartCount = computed(() => cart.value.length);
const total = computed(() => cart.value.reduce((s, p) => s + p.price, 0));

function addToCart(product) {
  cart.value.push(product);
}
</script>

<template>
  <main class="wrap">
    <h1>{{NAME}} — Vue shop</h1>
    <p>
      Cart: <strong>{{ cartCount }}</strong> item(s) · Total:
      <strong>${{ total }}</strong>
    </p>
    <p>
      <button
        v-for="cat in categories"
        :key="cat"
        @click="filter = cat"
        style="margin-right: 8px"
      >
        {{ cat }}
      </button>
    </p>
    <div class="grid">
      <ProductCard
        v-for="p in visible"
        :key="p.name"
        :product="p"
        @add="addToCart"
      />
    </div>
    <p v-if="cartCount === 0">Your cart is empty — add something tasty.</p>
  </main>
</template>
''';

const _vueProductCardVue = r'''<script setup>
defineProps({
  product: { type: Object, required: true },
});
const emit = defineEmits(['add']);
</script>

<template>
  <article class="card">
    <h3>{{ product.name }}</h3>
    <p>{{ product.category }} · ${{ product.price }}</p>
    <button @click="emit('add', product)">Add to cart</button>
  </article>
</template>

<style scoped>
.card {
  background: #fff;
  border: 1px solid #d7e5dd;
  border-radius: 12px;
  padding: 14px;
}
</style>
''';

const _vueCss = r'''body {
  font-family: system-ui, sans-serif;
  margin: 0;
  background: #f4fbf7;
  color: #14342a;
}
.wrap { max-width: 880px; margin: 0 auto; padding: 28px 20px; }
.grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(180px, 1fr));
  gap: 14px;
}
button {
  background: #41b883;
  color: #fff;
  border: 0;
  border-radius: 8px;
  padding: 8px 12px;
  font-weight: 700;
  cursor: pointer;
}
''';

const _nextPackageJson = r'''{
  "name": "cubicweb-next-starter",
  "private": true,
  "scripts": { "dev": "next dev", "build": "next build", "start": "next start" },
  "dependencies": { "next": "^14.2.0", "react": "^18.3.1", "react-dom": "^18.3.1" }
}
''';

const _nextLayout = r'''import './globals.css';

export const metadata = { title: '{{NAME}}' };

export default function RootLayout({ children }) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
''';

const _nextPage = r'''import Counter from './Counter';

// Server Component: runs on the server, fetches/renders data directly.
const products = [
  { name: 'Espresso', price: 3 },
  { name: 'Cappuccino', price: 5 },
  { name: 'Croissant', price: 4 },
  { name: 'Oat Latte', price: 6 },
];

export default function HomePage() {
  return (
    <main style={{ maxWidth: 760, margin: '0 auto', padding: 24 }}>
      <h1>{{NAME}}</h1>
      <p>Rendered by a Server Component — zero client JS for this list.</p>
      <ul>
        {products.map((p) => (
          <li key={p.name}>{p.name} — ${p.price}</li>
        ))}
      </ul>
      <Counter />
    </main>
  );
}
''';

const _nextCounter = r''''use client';
import { useState } from 'react';

export default function Counter() {
  const [count, setCount] = useState(0);
  return (
    <p>
      Client counter: <strong>{count}</strong>{' '}
      <button onClick={() => setCount(count + 1)}>Increment</button>
    </p>
  );
}
''';

const _nextCss = r'''body { font-family: system-ui, sans-serif; margin: 0; }
button { padding: 6px 12px; border-radius: 8px; border: 1px solid #111; background: #fff; cursor: pointer; }
''';

const _sveltePackageJson = r'''{
  "name": "cubicweb-sveltekit-starter",
  "private": true,
  "scripts": { "dev": "vite dev", "build": "vite build", "preview": "vite preview" },
  "devDependencies": {
    "@sveltejs/kit": "^2.5.0",
    "@sveltejs/adapter-auto": "^3.0.0",
    "@sveltejs/vite-plugin-svelte": "^3.0.0",
    "svelte": "^4.2.0",
    "vite": "^5.0.0"
  },
  "type": "module"
}
''';

const _svelteConfig = r'''import adapter from '@sveltejs/adapter-auto';
import { vitePreprocess } from '@sveltejs/vite-plugin-svelte';

/** @type {import('@sveltejs/kit').Config} */
const config = {
  preprocess: vitePreprocess(),
  kit: { adapter: adapter() },
};

export default config;
''';

const _viteConfig = r'''import { sveltekit } from '@sveltejs/kit/vite';
import { defineConfig } from 'vite';

export default defineConfig({
  plugins: [sveltekit()],
});
''';

const _svelteAppHtml = r'''<!DOCTYPE html>
<html lang="en">
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <title>{{NAME}}</title>
    %sveltekit.head%
  </head>
  <body data-sveltekit-preload-data="hover">
    <div style="display: contents">%sveltekit.body%</div>
  </body>
</html>
''';

const _sveltePage = r'''<script>
  let count = 0;
  let draft = '';
  let tasks = [
    { text: 'Learn Svelte reactivity', done: true },
    { text: 'Try $: reactive statements', done: false },
    { text: 'Ship it', done: false },
  ];
  $: remaining = tasks.filter((t) => !t.done).length;
  $: doubled = count * 2;

  function add() {
    if (!draft.trim()) return;
    tasks = [...tasks, { text: draft.trim(), done: false }];
    draft = '';
  }
</script>

<h1>{{NAME}} — SvelteKit</h1>

<p>
  Counter: {count} (doubled: {doubled})
  <button on:click={() => count++}>+1</button>
</p>

<p>{remaining} task(s) left</p>
<input bind:value={draft} placeholder="New task" on:keydown={(e) => e.key === 'Enter' && add()} />
<button on:click={add}>Add</button>
<ul>
  {#each tasks as task}
    <li>
      <label>
        <input type="checkbox" bind:checked={task.done} />
        <span style:opacity={task.done ? 0.5 : 1}>{task.text}</span>
      </label>
    </li>
  {/each}
</ul>
''';

const _astroPackageJson = r'''{
  "name": "cubicweb-astro-starter",
  "private": true,
  "type": "module",
  "scripts": { "dev": "astro dev", "build": "astro build", "preview": "astro preview" },
  "dependencies": { "astro": "^4.16.0" }
}
''';

const _astroConfig = r'''import { defineConfig } from 'astro/config';

export default defineConfig({});
''';

const _astroPage = r'''---
import Card from '../components/Card.astro';

const projects = [
  { title: 'Nebula Dashboard', tag: 'Web App', year: 2024 },
  { title: 'Fern E-commerce', tag: 'Store', year: 2024 },
  { title: 'Atlas Docs', tag: 'Docs', year: 2023 },
];
---
<html lang="en">
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <title>{{NAME}}</title>
  </head>
  <body>
    <h1>{{NAME}} — Astro islands</h1>
    <p>This list is rendered at build time from frontmatter data — zero client JS.</p>
    <section>
      {projects.map((p) => <Card title={p.title} tag={p.tag} year={p.year} />)}
    </section>
  </body>
</html>
''';

const _astroCard = r'''---
const { title, tag, year } = Astro.props;
---
<article class="card">
  <h3>{title}</h3>
  <p>{tag} · {year}</p>
</article>

<style>
  .card { border: 1px solid #ddd; border-radius: 12px; padding: 16px; margin: 8px 0; }
</style>
''';

const _nuxtPackageJson = r'''{
  "name": "cubicweb-nuxt-starter",
  "private": true,
  "scripts": { "dev": "nuxt dev", "build": "nuxt build", "preview": "nuxt preview" },
  "dependencies": { "nuxt": "^3.13.0", "vue": "^3.5.0" }
}
''';

const _nuxtConfig = r'''export default defineNuxtConfig({
  compatibilityDate: '2024-11-01',
});
''';

const _nuxtApp = r'''<script setup>
import { ref, computed } from 'vue';

const count = ref(0);
const draft = ref('');
const tasks = ref([
  { text: 'Learn Nuxt composition API', done: true },
  { text: 'Try ref and computed', done: false },
]);

const remaining = computed(() => tasks.value.filter((t) => !t.done).length);

function add() {
  if (!draft.value.trim()) return;
  tasks.value.push({ text: draft.value.trim(), done: false });
  draft.value = '';
}
</script>

<template>
  <main>
    <h1>{{NAME}} — Nuxt</h1>
    <p>
      Counter: <strong>{{ count }}</strong>
      <button @click="count++">+1</button>
    </p>
    <p>{{ remaining }} task(s) left</p>
    <input v-model="draft" placeholder="New task" @keydown.enter="add" />
    <button @click="add">Add</button>
    <ul>
      <li v-for="t in tasks" :key="t.text">
        <label>
          <input type="checkbox" v-model="t.done" />
          <span :style="{ opacity: t.done ? 0.5 : 1 }">{{ t.text }}</span>
        </label>
      </li>
    </ul>
  </main>
</template>
''';

const _angularPackageJson = r'''{
  "name": "cubicweb-angular-starter",
  "private": true,
  "scripts": { "start": "ng serve", "build": "ng build" },
  "dependencies": {
    "@angular/common": "^17.3.0",
    "@angular/compiler": "^17.3.0",
    "@angular/core": "^17.3.0",
    "@angular/platform-browser": "^17.3.0",
    "rxjs": "^7.8.0",
    "zone.js": "^0.14.0"
  },
  "devDependencies": { "@angular/cli": "^17.3.0", "@angular/compiler-cli": "^17.3.0", "typescript": "^5.4.0" }
}
''';

const _angularJson = r'''{
  "$schema": "./node_modules/@angular/cli/lib/config/schema.json",
  "version": 1,
  "newProjectRoot": "projects",
  "projects": {
    "cubicweb-angular-starter": {
      "projectType": "application",
      "root": "",
      "sourceRoot": "src",
      "architect": {
        "build": {
          "builder": "@angular-devkit/build-angular:application",
          "options": {
            "outputPath": "dist/cubicweb-angular-starter",
            "browser": "src/main.ts",
            "index": "src/index.html"
          }
        },
        "serve": { "builder": "@angular-devkit/build-angular:dev-server" }
      }
    }
  }
}
''';

const _angularIndex = r'''<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>{{NAME}}</title>
  <meta name="viewport" content="width=device-width, initial-scale=1">
</head>
<body>
  <app-root></app-root>
</body>
</html>
''';

const _angularMain = r'''import 'zone.js';
import { bootstrapApplication } from '@angular/platform-browser';
import { AppComponent } from './app/app.component';

bootstrapApplication(AppComponent).catch((err) => console.error(err));
''';

const _angularTsconfig = r'''{
  "compileOnSave": false,
  "compilerOptions": {
    "target": "ES2022",
    "module": "ES2022",
    "lib": ["ES2022", "dom"],
    "experimentalDecorators": true,
    "skipLibCheck": true,
    "moduleResolution": "bundler"
  },
  "angularCompilerOptions": {
    "strict/templates": false
  }
}
''';

const _angularTsconfigApp = r'''{
  "extends": "./tsconfig.json",
  "compilerOptions": {
    "outDir": "./dist/out-tsc",
    "types": []
  },
  "files": ["src/main.ts"],
  "include": ["src/**/*.ts"]
}
''';

const _angularComponent = r'''import { Component } from '@angular/core';
import { NgForOf, NgIf } from '@angular/common';
import { FormsModule } from '@angular/forms';

interface Task { text: string; done: boolean; }

@Component({
  selector: 'app-root',
  standalone: true,
  imports: [NgForOf, NgIf, FormsModule],
  template: `
    <main style="max-width:640px;margin:0 auto;padding:24px;font-family:system-ui,sans-serif">
      <h1>{{ title }}</h1>
      <p>Counter: <strong>{{ count }}</strong>
        <button (click)="increment()">+1</button>
      </p>
      <p>{{ remaining }} task(s) left</p>
      <input [(ngModel)]="draft" placeholder="New task" (keydown.enter)="add()" />
      <button (click)="add()">Add</button>
      <ul>
        <li *ngFor="let t of tasks">
          <label>
            <input type="checkbox" [(ngModel)]="t.done" />
            <span [style.opacity]="t.done ? 0.5 : 1">{{ t.text }}</span>
          </label>
        </li>
      </ul>
      <p *ngIf="remaining === 0">All done!</p>
    </main>
  `,
})
export class AppComponent {
  title = '{{NAME}} — Angular';
  count = 0;
  draft = '';
  tasks: Task[] = [
    { text: 'Learn Angular standalone components', done: true },
    { text: 'Try template bindings', done: false },
  ];

  get remaining(): number {
    return this.tasks.filter((t) => !t.done).length;
  }

  increment(): void {
    this.count++;
  }

  add(): void {
    const text = this.draft.trim();
    if (!text) return;
    this.tasks.push({ text, done: false });
    this.draft = '';
  }
}
''';

const _phpIndex = r'''<?php
$products = [
    ['name' => 'Espresso', 'category' => 'Coffee', 'price' => 3],
    ['name' => 'Cappuccino', 'category' => 'Coffee', 'price' => 5],
    ['name' => 'Croissant', 'category' => 'Bakery', 'price' => 4],
    ['name' => 'Oat Latte', 'category' => 'Coffee', 'price' => 6],
    ['name' => 'Blueberry Muffin', 'category' => 'Bakery', 'price' => 4],
];

$q = trim($_GET['q'] ?? '');
$results = array_values(array_filter($products, function ($p) use ($q) {
    return $q === '' || stripos($p['name'], $q) !== false;
}));
?>
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title><?= htmlspecialchars('{{NAME}}') ?></title>
  <link rel="stylesheet" href="styles.css">
</head>
<body>
  <h1><?= htmlspecialchars('{{NAME}}') ?> — PHP catalog</h1>
  <form method="get">
    <input name="q" value="<?= htmlspecialchars($q) ?>" placeholder="Search products">
    <button type="submit">Search</button>
  </form>
  <p><?= count($results) ?> product(s) found</p>
  <ul>
    <?php foreach ($results as $p): ?>
      <li>
        <strong><?= htmlspecialchars($p['name']) ?></strong>
        — <?= htmlspecialchars($p['category']) ?> · $<?= (int) $p['price'] ?>
      </li>
    <?php endforeach; ?>
  </ul>
</body>
</html>
''';

const _phpCss = r'''body { font-family: system-ui, sans-serif; margin: 24px; color: #1a1a2e; }
input, button { padding: 8px 12px; border-radius: 8px; }
button { background: #777bb4; color: #fff; border: 0; font-weight: 700; cursor: pointer; }
li { margin: 6px 0; }
''';

const _flaskApp = r'''from flask import Flask, request, render_template_string

app = Flask(__name__)

PRODUCTS = [
    {"name": "Espresso", "category": "Coffee", "price": 3},
    {"name": "Cappuccino", "category": "Coffee", "price": 5},
    {"name": "Croissant", "category": "Bakery", "price": 4},
    {"name": "Oat Latte", "category": "Coffee", "price": 6},
    {"name": "Blueberry Muffin", "category": "Bakery", "price": 4},
]

PAGE = """
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>{{NAME}}</title>
  <style>
    body { font-family: system-ui, sans-serif; margin: 24px; color: #1a1a2e; }
    li { margin: 6px 0; }
  </style>
</head>
<body>
  <h1>{{NAME}} — Flask shop</h1>
  <form method="get">
    <input name="q" value="{{ q }}" placeholder="Search products">
    <button type="submit">Search</button>
  </form>
  <p>{{ results|length }} product(s) found</p>
  <ul>
    {% for p in results %}
      <li><strong>{{ p.name }}</strong> — {{ p.category }} · ${{ p.price }}</li>
    {% endfor %}
  </ul>
</body>
</html>
"""


@app.route("/")
def index():
    q = request.args.get("q", "").strip().lower()
    results = [p for p in PRODUCTS if not q or q in p["name"].lower()]
    return render_template_string(PAGE, results=results, q=q)


if __name__ == "__main__":
    app.run(host="127.0.0.1", port=5000)
''';

/// Blank-scratch starter: a clean, empty-but-valid project (separate
/// CSS/JS files, semantic landmarks) ready for the user — or AI — to
/// build on from zero. No content, no theme, no placeholders.
const _blankHtml = r'''<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>{{NAME}}</title>
  <link rel="stylesheet" href="styles.css">
</head>
<body>
  <header id="site-header">
    <!-- Site header / navigation goes here -->
  </header>

  <main id="site-main">
    <!-- Page content goes here -->
  </main>

  <footer id="site-footer">
    <!-- Footer goes here -->
  </footer>

  <script src="app.js" defer></script>
</body>
</html>''';

const _blankCss = r'''/* Blank scratch project — add your styles here. */
* {
  box-sizing: border-box;
  margin: 0;
  padding: 0;
}

body {
  font-family: system-ui, -apple-system, "Segoe UI", sans-serif;
  line-height: 1.6;
  color: #1a1a2e;
  background: #ffffff;
}

img {
  max-width: 100%;
  height: auto;
  display: block;
}

a {
  color: inherit;
}
''';

const _blankJs = r'''// Blank scratch project — add your scripts here.
document.addEventListener('DOMContentLoaded', () => {
  // Entry point. Wire up interactions here.
});
''';
