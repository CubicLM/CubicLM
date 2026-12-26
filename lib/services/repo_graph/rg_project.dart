part of '../cubic_repo_graph_service.dart';

/// Project assembly: entry points, dependency parse, gitignore, package
/// stack, BFS order. Shared by GitHub import, local import and demo.
class RgProjectLoader {
  RgProjectLoader._();

  static final RegExp _ignoredDirs =
      RegExp(r'(^|/)(node_modules|\.git|__pycache__|\.next|\.dart_tool|build|dist|\.cache|\.idea|vendor)(/|$)');

  static RgProjectData fromFiles(
    List<RgLocalFileInput> inputs, {
    String? projectName,
    RgProgress? onProgress,
  }) {
    final files = <RgFileNode>[];
    // Determine a common root folder prefix (file_picker returns full paths).
    var analogRoot = '';
    if (inputs.isNotEmpty) {
      final firstPath = inputs.first.path.replaceAll('\\', '/');
      final parts = firstPath.split('/');
      if (parts.length > 1 && inputs.every((f) =>
          f.path.replaceAll('\\', '/').startsWith('${parts.first}/'))) {
        analogRoot = parts.first;
      }
    }
    // Find .gitignore first.
    var gitignorePatterns = <String>[];
    for (final f in inputs) {
      if (f.name == '.gitignore') {
        final text = utf8.decode(f.bytes, allowMalformed: true);
        gitignorePatterns = RgParser.parseGitignore(text);
        break;
      }
    }

    final total = inputs.length;
    for (var i = 0; i < total; i++) {
      final input = inputs[i];
      var path = input.path.replaceAll('\\', '/');
      // Strip the picked root folder name to mirror the web folder drop.
      if (analogRoot.isNotEmpty && path.startsWith('$analogRoot/')) {
        path = path.substring(analogRoot.length + 1);
      } else if (path.startsWith('/')) {
        path = path.substring(1);
      }
      // Drop leading drive letter / absolute segments for readability.
      final driveMatch = RegExp(r'^[A-Za-z]:/').firstMatch(path);
      if (driveMatch != null) path = path.substring(driveMatch.end);
      if (onProgress != null && i % 20 == 0) {
        onProgress('Processing: $path', total == 0 ? 0 : i / total);
      }
      if (_ignoredDirs.hasMatch(path)) continue;
      final ext = RgFileTypes.extensionOf(input.name);
      final binary = RgFileTypes.isBinaryExtension(ext);
      final gitignored = RgParser.matchesGitignore(path, gitignorePatterns);
      var content = '';
      if (!binary && input.bytes.length < 500000) {
        try {
          content = utf8.decode(input.bytes, allowMalformed: true);
        } catch (_) {}
      }
      files.add(RgFileNode(
        path: path,
        name: input.name,
        content: content,
        size: input.bytes.length,
        extension: ext,
        language: RgFileTypes.languageOf(ext),
        lineCount: content.isEmpty ? 0 : content.split('\n').length,
        isBinary: binary,
        isGitignored: gitignored,
      ));
    }
    final name = projectName?.trim().isNotEmpty == true
        ? projectName!.trim()
        : (analogRoot.isNotEmpty
            ? analogRoot
            : files.isNotEmpty
                ? files.first.path.split('/').first
                : 'Local Project');
    return buildProject(
      files: files,
      name: name,
      source: RgProjectSource.local,
      gitignorePatterns: gitignorePatterns,
    );
  }

  static RgProjectData buildProject({
    required List<RgFileNode> files,
    required String name,
    String description = '',
    String branch = '',
    required RgProjectSource source,
    List<String> gitignorePatterns = const [],
    RgRepoMeta? repoMeta,
    Map<String, dynamic>? packageJsonOverride,
  }) {
    final entryPoints = RgParser.detectEntryPoints(files);
    for (final f in files) {
      f.isEntryPoint = entryPoints.contains(f.path);
    }
    final deps = <RgDependency>[];
    for (final f in files) {
      deps.addAll(RgParser.parseFileDependencies(f, files));
    }
    var ignored = gitignorePatterns;
    if (ignored.isEmpty) {
      for (final f in files) {
        if (f.name == '.gitignore' && f.content.isNotEmpty) {
          ignored = RgParser.parseGitignore(f.content);
          break;
        }
      }
    }
    Map<String, dynamic>? packageJson = packageJsonOverride;
    var techStack = <String>[];
    if (packageJson == null) {
      for (final f in files) {
        if (f.name == 'package.json' && f.content.isNotEmpty) {
          try {
            final decoded = jsonDecode(f.content);
            if (decoded is Map<String, dynamic>) {
              packageJson = decoded;
              techStack = RgParser.detectTechStack(packageJson);
            }
          } catch (_) {}
          break;
        }
      }
    } else {
      techStack = RgParser.detectTechStack(packageJson);
    }
    final fileOrder = RgAnalysis.computeFileOrder(files, deps, entryPoints);
    return RgProjectData(
      name: name,
      description: description,
      branch: branch,
      source: source,
      files: files,
      dependencies: deps,
      gitignorePatterns: ignored,
      packageJson: packageJson,
      techStack: techStack,
      entryPoints: entryPoints,
      repoMeta: repoMeta,
      fileOrder: fileOrder,
    );
  }
}

/// Built-in demo project (React-style sample with intentional links,
/// circular dependency, orphan, notes, test/config files and findings so
/// every panel has content without any network call).
class RgDemoProject {
  RgDemoProject._();

  static RgProjectData build() {
    final contents = <String, String>{
      'src/main.tsx': """import React from 'react';
import ReactDOM from 'react-dom/client';
import App from './App';
import './index.css';

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <App />
  </React.StrictMode>
);
""",
      'src/App.tsx': """import { Header } from './components/Header';
import { Dashboard } from './components/Dashboard';
import { useApi } from './hooks/useApi';
import './App.css';

export default function App() {
  const { data } = useApi('/stats');
  return (
    <div className="app">
      <Header />
      <Dashboard data={data} />
    </div>
  );
}
""",
      'src/components/Header.tsx': """import { Logo } from './Logo';
import { Nav } from './Nav';
import '../styles/header.css';

export function Header() {
  return (
    <header>
      <Logo />
      <Nav />
    </header>
  );
}
""",
      'src/components/Dashboard.tsx': """import { Chart } from './Chart';
import { StatsCard } from './StatsCard';
import { formatNumber } from '../utils/format';

export function Dashboard({ data }: { data: any }) {
  return (
    <main>
      <StatsCard value={formatNumber(data?.total)} />
      <Chart data={data?.chart} />
    </main>
  );
}
""",
      'src/components/Logo.tsx': """export function Logo() {
  return <div className="logo">DemoGraph</div>;
}
""",
      'src/components/Nav.tsx': """import { NavLink } from 'react-router-dom';

export function Nav() {
  return (
    <nav>
      <NavLink to="/">Home</NavLink>
      <NavLink to="/about">About</NavLink>
    </nav>
  );
}
""",
      'src/components/Chart.tsx': """import { useMemo } from 'react';
import { formatNumber } from '../utils/format';

export function Chart({ data }: { data: any[] }) {
  // TODO: add tooltip support
  const processed = useMemo(() => data?.map(d => ({
    ...d, label: formatNumber(d.value)
  })), [data]);
  return <div className="chart">{JSON.stringify(processed)}</div>;
}
""",
      'src/components/StatsCard.tsx': """import { formatNumber } from '../utils/format';

export function StatsCard({ value }: { value: string }) {
  return <div className="stats-card">{formatNumber(Number(value))}</div>;
}
""",
      'src/hooks/useApi.ts': """import { useState, useEffect } from 'react';
import { fetchData } from '../utils/api';

export function useApi(url: string) {
  const [data, setData] = useState(null);
  useEffect(() => { fetchData(url).then(setData); }, [url]);
  return { data };
}
""",
      'src/hooks/useTheme.ts': """import { useApi } from './useApi';
export function useTheme() { return useApi('/theme'); }
""",
      'src/utils/api.ts': """import { normalizeResponse } from './normalize';

export async function fetchData(url: string) {
  const res = await fetch(url);
  return normalizeResponse(await res.json());
}
""",
      'src/utils/normalize.ts': """import { fetchData } from './api';

export function normalizeResponse(data: any) {
  // FIXME: circular import with api.ts — move shared types out
  return data ?? fetchData('/empty');
}
""",
      'src/utils/format.ts': """export function formatNumber(n: number): string {
  // NOTE: locale-aware formatting
  return new Intl.NumberFormat().format(n);
}
""",
      'src/utils/legacy.ts': """export const LEGACY_FLAG = true;
export function oldHelper() {
  // HACK: kept for backwards compatibility
  return LEGACY_FLAG;
}
""",
      'src/index.css': """@tailwind base;
@tailwind components;
@tailwind utilities;

body { margin: 0; font-family: sans-serif; }
""",
      'src/App.css': """.app { min-height: 100vh; }
""",
      'src/styles/header.css': """header { display: flex; padding: 1rem; border-bottom: 1px solid #eee; }
.logo { font-weight: bold; font-size: 1.2rem; }
""",
      'src/__tests__/format.test.ts': """import { formatNumber } from '../utils/format';

test('formats numbers', () => {
  expect(formatNumber(1000)).toBeTruthy();
});
""",
      'vite.config.ts': """import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

export default defineConfig({ plugins: [react()] });
""",
      'package.json': """{
  "name": "demo-app",
  "dependencies": {
    "react": "^18",
    "react-dom": "^18",
    "react-router-dom": "^6",
    "typescript": "^5",
    "vite": "^5",
    "tailwindcss": "^3"
  },
  "scripts": { "dev": "vite", "build": "vite build" }
}
""",
      'index.html': """<!DOCTYPE html>
<html>
<head><title>Demo App</title></head>
<body>
  <div id="root"></div>
  <script type="module" src="/src/main.tsx"></script>
</body>
</html>
""",
      '.github/workflows/ci.yml': """name: CI
on:
  push:
    branches: [main]
  pull_request:
jobs:
  test:
    runs-on: ubuntu-latest
""",
      '.env.example': """# Copy to .env and fill in real values
API_URL=https://api.example.com
""",
      'src/config/demo.ts': """// Demo-only fake credentials used to exercise the security panel
export const demoConfig = {
  apiBase: 'https://demo.example.com',
  sessionToken: 'sk-dem0f1e2d3c4b5a69788796a5b4c3d2e1f0a9b8c7',
  adminPassword: 'S3cureDemoPass!',
};
""",
    };
    final files = <RgFileNode>[];
    contents.forEach((path, content) {
      files.add(RgFileNode.fromContent(path, content));
    });
    final pkg = jsonDecode(contents['package.json']!) as Map<String, dynamic>;
    return RgProjectLoader.buildProject(
      files: files,
      name: 'demo-app',
      description: 'A sample React app for demonstration',
      branch: 'main',
      source: RgProjectSource.local,
      packageJsonOverride: pkg,
    );
  }
}
