# VYRA ProGuard rules
-keepattributes Signature,InnerClasses,EnclosingMethod,RuntimeVisibleAnnotations
-keep class com.vyra.music.network.dto.** { *; }
-keep class com.vyra.music.core.model.** { *; }

# Preserve Media3 & PlaybackService
-keep class com.vyra.music.player.** { *; }
-keepclassmembers class * extends androidx.media3.session.MediaSessionService { *; }
-dontwarn androidx.media3.**

# Preserve Room & DataStore
-keep class * extends androidx.room.RoomDatabase
-keep @androidx.room.Entity class *
-dontwarn androidx.datastore.**
