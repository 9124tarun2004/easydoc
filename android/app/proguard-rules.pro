# ── EasyDoc ProGuard / R8 Rules ───────────────────────────────────────────────

# ── Flutter ───────────────────────────────────────────────────────────────────
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.**

# ── Firebase ──────────────────────────────────────────────────────────────────
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**

# Firebase Auth
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes EnclosingMethod
-keepattributes InnerClasses

# Firestore
-keep class com.google.firestore.** { *; }
-dontwarn com.google.firestore.**

# Google Sign-In
-keep class com.google.android.gms.auth.** { *; }
-keep class com.google.android.gms.common.** { *; }

# ── HTTP / Networking ─────────────────────────────────────────────────────────
# Dart's http package uses OkHttp under the hood on Android.
# These rules prevent R8 from stripping classes needed for HTTPS.
-keep class okhttp3.** { *; }
-keep interface okhttp3.** { *; }
-dontwarn okhttp3.**
-dontwarn okio.**

# Keep OkHttp internal classes used by dart:io IOClient
-keep class com.squareup.okhttp.** { *; }
-dontwarn com.squareup.okhttp.**

# Conscrypt — Android TLS provider needed for HTTPS on older devices
-keep class org.conscrypt.** { *; }
-dontwarn org.conscrypt.**

# Keep all SSL/TLS related classes
-keep class javax.net.ssl.** { *; }
-keep class java.security.** { *; }
-dontwarn javax.net.ssl.**

# Keep JSON serialization intact (dart:convert uses reflection-like patterns)
-keepclassmembers class * {
    @com.google.gson.annotations.SerializedName <fields>;
}

# ── PDF / Printing ────────────────────────────────────────────────────────────
-keep class com.example.printing.** { *; }
-dontwarn com.example.printing.**

# ── Speech to Text ────────────────────────────────────────────────────────────
-keep class com.csdcorp.speech_to_text.** { *; }
-dontwarn com.csdcorp.speech_to_text.**

# ── Kotlin ────────────────────────────────────────────────────────────────────
-keep class kotlin.** { *; }
-dontwarn kotlin.**
-keep class kotlinx.** { *; }
-dontwarn kotlinx.**

# ── Keep app entry points ─────────────────────────────────────────────────────
-keep class com.easydoc.app.** { *; }

# ── Prevent stripping of exception classes ────────────────────────────────────
# Needed so typed exception handling works correctly in release
-keep class * extends java.lang.Exception { *; }
-keep class * extends java.lang.RuntimeException { *; }

# ── NOTE: Do NOT strip debug logs in release ─────────────────────────────────
# We intentionally keep print() calls so logcat shows AI diagnostics.
# Remove this comment and uncomment below only after the AI issue is resolved:
# -assumenosideeffects class android.util.Log {
#     public static *** d(...);
#     public static *** v(...);
# }
