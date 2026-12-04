# CubicLM R8 keep rules
# Hive boxes are accessed via Map<String,dynamic> — keep Hive internals.
-keep class io.flutter.plugins.** { *; }
-keep class com.cubiclm.** { *; }

# llama.cpp / SD FFI are loaded via dart:ffi DynamicLibrary — no Java keep needed,
# but keep any Java bridge if added in future.
-keep class com.example.** { *; }

# llama_flutter_android: the native loader resolves the Kotlin progress /
# token callbacks via JNI string lookup
# (GetMethodID(..., "invoke", "(Ljava/lang/Object;)Ljava/lang/Object;")).
# R8 must not rename or strip kotlin.jvm.functions.Function1 (or the
# synthetic lambda classes implementing it) — otherwise nativeLoadModel
# aborts the process (SIGABRT, NoSuchMethodError LK3/t;.invoke) with no
# Dart log. Only release builds minify, which is why debug never crashed.
-keep class com.write4me.llama_flutter_android.** { *; }
-keep interface kotlin.jvm.functions.Function1 { *; }
-keep class kotlin.jvm.functions.Function1 { *; }
-keepclasseswithmembernames class * implements kotlin.jvm.functions.Function1 {
    public java.lang.Object invoke(java.lang.Object);
}

# FlutterSecureStorage uses EncryptedSharedPreferences via reflection.
-keep class androidx.security.crypto.** { *; }

# crashlytics
-keep class com.google.firebase.crashlytics.** { *; }
-dontwarn com.google.firebase.crashlytics.**

# share_plus: file sharing goes through its FileProvider + intent
# builder. Entry points are kept automatically, but pin the whole
# package — a renamed/stripped helper here breaks Share.shareXFiles
# ONLY in release (debug never minifies), surfacing as a bare
# "Share failed" with no other symptom.
-keep class dev.fluttercommunity.plus.share.** { *; }
-keep class androidx.core.content.FileProvider { *; }

# google_mlkit_text_recognition references the optional script-specific
# recognizers (Chinese/Devanagari/Japanese/Korean); only the Latin model is
# bundled, so R8 reports them as missing classes. Suppress the warnings.
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions$Builder
