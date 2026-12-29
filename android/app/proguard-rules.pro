# Keep attributes reflection-based libraries (Gson, Firebase, WorkManager)
# need at runtime in a minified release build.
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod,Exceptions

# Keep the plugin registrants and every app class named from the manifest,
# the foreground service and the method channels.
-keep class io.flutter.plugins.GeneratedPluginRegistrant { *; }
-keep class com.anilord.app.** { *; }
-keep class io.flutter.plugin.** { *; }

# Firebase and Google Play services resolve components by class name.
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**

# Image cropping UI is started by class name from the manifest.
-keep class com.yalantis.ucrop.** { *; }
-dontwarn com.yalantis.ucrop.**

# Optional Play Core deferred-component classes the Flutter engine mentions.
-dontwarn com.google.android.play.core.**

# media_kit / libmpv reaches its native callbacks reflectively.
-keep class com.alexmercerind.** { *; }
-keep class media_kit.** { *; }
-dontwarn com.alexmercerind.**

# hive_ce reads its boxes through generated adapters.
-keep class com.hivedb.** { *; }
-keep class * extends com.hivedb.** { *; }

# Notifications, background work and connectivity.
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class dev.fluttercommunity.workmanager.** { *; }
-keep class dev.fluttercommunity.plus.connectivity.** { *; }
-dontwarn androidx.work.**

# Image picking and sharing bridge through intents.
-keep class io.flutter.plugins.imagepicker.** { *; }
-dontwarn io.flutter.plugins.**
