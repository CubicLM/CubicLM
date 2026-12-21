part of 'web_scaffold.dart';

Map<String, String> _nuxtScaffold(String name) => {
      'package.json': r'''{
  "name": "cubicweb-app",
  "private": true,
  "type": "module",
  "scripts": { "dev": "nuxt dev", "build": "nuxt build", "preview": "nuxt preview" },
  "dependencies": { "nuxt": "^3.13.0", "vue": "^3.5.0", "vue-router": "^4.4.0" }
}
''',
      'nuxt.config.js': r'''export default defineNuxtConfig({
  compatibilityDate: '2024-04-03',
  devtools: { enabled: false },
});
''',
      'app.vue': r'''<template>
  <NuxtLayout>
    <NuxtPage />
  </NuxtLayout>
</template>
''',
      'layouts/default.vue': r'''<template>
  <div>
    <header class="site-header">
      <strong>{{NAME}}</strong>
      <nav>
        <NuxtLink to="/">Home</NuxtLink>
      </nav>
    </header>
    <main>
      <slot />
    </main>
    <footer class="site-footer">
      <small>Built with CubicWeb Builder</small>
    </footer>
  </div>
</template>

<style>
.site-header { display: flex; justify-content: space-between; padding: 16px 24px; }
.site-header nav a { margin-left: 16px; }
.site-footer { padding: 16px 24px; opacity: 0.7; }
</style>
'''.replaceAll('{{NAME}}', name),
      'pages/index.vue': _nuxtPage.replaceAll('{{NAME}}', name),
      'README.md': _readme(name, 'Nuxt 3',
          '`npm install`, then `npm run dev`. Dependencies install from package.json — never edit node_modules by hand.'),
      '.gitignore': 'node_modules/\ndist/\n.nuxt/\n.output/\n',
    };


const _nuxtPage = r'''<script setup>
const count = ref(0);
</script>

<template>
  <section class="hero">
    <h1>{{NAME}}</h1>
    <p>
      Nuxt skeleton is ready. Describe the site in chat and the AI
      builds it on this structure.
    </p>
    <button class="btn primary" @click="count++">
      Clicked {{ count }} times
    </button>
  </section>
</template>

<style scoped>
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
</style>
''';

// ── Angular bones ───────────────────────────────────────────────────

