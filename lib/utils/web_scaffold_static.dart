part of 'web_scaffold.dart';

Map<String, String> _staticScaffold(String name) => {
      'index.html': _staticIndex.replaceAll('{{NAME}}', name),
      'styles.css': _staticCss,
      'app.js': _staticJs,
      'README.md': _readme(name, 'HTML + CSS + JS',
          'Open `index.html` in a browser, or use the Preview tab.'),
    };


const _staticIndex = r'''<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>{{NAME}}</title>
  <link rel="stylesheet" href="styles.css">
</head>
<body>
  <header class="site-header">
    <a class="logo" href="#">{{NAME}}</a>
    <nav class="site-nav">
      <a href="#main">Home</a>
      <a href="#main">About</a>
      <a href="#main">Contact</a>
    </nav>
  </header>

  <main id="main">
    <section class="hero">
      <h1>{{NAME}}</h1>
      <p>Your site starts here. Describe what you want in chat and the
      AI builds it on this skeleton — structure, styles and scripts
      are already in place.</p>
      <div class="hero-actions">
        <a class="btn primary" href="#main">Get started</a>
        <a class="btn" href="#main">Learn more</a>
      </div>
    </section>
  </main>

  <footer class="site-footer">
    <small>&copy; {{NAME}} · Built with CubicWeb Builder</small>
  </footer>

  <script src="app.js"></script>
</body>
</html>
''';

const _staticCss = r''':root {
  --bg: #0b0b12;
  --surface: #14141f;
  --line: rgba(255, 255, 255, 0.1);
  --text: #f2f2f8;
  --muted: #9a9ab0;
  --accent: #7c5cff;
}

* { box-sizing: border-box; margin: 0; padding: 0; }

body {
  background: var(--bg);
  color: var(--text);
  font-family: system-ui, -apple-system, "Segoe UI", sans-serif;
  line-height: 1.6;
}

.site-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 16px 24px;
  border-bottom: 1px solid var(--line);
}

.logo { color: var(--text); font-weight: 800; text-decoration: none; }

.site-nav { display: flex; gap: 20px; }
.site-nav a { color: var(--muted); text-decoration: none; }
.site-nav a:hover { color: var(--text); }

.hero {
  max-width: 880px;
  margin: 0 auto;
  padding: 72px 24px;
  text-align: center;
}

.hero h1 { font-size: clamp(32px, 6vw, 56px); letter-spacing: -0.03em; }
.hero p { color: var(--muted); margin: 16px auto 28px; max-width: 560px; }
.hero-actions { display: flex; gap: 12px; justify-content: center; flex-wrap: wrap; }

.btn {
  display: inline-block;
  padding: 10px 20px;
  border-radius: 10px;
  border: 1px solid var(--line);
  color: var(--text);
  text-decoration: none;
  font-weight: 600;
}

.btn.primary { background: var(--accent); border-color: transparent; color: #fff; }

.site-footer {
  padding: 20px 24px;
  border-top: 1px solid var(--line);
  color: var(--muted);
  text-align: center;
}
''';

const _staticJs = r'''"use strict";

// Page behaviour starts here. The AI adds feature code in this file
// (or splits it into js/ modules) as the site grows.

document.addEventListener("DOMContentLoaded", () => {
  // Example: smooth in-page anchor scrolling for the nav links.
  document.querySelectorAll('a[href^="#"]').forEach((link) => {
    link.addEventListener("click", (event) => {
      const target = document.querySelector(link.getAttribute("href"));
      if (target) {
        event.preventDefault();
        target.scrollIntoView({ behavior: "smooth" });
      }
    });
  });
});
''';

// ── React bones ─────────────────────────────────────────────────────

