part of 'web_scaffold.dart';

Map<String, String> _angularScaffold(String name) => {
      'package.json': r'''{
  "name": "cubicweb-app",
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
  "devDependencies": {
    "@angular/cli": "^17.3.0",
    "@angular/compiler-cli": "^17.3.0",
    "typescript": "^5.4.0"
  }
}
''',
      'angular.json': r'''{
  "$schema": "./node_modules/@angular/cli/lib/config/schema.json",
  "version": 1,
  "newProjectRoot": "projects",
  "projects": {
    "cubicweb-app": {
      "projectType": "application",
      "root": "",
      "sourceRoot": "src",
      "architect": {
        "build": {
          "builder": "@angular-devkit/build-angular:application",
          "options": {
            "outputPath": "dist/cubicweb-app",
            "browser": "src/main.ts",
            "index": "src/index.html"
          }
        },
        "serve": { "builder": "@angular-devkit/build-angular:dev-server" }
      }
    }
  }
}
''',
      'src/index.html': _angularIndex.replaceAll('{{NAME}}', name),
      'src/main.ts': r'''import 'zone.js';
import { bootstrapApplication } from '@angular/platform-browser';
import { AppComponent } from './app/app.component';

bootstrapApplication(AppComponent).catch((err) => console.error(err));
''',
      'src/app/app.component.ts': _angularComponent.replaceAll('{{NAME}}', name),
      'src/styles.css': _staticCss,
      'tsconfig.json': r'''{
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
    "strictTemplates": false
  }
}
''',
      'tsconfig.app.json': r'''{
  "extends": "./tsconfig.json",
  "compilerOptions": {
    "outDir": "./dist/out-tsc",
    "types": []
  },
  "files": ["src/main.ts"],
  "include": ["src/**/*.ts"]
}
''',
      'README.md': _readme(name, 'Angular (standalone components)',
          '`npm install`, then `npm start`. Dependencies install from package.json — never edit node_modules by hand.'),
      '.gitignore': 'node_modules/\ndist/\n',
    };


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

const _angularComponent = r'''import { Component } from '@angular/core';

@Component({
  selector: 'app-root',
  standalone: true,
  template: `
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
        Angular skeleton is ready. Describe the site in chat and the AI
        builds it on this structure.
      </p>
      <p>
        Counter: <strong>{{ count }}</strong>
        <button (click)="increment()">+1</button>
      </p>
    </main>

    <footer class="site-footer">
      <small>Built with CubicWeb Builder</small>
    </footer>
  `,
  styles: [
    `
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
      .hero {
        max-width: 880px;
        margin: 0 auto;
        padding: 72px 24px;
        text-align: center;
      }
      .hero h1 { font-size: clamp(32px, 6vw, 56px); letter-spacing: -0.03em; }
      .hero p { color: #9a9ab0; margin: 16px auto 28px; max-width: 560px; }
      .site-footer {
        padding: 20px 24px;
        border-top: 1px solid rgba(255, 255, 255, 0.1);
        color: #9a9ab0;
        text-align: center;
      }
    `,
  ],
})
export class AppComponent {
  title = '{{NAME}}';
  count = 0;

  increment(): void {
    this.count++;
  }
}
''';

// ── PHP / Flask bones ───────────────────────────────────────────────

