part of 'cubicapp_templates.dart';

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

