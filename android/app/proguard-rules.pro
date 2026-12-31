# VYRA Flutter ProGuard rules
-keepattributes Signature,InnerClasses,EnclosingMethod,RuntimeVisibleAnnotations,AnnotationDefault

# Native MethodChannel bridge & DSP engine
-keep class com.vyra.music.MainActivity { *; }
-keep class com.vyra.music.VyraNativeBridge { *; }
-keep class com.vyra.music.VyraNativeBridge$** { *; }
-keep class com.vyra.music.VyraNativeAudioEngine { *; }
-keep class com.vyra.music.VyraSpatialAudioProcessor { *; }
-keep class com.vyra.music.VyraNowPlayingWidgetProvider { *; }
-keep class com.vyra.music.VyraMiniBarWidgetProvider { *; }
-keep class com.vyra.music.VyraPlayerShelfWidgetProvider { *; }
-keep class com.vyra.music.VyraWidgetActionReceiver { *; }
-keep class com.vyra.music.VyraWidgetUpdater { *; }
-keep class com.vyra.music.VyraWidgetRenderer { *; }
-keep class com.vyra.music.VyraWidgetStore { *; }
-keep class com.vyra.music.VyraWidgetState { *; }
-keep class com.vyra.music.VyraWidgetQuickTrack { *; }
-keepclassmembers class com.vyra.music.R$drawable { public static <fields>; }
-keepclassmembers class com.vyra.music.R$layout { public static <fields>; }
-keepclassmembers class com.vyra.music.R$id { public static <fields>; }
-keepclassmembers class com.vyra.music.R$color { public static <fields>; }

# audio_service & MediaSession
-keep class com.ryanheise.audioservice.** { *; }
-keep class com.ryanheise.just_audio.** { *; }
-keepclassmembers class * extends androidx.media.MediaBrowserServiceCompat { *; }

# Media3 / ExoPlayer
-keep class androidx.media3.exoplayer.** { *; }
-keep class androidx.media3.session.** { *; }
-keep class androidx.media3.common.** { *; }
-keep class com.google.android.exoplayer2.** { *; }
-dontwarn androidx.media3.**
-dontwarn com.google.android.exoplayer2.**

# Kotlin coroutines
-dontwarn kotlinx.coroutines.**
-dontwarn kotlinx.serialization.**

# Flutter wrapper
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Flutter Play Store deferred components (not used by VYRA offline APK)
-dontwarn com.google.android.play.core.splitcompat.**
-dontwarn com.google.android.play.core.splitinstall.**
-dontwarn com.google.android.play.core.tasks.**
