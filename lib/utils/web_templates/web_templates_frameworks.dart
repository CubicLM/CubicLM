part of '../web_templates.dart';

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
