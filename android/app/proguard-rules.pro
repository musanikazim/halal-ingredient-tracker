# ML Kit's native text recognition calls these classes by name. Without these
# rules, scanning works in debug builds and fails in release builds.
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.libraries.vision.** { *; }
-keep class com.google.android.gms.internal.mlkit_** { *; }
