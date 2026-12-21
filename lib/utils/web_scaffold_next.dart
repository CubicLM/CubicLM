part of 'web_scaffold.dart';

Map<String, String> _nextScaffold(String name) => {
      'package.json': r'''{
  "name": "cubicweb-app",
  "private": true,
  "scripts": { "dev": "next dev", "build": "next build", "start": "next start" },
  "dependencies": { "next": "^14.2.5", "react": "^18.3.1", "react-dom": "^18.3.1" }
}
''',
      'app/layout.jsx': r'''import './globals.css';

export const metadata = {
  title: '{{NAME}}',
  description: '{{NAME}} — built with CubicWeb Builder',
};

export default function RootLayout({ children }) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
'''.replaceAll('{{NAME}}', name),
      'app/page.jsx': _nextPage.replaceAll('{{NAME}}', name),
      'app/globals.css': _staticCss,
      'README.md': _readme(name, 'Next.js (App Router)',
          '`npm install`, then `npm run dev`. Dependencies install from package.json — never edit node_modules by hand.'),
      '.gitignore': 'node_modules/\n.next/\ndist/\n',
    };


const _nextPage = r'''export default function HomePage() {
  return (
    <main>
      <header className="site-header">
        <strong>{{NAME}}</strong>
        <nav>
          <a href="#main">Home</a>
          <a href="#main">About</a>
          <a href="#main">Contact</a>
        </nav>
      </header>

      <section id="main" className="hero">
        <h1>{{NAME}}</h1>
        <p>
          Next.js skeleton is ready. Describe the site in chat and the AI
          builds it on this structure.
        </p>
      </section>

      <footer className="site-footer">
        <small>Built with CubicWeb Builder</small>
      </footer>
    </main>
  );
}
''';

// ── Vue bones ───────────────────────────────────────────────────────

