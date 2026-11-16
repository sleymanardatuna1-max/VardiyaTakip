# Flutter Engine and plugins
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Flutter Local Notifications
-keep class com.dexterous.flutterlocalnotifications.** { *; }

# Vardiya Widget and App Components
-keep class com.multistech.vardiyatakip.MainActivity { *; }
-keep class com.multistech.vardiyatakip.VardiyaWidgetProvider { *; }

# Desugaring and Annotations
-keepattributes *Annotation*
-keepattributes Signature

# Google Play Core (Flutter deferred components reference these optionally)
-dontwarn com.google.android.play.core.**

