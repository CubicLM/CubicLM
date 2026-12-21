part of 'web_scaffold.dart';

Map<String, String> _vueScaffold(String name) => {
      'package.json': r'''{
  "name": "cubicweb-app",
  "private": true,
  "type": "module",
  "scripts": { "dev": "vite", "build": "vite build", "preview": "vite preview" },
  "dependencies": { "vue": "^3.4.0" },
  "devDependencies": { "@vitejs/plugin-vue": "^5.1.0", "vite": "^5.4.0" }
}
''',
      'vite.config.js': r'''import { defineConfig } from 'vite';
import vue from '@vitejs/plugin-vue';

export default defineConfig({
  plugins: [vue()],
});
''',
      'index.html': _vueIndex.replaceAll('{{NAME}}', name),
      'src/main.js': r'''import { createApp } from 'vue';
import App from './App.vue';
import './styles.css';

createApp(App).mount('#app');
''',
      'src/App.vue': _vueApp.replaceAll('{{NAME}}', name),
      'src/styles.css': _staticCss,
      'README.md': _readme(name, 'Vue 3 (Vite)',
          '`npm install`, then `npm run dev`. Dependencies install from package.json — never edit node_modules by hand.'),
      '.gitignore': 'node_modules/\ndist/\n',
    };


const _vueIndex = r'''<!doctype html>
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

const _vueApp = r'''<script setup>
import { ref } from 'vue';

const count = ref(0);
</script>

<template>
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
      Vue skeleton is ready. Describe the site in chat and the AI builds
      it on this structure.
    </p>
    <button class="btn primary" @click="count++">
      Clicked {{ count }} times
    </button>
  </main>

  <footer class="site-footer">
    <small>Built with CubicWeb Builder</small>
  </footer>
</template>

<style scoped>
.site-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 16px 24px;
  border-bottom: 1px solid var(--line);
}
.site-header nav a { color: var(--muted); text-decoration: none; margin-left: 20px; }
.site-header nav a:hover { color: var(--text); }
.hero { max-width: 880px; margin: 0 auto; padding: 72px 24px; text-align: center; }
.hero h1 { font-size: clamp(32px, 6vw, 56px); letter-spacing: -0.03em; }
.hero p { color: var(--muted); margin: 16px auto 28px; max-width: 560px; }
.btn {
  padding: 10px 20px;
  border-radius: 10px;
  border: 1px solid var(--line);
  background: transparent;
  color: var(--text);
  font-weight: 600;
  cursor: pointer;
}
.btn.primary { background: var(--accent); border-color: transparent; color: #fff; }
.site-footer {
  padding: 20px 24px;
  border-top: 1px solid var(--line);
  color: var(--muted);
  text-align: center;
}
</style>
''';

// ── SvelteKit / Astro / Nuxt bones ──────────────────────────────────

