part of 'web_scaffold.dart';

Map<String, String> _astroScaffold(String name) => {
      'package.json': r'''{
  "name": "cubicweb-app",
  "private": true,
  "type": "module",
  "scripts": { "dev": "astro dev", "build": "astro build", "preview": "astro preview" },
  "dependencies": { "astro": "^4.16.0" }
}
''',
      'astro.config.mjs': r'''import { defineConfig } from 'astro/config';

export default defineConfig({});
''',
      'src/layouts/Layout.astro': r'''---
interface Props {
  title: string;
}
const { title } = Astro.props;
---
<!doctype html>
<html lang="en">
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <title>{title}</title>
  </head>
  <body>
    <slot />
  </body>
</html>
''',
      'src/pages/index.astro': _astroPage.replaceAll('{{NAME}}', name),
      'README.md': _readme(name, 'Astro',
          '`npm install`, then `npm run dev`. Dependencies install from package.json — never edit node_modules by hand.'),
      '.gitignore': 'node_modules/\ndist/\n.astro/\n',
    };


const _astroPage = r'''---
import Layout from '../layouts/Layout.astro';
---

<Layout title="{{NAME}}">
  <header class="site-header">
    <strong>{{NAME}}</strong>
    <nav>
      <a href="#main">Home</a>
      <a href="#main">About</a>
      <a href="#main">Contact</a>
    </nav>
  </header>

  <main id="main" class="hero">
    <h1>{{NAME}}</h1>
    <p>
      Astro skeleton is ready. Describe the site in chat and the AI
      builds it on this structure.
    </p>
  </main>

  <footer class="site-footer">
    <small>Built with CubicWeb Builder</small>
  </footer>
</Layout>

<style>
  body { background: #0b0b12; color: #f2f2f8; font-family: system-ui, sans-serif; }
  .site-header {
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding: 16px 24px;
    border-bottom: 1px solid rgba(255, 255, 255, 0.1);
  }
  .site-header nav a { color: #9a9ab0; text-decoration: none; margin-left: 20px; }
  .hero { max-width: 880px; margin: 0 auto; padding: 72px 24px; text-align: center; }
  .hero h1 { font-size: clamp(32px, 6vw, 56px); letter-spacing: -0.03em; }
  .hero p { color: #9a9ab0; margin: 16px auto 28px; max-width: 560px; }
  .site-footer {
    padding: 20px 24px;
    border-top: 1px solid rgba(255, 255, 255, 0.1);
    color: #9a9ab0;
    text-align: center;
  }
</style>
''';

