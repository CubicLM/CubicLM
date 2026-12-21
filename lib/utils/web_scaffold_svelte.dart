part of 'web_scaffold.dart';

Map<String, String> _svelteScaffold(String name) => {
      'package.json': r'''{
  "name": "cubicweb-app",
  "private": true,
  "type": "module",
  "scripts": { "dev": "vite dev", "build": "vite build", "preview": "vite preview" },
  "devDependencies": {
    "@sveltejs/adapter-auto": "^3.2.0",
    "@sveltejs/kit": "^2.5.0",
    "@sveltejs/vite-plugin-svelte": "^3.1.0",
    "svelte": "^5.0.0",
    "vite": "^5.4.0"
  }
}
''',
      'svelte.config.js': r'''import adapter from '@sveltejs/adapter-auto';

/** @type {import('@sveltejs/kit').Config} */
const config = {
  kit: {
    adapter: adapter(),
  },
};

export default config;
''',
      'vite.config.js': r'''import { sveltekit } from '@sveltejs/kit/vite';
import { defineConfig } from 'vite';

export default defineConfig({
  plugins: [sveltekit()],
});
''',
      'src/app.html': r'''<!doctype html>
<html lang="en">
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    %sveltekit.head%
  </head>
  <body data-sveltekit-preload-data="hover">
    <div style="display: contents">%sveltekit.body%</div>
  </body>
</html>
''',
      'src/routes/+layout.svelte': r'''<script>
  let { children } = $props();
</script>

{@render children()}
''',
      'src/routes/+page.svelte': _sveltePage.replaceAll('{{NAME}}', name),
      'README.md': _readme(name, 'SvelteKit',
          '`npm install`, then `npm run dev`. Dependencies install from package.json — never edit node_modules by hand.'),
      '.gitignore': 'node_modules/\ndist/\n.svelte-kit/\n',
    };


const _sveltePage = r'''<svelte:head>
  <title>{{NAME}}</title>
</svelte:head>

<script>
  let count = $state(0);
</script>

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
    SvelteKit skeleton is ready. Describe the site in chat and the AI
    builds it on this structure.
  </p>
  <button class="btn primary" onclick={() => count++}>
    Clicked {count} times
  </button>
</main>

<footer class="site-footer">
  <small>Built with CubicWeb Builder</small>
</footer>

<style>
  .site-header {
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding: 16px 24px;
    border-bottom: 1px solid rgba(255, 255, 255, 0.1);
  }
  .site-header nav a {
    color: #9a9ab0;
    text-decoration: none;
    margin-left: 20px;
  }
  .hero { max-width: 880px; margin: 0 auto; padding: 72px 24px; text-align: center; }
  .hero h1 { font-size: clamp(32px, 6vw, 56px); letter-spacing: -0.03em; }
  .hero p { color: #9a9ab0; margin: 16px auto 28px; max-width: 560px; }
  .btn {
    padding: 10px 20px;
    border-radius: 10px;
    border: 1px solid rgba(255, 255, 255, 0.1);
    background: transparent;
    color: #f2f2f8;
    font-weight: 600;
    cursor: pointer;
  }
  .btn.primary { background: #7c5cff; border-color: transparent; color: #fff; }
  .site-footer {
    padding: 20px 24px;
    border-top: 1px solid rgba(255, 255, 255, 0.1);
    color: #9a9ab0;
    text-align: center;
  }
</style>
''';

