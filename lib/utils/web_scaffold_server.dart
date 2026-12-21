part of 'web_scaffold.dart';

Map<String, String> _phpScaffold(String name) => {
      'index.php': _phpIndex.replaceAll('{{NAME}}', name),
      'styles.css': _staticCss,
      'app.js': _staticJs,
      'README.md': _readme(name, 'PHP (server-rendered)',
          'Run `php -S localhost:8000` in this folder, then open the printed URL — or use the Preview tab.'),
    };

Map<String, String> _flaskScaffold(String name) => {
      'app.py': _flaskApp.replaceAll('{{NAME}}', name),
      'requirements.txt': 'flask>=3.0\n',
      'README.md': _readme(name, 'Python (Flask)',
          '`pip install -r requirements.txt`, then `python3 -m flask --app app run` — or use the Preview tab.'),
    };

// ── Shared static bones ─────────────────────────────────────────────


const _phpIndex = r'''<?php
$title = '{{NAME}}';
$nav = ['Home' => '#main', 'About' => '#main', 'Contact' => '#main'];
?>
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title><?= htmlspecialchars($title, ENT_QUOTES, 'UTF-8') ?></title>
  <link rel="stylesheet" href="styles.css">
</head>
<body>
  <header class="site-header">
    <a class="logo" href="#main"><?= htmlspecialchars($title, ENT_QUOTES, 'UTF-8') ?></a>
    <nav class="site-nav">
      <?php foreach ($nav as $label => $href): ?>
        <a href="<?= htmlspecialchars($href, ENT_QUOTES, 'UTF-8') ?>"><?= htmlspecialchars($label, ENT_QUOTES, 'UTF-8') ?></a>
      <?php endforeach; ?>
    </nav>
  </header>

  <main id="main" class="hero">
    <h1><?= htmlspecialchars($title, ENT_QUOTES, 'UTF-8') ?></h1>
    <p>
      PHP skeleton is ready. Describe the site in chat and the AI builds
      it on this structure.
    </p>
  </main>

  <footer class="site-footer">
    <small>&copy; <?= htmlspecialchars($title, ENT_QUOTES, 'UTF-8') ?> · Built with CubicWeb Builder</small>
  </footer>

  <script src="app.js"></script>
</body>
</html>
''';

const _flaskApp = r'''from flask import Flask, render_template_string

app = Flask(__name__)

HTML = """
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>{{ title }}</title>
  <style>
    body { background: #0b0b12; color: #f2f2f8; font-family: system-ui, sans-serif; margin: 0; }
    .site-header { display: flex; justify-content: space-between; padding: 16px 24px; border-bottom: 1px solid rgba(255,255,255,0.1); }
    .site-header nav a { color: #9a9ab0; text-decoration: none; margin-left: 20px; }
    .hero { max-width: 880px; margin: 0 auto; padding: 72px 24px; text-align: center; }
    .hero h1 { font-size: clamp(32px, 6vw, 56px); letter-spacing: -0.03em; }
    .hero p { color: #9a9ab0; margin: 16px auto 28px; max-width: 560px; }
    .site-footer { padding: 20px 24px; border-top: 1px solid rgba(255,255,255,0.1); color: #9a9ab0; text-align: center; }
  </style>
</head>
<body>
  <header class="site-header">
    <strong>{{ title }}</strong>
    <nav>
      <a href="#main">Home</a>
      <a href="#main">About</a>
      <a href="#main">Contact</a>
    </nav>
  </header>

  <main id="main" class="hero">
    <h1>{{ title }}</h1>
    <p>Flask skeleton is ready. Describe the site in chat and the AI builds it on this structure.</p>
  </main>

  <footer class="site-footer">
    <small>&copy; {{ title }} · Built with CubicWeb Builder</small>
  </footer>
</body>
</html>
"""


@app.route("/")
def index():
    return render_template_string(HTML, title="{{NAME}}")
''';
