part of 'web_scaffold.dart';

Map<String, String> _reactScaffold(String name) => {
      'package.json': r'''{
  "name": "cubicweb-app",
  "private": true,
  "type": "module",
  "scripts": { "dev": "vite", "build": "vite build", "preview": "vite preview" },
  "dependencies": { "react": "^18.3.1", "react-dom": "^18.3.1" },
  "devDependencies": { "@vitejs/plugin-react": "^4.3.1", "vite": "^5.4.0" }
}
''',
      'vite.config.js': r'''import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

export default defineConfig({
  plugins: [react()],
});
''',
      'index.html': _reactIndex.replaceAll('{{NAME}}', name),
      'src/main.jsx': r'''import React from 'react';
import { createRoot } from 'react-dom/client';
import App from './App.jsx';
import './index.css';

createRoot(document.getElementById('root')).render(
  <React.StrictMode>
    <App />
  </React.StrictMode>,
);
''',
      'src/App.jsx': _reactApp.replaceAll('{{NAME}}', name),
      'src/App.css': _reactAppCss,
      'src/index.css': _staticCss,
      'README.md': _readme(name, 'React (Vite)',
          '`npm install`, then `npm run dev`. Dependencies install from package.json — never edit node_modules by hand.'),
      '.gitignore': 'node_modules/\ndist/\n',
    };


const _reactIndex = r'''<!doctype html>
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

const _reactApp = r'''import { useState } from 'react';
import './App.css';

export default function App() {
  const [count, setCount] = useState(0);

  return (
    <div>
      <header className="site-header">
        <strong>{{NAME}}</strong>
        <nav>
          <a href="#main">Home</a>
          <a href="#main">About</a>
          <a href="#main">Contact</a>
        </nav>
      </header>

      <main id="main" className="hero">
        <h1>{{NAME}}</h1>
        <p>
          React skeleton is ready. Describe the site in chat and the AI
          builds it on this structure.
        </p>
        <button className="btn primary" onClick={() => setCount(count + 1)}>
          Clicked {count} times
        </button>
      </main>

      <footer className="site-footer">
        <small>Built with CubicWeb Builder</small>
      </footer>
    </div>
  );
}
''';

const _reactAppCss = r'''.site-header {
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
''';

// ── Next bones ──────────────────────────────────────────────────────

