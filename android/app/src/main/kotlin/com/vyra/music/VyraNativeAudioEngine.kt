package com.vyra.music

import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.annotation.OptIn
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.PlaybackParameters
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.DefaultRenderersFactory
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.audio.AudioSink
import androidx.media3.exoplayer.audio.DefaultAudioSink
import java.io.File

/**
 * Thread-safe, crash-proof Media3 ExoPlayer audio engine with in-app PCM DSP
 * ([VyraSpatialAudioProcessor]) wired directly into [DefaultAudioSink].
 *
 * ALL ExoPlayer mutations run strictly serialized on the Android Main Looper so
 * rapid sequential track switches (`A -> B -> C`) NEVER crash or race!
 */
@OptIn(UnstableApi::class)
class VyraNativeAudioEngine(
    context: Context,
    private val spatialProcessor: VyraSpatialAudioProcessor,
    private val onEvent: (String, Map<String, Any?>) -> Unit
) {
    private val appContext = context.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())
    private var exoPlayer: ExoPlayer? = null
    private var currentSpeed: Float = 1.0f
    private var currentPitch: Float = 1.0f
    private var activeSongId: String = ""
    private var isReleased = false

    private val positionTicker = object : Runnable {
        override fun run() {
            val player = exoPlayer ?: return
            if (isReleased) return
            runCatching {
                onEvent(
                    "onNativePosition",
                    mapOf(
                        "songId" to activeSongId,
                        "positionMs" to player.currentPosition.coerceAtLeast(0L),
                        "durationMs" to player.duration.takeIf { it > 0L && it != C.TIME_UNSET },
                        "bass" to VyraLiveAudioMeter.bassEnergy.toDouble(),
                        "mid" to VyraLiveAudioMeter.vocalMidEnergy.toDouble(),
                        "rms" to VyraLiveAudioMeter.overallRms.toDouble(),
                        "beat" to VyraLiveAudioMeter.beatPulse.toDouble()
                    )
                )
            }
            if (player.isPlaying) {
                mainHandler.postDelayed(this, 60L)
            }
        }
    }

    private fun ensurePlayer(): ExoPlayer {
        exoPlayer?.let { return it }
        val renderersFactory = object : DefaultRenderersFactory(appContext) {
            override fun buildAudioSink(
                context: Context,
                enableFloatOutput: Boolean,
                enableAudioTrackPlaybackParams: Boolean
            ): AudioSink {
                return DefaultAudioSink.Builder(context)
                    .setEnableFloatOutput(false)
                    .setEnableAudioTrackPlaybackParams(enableAudioTrackPlaybackParams)
                    .setAudioProcessors(arrayOf(spatialProcessor))
                    .build()
            }
        }
        val audioAttributes = AudioAttributes.Builder()
            .setContentType(C.AUDIO_CONTENT_TYPE_MUSIC)
            .setUsage(C.USAGE_MEDIA)
            .build()

        val player = ExoPlayer.Builder(appContext, renderersFactory)
            .setAudioAttributes(audioAttributes, true)
            .setHandleAudioBecomingNoisy(true)
            .setWakeMode(C.WAKE_MODE_LOCAL)
            .build()

        player.addListener(object : Player.Listener {
            override fun onPlaybackStateChanged(playbackState: Int) {
                emitState(player)
            }

            override fun onIsPlayingChanged(isPlaying: Boolean) {
                emitState(player)
                mainHandler.removeCallbacks(positionTicker)
                if (isPlaying && !isReleased) {
                    mainHandler.post(positionTicker)
                }
            }

            override fun onPlayerError(error: PlaybackException) {
                onEvent(
                    "onNativePlaybackState",
                    mapOf(
                        "songId" to activeSongId,
                        "playing" to false,
                        "state" to "error",
                        "positionMs" to player.currentPosition.coerceAtLeast(0L),
                        "durationMs" to 0L,
                        "error" to (error.localizedMessage ?: error.errorCodeName)
                    )
                )
            }
        })
        exoPlayer = player
        return player
    }

    private fun emitState(player: ExoPlayer) {
        val stateName = when (player.playbackState) {
            Player.STATE_IDLE -> "idle"
            Player.STATE_BUFFERING -> "buffering"
            Player.STATE_READY -> "ready"
            Player.STATE_ENDED -> "completed"
            else -> "idle"
        }
        onEvent(
            "onNativePlaybackState",
            mapOf(
                "songId" to activeSongId,
                "playing" to player.playWhenReady.and(player.playbackState != Player.STATE_ENDED),
                "isActuallyPlaying" to player.isPlaying,
                "state" to stateName,
                "positionMs" to player.currentPosition.coerceAtLeast(0L),
                "durationMs" to (player.duration.takeIf { it > 0L && it != C.TIME_UNSET } ?: 0L),
                "audioSessionId" to player.audioSessionId.takeIf { it > 0 && it != C.AUDIO_SESSION_ID_UNSET }
            )
        )
    }

    private fun runOnMain(block: () -> Unit) {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            block()
        } else {
            mainHandler.post(block)
        }
    }

    fun prepare(
        songId: String,
        source: String,
        initialPositionMs: Long,
        autoPlay: Boolean,
        speed: Float,
        pitch: Float
    ) = runOnMain {
        if (isReleased || source.isBlank()) return@runOnMain
        runCatching {
            val player = ensurePlayer()
            activeSongId = songId
            val uri = if (source.startsWith("content://") || source.startsWith("file://")) {
                Uri.parse(source)
            } else {
                Uri.fromFile(File(source))
            }
            val item = MediaItem.fromUri(uri)
            currentSpeed = speed.coerceIn(0.5f, 2.5f)
            currentPitch = pitch.coerceIn(0.5f, 2.0f)
            player.setPlaybackParameters(PlaybackParameters(currentSpeed, currentPitch))
            player.setMediaItem(item, initialPositionMs.coerceAtLeast(0L))
            player.prepare()
            player.playWhenReady = autoPlay
            emitState(player)
        }.onFailure { err ->
            onEvent(
                "onNativePlaybackState",
                mapOf(
                    "songId" to songId,
                    "playing" to false,
                    "state" to "error",
                    "positionMs" to 0L,
                    "durationMs" to 0L,
                    "error" to (err.message ?: "Playback prepare failed")
                )
            )
        }
    }

    fun play() = runOnMain {
        if (isReleased) return@runOnMain
        runCatching {
            val player = ensurePlayer()
            if (player.playbackState == Player.STATE_ENDED) {
                player.seekTo(0L)
            }
            player.playWhenReady = true
            player.play()
            emitState(player)
        }
    }

    fun pause() = runOnMain {
        if (isReleased) return@runOnMain
        runCatching {
            val player = exoPlayer ?: return@runCatching
            player.playWhenReady = false
            player.pause()
            emitState(player)
        }
    }

    fun stop() = runOnMain {
        if (isReleased) return@runOnMain
        mainHandler.removeCallbacks(positionTicker)
        runCatching {
            val player = exoPlayer ?: return@runCatching
            player.playWhenReady = false
            player.stop()
            player.clearMediaItems()
            activeSongId = ""
            emitState(player)
        }
    }

    fun seek(positionMs: Long) = runOnMain {
        if (isReleased) return@runOnMain
        runCatching {
            val player = exoPlayer ?: return@runOnMain
            val clamped = positionMs.coerceAtLeast(0L)
            player.seekTo(clamped)
            onEvent(
                "onNativePosition",
                mapOf(
                    "songId" to activeSongId,
                    "positionMs" to clamped,
                    "durationMs" to player.duration.takeIf { it > 0L && it != C.TIME_UNSET }
                )
            )
        }
    }

    fun setSpeed(speed: Float) = runOnMain {
        currentSpeed = speed.coerceIn(0.5f, 2.5f)
        runCatching {
            exoPlayer?.setPlaybackParameters(PlaybackParameters(currentSpeed, currentPitch))
        }
    }

    fun setPitch(pitch: Float) = runOnMain {
        currentPitch = pitch.coerceIn(0.5f, 2.0f)
        runCatching {
            exoPlayer?.setPlaybackParameters(PlaybackParameters(currentSpeed, currentPitch))
        }
    }

    fun setVolume(volume: Float) = runOnMain {
        runCatching {
            exoPlayer?.volume = volume.coerceIn(0f, 1f)
        }
    }

    fun release() = runOnMain {
        isReleased = true
        mainHandler.removeCallbacks(positionTicker)
        runCatching { exoPlayer?.release() }
        exoPlayer = null
    }
}
