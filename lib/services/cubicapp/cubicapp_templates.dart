/// CubicApp Builder — Android project templates.
///
/// Each template provides a starting point for AI to generate a full Android
/// project. Templates include a base project structure and a system prompt
/// that guides the AI on what to generate.
library;

import 'dart:convert' as json;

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

const _githubActionsWorkflow = r'''name: Build Android APK & Bundle

on:
  push:
    branches: [ main, master ]
  workflow_dispatch:

permissions:
  contents: write

jobs:
  build:
    runs-on: ubuntu-latest

    steps:
      - uses: actions/checkout@v4

      - name: Set up JDK 17
        uses: actions/setup-java@v4
        with:
          distribution: 'temurin'
          java-version: '17'

      - name: Setup Gradle
        uses: gradle/actions/setup-gradle@v3

      - name: Make gradlew executable
        run: chmod +x gradlew

      - name: Build Debug APK
        run: ./gradlew assembleDebug --stacktrace --no-daemon

      - name: Build Debug AAB
        run: ./gradlew bundleDebug --stacktrace --no-daemon

      - name: Upload APK Artifact
        uses: actions/upload-artifact@v4
        with:
          name: apk-debug
          path: app/build/outputs/apk/debug/*.apk
          if-no-files-found: ignore

      - name: Upload AAB Artifact
        uses: actions/upload-artifact@v4
        with:
          name: aab-debug
          path: app/build/outputs/bundle/debug/*.aab
          if-no-files-found: ignore
''';

// ─── Helper: Generate build.gradle.kts ──────────────────────────────────

String _buildGradleKts({
  required String appId,
  required String appName,
  int minSdk = 23,
  int compileSdk = 34,
  int targetSdk = 34,
}) =>
    '''
plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "$appId"
    compileSdk = $compileSdk

    defaultConfig {
        applicationId = "$appId"
        minSdk = $minSdk
        targetSdk = $targetSdk
        versionCode = 1
        versionName = "1.0"
    }

    buildFeatures {
        compose = true
        viewBinding = true
    }
    composeOptions {
        kotlinCompilerExtensionVersion = "1.5.11"
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = "17"
    }
}

dependencies {
    implementation("androidx.core:core-ktx:1.12.0")
    implementation("androidx.appcompat:appcompat:1.6.1")
    implementation("com.google.android.material:material:1.11.0")
    implementation("androidx.constraintlayout:constraintlayout:2.1.4")
    implementation("androidx.recyclerview:recyclerview:1.3.2")
    implementation("androidx.webkit:webkit:1.8.0")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.7.0")
    implementation("androidx.activity:activity-compose:1.8.2")
    implementation(platform("androidx.compose:compose-bom:2024.02.01"))
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.ui:ui-graphics")
    implementation("androidx.compose.ui:ui-tooling-preview")
    implementation("androidx.compose.material3:material3")
}
''';

/// Root build file: configuration lives in settings.gradle.kts and the
/// app module. An `android {}` block here would break the build.
const _rootBuildGradleKts = '''
// CubicApp Builder — root project.
// Plugin versions are pinned in settings.gradle.kts; module config is in
// app/build.gradle.kts.
''';

/// settings.gradle.kts with the plugin versions pinned so Gradle can
/// resolve AGP/Kotlin from google()/gradlePluginPortal on-device.
String cubicAppSettingsGradle(String appName) => _settingsGradle(appName);

String _settingsGradle(String appName) =>
    '''
pluginManagement {
    plugins {
        id("com.android.application") version "8.3.2"
        id("org.jetbrains.kotlin.android") version "1.9.23"
    }
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}
dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}
rootProject.name = "$appName"
include(":app")
''';

String _gradleProperties() =>
    '''
android.useAndroidX=true
kotlin.code.style=official
android.nonTransitiveRClass=true
org.gradle.jvmargs=-Xmx1024m -Dfile.encoding=UTF-8
org.gradle.workers.max=2
android.aapt2FromMaven=false
''';

String _proguardRules() =>
    '''
# Default ProGuard rules
-keepattributes *Annotation*
-keep class com.google.android.material.** { *; }
''';

String _gitignore() =>
    '''
*.iml
.gradle
/local.properties
/.idea
.DS_Store
/build
/captures
.externalNativeBuild
.cxx
local.properties
/app/build
/app/release
*.apk
*.aab
*.jks
*.keystore
''';

// ─── Template: WebView Wrapper ──────────────────────────────────────────

const _webViewActivity = r'''package {{PACKAGE}}

import android.annotation.SuppressLint
import android.os.Bundle
import android.webkit.WebChromeClient
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.appcompat.app.AppCompatActivity

class MainActivity : AppCompatActivity() {
    private lateinit var webView: WebView

    @SuppressLint("SetJavaScriptEnabled")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        webView = WebView(this)
        setContentView(webView)

        webView.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            loadWithOverviewMode = true
            useWideViewPort = true
            builtInZoomControls = true
            displayZoomControls = false
            mixedContentMode = WebSettings.MIXED_CONTENT_ALWAYS_ALLOW
        }
        webView.webViewClient = WebViewClient()
        webView.webChromeClient = WebChromeClient()
        webView.loadUrl("{{URL}}")
    }

    override fun onBackPressed() {
        if (webView.canGoBack()) webView.goBack()
        else super.onBackPressed()
    }
}
''';

// ─── Template: Notes App ────────────────────────────────────────────────

const _notesLayoutXml = r'''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:orientation="vertical"
    android:padding="16dp">

    <TextView
        android:id="@+id/title"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:text="My Notes"
        android:textSize="24sp"
        android:textStyle="bold"
        android:layout_marginBottom="16dp"/>

    <com.google.android.material.textfield.TextInputLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:hint="New note"
        android:layout_marginBottom="8dp">

        <com.google.android.material.textfield.TextInputEditText
            android:id="@+id/noteInput"
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:minLines="2"/>
    </com.google.android.material.textfield.TextInputLayout>

    <Button
        android:id="@+id/addBtn"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:text="Add Note"
        android:layout_marginBottom="16dp"/>

    <androidx.recyclerview.widget.RecyclerView
        android:id="@+id/notesList"
        android:layout_width="match_parent"
        android:layout_height="0dp"
        android:layout_weight="1"/>
</LinearLayout>
''';

const _notesItemXml = r'''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent"
    android:layout_height="wrap_content"
    android:orientation="vertical"
    android:padding="12dp">

    <TextView
        android:id="@+id/noteText"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:textSize="16sp"/>

    <TextView
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:text="Long-press to delete"
        android:textSize="11sp"
        android:alpha="0.55"/>
</LinearLayout>
''';

const _notesMainActivity = r'''package {{PACKAGE}}

import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.TextView
import android.widget.Toast
import androidx.appcompat.app.AppCompatActivity
import androidx.recyclerview.widget.LinearLayoutManager
import androidx.recyclerview.widget.RecyclerView
import com.google.android.material.textfield.TextInputEditText

class MainActivity : AppCompatActivity() {
    private val notes = mutableListOf<String>()
    private lateinit var adapter: NotesAdapter

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_main)

        val input = findViewById<TextInputEditText>(R.id.noteInput)
        val addBtn = findViewById<Button>(R.id.addBtn)
        val list = findViewById<RecyclerView>(R.id.notesList)

        adapter = NotesAdapter(notes) { pos ->
            notes.removeAt(pos)
            adapter.notifyItemRemoved(pos)
        }
        list.layoutManager = LinearLayoutManager(this)
        list.adapter = adapter

        addBtn.setOnClickListener {
            val text = input.text?.toString()?.trim() ?: ""
            if (text.isNotEmpty()) {
                notes.add(0, text)
                adapter.notifyItemInserted(0)
                input.text?.clear()
            } else {
                Toast.makeText(this, "Type a note first", Toast.LENGTH_SHORT).show()
            }
        }
    }
}

class NotesAdapter(
    private val items: List<String>,
    private val onDelete: (Int) -> Unit
) : RecyclerView.Adapter<NotesAdapter.VH>() {
    class VH(v: View) : RecyclerView.ViewHolder(v) {
        val text: TextView = v.findViewById(R.id.noteText)
    }
    override fun onCreateViewHolder(p: ViewGroup, viewType: Int) =
        VH(LayoutInflater.from(p.context).inflate(R.layout.item_note, p, false))
    override fun getItemCount() = items.size
    override fun onBindViewHolder(h: VH, pos: Int) {
        h.text.text = items[pos]
        h.itemView.setOnLongClickListener {
            onDelete(pos)
            true
        }
    }
}
''';

// ─── Template: Todo App ─────────────────────────────────────────────────

const _todoLayoutXml = r'''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:orientation="vertical"
    android:padding="16dp">

    <TextView
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:text="My Tasks"
        android:textSize="24sp"
        android:textStyle="bold"
        android:layout_marginBottom="16dp"/>

    <EditText
        android:id="@+id/todoInput"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:hint="New task"
        android:layout_marginBottom="8dp"/>

    <Button
        android:id="@+id/addBtn"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:text="Add Task"
        android:layout_marginBottom="16dp"/>

    <androidx.recyclerview.widget.RecyclerView
        android:id="@+id/todoList"
        android:layout_width="match_parent"
        android:layout_height="0dp"
        android:layout_weight="1"/>
</LinearLayout>
''';

const _todoItemXml = r'''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent"
    android:layout_height="wrap_content"
    android:orientation="horizontal"
    android:gravity="center_vertical"
    android:padding="12dp">

    <CheckBox
        android:id="@+id/todoCheck"
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"/>

    <TextView
        android:id="@+id/todoText"
        android:layout_width="0dp"
        android:layout_weight="1"
        android:layout_height="wrap_content"
        android:textSize="16sp"/>
</LinearLayout>
''';

const _todoMainActivity = r'''package {{PACKAGE}}

import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.*
import androidx.appcompat.app.AppCompatActivity
import androidx.recyclerview.widget.LinearLayoutManager
import androidx.recyclerview.widget.RecyclerView

data class TodoItem(val text: String, var done: Boolean = false)

class MainActivity : AppCompatActivity() {
    private val items = mutableListOf<TodoItem>()
    private lateinit var adapter: TodoAdapter

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_main)

        val input = findViewById<EditText>(R.id.todoInput)
        val addBtn = findViewById<Button>(R.id.addBtn)
        val list = findViewById<RecyclerView>(R.id.todoList)

        adapter = TodoAdapter(items) { pos ->
            items[pos].done = !items[pos].done
            adapter.notifyItemChanged(pos)
        }
        list.layoutManager = LinearLayoutManager(this)
        list.adapter = adapter

        addBtn.setOnClickListener {
            val text = input.text?.toString()?.trim() ?: ""
            if (text.isNotEmpty()) {
                items.add(TodoItem(text))
                adapter.notifyItemInserted(items.size - 1)
                input.text?.clear()
            }
        }
    }
}

class TodoAdapter(
    private val items: List<TodoItem>,
    private val onToggle: (Int) -> Unit
) : RecyclerView.Adapter<TodoAdapter.VH>() {
    class VH(v: View) : RecyclerView.ViewHolder(v) {
        val check: CheckBox = v.findViewById(R.id.todoCheck)
        val text: TextView = v.findViewById(R.id.todoText)
    }
    override fun onCreateViewHolder(p: ViewGroup, viewType: Int) =
        VH(LayoutInflater.from(p.context).inflate(R.layout.item_todo, p, false))
    override fun getItemCount() = items.size
    override fun onBindViewHolder(h: VH, pos: Int) {
        h.text.text = items[pos].text
        h.check.isChecked = items[pos].done
        h.itemView.setOnClickListener { onToggle(pos) }
    }
}
''';

// ─── Template: Calculator ───────────────────────────────────────────────

const _calcLayoutXml = r'''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:orientation="vertical"
    android:padding="16dp">

    <TextView
        android:id="@+id/display"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:gravity="end"
        android:padding="16dp"
        android:text="0"
        android:textSize="36sp"
        android:textStyle="bold"
        android:layout_marginBottom="16dp"/>

    <GridLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:columnCount="4">

        <Button android:id="@+id/btnClear" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="C"/>
        <Button android:id="@+id/btnOpen" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="("/>
        <Button android:id="@+id/btnClose" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text=")"/>
        <Button android:id="@+id/btnBack" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="Del"/>

        <Button android:id="@+id/btn7" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="7"/>
        <Button android:id="@+id/btn8" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="8"/>
        <Button android:id="@+id/btn9" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="9"/>
        <Button android:id="@+id/btnDiv" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="/"/>

        <Button android:id="@+id/btn4" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="4"/>
        <Button android:id="@+id/btn5" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="5"/>
        <Button android:id="@+id/btn6" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="6"/>
        <Button android:id="@+id/btnMul" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="*"/>

        <Button android:id="@+id/btn1" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="1"/>
        <Button android:id="@+id/btn2" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="2"/>
        <Button android:id="@+id/btn3" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="3"/>
        <Button android:id="@+id/btnSub" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="-"/>

        <Button android:id="@+id/btn0" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="0"/>
        <Button android:id="@+id/btnDot" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="."/>
        <Button android:id="@+id/btnEquals" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="="/>
        <Button android:id="@+id/btnAdd" style="@style/Widget.AppCompat.Button"
            android:layout_width="0dp" android:layout_columnWeight="1" android:text="+"/>
    </GridLayout>
</LinearLayout>
''';

const _calcMainActivity = r'''package {{PACKAGE}}

import android.os.Bundle
import android.widget.Button
import android.widget.TextView
import androidx.appcompat.app.AppCompatActivity

class MainActivity : AppCompatActivity() {
    private lateinit var display: TextView
    private var current = ""

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_main)
        display = findViewById(R.id.display)

        val buttons = mapOf(
            R.id.btn0 to "0", R.id.btn1 to "1", R.id.btn2 to "2",
            R.id.btn3 to "3", R.id.btn4 to "4", R.id.btn5 to "5",
            R.id.btn6 to "6", R.id.btn7 to "7", R.id.btn8 to "8",
            R.id.btn9 to "9", R.id.btnDot to ".",
            R.id.btnAdd to "+", R.id.btnSub to "-",
            R.id.btnMul to "*", R.id.btnDiv to "/",
            R.id.btnOpen to "(", R.id.btnClose to ")"
        )

        for ((id, value) in buttons) {
            findViewById<Button>(id).setOnClickListener { append(value) }
        }

        findViewById<Button>(R.id.btnClear).setOnClickListener {
            current = ""
            display.text = "0"
        }
        findViewById<Button>(R.id.btnEquals).setOnClickListener { calculate() }
        findViewById<Button>(R.id.btnBack).setOnClickListener {
            if (current.isNotEmpty()) {
                current = current.dropLast(1)
                display.text = current.ifEmpty { "0" }
            }
        }
    }

    private fun append(s: String) {
        current += s
        display.text = current
    }

    private fun calculate() {
        try {
            val result = eval(current)
            display.text = if (result == result.toLong().toDouble())
                result.toLong().toString() else String.format("%.6g", result)
            current = display.text.toString()
        } catch (e: Exception) {
            display.text = "Error"
            current = ""
        }
    }

    private fun eval(expr: String): Double {
        return object : Any() {
            var pos = -1; var ch = 0

            fun nextChar() { ch = if (++pos < expr.length) expr[pos].code else -1 }
            fun eat(c: Int): Boolean {
                while (ch == ' '.code) nextChar()
                if (ch == c) { nextChar(); return true }
                return false
            }
            fun parse(): Double {
                nextChar()
                val x = parseExpression()
                if (pos < expr.length) throw RuntimeException("Unexpected: ${expr[pos]}")
                return x
            }
            fun parseExpression(): Double {
                var x = parseTerm()
                while (true) {
                    if (eat('+'.code)) x += parseTerm()
                    else if (eat('-'.code)) x -= parseTerm()
                    else return x
                }
            }
            fun parseTerm(): Double {
                var x = parseFactor()
                while (true) {
                    if (eat('*'.code)) x *= parseFactor()
                    else if (eat('/'.code)) x /= parseFactor()
                    else return x
                }
            }
            fun parseFactor(): Double {
                if (eat('+'.code)) return parseFactor()
                if (eat('-'.code)) return -parseFactor()
                var x: Double
                val startPos = pos
                if (eat('('.code)) {
                    x = parseExpression()
                    eat(')'.code)
                } else if (ch in '0'.code..'9'.code || ch == '.'.code) {
                    while (ch in '0'.code..'9'.code || ch == '.'.code) nextChar()
                    x = expr.substring(startPos, pos).toDouble()
                } else {
                    throw RuntimeException("Unexpected: ${if (ch != -1) expr[pos] else 'EOF'}")
                }
                return x
            }
        }.parse()
    }
}
''';

// ─── Template: Quiz App ─────────────────────────────────────────────────

const _quizMainActivity = r'''package {{PACKAGE}}

import android.os.Bundle
import android.widget.*
import androidx.appcompat.app.AppCompatActivity

class MainActivity : AppCompatActivity() {
    private val questions = listOf(
        Triple("What is 2 + 2?", listOf("3", "4", "5", "6"), 1),
        Triple("Capital of Japan?", listOf("Seoul", "Tokyo", "Beijing", "Bangkok"), 1),
        Triple("Which planet is closest to the Sun?", listOf("Venus", "Earth", "Mercury", "Mars"), 2),
        Triple("1 km = ?", listOf("100m", "1000m", "10000m", "10m"), 1),
        Triple("Square root of 9?", listOf("2", "4", "3", "5"), 2)
    )
    private var current = 0
    private var score = 0

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        showQuestion()
    }

    private fun showQuestion() {
        if (current >= questions.size) {
            val tv = TextView(this).apply {
                text = "Score: $score / ${questions.size}"
                textSize = 22f
                setPadding(32, 32, 32, 32)
            }
            setContentView(tv)
            return
        }
        val (q, options, _) = questions[current]
        val layout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(32, 32, 32, 32)
        }
        layout.addView(TextView(this).apply {
            text = q; textSize = 20f; setPadding(0, 0, 0, 24)
        })
        for ((_, opt) in options.withIndex()) {
            val btn = Button(this).apply {
                text = opt
                setOnClickListener { checkAnswer(options.indexOf(opt)) }
            }
            layout.addView(btn)
        }
        setContentView(layout)
    }

    private fun checkAnswer(selected: Int) {
        if (selected == questions[current].third) score++
        current++
        showQuestion()
    }
}
''';

// ─── Export all templates ───────────────────────────────────────────────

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
