/// CubicApp Builder — Android project templates.
///
/// Each template provides a starting point for AI to generate a full Android
/// project. Templates include a base project structure and a system prompt
/// that guides the AI on what to generate.
library;

import 'dart:convert' as json;

part 'cubicapp_template_calc.dart';
part 'cubicapp_template_gradle.dart';
part 'cubicapp_template_notes.dart';
part 'cubicapp_template_quiz.dart';
part 'cubicapp_template_todo.dart';
part 'cubicapp_template_webview.dart';

/// A single file in a template project.
class CubicAppFile {
  final String path;
  final String content;

  const CubicAppFile({required this.path, required this.content});

  Map<String, String> toMap() => {'path': path, 'content': content};
}

/// A project template with metadata, base files, and AI generation prompt.
class CubicAppTemplate {
  final String id;
  final String name;
  final String description;
  final String icon; // lucide icon name
  final List<CubicAppFile> baseFiles;
  final String systemPrompt;

  const CubicAppTemplate({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    required this.baseFiles,
    required this.systemPrompt,
  });
}

// ─── GitHub Actions Workflow ─────────────────────────────────────────────

List<CubicAppTemplate> cubicAppTemplates() => [
      const CubicAppTemplate(
        id: 'compose_m3',
        name: 'Jetpack Compose M3',
        description:
            'Modern declarative Android UI using Jetpack Compose, Material3, and ViewModel.',
        icon: 'layout',
        baseFiles: [],
        systemPrompt:
            'Generate a Jetpack Compose Material 3 Android app. Use setContent { MaterialTheme { ... } }, '
            'Composable functions, ViewModel with StateFlow, Surface, Scaffold, TopAppBar, and Cards.',
      ),
      const CubicAppTemplate(
        id: 'wear_os',
        name: 'Wear OS Watch App',
        description:
            'Compact watch-style Compose UI for tiny screens. Builds with standard Material 3.',
        icon: 'watch',
        baseFiles: [],
        systemPrompt:
            'Generate a watch-style Android app using Kotlin and Jetpack Compose Material 3. '
            'Optimize for very small round/square screens: one focused action per screen, large '
            'tap targets, short text. Use only the dependencies already in app/build.gradle.kts.',
      ),
      const CubicAppTemplate(
        id: 'adaptive_pane',
        name: 'Adaptive Multi-Pane',
        description:
            'Responsive layout adapting dynamically across phones, tablets, and foldables.',
        icon: 'smartphone',
        baseFiles: [],
        systemPrompt:
            'Generate an adaptive Android app supporting Phone (single-pane) and Tablet/Foldable (two-pane List-Detail). '
            'Use Jetpack Compose WindowSizeClass or SlidingPaneLayout for responsive UI.',
      ),
      const CubicAppTemplate(
        id: 'webview',
        name: 'WebView Wrapper',
        description:
            'Wraps any URL as a native Android app with back navigation, zoom, and JS support.',
        icon: 'globe',
        baseFiles: [],
        systemPrompt:
            'Generate a WebView-based Android app that loads a user-specified URL. '
            'Include back-button navigation, JavaScript enabled, DOM storage, zoom controls, '
            'and mixed content support. Use Kotlin with Material Design components.',
      ),
      const CubicAppTemplate(
        id: 'blank',
        name: 'Blank Starter',
        description:
            'Minimal empty Android project with Kotlin + Material Design. AI fills in the rest.',
        icon: 'file',
        baseFiles: [],
        systemPrompt:
            'Generate a minimal Android starter project with a single Activity and '
            'Material Design. Use Kotlin, ViewBinding, and Material3 components. '
            'Add a simple centered "Hello World" text as the starting point.',
      ),
      const CubicAppTemplate(
        id: 'notes',
        name: 'Notes App',
        description:
            'Add, view, and delete notes with RecyclerView. Material Design UI.',
        icon: 'stickyNote',
        baseFiles: [],
        systemPrompt:
            'Generate a Notes Android app with: add/view/delete notes, RecyclerView list, '
            'Material Design TextInputLayout, and simple in-memory storage. Use Kotlin.',
      ),
      const CubicAppTemplate(
        id: 'todo',
        name: 'Todo App',
        description:
            'Task list with checkbox toggle. Material Design with RecyclerView.',
        icon: 'checkSquare',
        baseFiles: [],
        systemPrompt:
            'Generate a Todo Android app with: add tasks, toggle completion with checkbox, '
            'RecyclerView list, Material Design UI. Use Kotlin.',
      ),
      const CubicAppTemplate(
        id: 'calculator',
        name: 'Calculator',
        description:
            'Basic arithmetic calculator with buttons grid. Supports +, -, *, /.',
        icon: 'calculator',
        baseFiles: [],
        systemPrompt:
            'Generate a Calculator Android app with: grid of number/operator buttons, '
            'expression display, evaluate with built-in parser, backspace and clear. Use Kotlin.',
      ),
      const CubicAppTemplate(
        id: 'quiz',
        name: 'Quiz App',
        description:
            'Multiple choice quiz with scoring. Perfect for trivia apps.',
        icon: 'brainCircuit',
        baseFiles: [],
        systemPrompt:
            'Generate a Quiz Android app with: multiple choice questions, scoring system, '
            'progress indicator, and results screen. Use Kotlin with Material Design.',
      ),
      const CubicAppTemplate(
        id: 'ai_generate',
        name: 'AI Generate',
        description:
            'No template - describe what you want and AI generates the full project.',
        icon: 'sparkles',
        baseFiles: [],
        systemPrompt:
            'Generate a complete Android project based on the user\'s description. '
            'Use Kotlin with Material Design. Include all necessary files: build.gradle, '
            'manifest, activities, layouts, and resources.',
      ),
    ];

/// Build a complete Android project from a template + AI modifications.
///
/// Returns a map of path -> content for all project files.
Map<String, String> buildCubicAppProject({
  required CubicAppTemplate template,
  required String appId,
  required String appName,
}) {
  final files = <String, String>{};

  // Root project files
  files['build.gradle.kts'] = _rootBuildGradleKts;
  files['settings.gradle.kts'] = _settingsGradle(appName);
  files['gradle.properties'] = _gradleProperties();
  files['.gitignore'] = _gitignore();
  files['README.md'] = '# $appName\n\nGenerated by CubicApp Builder.\n';

  // GitHub Actions
  files['.github/workflows/build.yml'] = _githubActionsWorkflow;

  // App module
  files['app/build.gradle.kts'] = _buildGradleKts(
    appId: appId,
    appName: appName,
    minSdk: 23,
    compileSdk: 34,
    targetSdk: 34,
  );
  files['app/proguard-rules.pro'] = _proguardRules();

  // AndroidManifest
  files['app/src/main/AndroidManifest.xml'] =
      '''<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.INTERNET"/>
    <application
        android:allowBackup="true"
        android:label="$appName"
        android:supportsRtl="true"
        android:theme="@style/Theme.Material3.DayNight.NoActionBar">
        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:configChanges="orientation|screenSize">
            <intent-filter>
                <action android:name="android.intent.action.MAIN"/>
                <category android:name="android.intent.category.LAUNCHER"/>
            </intent-filter>
        </activity>
    </application>
</manifest>
''';

  // Template-specific files. `ai_generate` (and any unknown id) starts from
  // the blank starter so an offline project is always buildable.
  final pkg = appId.replaceAll('.', '/');
  final templateId = template.id == 'ai_generate' ? 'blank' : template.id;
  switch (templateId) {
    case 'compose_m3':
      files['app/src/main/java/$pkg/MainActivity.kt'] = '''package $appId

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MaterialTheme {
                Surface(
                    modifier = Modifier.fillMaxSize(),
                    color = MaterialTheme.colorScheme.background
                ) {
                    MainScreen()
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MainScreen() {
    var count by remember { mutableIntStateOf(0) }
    Scaffold(
        topBar = { TopAppBar(title = { Text("CubicApp Compose") }) }
    ) { innerPadding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding),
            verticalArrangement = Arrangement.Center,
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Text("Counter: \$count", style = MaterialTheme.typography.headlineMedium)
            Spacer(modifier = Modifier.height(16.dp))
            Button(onClick = { count++ }) {
                Text("Increment")
            }
        }
    }
}
''';
    case 'wear_os':
      files['app/src/main/java/$pkg/MainActivity.kt'] = '''package $appId

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MaterialTheme {
                Box(
                    modifier = Modifier.fillMaxSize(),
                    contentAlignment = Alignment.Center
                ) {
                    Text("Wear OS App", style = MaterialTheme.typography.titleMedium)
                }
            }
        }
    }
}
''';
    case 'adaptive_pane':
      files['app/src/main/java/$pkg/MainActivity.kt'] = '''package $appId

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MaterialTheme {
                Surface(modifier = Modifier.fillMaxSize()) {
                    Text("Adaptive Two-Pane Layout", modifier = Modifier.padding(16.dp))
                }
            }
        }
    }
}
''';
    case 'webview':
      files['app/src/main/java/$pkg/MainActivity.kt'] = _webViewActivity
          .replaceAll('{{PACKAGE}}', appId)
          .replaceAll('{{URL}}', 'https://example.com');
    case 'notes':
      files['app/src/main/java/$pkg/MainActivity.kt'] =
          _notesMainActivity.replaceAll('{{PACKAGE}}', appId);
      files['app/src/main/res/layout/activity_main.xml'] = _notesLayoutXml;
      files['app/src/main/res/layout/item_note.xml'] = _notesItemXml;
    case 'todo':
      files['app/src/main/java/$pkg/MainActivity.kt'] =
          _todoMainActivity.replaceAll('{{PACKAGE}}', appId);
      files['app/src/main/res/layout/activity_main.xml'] = _todoLayoutXml;
      files['app/src/main/res/layout/item_todo.xml'] = _todoItemXml;
    case 'calculator':
      files['app/src/main/java/$pkg/MainActivity.kt'] =
          _calcMainActivity.replaceAll('{{PACKAGE}}', appId);
      files['app/src/main/res/layout/activity_main.xml'] = _calcLayoutXml;
    case 'quiz':
      files['app/src/main/java/$pkg/MainActivity.kt'] =
          _quizMainActivity.replaceAll('{{PACKAGE}}', appId);
    case 'blank':
      files['app/src/main/java/$pkg/MainActivity.kt'] = '''package $appId

import android.os.Bundle
import androidx.appcompat.app.AppCompatActivity

part 'cubicapp_template_calc.dart';
part 'cubicapp_template_gradle.dart';
part 'cubicapp_template_notes.dart';
part 'cubicapp_template_quiz.dart';
part 'cubicapp_template_todo.dart';
part 'cubicapp_template_webview.dart';

class MainActivity : AppCompatActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_main)
    }
}
''';
      files['app/src/main/res/layout/activity_main.xml'] =
          '''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:gravity="center"
    android:orientation="vertical">
    <TextView
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:text="Hello World!"
        android:textSize="24sp"/>
</LinearLayout>
''';
    default:
      break;
  }

  // Safety net: every project must ship a launcher activity, otherwise the
  // APK cannot start. Unknown template ids fall back to the blank starter.
  final mainActivityPath = 'app/src/main/java/$pkg/MainActivity.kt';
  if (!files.containsKey(mainActivityPath)) {
    final blank = cubicAppTemplates().firstWhere((t) => t.id == 'blank');
    files.addAll(buildCubicAppProject(
        template: blank, appId: appId, appName: appName));
  }

  return files;
}

/// Parse AI-generated files from structured JSON output.
///
/// Models rarely return perfectly valid JSON for multi-file projects, so this
/// falls back through three strategies instead of silently returning nothing:
/// strict JSON → lenient JSON (raw newlines / unescaped quotes) → markdown
/// code fences (` ```kotlin ` with a path comment). Paths are sanitised so a
/// malformed response can never write outside the project.
Map<String, String> parseAiGeneratedFiles(String raw) {
  final files = <String, String>{};
  final source = raw.trim();

  // 1) Strict JSON: {"files":[{"path":"...","content":"..."}]}
  final jsonMatch = RegExp(r'\{[\s\S]*"files"[\s\S]*\}').firstMatch(source);
  if (jsonMatch != null) {
    try {
      final decoded = Map<String, dynamic>.from(
          json.jsonDecode(jsonMatch.group(0)!) as Map);
      final list = decoded['files'] as List?;
      if (list != null) {
        for (final f in list) {
          final m = Map<String, dynamic>.from(f as Map);
          final path = (m['path'] ?? '').toString();
          final content = (m['content'] ?? '').toString();
          if (path.isNotEmpty && content.isNotEmpty) {
            files[path] = content;
          }
        }
      }
    } catch (_) {
      // Fall through to the lenient readers below.
    }
  }

  // 2) Lenient JSON: same shape, but content may hold raw newlines or
  //    unescaped quotes (very common with smaller models).
  if (files.isEmpty) files.addAll(_parseFilesLenient(source));

  // 3) Markdown fences with a path hint, or a bare Kotlin activity.
  if (files.isEmpty) files.addAll(_parseFilesFromMarkdown(source));

  final out = <String, String>{};
  for (final entry in files.entries) {
    final path = entry.key
        .replaceAll('\\', '/')
        .replaceFirst(RegExp(r'^\.?/'), '')
        .trim();
    if (path.isEmpty || path.startsWith('/') || path.contains('..')) continue;
    if (entry.value.trim().isEmpty) continue;
    out[path] = entry.value;
  }
  return out;
}

/// Reads `"path": "...", "content": "..."` pairs without a strict JSON
/// parser. A quote only closes the content string when it is followed by
/// `}`, `]` or `,`, so Kotlin string literals survive.
Map<String, String> _parseFilesLenient(String source) {
  final files = <String, String>{};
  final pathRe = RegExp(r'"path"\s*:\s*"((?:[^"\\]|\\.)*)"');
  for (final match in pathRe.allMatches(source)) {
    final path = match.group(1) ?? '';
    final contentKey = RegExp(r'"content"\s*:\s*"').firstMatch(
        source.substring(match.end));
    if (contentKey == null) continue;
    final contentStart = match.end + contentKey.end;
    final content = _readLooseJsonString(source, contentStart);
    if (path.isNotEmpty && content != null && content.isNotEmpty) {
      files[path] = content;
    }
  }
  return files;
}

/// [start] must point just after the opening quote. Returns the decoded
/// string, or null when the string never terminates.
String? _readLooseJsonString(String s, int start) {
  final buf = StringBuffer();
  var i = start;
  while (i < s.length) {
    final c = s[i];
    if (c == '\\' && i + 1 < s.length) {
      final n = s[i + 1];
      switch (n) {
        case 'n':
          buf.write('\n');
        case 'r':
          buf.write('\r');
        case 't':
          buf.write('\t');
        case 'u':
          if (i + 5 < s.length) {
            final code =
                int.tryParse(s.substring(i + 2, i + 6), radix: 16);
            if (code != null) {
              buf.writeCharCode(code);
              i += 4;
            }
          }
        default:
          buf.write(n);
      }
      i += 2;
      continue;
    }
    if (c == '"') {
      // Only a structural quote closes the string; anything else is code.
      var j = i + 1;
      while (j < s.length && (s[j] == ' ' || s[j] == '\n' || s[j] == '\r')) {
        j++;
      }
      if (j >= s.length || s[j] == '}' || s[j] == ']' || s[j] == ',') {
        return buf.toString();
      }
      buf.write(c);
      i++;
      continue;
    }
    buf.write(c);
    i++;
  }
  return null;
}

/// Salvages files from ``` fenced blocks. The path comes from the fence info
/// string, a `// path/to/File.kt` first-line comment, or — for a lone
/// activity — the declared Kotlin package.
Map<String, String> _parseFilesFromMarkdown(String source) {
  final files = <String, String>{};
  final fenceRe = RegExp(r'```([\w+./-]*)\s*\n([\s\S]*?)```');
  for (final match in fenceRe.allMatches(source)) {
    final info = (match.group(1) ?? '').trim();
    var body = match.group(2) ?? '';
    if (body.trim().isEmpty) continue;
    var path = info.contains('/') ? info : '';

    if (path.isEmpty) {
      final firstLine = body.split('\n').first.trim();
      final hint = RegExp(
              r'^(?://|<!--|#|/\*)\s*(?:file:)?\s*([\w./-]+\.(?:kt|java|xml|kts|gradle|json|md|properties|pro))',
              caseSensitive: false)
          .firstMatch(firstLine);
      if (hint != null) {
        path = hint.group(1) ?? '';
        body = body.split('\n').skip(1).join('\n');
      }
    }

    if (path.isEmpty && body.contains('class MainActivity')) {
      final pkg = RegExp(r'^package\s+([\w.]+)', multiLine: true)
          .firstMatch(body)
          ?.group(1);
      if (pkg != null) {
        path = 'app/src/main/java/${pkg.replaceAll('.', '/')}/MainActivity.kt';
      }
    }
    if (path.isEmpty && body.contains('<manifest')) {
      path = 'app/src/main/AndroidManifest.xml';
    }
    if (path.isNotEmpty) files[path] = body;
  }

  // Bare Kotlin response (no fences, no JSON).
  if (files.isEmpty &&
      source.startsWith('package ') &&
      source.contains('class MainActivity')) {
    final pkg =
        RegExp(r'^package\s+([\w.]+)').firstMatch(source)?.group(1);
    if (pkg != null) {
      files['app/src/main/java/${pkg.replaceAll('.', '/')}/MainActivity.kt'] =
          source;
    }
  }
  return files;
}

/// Lowercase alphanumeric slug used for package ids and file names.
String cubicAppSlug(String input) {
  final slug = input.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');
  return slug.isEmpty ? 'app' : slug;
}

/// Stable, unique-per-name Android applicationId.
String cubicAppIdForName(String name) => 'com.cubicapp.${cubicAppSlug(name)}';

/// Turns a free-form prompt into a short, human-readable app name.
String cubicAppNameFromPrompt(String prompt, {String fallback = 'My App'}) {
  var text = prompt.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (text.isEmpty) return fallback;
  text = text.replaceFirst(
      RegExp(r'^(please\s+)?(build|create|make|generate|develop|design)\s+',
          caseSensitive: false),
      '');
  text = text.replaceFirst(
      RegExp(r'^(me\s+)?(an?|the)?\s*(android\s+)?(app|application)?\s*(for|that|which|to)?\s+',
          caseSensitive: false),
      '');
  text = text.trim();
  if (text.isEmpty) return fallback;
  final words = text.split(' ').take(5).join(' ');
  final trimmed =
      words.length > 40 ? '${words.substring(0, 40).trimRight()}…' : words;
  return trimmed[0].toUpperCase() + trimmed.substring(1);
}
