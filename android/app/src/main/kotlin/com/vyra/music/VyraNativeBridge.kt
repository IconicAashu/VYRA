package com.vyra.music

import android.Manifest
import android.app.Activity
import android.app.RecoverableSecurityException
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.IntentSender
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.icu.text.Transliterator
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.media.MediaScannerConnection
import android.media.RingtoneManager
import android.media.audiofx.BassBoost
import android.media.audiofx.DynamicsProcessing
import android.media.audiofx.Equalizer
import android.media.audiofx.LoudnessEnhancer
import android.media.audiofx.PresetReverb
import android.media.audiofx.Virtualizer
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import android.util.LruCache
import android.util.Size
import android.view.HapticFeedbackConstants
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.asCoroutineDispatcher
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.io.FileNotFoundException
import java.io.FileOutputStream
import java.io.RandomAccessFile
import java.nio.ByteOrder
import java.nio.charset.Charset
import java.nio.charset.StandardCharsets
import java.util.Locale
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger
import kotlin.math.abs
import kotlin.math.sqrt

/**
 * Clean, zero-bloat native Android MethodChannel bridge for VYRA v5.0.0.
 *
 * Channel: `com.vyra.music/native`
 * - `scanLocalAudio`: Fast MediaStore scanner on Dispatchers.IO
 * - `getArtworkFile`: Disk-cached, memory-bounded album artwork loader
 * - `extractPalette`: Lightweight 24x24 artwork palette extractor (zero-jank)
 * - `deleteSong`: Scoped-Storage-safe deletion (API 26–35)
 * - `extractEmbeddedLyrics`: ID3v2 USLT/SYLT, MP4 ©lyr, FLAC Vorbis + sidecar .lrc
 * - `triggerHaptic`: Guaranteed native haptics with One UI OneShot fallback
 * - `setAppIcon` / `getAppIcon`: Toggles strictly between VYRA Red & VYRA White
 * - `hasAudioPermission` / `getDeviceSdkInt`
 */
class VyraNativeBridge(
    private val activity: Activity,
    messenger: BinaryMessenger
) : MethodChannel.MethodCallHandler {

    private val appContext: Context = activity.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())
    private val channel = MethodChannel(messenger, CHANNEL_NAME)
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val audioManager: AudioManager? =
        appContext.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
    private val spatialProcessor = VyraSpatialAudioProcessor()
    private val nativeAudioEngine = VyraNativeAudioEngine(
        context = appContext,
        spatialProcessor = spatialProcessor,
        onEvent = { method, payload ->
            mainHandler.post {
                runCatching { channel.invokeMethod(method, payload) }
            }
        }
    )
    private val activeEnvelopeToken = AtomicInteger(0)
    private val audioFxLock = Any()
    // Dedicated single-thread executor guarantees at most ONE MediaCodec decoder runs at once
    // (prevents Samsung Exynos/Qualcomm hardware codec crashes & OOM during rapid track taps!).
    private val envelopeExecutor = Executors.newSingleThreadExecutor { r ->
        Thread(r, "vyra-envelope-decoder").apply { isDaemon = true }
    }
    private val envelopeDispatcher = envelopeExecutor.asCoroutineDispatcher()

    private class SafeResult(
        private val raw: MethodChannel.Result,
        private val mainHandler: Handler
    ) : MethodChannel.Result {
        private val replied = AtomicBoolean(false)

        override fun success(result: Any?) {
            if (replied.compareAndSet(false, true)) {
                mainHandler.post { runCatching { raw.success(result) } }
            }
        }

        override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
            if (replied.compareAndSet(false, true)) {
                mainHandler.post { runCatching { raw.error(errorCode, errorMessage, errorDetails) } }
            }
        }

        override fun notImplemented() {
            if (replied.compareAndSet(false, true)) {
                mainHandler.post { runCatching { raw.notImplemented() } }
            }
        }
    }

    private var pendingDelete: PendingDeleteRequest? = null
    private var pendingBackupPick: MethodChannel.Result? = null
    private var pendingExportBackup: Triple<String, String, MethodChannel.Result>? = null
    private var pendingImportBackupFile: MethodChannel.Result? = null
    private var pendingImagePick: Pair<String, MethodChannel.Result>? = null
    private var pendingTextPick: MethodChannel.Result? = null
    private var pendingVideoPick: MethodChannel.Result? = null
    private var volumeReceiverRegistered = false
    private var configReceiverRegistered = false
    @Volatile
    private var widgetListenerReady = false
    @Volatile
    private var pendingWidgetCommand: Map<String, String>? = null

    // Native Android AudioFX instances (safely released & re-attached on session changes)
    private var boundAudioSessionId: Int = 0
    private var eqEffect: Equalizer? = null
    private var bassBoostEffect: BassBoost? = null
    private var virtualizerEffect: Virtualizer? = null
    private var reverbEffect: PresetReverb? = null
    private var loudnessEffect: LoudnessEnhancer? = null
    private var dynamicsEffect: DynamicsProcessing? = null

    private val energyCache = object : LruCache<String, Map<String, Any>>(16) {}
    // Thread-safe per-song negative artwork cache (keyed by songId+filePath+fileSize+dateModified).
    private val noArtKeys = ConcurrentHashMap<String, Boolean>()

    private val volumeReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == "android.media.VOLUME_CHANGED_ACTION") {
                val streamType = intent.getIntExtra("android.media.EXTRA_VOLUME_STREAM_TYPE", -1)
                if (streamType == AudioManager.STREAM_MUSIC) {
                    val vol = getMusicVolumeNormalized()
                    mainHandler.post {
                        runCatching {
                            channel.invokeMethod("onVolumeChanged", vol.toDouble())
                        }
                    }
                }
            }
        }
    }

    private val configChangeReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == Intent.ACTION_CONFIGURATION_CHANGED && context != null) {
                VyraWidgetUpdater.enqueueUpdateAll(context)
            }
        }
    }

    private val icuTransliterator: Transliterator? by lazy {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            runCatching {
                Transliterator.getInstance("Any-Latin; Latin-ASCII")
            }.getOrNull()
        } else {
            null
        }
    }

    private data class PendingDeleteRequest(
        val id: String,
        val contentUri: String,
        val filePath: String,
        val retryAfterConsent: Boolean,
        val result: MethodChannel.Result
    )

    init {
        activeInstance = this
        channel.setMethodCallHandler(this)
        registerVolumeReceiver()
        registerConfigReceiver()
        // One-time cleanup of poisoned legacy albumId-keyed artwork cache.
        scope.launch(Dispatchers.IO) {
            runCatching {
                val legacyDir = File(appContext.cacheDir, "vyra_art")
                if (legacyDir.exists()) legacyDir.deleteRecursively()
            }
        }
    }

    fun dispatchWidgetCommand(command: String, trackId: String): Boolean {
        if (command.isBlank()) return false
        val payload = mapOf("command" to command, "trackId" to trackId)
        if (!widgetListenerReady) {
            pendingWidgetCommand = payload
            return false
        }
        mainHandler.post {
            runCatching { channel.invokeMethod("onWidgetCommand", payload) }
        }
        return true
    }

    fun handleWidgetLaunchIntent(intent: Intent?) {
        val cmd = intent?.getStringExtra(VyraWidgetUpdater.EXTRA_WIDGET_COMMAND)?.trim().orEmpty()
        if (cmd.isEmpty()) return
        val trackId = intent?.getStringExtra(VyraWidgetUpdater.EXTRA_TRACK_ID)?.trim().orEmpty()
        intent?.removeExtra(VyraWidgetUpdater.EXTRA_WIDGET_COMMAND)
        intent?.removeExtra(VyraWidgetUpdater.EXTRA_TRACK_ID)
        val payload = mapOf("command" to cmd, "trackId" to trackId)
        if (widgetListenerReady) {
            mainHandler.post {
                runCatching { channel.invokeMethod("onWidgetCommand", payload) }
            }
        } else {
            pendingWidgetCommand = payload
        }
    }

    private fun registerVolumeReceiver() {
        if (volumeReceiverRegistered) return
        runCatching {
            val filter = IntentFilter("android.media.VOLUME_CHANGED_ACTION")
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                appContext.registerReceiver(volumeReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
            } else {
                appContext.registerReceiver(volumeReceiver, filter)
            }
            volumeReceiverRegistered = true
        }
    }

    private fun registerConfigReceiver() {
        if (configReceiverRegistered) return
        runCatching {
            val filter = IntentFilter(Intent.ACTION_CONFIGURATION_CHANGED)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                appContext.registerReceiver(configChangeReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
            } else {
                appContext.registerReceiver(configChangeReceiver, filter)
            }
            configReceiverRegistered = true
        }
    }

    fun dispose() {
        if (activeInstance === this) {
            activeInstance = null
        }
        widgetListenerReady = false
        pendingWidgetCommand = null
        activeEnvelopeToken.incrementAndGet()
        nativeAudioEngine.release()
        releaseAudioEffects()
        runCatching { envelopeDispatcher.close() }
        runCatching { envelopeExecutor.shutdownNow() }
        if (volumeReceiverRegistered) {
            runCatching { appContext.unregisterReceiver(volumeReceiver) }
            volumeReceiverRegistered = false
        }
        if (configReceiverRegistered) {
            runCatching { appContext.unregisterReceiver(configChangeReceiver) }
            configReceiverRegistered = false
        }
        channel.setMethodCallHandler(null)
        pendingDelete?.let {
            runCatching { it.result.success("canceled") }
        }
        pendingDelete = null
        pendingBackupPick?.let {
            runCatching { it.success(null) }
        }
        pendingBackupPick = null
        pendingExportBackup?.let { (tempPath, _, res) ->
            runCatching { File(tempPath).delete() }
            runCatching { res.success(mapOf("status" to "cancelled")) }
        }
        pendingExportBackup = null
        pendingImportBackupFile?.let {
            runCatching { it.success(mapOf("status" to "cancelled")) }
        }
        pendingImportBackupFile = null
        pendingImagePick?.let {
            runCatching { it.second.success(null) }
        }
        pendingImagePick = null
        pendingTextPick?.let {
            runCatching { it.success(null) }
        }
        pendingTextPick = null
        pendingVideoPick?.let {
            runCatching { it.success(null) }
        }
        pendingVideoPick = null
        scope.cancel()
    }

    override fun onMethodCall(call: MethodCall, rawResult: MethodChannel.Result) {
        val result = SafeResult(rawResult, mainHandler)
        when (call.method) {
            "nativePrepare" -> {
                val songId = call.argument<String>("songId").orEmpty()
                val source = call.argument<String>("source").orEmpty()
                val initialPosMs = (call.argument<Number>("initialPositionMs")?.toLong()) ?: 0L
                val autoPlay = call.argument<Boolean>("autoPlay") ?: true
                val speed = (call.argument<Number>("speed")?.toFloat()) ?: 1.0f
                val pitch = (call.argument<Number>("pitch")?.toFloat()) ?: 1.0f
                nativeAudioEngine.prepare(songId, source, initialPosMs, autoPlay, speed, pitch)
                result.success(true)
            }

            "nativePlay" -> {
                nativeAudioEngine.play()
                result.success(true)
            }

            "nativePause" -> {
                nativeAudioEngine.pause()
                result.success(true)
            }

            "nativeStop" -> {
                nativeAudioEngine.stop()
                result.success(true)
            }

            "nativeSeek" -> {
                val posMs = (call.argument<Number>("positionMs")?.toLong()) ?: 0L
                nativeAudioEngine.seek(posMs)
                result.success(true)
            }

            "nativeSetSpeed" -> {
                val speed = (call.argument<Number>("speed")?.toFloat()) ?: 1.0f
                nativeAudioEngine.setSpeed(speed)
                result.success(true)
            }

            "nativeSetPitch" -> {
                val pitch = (call.argument<Number>("pitch")?.toFloat()) ?: 1.0f
                nativeAudioEngine.setPitch(pitch)
                result.success(true)
            }

            "nativeSetVolume" -> {
                val vol = (call.argument<Number>("volume")?.toFloat()) ?: 1.0f
                nativeAudioEngine.setVolume(vol)
                result.success(true)
            }

            "getLastCrashLog" -> {
                val logFile = File(appContext.filesDir, MainActivity.CRASH_LOG_FILE)
                val text = runCatching {
                    if (logFile.exists() && logFile.length() > 0L) logFile.readText() else null
                }.getOrNull()
                result.success(text)
            }

            "clearLastCrashLog" -> {
                val logFile = File(appContext.filesDir, MainActivity.CRASH_LOG_FILE)
                runCatching { if (logFile.exists()) logFile.delete() }
                result.success(true)
            }

            "appendCrashLog" -> {
                val text = call.argument<String>("text").orEmpty()
                if (text.isNotBlank()) {
                    runCatching {
                        val logFile = File(appContext.filesDir, MainActivity.CRASH_LOG_FILE)
                        logFile.writeText(text)
                    }
                }
                result.success(true)
            }

            "scanLocalAudio" -> {
                val minDurationSec = call.argument<Int>("minDurationSec") ?: 15
                val skipRecordings = call.argument<Boolean>("skipRecordings") ?: true
                val excludedFolders = call.argument<List<String>>("excludedFolders") ?: emptyList()
                scope.launch {
                    val outcome = withContext(Dispatchers.IO) {
                        scanLocalAudioInternal(minDurationSec, skipRecordings, excludedFolders)
                    }
                    outcome.fold(
                        onSuccess = { songs -> result.success(songs) },
                        onFailure = { err ->
                            result.error("SCAN_FAILED", err.message ?: "Audio scan failed", null)
                        }
                    )
                }
            }

            "getArtworkFile" -> {
                val songId = call.argument<String>("songId").orEmpty()
                val albumId = call.argument<String>("albumId").orEmpty()
                val albumName = call.argument<String>("albumName").orEmpty()
                val sizePx = (call.argument<Int>("sizePx") ?: 256).coerceIn(64, 1024)
                val contentUri = call.argument<String>("contentUri").orEmpty()
                val filePath = call.argument<String>("filePath").orEmpty()
                val fileSize = (call.argument<Number>("fileSize")?.toLong()) ?: 0L
                val dateModified = (call.argument<Number>("dateModified")?.toLong()) ?: 0L
                val isAlbumEntity = call.argument<Boolean>("isAlbumEntity") ?: false
                scope.launch {
                    val path = withContext(Dispatchers.IO) {
                        loadArtworkFileInternal(
                            songId = songId,
                            albumId = albumId,
                            albumName = albumName,
                            sizePx = sizePx,
                            contentUri = contentUri,
                            filePath = filePath,
                            fileSize = fileSize,
                            dateModified = dateModified,
                            isAlbumEntity = isAlbumEntity
                        )
                    }
                    result.success(path)
                }
            }

            "extractPalette" -> {
                val songId = call.argument<String>("songId").orEmpty()
                val albumId = call.argument<String>("albumId").orEmpty()
                val albumName = call.argument<String>("albumName").orEmpty()
                val contentUri = call.argument<String>("contentUri").orEmpty()
                val filePath = call.argument<String>("filePath").orEmpty()
                val fileSize = (call.argument<Number>("fileSize")?.toLong()) ?: 0L
                val dateModified = (call.argument<Number>("dateModified")?.toLong()) ?: 0L
                val isAlbumEntity = call.argument<Boolean>("isAlbumEntity") ?: false
                scope.launch {
                    val palette = withContext(Dispatchers.IO) {
                        extractPaletteInternal(
                            songId = songId,
                            albumId = albumId,
                            albumName = albumName,
                            contentUri = contentUri,
                            filePath = filePath,
                            fileSize = fileSize,
                            dateModified = dateModified,
                            isAlbumEntity = isAlbumEntity
                        )
                    }
                    result.success(palette)
                }
            }

            "deleteSong" -> {
                val id = call.argument<String>("id").orEmpty()
                val contentUri = call.argument<String>("contentUri").orEmpty()
                val filePath = call.argument<String>("filePath").orEmpty()
                handleDeleteSong(id, contentUri, filePath, isRetryAfterConsent = false, result = result)
            }

            "extractEmbeddedLyrics" -> {
                val filePath = call.argument<String>("filePath").orEmpty()
                scope.launch {
                    val lyrics = withContext(Dispatchers.IO) {
                        extractLyricsAndSidecar(filePath)
                    }
                    result.success(lyrics)
                }
            }

            "triggerHaptic" -> {
                val type = call.argument<String>("type") ?: "click"
                val enabled = call.argument<Boolean>("enabled") ?: true
                performHaptic(type, enabled)
                result.success(null)
            }

            "setAppIcon" -> {
                val icon = call.argument<String>("icon") ?: ICON_DEFAULT
                result.success(applyAppIcon(icon))
            }

            "getAppIcon" -> {
                result.success(getCurrentlyEnabledIcon())
            }

            "hasAudioPermission" -> {
                result.success(hasAudioPermission())
            }

            "getDeviceSdkInt" -> {
                result.success(Build.VERSION.SDK_INT)
            }

            "getSystemMusicVolume" -> {
                result.success(getMusicVolumeNormalized().toDouble())
            }

            "setSystemMusicVolume" -> {
                val value = (call.argument<Double>("volume") ?: 0.5).toFloat().coerceIn(0f, 1f)
                setMusicVolumeNormalized(value)
                result.success(getMusicVolumeNormalized().toDouble())
            }

            "transliterateToLatin" -> {
                val text = call.argument<String>("text").orEmpty()
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && text.isNotEmpty()) {
                    scope.launch {
                        val output = withContext(Dispatchers.Default) {
                            runCatching { icuTransliterator?.transliterate(text) }.getOrNull()
                        }
                        result.success(output)
                    }
                } else {
                    result.success(null)
                }
            }

            "openOutputDevicePicker" -> {
                result.success(openMediaOutputSwitcher())
            }

            "openBluetoothSettings" -> {
                result.success(openBluetoothSettings())
            }

            "attachAudioEffects" -> {
                val sessionId = call.argument<Int>("sessionId") ?: 0
                result.success(attachAudioEffects(sessionId))
            }

            "applyAudioEffects" -> {
                val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                spatialProcessor.applyParams(args)
                result.success(true)
            }

            "get8dSpatialState" -> {
                result.success(spatialProcessor.get8dSpatialState())
            }

            "extractAudioEnergyEnvelope" -> {
                // Disabled native concurrent MediaCodec decoding to eliminate MediaTek/Samsung
                // SIGABRT/SIGSEGV crashes during playback. VyraLiveAudioMeter now uses smooth
                // pure-Dart multi-harmonic wave energy synced directly to playback position.
                result.success(null)
            }

            "pickJsonBackupFile" -> {
                handlePickJsonBackup(result)
            }

            "exportBackupWithPicker" -> {
                val tempFilePath = call.argument<String>("tempFilePath").orEmpty()
                val suggestedFileName =
                    call.argument<String>("suggestedFileName").orEmpty().ifBlank { "VYRA_Backup.json" }
                handleExportBackupWithPicker(tempFilePath, suggestedFileName, result)
            }

            "importBackupWithPicker" -> {
                handleImportBackupWithPicker(result)
            }

            "saveImageToGallery" -> {
                val bytes = call.argument<ByteArray>("bytes")
                val fileName = call.argument<String>("fileName").orEmpty()
                    .ifBlank { "VYRA_Soundprint_${System.currentTimeMillis()}.png" }
                handleSaveImageToGallery(bytes, fileName, result)
            }

            "pickImageFile" -> {
                val prefix = call.argument<String>("prefix") ?: "custom"
                handlePickImageFile(prefix, result)
            }

            "pickLrcFile" -> {
                handlePickLrcFile(result)
            }

            "pickVideoFile" -> {
                handlePickVideoFile(result)
            }

            "getAudioOutputDevices" -> {
                result.success(getAudioOutputDevicesInternal())
            }

            "selectAudioOutputDevice" -> {
                val deviceId = call.argument<Int>("deviceId") ?: -1
                result.success(selectAudioOutputDeviceInternal(deviceId))
            }

            "setAsRingtone" -> {
                val contentUri = call.argument<String>("contentUri").orEmpty()
                val filePath = call.argument<String>("filePath").orEmpty()
                val kind = call.argument<String>("kind") ?: "ringtone"
                result.success(handleSetAsRingtone(contentUri, filePath, kind))
            }

            "updateHomeWidget" -> {
                val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                val state = VyraWidgetState.fromMap(args)
                VyraWidgetUpdater.saveAndUpdateAllAsync(appContext, state)
                result.success(true)
            }

            "consumePendingWidgetCommand" -> {
                widgetListenerReady = true
                val cmd = pendingWidgetCommand
                pendingWidgetCommand = null
                result.success(cmd)
            }

            else -> result.notImplemented()
        }
    }

    // -------------------------------------------------------------------------
    // 1. MediaStore Local Audio Scanner
    // -------------------------------------------------------------------------

    private fun requiredAudioPermission(): String =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Manifest.permission.READ_MEDIA_AUDIO
        } else {
            Manifest.permission.READ_EXTERNAL_STORAGE
        }

    private fun hasAudioPermission(): Boolean =
        appContext.checkSelfPermission(requiredAudioPermission()) ==
            PackageManager.PERMISSION_GRANTED

    private fun scanLocalAudioInternal(
        minDurationSec: Int,
        skipRecordings: Boolean,
        excludedFolders: List<String>
    ): Result<List<Map<String, Any?>>> = runCatching {
        if (!hasAudioPermission()) {
            throw SecurityException("Audio storage permission not granted.")
        }

        val collection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
        } else {
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        }

        val projection = buildList {
            add(MediaStore.Audio.Media._ID)
            add(MediaStore.Audio.Media.TITLE)
            add(MediaStore.Audio.Media.ARTIST)
            add(MediaStore.Audio.Media.ARTIST_ID)
            add(MediaStore.Audio.Media.ALBUM)
            add(MediaStore.Audio.Media.ALBUM_ID)
            add(MediaStore.Audio.Media.DURATION)
            add(MediaStore.Audio.Media.SIZE)
            add(MediaStore.Audio.Media.DATE_ADDED)
            add(MediaStore.Audio.Media.DATE_MODIFIED)
            add(MediaStore.Audio.Media.TRACK)
            add(MediaStore.Audio.Media.COMPOSER)
            add(MediaStore.Audio.Media.YEAR)
            add(MediaStore.Audio.Media.MIME_TYPE)
            add(MediaStore.Audio.Media.DATA)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                add(MediaStore.Audio.Media.RELATIVE_PATH)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                add(MediaStore.Audio.Media.GENRE)
                add(MediaStore.Audio.Media.ALBUM_ARTIST)
                add(MediaStore.Audio.Media.DISC_NUMBER)
                add(MediaStore.Audio.Media.BITRATE)
            }
        }.toTypedArray()

        val minDurationMs = (minDurationSec.coerceAtLeast(0)) * 1000L
        val selection = if (minDurationMs > 0L) {
            "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND ${MediaStore.Audio.Media.DURATION} >= ?"
        } else {
            "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND (${MediaStore.Audio.Media.DURATION} IS NULL OR ${MediaStore.Audio.Media.DURATION} >= ?)"
        }
        val selectionArgs = arrayOf(minDurationMs.toString())
        val sortOrder = "${MediaStore.Audio.Media.TITLE} COLLATE NOCASE ASC"

        val normalizedExcluded = excludedFolders
            .map { it.trim().trimEnd('/').lowercase(Locale.ROOT) }
            .filter { it.isNotEmpty() }
            .toSet()

        val results = mutableListOf<Map<String, Any?>>()
        val albumArtBaseUri = Uri.parse("content://media/external/audio/albumart")

        // Fast bulk MediaStore.Audio.Genres map for API < 30 or blank GENRE columns
        val genreByAudioId = mutableMapOf<Long, String>()
        runCatching {
            val genresUri = MediaStore.Audio.Genres.EXTERNAL_CONTENT_URI
            appContext.contentResolver.query(
                genresUri,
                arrayOf(MediaStore.Audio.Genres._ID, MediaStore.Audio.Genres.NAME),
                null,
                null,
                null
            )?.use { gc ->
                val gidCol = gc.getColumnIndex(MediaStore.Audio.Genres._ID)
                val gnameCol = gc.getColumnIndex(MediaStore.Audio.Genres.NAME)
                if (gidCol >= 0 && gnameCol >= 0) {
                    while (gc.moveToNext()) {
                        val gid = gc.getLong(gidCol)
                        val gname = gc.getString(gnameCol)?.trim().orEmpty()
                        if (gname.isEmpty() || gname == "<unknown>") continue
                        runCatching {
                            val membersUri = MediaStore.Audio.Genres.Members.getContentUri("external", gid)
                            appContext.contentResolver.query(
                                membersUri,
                                arrayOf(MediaStore.Audio.Genres.Members.AUDIO_ID),
                                null,
                                null,
                                null
                            )?.use { mc ->
                                val aidCol = mc.getColumnIndex(MediaStore.Audio.Genres.Members.AUDIO_ID)
                                if (aidCol >= 0) {
                                    while (mc.moveToNext()) {
                                        genreByAudioId.putIfAbsent(mc.getLong(aidCol), gname)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        val cursor = appContext.contentResolver.query(
            collection,
            projection,
            selection,
            selectionArgs,
            sortOrder
        ) ?: error("MediaStore query returned null cursor.")

        cursor.use { c ->
            val idCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val titleCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val artistCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val artistIdCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST_ID)
            val albumCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
            val albumIdCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM_ID)
            val durationCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
            val sizeCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.SIZE)
            val dateAddedCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DATE_ADDED)
            val dateModCol = c.getColumnIndex(MediaStore.Audio.Media.DATE_MODIFIED)
            val trackCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.TRACK)
            val composerCol = c.getColumnIndex(MediaStore.Audio.Media.COMPOSER)
            val yearCol = c.getColumnIndex(MediaStore.Audio.Media.YEAR)
            val mimeCol = c.getColumnIndex(MediaStore.Audio.Media.MIME_TYPE)
            val dataCol = c.getColumnIndex(MediaStore.Audio.Media.DATA)
            val relPathCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                c.getColumnIndex(MediaStore.Audio.Media.RELATIVE_PATH)
            } else -1
            val genreCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                c.getColumnIndex(MediaStore.Audio.Media.GENRE)
            } else -1
            val albumArtistCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                c.getColumnIndex(MediaStore.Audio.Media.ALBUM_ARTIST)
            } else -1
            val discCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                c.getColumnIndex(MediaStore.Audio.Media.DISC_NUMBER)
            } else -1
            val bitrateCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                c.getColumnIndex(MediaStore.Audio.Media.BITRATE)
            } else -1

            while (c.moveToNext()) {
                runCatching {
                    val id = c.getLong(idCol)
                    val title = c.getString(titleCol)?.takeIf { it.isNotBlank() } ?: return@runCatching
                    val rawArtist = c.getString(artistCol)
                    val artist = if (rawArtist.isNullOrBlank() || rawArtist == "<unknown>") "Unknown Artist" else rawArtist
                    val artistId = c.getLong(artistIdCol).toString()
                    val rawAlbum = c.getString(albumCol)
                    val album = if (rawAlbum.isNullOrBlank() || rawAlbum == "<unknown>") "Unknown Album" else rawAlbum
                    val albumIdLong = c.getLong(albumIdCol)
                    val albumId = albumIdLong.toString()
                    val durationMs = c.getLong(durationCol).coerceAtLeast(0L)
                    val sizeBytes = c.getLong(sizeCol).coerceAtLeast(0L)
                    val dateAdded = c.getLong(dateAddedCol).coerceAtLeast(0L)
                    val dateModified = if (dateModCol >= 0) c.getLong(dateModCol).coerceAtLeast(0L) else dateAdded
                    val rawTrack = c.getInt(trackCol).coerceAtLeast(0)
                    val trackNum = if (rawTrack >= 1000) rawTrack % 1000 else rawTrack
                    val discFromTrack = if (rawTrack >= 1000) rawTrack / 1000 else 1
                    val discNum = if (discCol >= 0) {
                        val rawDisc = c.getString(discCol)?.substringBefore('/')?.trim()?.toIntOrNull() ?: 0
                        if (rawDisc > 0) rawDisc else discFromTrack
                    } else discFromTrack
                    val composer = if (composerCol >= 0) c.getString(composerCol).orEmpty().trim() else ""
                    val year = if (yearCol >= 0) c.getInt(yearCol).coerceAtLeast(0) else 0
                    val mimeType = if (mimeCol >= 0) c.getString(mimeCol).orEmpty() else ""
                    val albumArtist = if (albumArtistCol >= 0) c.getString(albumArtistCol).orEmpty().trim() else ""
                    val bitrateBps = if (bitrateCol >= 0) c.getInt(bitrateCol).coerceAtLeast(0) else 0
                    val filePath = if (dataCol >= 0) c.getString(dataCol).orEmpty() else ""
                    val relPath = if (relPathCol >= 0) c.getString(relPathCol).orEmpty() else ""
                    val rawGenre = if (genreCol >= 0) c.getString(genreCol).orEmpty().trim() else ""
                    val genre = if (rawGenre.isNotEmpty() && rawGenre != "<unknown>") {
                        rawGenre
                    } else {
                        genreByAudioId[id].orEmpty()
                    }

                    val folderPath = relPath.trimEnd('/').ifBlank {
                        File(filePath).parent.orEmpty()
                    }
                    val normalizedFolder = folderPath.trimEnd('/').lowercase(Locale.ROOT)
                    if (normalizedFolder in normalizedExcluded) return@runCatching
                    if (skipRecordings && isVoiceNoteOrRecording(folderPath, filePath)) return@runCatching

                    val folderName = folderPath.substringAfterLast('/').ifBlank { "Device Storage" }
                    val contentUri = ContentUris.withAppendedId(collection, id).toString()
                    val artworkUri = if (albumIdLong > 0L && !isGenericOrUnknownAlbum(album)) {
                        ContentUris.withAppendedId(albumArtBaseUri, albumIdLong).toString()
                    } else null

                    val formatLabel = resolveFormatLabel(mimeType, filePath)

                    results += mapOf(
                        "id" to id.toString(),
                        "title" to title,
                        "artist" to artist,
                        "artistId" to artistId,
                        "albumArtist" to albumArtist,
                        "album" to album,
                        "albumId" to albumId,
                        "genre" to genre,
                        "composer" to composer,
                        "year" to year,
                        "folderName" to folderName,
                        "folderPath" to folderPath,
                        "durationMs" to durationMs,
                        "durationSeconds" to (durationMs / 1000L).toInt(),
                        "sizeBytes" to sizeBytes,
                        "dateAdded" to dateAdded,
                        "dateModified" to dateModified,
                        "trackNumber" to trackNum,
                        "discNumber" to discNum,
                        "bitrate" to bitrateBps,
                        "bitrateKbps" to (if (bitrateBps > 0) bitrateBps / 1000 else 0),
                        "sampleRate" to 0,
                        "mimeType" to mimeType,
                        "formatLabel" to formatLabel,
                        "contentUri" to contentUri,
                        "filePath" to filePath,
                        "artworkUri" to artworkUri
                    )
                }
            }
        }
        results
    }

    private fun handleSetAsRingtone(contentUri: String, filePath: String, kind: String): String {
        return runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.System.canWrite(appContext)) {
                val intent = Intent(Settings.ACTION_MANAGE_WRITE_SETTINGS).apply {
                    data = Uri.parse("package:${appContext.packageName}")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                activity.startActivity(intent)
                return "permission_required"
            }
            val uri = when {
                contentUri.isNotEmpty() -> Uri.parse(contentUri)
                filePath.isNotEmpty() -> Uri.fromFile(File(filePath))
                else -> return "failed"
            }
            val type = when (kind) {
                "notification" -> RingtoneManager.TYPE_NOTIFICATION
                "alarm" -> RingtoneManager.TYPE_ALARM
                else -> RingtoneManager.TYPE_RINGTONE
            }
            RingtoneManager.setActualDefaultRingtoneUri(appContext, type, uri)
            "ok"
        }.getOrElse { "failed" }
    }

    private fun isVoiceNoteOrRecording(folderPath: String, filePath: String): Boolean {
        val haystack = "$folderPath/$filePath".lowercase(Locale.ROOT)
        return RECORDING_KEYWORDS.any { haystack.contains(it) }
    }

    private fun resolveFormatLabel(mimeType: String, filePath: String): String {
        val ext = File(filePath).extension.uppercase(Locale.ROOT)
        return when {
            ext in KNOWN_AUDIO_EXTS -> ext
            mimeType.contains("flac", ignoreCase = true) -> "FLAC"
            mimeType.contains("mpeg", ignoreCase = true) -> "MP3"
            mimeType.contains("mp4", ignoreCase = true) || mimeType.contains("m4a", ignoreCase = true) -> "M4A"
            mimeType.contains("aac", ignoreCase = true) -> "AAC"
            mimeType.contains("ogg", ignoreCase = true) -> "OGG"
            mimeType.contains("opus", ignoreCase = true) -> "OPUS"
            mimeType.contains("wav", ignoreCase = true) || mimeType.contains("x-wav", ignoreCase = true) -> "WAV"
            mimeType.contains("wma", ignoreCase = true) -> "WMA"
            ext.isNotBlank() -> ext
            else -> "AUDIO"
        }
    }

    // -------------------------------------------------------------------------
    // 2. Strict Per-Song Disk-Cached Embedded Artwork Loader (`artwork_cache_v2`)
    // -------------------------------------------------------------------------

    private fun artworkCacheDir(): File = File(appContext.cacheDir, ARTWORK_CACHE_DIR_V2).apply {
        if (!exists()) mkdirs()
    }

    private fun isGenericOrUnknownAlbum(albumName: String): Boolean {
        val norm = albumName.trim().lowercase(Locale.ROOT)
        return norm.isEmpty() || GENERIC_ALBUM_NAMES.contains(norm)
    }

    private fun buildArtworkBaseKey(
        songId: String,
        albumId: String,
        albumName: String,
        contentUri: String,
        filePath: String,
        fileSize: Long,
        dateModified: Long,
        isAlbumEntity: Boolean
    ): String {
        if (isAlbumEntity && albumId.isNotBlank() && albumId != "0" && !isGenericOrUnknownAlbum(albumName)) {
            val safeAlbum = albumId.replace(Regex("[^a-zA-Z0-9._-]"), "_")
            val albumHash = Integer.toHexString(albumName.trim().lowercase(Locale.ROOT).hashCode())
            return "album_${safeAlbum}_$albumHash"
        }
        val idPart = songId.takeIf { it.isNotBlank() }
            ?.replace(Regex("[^a-zA-Z0-9._-]"), "_")
            ?: "noid"
        val identitySource = if (filePath.isNotBlank()) filePath.lowercase(Locale.ROOT) else contentUri
        val pathHash = Integer.toHexString(identitySource.hashCode())
        return "song_${idPart}_${pathHash}_${fileSize}_$dateModified"
    }

    private fun loadArtworkFileInternal(
        songId: String,
        albumId: String,
        albumName: String,
        sizePx: Int,
        contentUri: String,
        filePath: String,
        fileSize: Long,
        dateModified: Long,
        isAlbumEntity: Boolean
    ): String? {
        val baseKey = buildArtworkBaseKey(
            songId = songId,
            albumId = albumId,
            albumName = albumName,
            contentUri = contentUri,
            filePath = filePath,
            fileSize = fileSize,
            dateModified = dateModified,
            isAlbumEntity = isAlbumEntity
        )
        if (noArtKeys.containsKey(baseKey)) return null

        val cacheFile = File(artworkCacheDir(), "${baseKey}_${sizePx}.jpg")
        if (cacheFile.exists() && cacheFile.length() > 0L) {
            return cacheFile.absolutePath
        }

        val bitmap = decodeBoundedArtwork(
            songId = songId,
            albumId = albumId,
            albumName = albumName,
            sizePx = sizePx,
            contentUri = contentUri,
            filePath = filePath,
            isAlbumEntity = isAlbumEntity
        )
        if (bitmap == null) {
            if (noArtKeys.size > 4096) noArtKeys.clear()
            noArtKeys[baseKey] = true
            return null
        }
        return try {
            val tmpFile = File(artworkCacheDir(), "${baseKey}_${sizePx}_${System.nanoTime()}.tmp")
            FileOutputStream(tmpFile).use { out ->
                bitmap.compress(Bitmap.CompressFormat.JPEG, 86, out)
            }
            if (tmpFile.renameTo(cacheFile)) {
                cacheFile.absolutePath
            } else {
                tmpFile.delete()
                if (cacheFile.exists() && cacheFile.length() > 0L) cacheFile.absolutePath else null
            }
        } catch (_: Throwable) {
            null
        } finally {
            if (!bitmap.isRecycled) bitmap.recycle()
        }
    }

    private fun decodeBoundedArtwork(
        songId: String,
        albumId: String,
        albumName: String,
        sizePx: Int,
        contentUri: String,
        filePath: String,
        isAlbumEntity: Boolean
    ): Bitmap? {
        // 1. PRIMARY (Source of Truth): Read THAT exact song file's own embeddedPicture
        //    using a fresh local MediaMetadataRetriever (never shared across threads!).
        if (filePath.isNotBlank() || contentUri.isNotBlank() || songId.isNotBlank()) {
            val retriever = MediaMetadataRetriever()
            try {
                var sourceSet = false
                if (filePath.isNotBlank() && File(filePath).canRead()) {
                    sourceSet = runCatching {
                        retriever.setDataSource(filePath)
                        true
                    }.getOrDefault(false)
                }
                if (!sourceSet && contentUri.isNotBlank()) {
                    sourceSet = runCatching {
                        retriever.setDataSource(appContext, Uri.parse(contentUri))
                        true
                    }.getOrDefault(false)
                }
                if (!sourceSet) {
                    val songIdLong = songId.toLongOrNull() ?: 0L
                    if (songIdLong > 0L) {
                        val mediaUri = ContentUris.withAppendedId(
                            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                            songIdLong
                        )
                        sourceSet = runCatching {
                            retriever.setDataSource(appContext, mediaUri)
                            true
                        }.getOrDefault(false)
                    }
                }
                if (sourceSet) {
                    val pic = runCatching { retriever.embeddedPicture }.getOrNull()
                    if (pic != null && pic.isNotEmpty() && pic.size <= MAX_EMBEDDED_ART_BYTES) {
                        decodeBytesBounded(pic, sizePx)?.let { return it }
                    }
                }
            } catch (_: Throwable) {
                // Ignore corrupt media tags and continue to binary fallback parser.
            } finally {
                runCatching { retriever.release() }
            }
        }

        // 2. Binary fallback parser for edge-case ID3v2 APIC (MP3), METADATA_BLOCK_PICTURE (FLAC),
        //    and covr atom (M4A/MP4) when MediaMetadataRetriever misses valid embedded art.
        if (filePath.isNotBlank() && File(filePath).canRead()) {
            val fallbackBytes = runCatching { extractEmbeddedPictureBytesFallback(File(filePath)) }.getOrNull()
            if (fallbackBytes != null && fallbackBytes.isNotEmpty() && fallbackBytes.size <= MAX_EMBEDDED_ART_BYTES) {
                decodeBytesBounded(fallbackBytes, sizePx)?.let { return it }
            }
        }

        // 3. STRICTLY NO blind MediaStore shared `albumart` / `loadThumbnail` fallback for
        //    individual songs! Only allow it for an explicit real grouped Album entity whose
        //    album name is non-empty and NOT a generic download/folder name.
        if (!isAlbumEntity || isGenericOrUnknownAlbum(albumName)) {
            return null
        }

        val albumIdLong = albumId.toLongOrNull() ?: 0L
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && albumIdLong > 0L) {
            val albumUri = ContentUris.withAppendedId(
                MediaStore.Audio.Albums.EXTERNAL_CONTENT_URI,
                albumIdLong
            )
            runCatching {
                return appContext.contentResolver.loadThumbnail(albumUri, Size(sizePx, sizePx), null)
            }
        }
        if (albumIdLong > 0L) {
            val artUri = ContentUris.withAppendedId(
                Uri.parse("content://media/external/audio/albumart"),
                albumIdLong
            )
            decodeUriBounded(artUri, sizePx)?.let { return it }
        }
        return null
    }

    private fun extractEmbeddedPictureBytesFallback(file: File): ByteArray? {
        val ext = file.extension.lowercase(Locale.ROOT)
        return when (ext) {
            "mp3" -> extractId3ApicBytes(file)
            "flac" -> extractFlacPictureBytes(file)
            "m4a", "mp4", "aac" -> extractMp4CovrBytes(file)
            else -> null
        }
    }

    private fun extractId3ApicBytes(file: File): ByteArray? {
        RandomAccessFile(file, "r").use { raf ->
            if (raf.length() < 10) return null
            val header = ByteArray(10)
            raf.readFully(header)
            if (header[0] != 'I'.code.toByte() || header[1] != 'D'.code.toByte() || header[2] != '3'.code.toByte()) {
                return null
            }
            val major = header[3].toInt() and 0xFF
            if (major != 3 && major != 4) return null
            val flags = header[5].toInt() and 0xFF
            val tagSize = syncSafeInt(header, 6)
            val endPos = (10L + tagSize).coerceAtMost(raf.length()).coerceAtMost(MAX_EMBEDDED_ART_BYTES.toLong())
            var pos = 10L
            if ((flags and 0x40) != 0 && pos + 4 <= endPos) {
                val extBuf = ByteArray(4)
                raf.seek(pos)
                raf.readFully(extBuf)
                val extSize = if (major == 4) syncSafeInt(extBuf, 0) else bigEndianInt(extBuf, 0)
                if (extSize > 0) pos += extSize
            }
            val frameHeader = ByteArray(10)
            while (pos + 10 <= endPos) {
                raf.seek(pos)
                raf.readFully(frameHeader)
                val frameId = String(frameHeader, 0, 4, StandardCharsets.ISO_8859_1)
                if (frameId[0].code == 0) break
                val frameSize = if (major == 4) syncSafeInt(frameHeader, 4) else bigEndianInt(frameHeader, 4)
                if (frameSize <= 0 || pos + 10 + frameSize > raf.length()) break
                if (frameId == "APIC" && frameSize <= MAX_EMBEDDED_ART_BYTES) {
                    val data = ByteArray(frameSize)
                    raf.readFully(data)
                    val encoding = data[0].toInt() and 0xFF
                    var idx = 1
                    while (idx < data.size && data[idx] != 0.toByte()) idx++
                    if (idx + 2 >= data.size) return null
                    idx += 2 // null terminator + picture type byte
                    val descEnd = findNullTerminator(data, idx, data.size, encoding)
                    if (descEnd < 0 || descEnd >= data.size) return null
                    return data.copyOfRange(descEnd, data.size)
                }
                pos += 10L + frameSize
            }
        }
        return null
    }

    private fun extractFlacPictureBytes(file: File): ByteArray? {
        RandomAccessFile(file, "r").use { raf ->
            if (raf.length() < 8) return null
            val magic = ByteArray(4)
            raf.readFully(magic)
            if (String(magic, StandardCharsets.ISO_8859_1) != "fLaC") return null
            var isLast = false
            while (!isLast && raf.filePointer + 4 <= raf.length()) {
                val blockHeader = ByteArray(4)
                raf.readFully(blockHeader)
                val firstByte = blockHeader[0].toInt() and 0xFF
                isLast = (firstByte and 0x80) != 0
                val blockType = firstByte and 0x7F
                val blockSize = ((blockHeader[1].toInt() and 0xFF) shl 16) or
                    ((blockHeader[2].toInt() and 0xFF) shl 8) or
                    (blockHeader[3].toInt() and 0xFF)
                if (blockSize < 0 || raf.filePointer + blockSize > raf.length()) break
                if (blockType == 6 && blockSize in 33..MAX_EMBEDDED_ART_BYTES) {
                    val data = ByteArray(blockSize)
                    raf.readFully(data)
                    var p = 4 // picture type
                    val mimeLen = bigEndianInt(data, p); p += 4
                    if (mimeLen < 0 || p + mimeLen + 4 > data.size) return null
                    p += mimeLen
                    val descLen = bigEndianInt(data, p); p += 4
                    if (descLen < 0 || p + descLen + 20 > data.size) return null
                    p += descLen + 16 // width, height, depth, indexed colors
                    val picLen = bigEndianInt(data, p); p += 4
                    if (picLen <= 0 || p + picLen > data.size) return null
                    return data.copyOfRange(p, p + picLen)
                } else {
                    raf.seek(raf.filePointer + blockSize)
                }
            }
        }
        return null
    }

    private fun extractMp4CovrBytes(file: File): ByteArray? {
        val readLimit = file.length().coerceAtMost(MAX_EMBEDDED_ART_BYTES.toLong()).toInt()
        if (readLimit < 32) return null
        val bytes = ByteArray(readLimit)
        RandomAccessFile(file, "r").use { it.readFully(bytes) }
        val covrIdx = indexOfAscii(bytes, "covr", 4, bytes.size - 16)
        if (covrIdx < 4) return null
        val covrSize = bigEndianInt(bytes, covrIdx - 4)
        if (covrSize < 24 || covrIdx - 4 + covrSize > bytes.size) return null
        val dataIdx = indexOfAscii(bytes, "data", covrIdx + 4, covrIdx - 4 + covrSize)
        if (dataIdx < 4) return null
        val dataBoxSize = bigEndianInt(bytes, dataIdx - 4)
        val picStart = dataIdx + 12 // 'data' + 4B type/flags + 4B reserved
        val picEnd = (dataIdx - 4 + dataBoxSize).coerceAtMost(bytes.size)
        if (picStart >= picEnd || picEnd - picStart > MAX_EMBEDDED_ART_BYTES) return null
        return bytes.copyOfRange(picStart, picEnd)
    }

    private fun decodeUriBounded(uri: Uri, targetPx: Int): Bitmap? {
        return runCatching {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            appContext.contentResolver.openInputStream(uri)?.use {
                BitmapFactory.decodeStream(it, null, bounds)
            }
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
            val opts = BitmapFactory.Options().apply {
                inSampleSize = calculateInSampleSize(bounds.outWidth, bounds.outHeight, targetPx)
                inPreferredConfig = Bitmap.Config.RGB_565
            }
            appContext.contentResolver.openInputStream(uri)?.use {
                BitmapFactory.decodeStream(it, null, opts)
            }
        }.getOrNull()
    }

    private fun decodeBytesBounded(bytes: ByteArray, targetPx: Int): Bitmap? {
        return runCatching {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
            val opts = BitmapFactory.Options().apply {
                inSampleSize = calculateInSampleSize(bounds.outWidth, bounds.outHeight, targetPx)
                inPreferredConfig = Bitmap.Config.RGB_565
            }
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts)
        }.getOrNull()
    }

    private fun calculateInSampleSize(width: Int, height: Int, reqSize: Int): Int {
        var inSampleSize = 1
        while (width / inSampleSize > reqSize * 2 || height / inSampleSize > reqSize * 2) {
            inSampleSize *= 2
        }
        return inSampleSize
    }

    // -------------------------------------------------------------------------
    // 3. Lightweight Native Artwork Palette Extractor (0-jank)
    // -------------------------------------------------------------------------

    private fun extractPaletteInternal(
        songId: String,
        albumId: String,
        albumName: String,
        contentUri: String,
        filePath: String,
        fileSize: Long,
        dateModified: Long,
        isAlbumEntity: Boolean
    ): Map<String, Any>? {
        val baseKey = buildArtworkBaseKey(
            songId = songId,
            albumId = albumId,
            albumName = albumName,
            contentUri = contentUri,
            filePath = filePath,
            fileSize = fileSize,
            dateModified = dateModified,
            isAlbumEntity = isAlbumEntity
        )
        if (noArtKeys.containsKey(baseKey)) return null
        val raw = runCatching {
            decodeBoundedArtwork(
                songId = songId,
                albumId = albumId,
                albumName = albumName,
                sizePx = 64,
                contentUri = contentUri,
                filePath = filePath,
                isAlbumEntity = isAlbumEntity
            )
        }.getOrNull() ?: return null
        val bmp = try {
            if (raw.isRecycled) return null
            if (raw.width != 24 || raw.height != 24) {
                Bitmap.createScaledBitmap(raw, 24, 24, true).also {
                    if (it !== raw && !raw.isRecycled) raw.recycle()
                }
            } else raw
        } catch (_: Throwable) {
            runCatching { if (!raw.isRecycled) raw.recycle() }
            return null
        }
        return try {
            if (bmp.isRecycled) return null
            val top = sampleRegionColor(bmp, 0, bmp.height / 2) ?: return null
            val bottom = sampleRegionColor(bmp, bmp.height / 2, bmp.height) ?: top
            val mid = blendColors(top, Color.BLACK, 0.35f)
            val topStripH = (bmp.height * 0.14f).toInt().coerceAtLeast(3)
            val topLum = sampleAverageLuminance(bmp, 0, topStripH)
            val avgLum = (luminance(top) + luminance(bottom) + luminance(mid)) / 3f
            mapOf(
                "primary" to top,
                "secondary" to bottom,
                "tertiary" to mid,
                "topLuminance" to topLum.toDouble(),
                "useDarkForeground" to ((avgLum * 0.75f) > 0.56f)
            )
        } catch (_: Throwable) {
            null
        } finally {
            runCatching { if (!bmp.isRecycled) bmp.recycle() }
        }
    }

    private fun sampleRegionColor(bitmap: Bitmap, yStart: Int, yEnd: Int): Int? {
        var rSum = 0.0
        var gSum = 0.0
        var bSum = 0.0
        var weightSum = 0.0

        // Fallback sums in case the artwork is pure monochrome / near-black / near-white.
        var fbR = 0.0
        var fbG = 0.0
        var fbB = 0.0
        var fbW = 0.0

        val hsv = FloatArray(3)
        for (y in yStart.coerceAtLeast(0) until yEnd.coerceAtMost(bitmap.height)) {
            for (x in 0 until bitmap.width) {
                val pixel = bitmap.getPixel(x, y)
                if (Color.alpha(pixel) < 128) continue
                val r = Color.red(pixel)
                val g = Color.green(pixel)
                val b = Color.blue(pixel)
                val lum = (0.2126f * r + 0.7152f * g + 0.0722f * b) / 255f
                Color.colorToHSV(pixel, hsv)
                val sat = hsv[1]

                fbR += r
                fbG += g
                fbB += b
                fbW += 1.0

                // Skip near-black & near-white pixels so vibrant highlights dominate
                // on high-contrast covers (e.g. neon streaks on black or crimson on cream).
                if (lum < 0.06f || lum > 0.94f) continue
                val weight = (0.25 + sat * sat * 14.0) * if (lum in 0.14f..0.82f) 1.35 else 0.7
                rSum += r * weight
                gSum += g * weight
                bSum += b * weight
                weightSum += weight
            }
        }
        if (weightSum > 0.0) {
            return Color.rgb(
                (rSum / weightSum).toInt().coerceIn(0, 255),
                (gSum / weightSum).toInt().coerceIn(0, 255),
                (bSum / weightSum).toInt().coerceIn(0, 255)
            )
        }
        if (fbW == 0.0) return null
        return Color.rgb(
            (fbR / fbW).toInt().coerceIn(0, 255),
            (fbG / fbW).toInt().coerceIn(0, 255),
            (fbB / fbW).toInt().coerceIn(0, 255)
        )
    }

    private fun sampleAverageLuminance(bitmap: Bitmap, yStart: Int, yEnd: Int): Float {
        var sum = 0.0
        var count = 0
        for (y in yStart.coerceAtLeast(0) until yEnd.coerceAtMost(bitmap.height)) {
            for (x in 0 until bitmap.width) {
                val pixel = bitmap.getPixel(x, y)
                if (Color.alpha(pixel) < 128) continue
                sum += luminance(pixel)
                count++
            }
        }
        return if (count > 0) (sum / count).toFloat() else 0.3f
    }

    private fun blendColors(c1: Int, c2: Int, ratio: Float): Int {
        val inv = 1f - ratio
        return Color.rgb(
            (Color.red(c1) * inv + Color.red(c2) * ratio).toInt().coerceIn(0, 255),
            (Color.green(c1) * inv + Color.green(c2) * ratio).toInt().coerceIn(0, 255),
            (Color.blue(c1) * inv + Color.blue(c2) * ratio).toInt().coerceIn(0, 255)
        )
    }

    private fun luminance(color: Int): Float {
        val r = Color.red(color) / 255f
        val g = Color.green(color) / 255f
        val b = Color.blue(color) / 255f
        return 0.2126f * r + 0.7152f * g + 0.0722f * b
    }

    // -------------------------------------------------------------------------
    // 4. Real Scoped-Storage Song Deletion (API 26–35)
    // -------------------------------------------------------------------------

    private fun resolveSongContentUri(id: String, contentUri: String): Uri? {
        if (contentUri.isNotBlank()) {
            val parsed = runCatching { Uri.parse(contentUri) }.getOrNull()
            if (parsed != null && parsed.scheme == "content") {
                return parsed
            }
        }
        val numericId = id.toLongOrNull() ?: return null
        if (numericId <= 0L) return null
        return runCatching {
            ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, numericId)
        }.getOrNull()
    }

    private fun handleDeleteSong(
        id: String,
        contentUri: String,
        filePath: String,
        isRetryAfterConsent: Boolean,
        result: MethodChannel.Result
    ) {
        val songUri = resolveSongContentUri(id, contentUri)
        if (songUri == null) {
            completeDeleteResult(result, deleteByFileFallback(filePath))
            return
        }

        // API 30+: system confirmation dialog via MediaStore.createDeleteRequest
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && !isRetryAfterConsent) {
            try {
                val pendingIntent = MediaStore.createDeleteRequest(
                    appContext.contentResolver,
                    listOf(songUri)
                )
                launchConsentRequest(
                    id = id,
                    contentUri = contentUri,
                    filePath = filePath,
                    intentSender = pendingIntent.intentSender,
                    retryAfterConsent = false,
                    result = result
                )
            } catch (_: FileNotFoundException) {
                result.success("already_missing")
            } catch (_: IllegalArgumentException) {
                if (isFileAlreadyMissing(songUri, filePath)) {
                    result.success("already_missing")
                } else {
                    completeDeleteResult(result, deleteByFileFallback(filePath))
                }
            } catch (e: SecurityException) {
                result.error("DELETE_DENIED", e.message ?: "Storage permission denied.", null)
            } catch (e: Throwable) {
                result.error("DELETE_FAILED", e.message ?: "Unable to request deletion.", null)
            }
            return
        }

        // API 29 & <= 28 & post-consent retry
        try {
            val deletedRows = appContext.contentResolver.delete(songUri, null, null)
            when {
                deletedRows > 0 -> result.success("deleted")
                isFileAlreadyMissing(songUri, filePath) -> result.success("already_missing")
                Build.VERSION.SDK_INT <= Build.VERSION_CODES.P ->
                    completeDeleteResult(result, deleteByFileFallback(filePath))
                else -> result.error("DELETE_FAILED", "Unable to delete audio file.", null)
            }
        } catch (e: SecurityException) {
            if (Build.VERSION.SDK_INT == Build.VERSION_CODES.Q &&
                e is RecoverableSecurityException &&
                !isRetryAfterConsent
            ) {
                launchConsentRequest(
                    id = id,
                    contentUri = contentUri,
                    filePath = filePath,
                    intentSender = e.userAction.actionIntent.intentSender,
                    retryAfterConsent = true,
                    result = result
                )
            } else {
                result.error("DELETE_DENIED", e.message ?: "Permission denied.", null)
            }
        } catch (_: FileNotFoundException) {
            result.success("already_missing")
        } catch (_: IllegalArgumentException) {
            if (isFileAlreadyMissing(songUri, filePath)) {
                result.success("already_missing")
            } else {
                completeDeleteResult(result, deleteByFileFallback(filePath))
            }
        } catch (e: Throwable) {
            result.error("DELETE_FAILED", e.message ?: "Unable to delete audio file.", null)
        }
    }

    @Suppress("DEPRECATION")
    private fun launchConsentRequest(
        id: String,
        contentUri: String,
        filePath: String,
        intentSender: IntentSender,
        retryAfterConsent: Boolean,
        result: MethodChannel.Result
    ) {
        if (pendingDelete != null) {
            result.error("DELETE_BUSY", "Another delete confirmation is already open.", null)
            return
        }
        pendingDelete = PendingDeleteRequest(
            id = id,
            contentUri = contentUri,
            filePath = filePath,
            retryAfterConsent = retryAfterConsent,
            result = result
        )
        try {
            activity.startIntentSenderForResult(
                intentSender,
                REQUEST_CODE_DELETE_SONG,
                null,
                0,
                0,
                0
            )
        } catch (e: Throwable) {
            pendingDelete = null
            result.error("DELETE_FAILED", e.message ?: "Unable to launch delete dialog.", null)
        }
    }

    fun handleActivityResult(requestCode: Int, resultCode: Int, data: Intent? = null): Boolean {
        if (requestCode == REQUEST_CODE_PICK_BACKUP) {
            val pending = pendingBackupPick ?: return true
            pendingBackupPick = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                pending.success(null)
                return true
            }
            val uri = data.data!!
            scope.launch {
                val content = withContext(Dispatchers.IO) {
                    runCatching {
                        appContext.contentResolver.openInputStream(uri)?.use { stream ->
                            stream.bufferedReader(StandardCharsets.UTF_8).readText()
                        }
                    }.getOrNull()
                }
                pending.success(content)
            }
            return true
        }
        if (requestCode == REQUEST_CODE_EXPORT_BACKUP) {
            val pending = pendingExportBackup ?: return true
            pendingExportBackup = null
            val (tempPath, suggestedName, res) = pending
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                runCatching { File(tempPath).delete() }
                res.success(mapOf("status" to "cancelled"))
                return true
            }
            val uri = data.data!!
            scope.launch {
                val outcome = withContext(Dispatchers.IO) {
                    val tempFile = File(tempPath)
                    try {
                        if (!tempFile.exists()) {
                            return@withContext mapOf<String, Any?>(
                                "status" to "error",
                                "message" to "Temporary backup file not found."
                            )
                        }
                        val outStream = appContext.contentResolver.openOutputStream(uri, "wt")
                            ?: return@withContext mapOf<String, Any?>(
                                "status" to "error",
                                "message" to "Unable to open destination file for writing."
                            )
                        outStream.use { output ->
                            tempFile.inputStream().use { input ->
                                input.copyTo(output, bufferSize = 32 * 1024)
                            }
                            output.flush()
                        }
                        val displayName = resolveDisplayName(uri, suggestedName)
                        mapOf<String, Any?>(
                            "status" to "saved",
                            "fileName" to displayName
                        )
                    } catch (err: Throwable) {
                        mapOf<String, Any?>(
                            "status" to "error",
                            "message" to (err.message ?: "Failed to save backup file.")
                        )
                    } finally {
                        runCatching { tempFile.delete() }
                    }
                }
                res.success(outcome)
            }
            return true
        }
        if (requestCode == REQUEST_CODE_IMPORT_BACKUP_FILE) {
            val pending = pendingImportBackupFile ?: return true
            pendingImportBackupFile = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                pending.success(mapOf("status" to "cancelled"))
                return true
            }
            val uri = data.data!!
            scope.launch {
                val outcome = withContext(Dispatchers.IO) {
                    var outFile: File? = null
                    try {
                        val target = File(
                            appContext.cacheDir,
                            "vyra_import_${System.currentTimeMillis()}.json"
                        )
                        outFile = target
                        val inStream = appContext.contentResolver.openInputStream(uri)
                            ?: return@withContext mapOf<String, Any?>(
                                "status" to "error",
                                "message" to "Unable to open the selected backup file."
                            )
                        inStream.use { input ->
                            FileOutputStream(target).use { output ->
                                input.copyTo(output, bufferSize = 32 * 1024)
                            }
                        }
                        val displayName = resolveDisplayName(uri, "backup.json")
                        mapOf<String, Any?>(
                            "status" to "picked",
                            "filePath" to target.absolutePath,
                            "fileName" to displayName
                        )
                    } catch (err: Throwable) {
                        runCatching { outFile?.delete() }
                        mapOf<String, Any?>(
                            "status" to "error",
                            "message" to (err.message ?: "Failed to read backup file.")
                        )
                    }
                }
                pending.success(outcome)
            }
            return true
        }
        if (requestCode == REQUEST_CODE_PICK_IMAGE) {
            val pending = pendingImagePick ?: return true
            pendingImagePick = null
            val (prefix, res) = pending
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                res.success(null)
                return true
            }
            val uri = data.data!!
            scope.launch {
                val savedPath = withContext(Dispatchers.IO) {
                    runCatching {
                        val dir = File(appContext.filesDir, "vyra_custom_images")
                        if (!dir.exists()) dir.mkdirs()
                        val mime = appContext.contentResolver.getType(uri).orEmpty().lowercase(Locale.ROOT)
                        val ext = when {
                            mime.contains("png") -> "png"
                            mime.contains("webp") -> "webp"
                            mime.contains("gif") -> "gif"
                            else -> "jpg"
                        }
                        val safePrefix = prefix.replace(Regex("[^a-zA-Z0-9_-]"), "_").take(32)
                        val outFile = File(dir, "${safePrefix}_${System.currentTimeMillis()}.$ext")
                        appContext.contentResolver.openInputStream(uri)?.use { input ->
                            FileOutputStream(outFile).use { output ->
                                input.copyTo(output)
                            }
                        } ?: return@runCatching null
                        outFile.absolutePath
                    }.getOrNull()
                }
                res.success(savedPath)
            }
            return true
        }
        if (requestCode == REQUEST_CODE_PICK_LRC) {
            val pending = pendingTextPick ?: return true
            pendingTextPick = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                pending.success(null)
                return true
            }
            val uri = data.data!!
            scope.launch {
                val content = withContext(Dispatchers.IO) {
                    runCatching {
                        appContext.contentResolver.openInputStream(uri)?.use { stream ->
                            stream.bufferedReader(StandardCharsets.UTF_8).readText()
                        }
                    }.getOrNull()
                }
                pending.success(content)
            }
            return true
        }
        if (requestCode == REQUEST_CODE_PICK_VIDEO) {
            val pending = pendingVideoPick ?: return true
            pendingVideoPick = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                pending.success(null)
                return true
            }
            val uri = data.data!!
            scope.launch {
                val savedPath = withContext(Dispatchers.IO) {
                    runCatching {
                        val dir = File(appContext.filesDir, "vyra_canvas_videos")
                        if (!dir.exists()) dir.mkdirs()
                        val outFile = File(dir, "canvas_${System.currentTimeMillis()}.mp4")
                        appContext.contentResolver.openInputStream(uri)?.use { input ->
                            FileOutputStream(outFile).use { output ->
                                input.copyTo(output)
                            }
                        } ?: return@runCatching null
                        outFile.absolutePath
                    }.getOrNull()
                }
                pending.success(savedPath)
            }
            return true
        }
        if (requestCode != REQUEST_CODE_DELETE_SONG) return false
        val pending = pendingDelete ?: return true
        pendingDelete = null
        if (resultCode != Activity.RESULT_OK) {
            pending.result.success("canceled")
            return true
        }
        if (pending.retryAfterConsent) {
            handleDeleteSong(
                id = pending.id,
                contentUri = pending.contentUri,
                filePath = pending.filePath,
                isRetryAfterConsent = true,
                result = pending.result
            )
        } else {
            pending.result.success("deleted")
        }
        return true
    }

    private fun deleteByFileFallback(filePath: String): Pair<String?, String?> {
        if (filePath.isBlank()) return "already_missing" to null
        return runCatching {
            val file = File(filePath)
            when {
                !file.exists() -> "already_missing" to null
                file.delete() -> "deleted" to null
                else -> null to "Unable to delete file from storage."
            }
        }.getOrElse { err ->
            if (err is FileNotFoundException) "already_missing" to null
            else null to (err.message ?: "Unable to delete file.")
        }
    }

    private fun completeDeleteResult(result: MethodChannel.Result, pair: Pair<String?, String?>) {
        val status = pair.first
        if (status != null) {
            result.success(status)
        } else {
            result.error("DELETE_FAILED", pair.second ?: "Unable to delete file.", null)
        }
    }

    private fun isFileAlreadyMissing(songUri: Uri, filePath: String): Boolean {
        val uriReadable = runCatching {
            appContext.contentResolver.openAssetFileDescriptor(songUri, "r")?.use { true } ?: false
        }.getOrDefault(false)
        if (uriReadable) return false
        if (filePath.isNotBlank()) {
            val exists = runCatching { File(filePath).exists() }.getOrDefault(false)
            if (exists) return false
        }
        return true
    }

    // -------------------------------------------------------------------------
    // 5. Embedded Lyrics & Sidecar .lrc Reader
    // -------------------------------------------------------------------------

    private fun extractLyricsAndSidecar(filePath: String): Map<String, Any?>? {
        if (filePath.isBlank()) return null
        val file = File(filePath)
        if (!file.exists() || !file.canRead() || !file.isFile) return null

        // 1. Embedded tags
        val embedded = runCatching {
            when (file.extension.lowercase(Locale.ROOT)) {
                "mp3" -> extractFromId3v2(file)
                "m4a", "mp4", "aac" -> extractFromMp4(file)
                "flac" -> extractFromFlac(file)
                else -> extractFromId3v2(file)
            }
        }.getOrNull()

        if (embedded?.first != null) {
            return mapOf(
                "syncedLrc" to embedded.first,
                "plainText" to (embedded.second ?: embedded.first),
                "provider" to "Embedded Tag"
            )
        }

        // 2. Sidecar .lrc file next to audio file
        val parentDir = file.parentFile
        if (parentDir != null) {
            val baseName = file.nameWithoutExtension
            val lrcFile = File(parentDir, "$baseName.lrc")
            if (lrcFile.exists() && lrcFile.canRead() && lrcFile.length() <= MAX_LYRICS_BYTES) {
                val raw = runCatching { lrcFile.readText() }.getOrNull()?.trim()
                if (!raw.isNullOrEmpty()) {
                    return mapOf(
                        "syncedLrc" to raw,
                        "plainText" to raw,
                        "provider" to "Local LRC"
                    )
                }
            }
            val txtFile = File(parentDir, "$baseName.txt")
            if (embedded == null && txtFile.exists() && txtFile.canRead() && txtFile.length() <= MAX_LYRICS_BYTES) {
                val raw = runCatching { txtFile.readText() }.getOrNull()?.trim()
                if (!raw.isNullOrEmpty()) {
                    return mapOf(
                        "syncedLrc" to null,
                        "plainText" to raw,
                        "provider" to "Local Text"
                    )
                }
            }
        }

        if (embedded?.second != null) {
            return mapOf(
                "syncedLrc" to null,
                "plainText" to embedded.second,
                "provider" to "Embedded Tag"
            )
        }
        return null
    }

    private fun extractFromId3v2(file: File): Pair<String?, String?>? {
        RandomAccessFile(file, "r").use { raf ->
            if (raf.length() < 10) return null
            val header = ByteArray(10)
            raf.readFully(header)
            if (header[0] != 'I'.code.toByte() || header[1] != 'D'.code.toByte() || header[2] != '3'.code.toByte()) {
                return null
            }
            val majorVersion = header[3].toInt() and 0xFF
            if (majorVersion < 2 || majorVersion > 4) return null
            val tagSize = syncSafeInt(header, 6).coerceAtMost(MAX_TAG_READ_BYTES)
            if (tagSize <= 0) return null

            val payload = ByteArray(tagSize)
            val bytesRead = raf.read(payload)
            if (bytesRead <= 0) return null

            var offset = 0
            val flags = header[5].toInt() and 0xFF
            if ((flags and 0x40) != 0 && bytesRead >= 4) {
                val extSize = if (majorVersion == 4) {
                    syncSafeInt(payload, 0).coerceAtLeast(0)
                } else {
                    4 + bigEndianInt(payload, 0).coerceAtLeast(0)
                }
                offset += extSize
            }

            var plainUslt: String? = null
            var syncedSylt: String? = null
            val headerSize = if (majorVersion == 2) 6 else 10
            while (offset + headerSize <= bytesRead) {
                val frameId = if (majorVersion == 2) {
                    String(payload, offset, 3, StandardCharsets.ISO_8859_1)
                } else {
                    String(payload, offset, 4, StandardCharsets.ISO_8859_1)
                }
                if (frameId.all { it == '\u0000' }) break
                val frameSize = when (majorVersion) {
                    2 -> ((payload[offset + 3].toInt() and 0xFF) shl 16) or
                        ((payload[offset + 4].toInt() and 0xFF) shl 8) or
                        (payload[offset + 5].toInt() and 0xFF)
                    4 -> syncSafeInt(payload, offset + 4)
                    else -> bigEndianInt(payload, offset + 4)
                }
                offset += headerSize
                if (frameSize <= 0 || offset + frameSize > bytesRead) break

                when (frameId) {
                    "USLT", "ULT" -> {
                        if (plainUslt == null) plainUslt = parseUsltFrame(payload, offset, frameSize)
                    }
                    "SYLT", "SLT" -> {
                        if (syncedSylt == null) syncedSylt = parseSyltFrame(payload, offset, frameSize)
                    }
                }
                offset += frameSize
            }
            return if (syncedSylt != null || plainUslt != null) syncedSylt to plainUslt else null
        }
    }

    private fun parseUsltFrame(data: ByteArray, start: Int, length: Int): String? {
        if (length < 5) return null
        val encoding = data[start].toInt() and 0xFF
        val contentStart = start + 4
        val end = start + length
        val descEnd = findNullTerminator(data, contentStart, end, encoding)
        val textStart = if (descEnd >= 0) descEnd else contentStart
        if (textStart >= end) return null
        return String(data, textStart, end - textStart, id3Charset(encoding))
            .trim('\u0000', '\uFEFF')
            .trim()
            .takeIf { it.isNotEmpty() }
    }

    private fun parseSyltFrame(data: ByteArray, start: Int, length: Int): String? {
        if (length < 7) return null
        val encoding = data[start].toInt() and 0xFF
        val timestampFormat = data[start + 4].toInt() and 0xFF
        if (timestampFormat != 2) return null
        val charset = id3Charset(encoding)
        val end = start + length
        var pos = findNullTerminator(data, start + 6, end, encoding)
        if (pos < 0) return null

        val builder = StringBuilder()
        while (pos < end) {
            val textEnd = findNullTerminator(data, pos, end, encoding)
            if (textEnd < 0) break
            val termSize = if (encoding == 1 || encoding == 2) 2 else 1
            val rawLen = (textEnd - termSize - pos).coerceAtLeast(0)
            val lineText = String(data, pos, rawLen, charset)
                .trim('\u0000', '\uFEFF')
                .replace("\r", "")
                .replace("\n", " ")
                .trim()
            pos = textEnd
            if (pos + 4 > end) break
            val ms = bigEndianInt(data, pos).toLong() and 0xFFFFFFFFL
            pos += 4
            if (lineText.isNotEmpty()) {
                val mins = ms / 60_000L
                val secs = (ms % 60_000L) / 1000L
                val centis = (ms % 1000L) / 10L
                builder.append(String.format(Locale.US, "[%02d:%02d.%02d]%s\n", mins, secs, centis, lineText))
            }
        }
        return builder.toString().trim().takeIf { it.isNotEmpty() }
    }

    private fun extractFromMp4(file: File): Pair<String?, String?>? {
        val size = file.length().coerceAtMost(MAX_TAG_READ_BYTES.toLong()).toInt()
        if (size < 16) return null
        val bytes = ByteArray(size)
        RandomAccessFile(file, "r").use { it.readFully(bytes) }
        val marker = byteArrayOf(0xA9.toByte(), 'l'.code.toByte(), 'y'.code.toByte(), 'r'.code.toByte())
        for (i in 0 until bytes.size - 24) {
            if (bytes[i] == marker[0] && bytes[i + 1] == marker[1] && bytes[i + 2] == marker[2] && bytes[i + 3] == marker[3]) {
                val boxSize = bigEndianInt(bytes, (i - 4).coerceAtLeast(0))
                if (boxSize in 16..524288 && i - 4 + boxSize <= bytes.size) {
                    val dataPos = indexOfAscii(bytes, "data", i + 4, i - 4 + boxSize)
                    if (dataPos >= 0 && dataPos + 12 < i - 4 + boxSize) {
                        val textStart = dataPos + 12
                        val textLen = (i - 4 + boxSize) - textStart
                        if (textLen > 0) {
                            val text = String(bytes, textStart, textLen, StandardCharsets.UTF_8).trim()
                            if (text.isNotEmpty()) return null to text
                        }
                    }
                }
            }
        }
        return null
    }

    private fun extractFromFlac(file: File): Pair<String?, String?>? {
        RandomAccessFile(file, "r").use { raf ->
            if (raf.length() < 8) return null
            val magic = ByteArray(4)
            raf.readFully(magic)
            if (String(magic, StandardCharsets.ISO_8859_1) != "fLaC") return null

            var isLast = false
            while (!isLast && raf.filePointer + 4 <= raf.length()) {
                val blockHeader = ByteArray(4)
                raf.readFully(blockHeader)
                val firstByte = blockHeader[0].toInt() and 0xFF
                isLast = (firstByte and 0x80) != 0
                val blockType = firstByte and 0x7F
                val blockSize = ((blockHeader[1].toInt() and 0xFF) shl 16) or
                    ((blockHeader[2].toInt() and 0xFF) shl 8) or
                    (blockHeader[3].toInt() and 0xFF)
                if (blockSize < 0 || raf.filePointer + blockSize > raf.length()) break
                if (blockSize == 0) continue

                if (blockType == 4 && blockSize <= MAX_TAG_READ_BYTES) {
                    val payload = ByteArray(blockSize)
                    raf.readFully(payload)
                    return parseVorbisCommentLyrics(payload)
                } else {
                    raf.seek(raf.filePointer + blockSize)
                }
            }
        }
        return null
    }

    private fun parseVorbisCommentLyrics(data: ByteArray): Pair<String?, String?>? {
        var pos = 0
        fun readLeInt(): Int {
            if (pos + 4 > data.size) return -1
            val v = (data[pos].toInt() and 0xFF) or
                ((data[pos + 1].toInt() and 0xFF) shl 8) or
                ((data[pos + 2].toInt() and 0xFF) shl 16) or
                ((data[pos + 3].toInt() and 0xFF) shl 24)
            pos += 4
            return v
        }
        val vendorLen = readLeInt()
        if (vendorLen < 0 || pos + vendorLen > data.size) return null
        pos += vendorLen
        val count = readLeInt()
        if (count <= 0) return null

        var synced: String? = null
        var plain: String? = null
        repeat(count.coerceAtMost(512)) {
            val len = readLeInt()
            if (len < 0 || pos + len > data.size) return@repeat
            val comment = String(data, pos, len, StandardCharsets.UTF_8)
            pos += len
            val eqIdx = comment.indexOf('=')
            if (eqIdx > 0) {
                val key = comment.substring(0, eqIdx).trim().uppercase(Locale.ROOT)
                val value = comment.substring(eqIdx + 1).trim()
                if (value.isNotEmpty()) {
                    when (key) {
                        "LYRICS", "SYNCEDLYRICS" -> if (synced == null) synced = value
                        "UNSYNCEDLYRICS" -> if (plain == null) plain = value
                    }
                }
            }
        }
        return if (synced != null || plain != null) synced to (plain ?: synced) else null
    }

    private fun indexOfAscii(data: ByteArray, target: String, from: Int, to: Int): Int {
        val bytes = target.toByteArray(StandardCharsets.ISO_8859_1)
        for (i in from..(to - bytes.size)) {
            var match = true
            for (j in bytes.indices) {
                if (data[i + j] != bytes[j]) {
                    match = false
                    break
                }
            }
            if (match) return i
        }
        return -1
    }

    private fun id3Charset(encoding: Int): Charset = when (encoding) {
        1 -> StandardCharsets.UTF_16
        2 -> StandardCharsets.UTF_16BE
        3 -> StandardCharsets.UTF_8
        else -> StandardCharsets.ISO_8859_1
    }

    private fun findNullTerminator(data: ByteArray, start: Int, end: Int, encoding: Int): Int {
        val isTwoByte = encoding == 1 || encoding == 2
        var i = start
        if (isTwoByte) {
            while (i + 1 < end) {
                if (data[i] == 0.toByte() && data[i + 1] == 0.toByte()) return i + 2
                i += 2
            }
        } else {
            while (i < end) {
                if (data[i] == 0.toByte()) return i + 1
                i++
            }
        }
        return -1
    }

    private fun syncSafeInt(data: ByteArray, offset: Int): Int {
        if (offset + 4 > data.size) return 0
        return ((data[offset].toInt() and 0x7F) shl 21) or
            ((data[offset + 1].toInt() and 0x7F) shl 14) or
            ((data[offset + 2].toInt() and 0x7F) shl 7) or
            (data[offset + 3].toInt() and 0x7F)
    }

    private fun bigEndianInt(data: ByteArray, offset: Int): Int {
        if (offset + 4 > data.size) return 0
        return ((data[offset].toInt() and 0xFF) shl 24) or
            ((data[offset + 1].toInt() and 0xFF) shl 16) or
            ((data[offset + 2].toInt() and 0xFF) shl 8) or
            (data[offset + 3].toInt() and 0xFF)
    }

    // -------------------------------------------------------------------------
    // 6. Guaranteed Native Haptics (One UI OneShot fallback)
    // -------------------------------------------------------------------------

    private fun resolveVibrator(): Vibrator? = try {
        val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            appContext.getSystemService(VibratorManager::class.java)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            appContext.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
        if (vibrator?.hasVibrator() == true) vibrator else null
    } catch (_: Throwable) {
        null
    }

    private fun performHaptic(type: String, enabled: Boolean) {
        if (!enabled) return
        val isTick = type == "tick"
        try {
            val vibrator = resolveVibrator()
            if (vibrator != null) {
                val effectId = if (isTick) VibrationEffect.EFFECT_TICK else VibrationEffect.EFFECT_CLICK
                val durationMs = if (isTick) 10L else 16L
                val amplitude = if (vibrator.hasAmplitudeControl()) {
                    if (isTick) 110 else 140
                } else {
                    VibrationEffect.DEFAULT_AMPLITUDE
                }
                val effect = when {
                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.R -> {
                        if (vibrator.areAllEffectsSupported(effectId) == Vibrator.VIBRATION_EFFECT_SUPPORT_YES) {
                            VibrationEffect.createPredefined(effectId)
                        } else {
                            VibrationEffect.createOneShot(durationMs, amplitude)
                        }
                    }
                    Build.VERSION.SDK_INT == Build.VERSION_CODES.Q -> {
                        VibrationEffect.createPredefined(effectId)
                    }
                    else -> {
                        VibrationEffect.createOneShot(durationMs, amplitude)
                    }
                }
                vibrator.vibrate(effect)
            } else {
                val view = activity.window?.decorView
                view?.performHapticFeedback(
                    if (isTick) HapticFeedbackConstants.CLOCK_TICK else HapticFeedbackConstants.CONTEXT_CLICK
                )
            }
        } catch (_: Throwable) {
            // Gracefully ignore missing vibrator access
        }
    }

    // -------------------------------------------------------------------------
    // 7. Launcher Icon Switcher (ONLY VYRA Red & VYRA White)
    // -------------------------------------------------------------------------

    private fun aliasForIcon(icon: String): String =
        if (icon == ICON_ALT1) ALIAS_ALT1 else ALIAS_DEFAULT

    private fun applyAppIcon(selected: String): Boolean {
        val pm = appContext.packageManager
        val targetAlias = aliasForIcon(selected)
        return runCatching {
            val targetComp = ComponentName(appContext.packageName, targetAlias)
            if (pm.getComponentEnabledSetting(targetComp) != PackageManager.COMPONENT_ENABLED_STATE_ENABLED) {
                pm.setComponentEnabledSetting(
                    targetComp,
                    PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                    PackageManager.DONT_KILL_APP
                )
            }
            listOf(ALIAS_DEFAULT, ALIAS_ALT1).forEach { alias ->
                if (alias != targetAlias) {
                    val comp = ComponentName(appContext.packageName, alias)
                    if (pm.getComponentEnabledSetting(comp) != PackageManager.COMPONENT_ENABLED_STATE_DISABLED) {
                        pm.setComponentEnabledSetting(
                            comp,
                            PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                            PackageManager.DONT_KILL_APP
                        )
                    }
                }
            }
            true
        }.getOrDefault(false)
    }

    private fun getCurrentlyEnabledIcon(): String {
        val pm = appContext.packageManager
        val alt1State = runCatching {
            pm.getComponentEnabledSetting(ComponentName(appContext.packageName, ALIAS_ALT1))
        }.getOrDefault(PackageManager.COMPONENT_ENABLED_STATE_DEFAULT)
        return if (alt1State == PackageManager.COMPONENT_ENABLED_STATE_ENABLED) ICON_ALT1 else ICON_DEFAULT
    }

    private fun getMusicVolumeNormalized(): Float {
        val am = audioManager ?: return 0.5f
        val max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1)
        val cur = am.getStreamVolume(AudioManager.STREAM_MUSIC).coerceIn(0, max)
        return cur.toFloat() / max.toFloat()
    }

    private fun setMusicVolumeNormalized(value: Float) {
        val am = audioManager ?: return
        val max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1)
        val target = (value.coerceIn(0f, 1f) * max).toInt().coerceIn(0, max)
        runCatching {
            am.setStreamVolume(AudioManager.STREAM_MUSIC, target, 0)
        }
    }

    private fun openMediaOutputSwitcher(): Boolean {
        val candidates = listOf(
            Intent("com.android.systemui.action.LAUNCH_MEDIA_OUTPUT_DIALOG").apply {
                putExtra("extra_package_name", appContext.packageName)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            },
            Intent("com.android.settings.panel.action.MEDIA_OUTPUT").apply {
                putExtra("com.android.settings.panel.extra.PACKAGE_NAME", appContext.packageName)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            },
            Intent(Settings.Panel.ACTION_VOLUME).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            },
            Intent(Settings.ACTION_BLUETOOTH_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            },
            Intent(Settings.ACTION_SOUND_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
        )
        for (intent in candidates) {
            val started = runCatching {
                activity.startActivity(intent)
                true
            }.getOrDefault(false)
            if (started) return true
        }
        return false
    }

    private fun openBluetoothSettings(): Boolean {
        val candidates = listOf(
            Intent(Settings.ACTION_BLUETOOTH_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            },
            Intent(Settings.ACTION_SOUND_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
        )
        for (intent in candidates) {
            val started = runCatching {
                activity.startActivity(intent)
                true
            }.getOrDefault(false)
            if (started) return true
        }
        return false
    }

    @Suppress("DEPRECATION")
    private fun handlePickJsonBackup(result: MethodChannel.Result) {
        if (pendingBackupPick != null) {
            result.error("PICK_BUSY", "Backup picker already open.", null)
            return
        }
        pendingBackupPick = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/json", "text/plain"))
        }
        runCatching {
            activity.startActivityForResult(intent, REQUEST_CODE_PICK_BACKUP)
        }.onFailure { err ->
            pendingBackupPick = null
            result.error("PICK_FAILED", err.message ?: "Unable to open document picker", null)
        }
    }

    @Suppress("DEPRECATION")
    private fun handleExportBackupWithPicker(
        tempFilePath: String,
        suggestedFileName: String,
        result: MethodChannel.Result
    ) {
        if (pendingExportBackup != null) {
            runCatching { File(tempFilePath).delete() }
            result.success(mapOf("status" to "error", "message" to "Save dialog already open."))
            return
        }
        if (tempFilePath.isBlank() || !File(tempFilePath).exists()) {
            result.success(mapOf("status" to "error", "message" to "Backup temp file is missing."))
            return
        }
        pendingExportBackup = Triple(tempFilePath, suggestedFileName, result)
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/json"
            putExtra(Intent.EXTRA_TITLE, suggestedFileName)
        }
        runCatching {
            activity.startActivityForResult(intent, REQUEST_CODE_EXPORT_BACKUP)
        }.onFailure { err ->
            pendingExportBackup = null
            runCatching { File(tempFilePath).delete() }
            result.success(
                mapOf(
                    "status" to "error",
                    "message" to (err.message ?: "Unable to open Save dialog.")
                )
            )
        }
    }

    @Suppress("DEPRECATION")
    private fun handleImportBackupWithPicker(result: MethodChannel.Result) {
        if (pendingImportBackupFile != null) {
            result.success(mapOf("status" to "error", "message" to "File picker already open."))
            return
        }
        pendingImportBackupFile = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(
                Intent.EXTRA_MIME_TYPES,
                arrayOf("application/json", "text/plain", "application/octet-stream")
            )
        }
        runCatching {
            activity.startActivityForResult(intent, REQUEST_CODE_IMPORT_BACKUP_FILE)
        }.onFailure { err ->
            pendingImportBackupFile = null
            result.success(
                mapOf(
                    "status" to "error",
                    "message" to (err.message ?: "Unable to open file picker.")
                )
            )
        }
    }

    private fun resolveDisplayName(uri: Uri, fallback: String): String {
        return runCatching {
            appContext.contentResolver.query(
                uri,
                arrayOf(OpenableColumns.DISPLAY_NAME),
                null,
                null,
                null
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0) {
                        val name = cursor.getString(idx)?.trim()
                        if (!name.isNullOrEmpty()) return@use name
                    }
                }
                null
            }
        }.getOrNull() ?: fallback
    }

    @Suppress("DEPRECATION")
    private fun handlePickImageFile(prefix: String, result: MethodChannel.Result) {
        if (pendingImagePick != null) {
            result.error("PICK_BUSY", "Image picker already open.", null)
            return
        }
        pendingImagePick = prefix to result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "image/*"
        }
        runCatching {
            activity.startActivityForResult(intent, REQUEST_CODE_PICK_IMAGE)
        }.onFailure { err ->
            pendingImagePick = null
            result.error("PICK_FAILED", err.message ?: "Unable to open image picker", null)
        }
    }

    @Suppress("DEPRECATION")
    private fun handlePickLrcFile(result: MethodChannel.Result) {
        if (pendingTextPick != null) {
            result.error("PICK_BUSY", "LRC picker already open.", null)
            return
        }
        pendingTextPick = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
        }
        runCatching {
            activity.startActivityForResult(intent, REQUEST_CODE_PICK_LRC)
        }.onFailure { err ->
            pendingTextPick = null
            result.error("PICK_FAILED", err.message ?: "Unable to open file picker", null)
        }
    }

    @Suppress("DEPRECATION")
    private fun handlePickVideoFile(result: MethodChannel.Result) {
        if (pendingVideoPick != null) {
            result.error("PICK_BUSY", "Video picker already open.", null)
            return
        }
        pendingVideoPick = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "video/*"
        }
        runCatching {
            activity.startActivityForResult(intent, REQUEST_CODE_PICK_VIDEO)
        }.onFailure { err ->
            pendingVideoPick = null
            result.error("PICK_FAILED", err.message ?: "Unable to open video picker", null)
        }
    }

    @Suppress("DEPRECATION")
    private fun getAudioOutputDevicesInternal(): List<Map<String, Any?>> {
        val am = audioManager ?: return listOf(
            mapOf(
                "id" to -1,
                "name" to "Phone Speaker",
                "type" to "speaker",
                "isActive" to true,
                "status" to "Built-in"
            )
        )
        val devices = runCatching {
            am.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        }.getOrDefault(emptyArray())

        val seen = HashSet<String>()
        val externals = ArrayList<Map<String, Any?>>()
        var speakerId = -1

        val btA2dpOn = runCatching { am.isBluetoothA2dpOn }.getOrDefault(false)
        val wiredOn = runCatching { am.isWiredHeadsetOn }.getOrDefault(false)
        val activeCommId = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            runCatching { am.communicationDevice?.id }.getOrNull()
        } else null

        for (d in devices) {
            val (kind, fallbackName) = when (d.type) {
                AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> {
                    speakerId = d.id
                    continue
                }
                AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
                AudioDeviceInfo.TYPE_BLUETOOTH_SCO -> "bluetooth" to "Bluetooth Audio"
                AudioDeviceInfo.TYPE_BLE_HEADSET,
                AudioDeviceInfo.TYPE_BLE_SPEAKER -> "earbuds" to "Bluetooth Earbuds"
                AudioDeviceInfo.TYPE_HEARING_AID -> "hearing_aid" to "Hearing Aid"
                AudioDeviceInfo.TYPE_WIRED_HEADSET,
                AudioDeviceInfo.TYPE_WIRED_HEADPHONES -> "wired" to "Wired Headphones"
                AudioDeviceInfo.TYPE_USB_DEVICE,
                AudioDeviceInfo.TYPE_USB_HEADSET -> "usb" to "USB Audio"
                else -> continue
            }
            val rawName = runCatching { d.productName?.toString()?.trim() }.getOrNull()
            val label = rawName.takeUnless { it.isNullOrEmpty() } ?: fallbackName
            // Deduplicate A2DP + SCO pairs for the same Bluetooth device name
            val dedupKey = "${if (kind == "bluetooth" || kind == "earbuds") "bt" else kind}::${label.lowercase()}"
            if (!seen.add(dedupKey)) continue

            val isBtKind = kind == "bluetooth" || kind == "earbuds"
            val isWiredKind = kind == "wired" || kind == "usb"
            val deviceActive = (activeCommId != null && activeCommId == d.id) ||
                (isBtKind && btA2dpOn) ||
                (isWiredKind && wiredOn)

            externals.add(
                mapOf(
                    "id" to d.id,
                    "name" to label,
                    "type" to kind,
                    "isActive" to deviceActive,
                    "status" to if (deviceActive) "Connected · Active" else "Connected"
                )
            )
        }

        // If external devices are connected but Android flags reported none active,
        // promote the first BT/BLE/wired device as the active media route.
        val hasActiveExternal = externals.any { it["isActive"] == true }
        val normalizedExternals = if (externals.isNotEmpty() && !hasActiveExternal) {
            externals.mapIndexed { idx, entry ->
                if (idx == 0) {
                    entry.toMutableMap().apply {
                        this["isActive"] = true
                        this["status"] = "Connected · Active"
                    }
                } else entry
            }
        } else {
            externals
        }

        val results = ArrayList<Map<String, Any?>>(normalizedExternals.size + 1)
        results.addAll(normalizedExternals)
        val speakerActive = normalizedExternals.none { it["isActive"] == true }
        results.add(
            mapOf(
                "id" to speakerId,
                "name" to "Phone Speaker",
                "type" to "speaker",
                "isActive" to speakerActive,
                "status" to if (speakerActive) "Built-in · Active" else "Built-in"
            )
        )
        return results
    }

    private fun selectAudioOutputDeviceInternal(deviceId: Int): Boolean {
        val opened = openMediaOutputSwitcher()
        if (opened) return true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val am = audioManager ?: return false
            if (deviceId == -1) {
                runCatching { am.clearCommunicationDevice() }
                return true
            }
            val target = am.availableCommunicationDevices.firstOrNull { it.id == deviceId }
            if (target != null) {
                return runCatching { am.setCommunicationDevice(target) }.getOrDefault(false)
            }
        }
        return false
    }

    // -------------------------------------------------------------------------
    // 8. Native Android AudioFX Engine (Safe / Zero MediaServer Crashes)
    // -------------------------------------------------------------------------

    @Suppress("DEPRECATION")
    private fun attachAudioEffects(sessionId: Int): Boolean = synchronized(audioFxLock) {
        if (sessionId <= 0) return false
        if (sessionId == boundAudioSessionId && eqEffect != null) return true
        releaseAudioEffects()
        boundAudioSessionId = sessionId

        // Guarded lazy attach — never crash playback if a device rejects legacy AudioFX
        // or DynamicsProcessing. All DSP runs safely in-app inside VyraSpatialAudioProcessor.
        runCatching { eqEffect = Equalizer(0, sessionId) }
        runCatching { bassBoostEffect = BassBoost(0, sessionId) }
        runCatching { virtualizerEffect = Virtualizer(0, sessionId) }
        runCatching { reverbEffect = PresetReverb(0, sessionId) }
        runCatching { loudnessEffect = LoudnessEnhancer(sessionId) }
        return eqEffect != null || bassBoostEffect != null
    }

    private fun releaseAudioEffects() = synchronized(audioFxLock) {
        runCatching { eqEffect?.release() }; eqEffect = null
        runCatching { bassBoostEffect?.release() }; bassBoostEffect = null
        runCatching { virtualizerEffect?.release() }; virtualizerEffect = null
        runCatching { reverbEffect?.release() }; reverbEffect = null
        runCatching { loudnessEffect?.release() }; loudnessEffect = null
        runCatching { dynamicsEffect?.release() }; dynamicsEffect = null
        boundAudioSessionId = 0
    }

    @Suppress("DEPRECATION")
    private fun applyAudioEffects(args: Map<*, *>) {
        val master = (args["masterEnabled"] as? Boolean) ?: true
        val eqEnabled = master && ((args["eqEnabled"] as? Boolean) ?: false)
        val rawBands = (args["nineBands"] as? List<*>)
            ?.mapNotNull { (it as? Number)?.toFloat() }
            ?: List(9) { 0f }

        // Map 9 UI bands (63..16K Hz) onto available hardware Equalizer bands
        runCatching {
            val eq = eqEffect ?: return@runCatching
            eq.enabled = eqEnabled
            if (eqEnabled) {
                val numBands = eq.numberOfBands.toInt()
                val range = eq.bandLevelRange
                val minMb = range[0].toInt()
                val maxMb = range[1].toInt()
                val uiFreqs = intArrayOf(63, 125, 250, 500, 1000, 2000, 4000, 8000, 16000)
                for (b in 0 until numBands) {
                    val centerHz = eq.getCenterFreq(b.toShort()) / 1000
                    var bestIdx = 0
                    var bestDist = Int.MAX_VALUE
                    for (i in uiFreqs.indices) {
                        val d = abs(centerHz - uiFreqs[i])
                        if (d < bestDist) {
                            bestDist = d
                            bestIdx = i
                        }
                    }
                    val norm = rawBands.getOrElse(bestIdx) { 0f }.coerceIn(-1f, 1f)
                    val targetMb = (norm * maxMb).toInt().coerceIn(minMb, maxMb)
                    eq.setBandLevel(b.toShort(), targetMb.toShort())
                }
            }
        }

        val bassOn = master && ((args["bassBoostEnabled"] as? Boolean) ?: false)
        val bassStrength = ((args["bassBoostStrength"] as? Number)?.toInt() ?: 350).coerceIn(0, 1000)
        runCatching {
            bassBoostEffect?.let { bb ->
                bb.enabled = bassOn
                if (bassOn) bb.setStrength(bassStrength.toShort())
            }
        }

        val virtOn = master && ((args["virtualizerEnabled"] as? Boolean) ?: false)
        val virtStrength = ((args["virtualizerStrength"] as? Number)?.toInt() ?: 300).coerceIn(0, 1000)
        runCatching {
            virtualizerEffect?.let { v ->
                v.enabled = virtOn
                if (virtOn) v.setStrength(virtStrength.toShort())
            }
        }

        val reverbOn = master && ((args["reverbEnabled"] as? Boolean) ?: false)
        val reverbAmount = ((args["reverbAmount"] as? Number)?.toFloat() ?: 0f).coerceIn(0f, 1f)
        runCatching {
            reverbEffect?.let { rv ->
                rv.enabled = reverbOn && reverbAmount > 0.02f
                if (reverbOn) {
                    val preset = when {
                        reverbAmount < 0.25f -> PresetReverb.PRESET_SMALLROOM
                        reverbAmount < 0.50f -> PresetReverb.PRESET_MEDIUMROOM
                        reverbAmount < 0.75f -> PresetReverb.PRESET_LARGEHALL
                        else -> PresetReverb.PRESET_PLATE
                    }
                    rv.preset = preset
                }
            }
        }

        val volBoostOn = master && ((args["volumeBoostEnabled"] as? Boolean) ?: false)
        val volBoostStrength = ((args["volumeBoostStrength"] as? Number)?.toFloat() ?: 0.35f).coerceIn(0f, 1f)
        val normOn = master && ((args["normalizationEnabled"] as? Boolean) ?: false)
        runCatching {
            loudnessEffect?.let { le ->
                val gainMb = when {
                    volBoostOn -> (volBoostStrength * 900f).toInt()
                    normOn -> 200
                    else -> 0
                }
                le.enabled = gainMb > 0
                if (gainMb > 0) le.setTargetGain(gainMb)
            }
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val compOn = master && ((args["compressionEnabled"] as? Boolean) ?: false)
            val compStrength = ((args["compressionStrength"] as? Number)?.toFloat() ?: 0.35f).coerceIn(0f, 1f)
            runCatching {
                dynamicsEffect?.let { dp ->
                    dp.enabled = compOn || normOn
                    if (compOn || normOn) {
                        dp.setInputGainAllChannelsTo(if (normOn) 2.5f else 0f)
                        dp.setLimiterAllChannelsTo(
                            DynamicsProcessing.Limiter(
                                true, true, 0,
                                5f, 80f,
                                if (compOn) (2.0f + compStrength * 4.0f) else 2.5f,
                                -1.5f, 0f
                            )
                        )
                    }
                }
            }
        }
    }

    // -------------------------------------------------------------------------
    // 9. Zero-Permission Beat-Synced Audio Energy Envelope (MediaExtractor+Codec)
    // -------------------------------------------------------------------------

    private fun extractAudioEnergyEnvelopeInternal(
        songId: String,
        source: String,
        token: Int
    ): Map<String, Any>? {
        if (songId.isBlank() || source.isBlank()) return null
        if (activeEnvelopeToken.get() != token) return null
        energyCache.get(songId)?.let { return it }

        val extractor = MediaExtractor()
        var codec: MediaCodec? = null
        return try {
            if (activeEnvelopeToken.get() != token) return null
            if (source.startsWith("content://")) {
                extractor.setDataSource(appContext, Uri.parse(source), null)
            } else {
                extractor.setDataSource(source)
            }
            var trackIndex = -1
            var format: MediaFormat? = null
            for (i in 0 until extractor.trackCount) {
                val f = extractor.getTrackFormat(i)
                val mime = f.getString(MediaFormat.KEY_MIME).orEmpty()
                if (mime.startsWith("audio/")) {
                    trackIndex = i
                    format = f
                    break
                }
            }
            if (trackIndex < 0 || format == null) return null
            extractor.selectTrack(trackIndex)

            val mime = format.getString(MediaFormat.KEY_MIME) ?: return null
            val durationUs = if (format.containsKey(MediaFormat.KEY_DURATION)) {
                format.getLong(MediaFormat.KEY_DURATION)
            } else 0L
            val sampleRate = if (format.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            } else 44100
            val channels = if (format.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                format.getInteger(MediaFormat.KEY_CHANNEL_COUNT).coerceAtLeast(1)
            } else 2

            val binMs = 62 // ~16 bins per second
            val maxBins = 3200 // memory bound (~3.3 min @16Hz, scales cleanly)
            val effectiveBinMs = if (durationUs > 0L) {
                maxOf(binMs.toLong(), (durationUs / 1000L) / maxBins).toInt()
            } else binMs
            val samplesPerBin = ((sampleRate * effectiveBinMs) / 1000).coerceAtLeast(256)

            codec = MediaCodec.createDecoderByType(mime)
            codec.configure(format, null, null, 0)
            codec.start()

            val info = MediaCodec.BufferInfo()
            val bassList = ArrayList<Double>(512)
            val midList = ArrayList<Double>(512)
            val rmsList = ArrayList<Double>(512)

            var inputDone = false
            var outputDone = false
            var accSq = 0.0
            var accBassSq = 0.0
            var accDiffSq = 0.0
            var lowPass = 0.0
            var prevSample = 0.0
            var sampleCount = 0
            var decodedFrames = 0

            while (!outputDone && rmsList.size < maxBins && activeEnvelopeToken.get() == token) {
                if (!inputDone) {
                    val inIdx = codec.dequeueInputBuffer(5_000)
                    if (inIdx >= 0) {
                        val buf = codec.getInputBuffer(inIdx)
                        if (buf != null) {
                            val read = extractor.readSampleData(buf, 0)
                            if (read < 0) {
                                codec.queueInputBuffer(inIdx, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                                inputDone = true
                            } else {
                                codec.queueInputBuffer(inIdx, 0, read, extractor.sampleTime, 0)
                                extractor.advance()
                            }
                        }
                    }
                }

                val outIdx = codec.dequeueOutputBuffer(info, 5_000)
                if (outIdx >= 0) {
                    val outBuf = codec.getOutputBuffer(outIdx)
                    if (outBuf != null && info.size > 0) {
                        outBuf.order(ByteOrder.LITTLE_ENDIAN)
                        val shortBuf = outBuf.asShortBuffer()
                        val totalShorts = info.size / 2
                        // Decimate reading every 4th frame for ultra-fast decoding
                        val step = channels * 4
                        var i = 0
                        while (i < totalShorts) {
                            val s = shortBuf.get(i) / 32768.0
                            accSq += s * s
                            lowPass += 0.08 * (s - lowPass)
                            accBassSq += lowPass * lowPass
                            val diff = s - prevSample
                            accDiffSq += diff * diff
                            prevSample = s
                            sampleCount += 4
                            decodedFrames += 4
                            if (sampleCount >= samplesPerBin) {
                                val n = (sampleCount / 4).coerceAtLeast(1)
                                rmsList.add(sqrt(accSq / n).coerceIn(0.0, 1.0))
                                bassList.add(sqrt(accBassSq / n).coerceIn(0.0, 1.0))
                                midList.add(sqrt(accDiffSq / n).coerceIn(0.0, 1.0))
                                accSq = 0.0; accBassSq = 0.0; accDiffSq = 0.0
                                sampleCount = 0
                                if (rmsList.size >= maxBins) break
                            }
                            i += step
                        }
                    }
                    codec.releaseOutputBuffer(outIdx, false)
                    if ((info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                        outputDone = true
                    }
                } else if (outIdx == MediaCodec.INFO_TRY_AGAIN_LATER && decodedFrames > sampleRate * 240) {
                    break
                }
            }

            if (activeEnvelopeToken.get() != token || rmsList.isEmpty()) return null

            fun normalize(list: List<Double>): List<Double> {
                val peak = list.maxOrNull()?.coerceAtLeast(0.001) ?: 1.0
                return list.map { (it / peak).coerceIn(0.0, 1.0) }
            }

            val resultMap = mapOf<String, Any>(
                "binDurationMs" to effectiveBinMs,
                "bass" to normalize(bassList),
                "mid" to normalize(midList),
                "rms" to normalize(rmsList)
            )
            energyCache.put(songId, resultMap)
            resultMap
        } catch (_: Throwable) {
            null
        } finally {
            runCatching { codec?.stop() }
            runCatching { codec?.release() }
            runCatching { extractor.release() }
        }
    }

    private fun handleSaveImageToGallery(
        bytes: ByteArray?,
        fileName: String,
        result: MethodChannel.Result
    ) {
        if (bytes == null || bytes.isEmpty()) {
            result.success(mapOf("status" to "error", "message" to "Image data is empty."))
            return
        }
        val safeName = fileName.replace(Regex("""[\\/:*?"<>|]"""), "_")
            .let { if (it.endsWith(".png", ignoreCase = true)) it else "$it.png" }

        scope.launch(Dispatchers.IO) {
            val outcome = runCatching {
                val resolver = appContext.contentResolver
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    val values = ContentValues().apply {
                        put(MediaStore.Images.Media.DISPLAY_NAME, safeName)
                        put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                        put(
                            MediaStore.Images.Media.RELATIVE_PATH,
                            "${Environment.DIRECTORY_PICTURES}/VYRA"
                        )
                        put(MediaStore.Images.Media.IS_PENDING, 1)
                    }
                    val uri = resolver.insert(
                        MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                        values
                    ) ?: error("MediaStore failed to allocate image URI.")
                    try {
                        val stream = resolver.openOutputStream(uri)
                            ?: error("Unable to open gallery output stream.")
                        stream.use { out ->
                            out.write(bytes)
                            out.flush()
                        }
                        val publish = ContentValues().apply {
                            put(MediaStore.Images.Media.IS_PENDING, 0)
                        }
                        resolver.update(uri, publish, null, null)
                        mapOf(
                            "status" to "saved",
                            "path" to "Pictures/VYRA/$safeName"
                        )
                    } catch (err: Throwable) {
                        runCatching { resolver.delete(uri, null, null) }
                        throw err
                    }
                } else {
                    @Suppress("DEPRECATION")
                    val baseDir = Environment.getExternalStoragePublicDirectory(
                        Environment.DIRECTORY_PICTURES
                    )
                    val targetDir = File(baseDir, "VYRA")
                    if (!targetDir.exists() && !targetDir.mkdirs()) {
                        error("Unable to create Pictures/VYRA folder.")
                    }
                    val outFile = File(targetDir, safeName)
                    FileOutputStream(outFile).use { out ->
                        out.write(bytes)
                        out.flush()
                    }
                    MediaScannerConnection.scanFile(
                        appContext,
                        arrayOf(outFile.absolutePath),
                        arrayOf("image/png"),
                        null
                    )
                    mapOf(
                        "status" to "saved",
                        "path" to "Pictures/VYRA/$safeName"
                    )
                }
            }.getOrElse { err ->
                mapOf(
                    "status" to "error",
                    "message" to (err.message ?: "Failed to save image to Pictures/VYRA.")
                )
            }
            withContext(Dispatchers.Main) {
                result.success(outcome)
            }
        }
    }

    companion object {
        const val CHANNEL_NAME = "com.vyra.music/native"
        @Volatile
        var activeInstance: VyraNativeBridge? = null
            private set
        private const val REQUEST_CODE_DELETE_SONG = 4109
        private const val REQUEST_CODE_PICK_BACKUP = 4110
        private const val REQUEST_CODE_PICK_IMAGE = 4111
        private const val REQUEST_CODE_PICK_LRC = 4112
        private const val REQUEST_CODE_PICK_VIDEO = 4113
        private const val REQUEST_CODE_EXPORT_BACKUP = 4114
        private const val REQUEST_CODE_IMPORT_BACKUP_FILE = 4115

        private const val ARTWORK_CACHE_DIR_V2 = "artwork_cache_v2"
        private const val MAX_EMBEDDED_ART_BYTES = 10 * 1024 * 1024
        private val GENERIC_ALBUM_NAMES = setOf(
            "",
            "<unknown>",
            "unknown",
            "unknown album",
            "download",
            "downloads",
            "snaptube",
            "snaptube audio",
            "vidmate",
            "music",
            "audio",
            "songs",
            "whatsapp audio",
            "telegram",
            "telegram audio",
            "recordings",
            "call recordings",
            "voice recorder"
        )
        private const val MAX_TAG_READ_BYTES = 2 * 1024 * 1024
        private const val MAX_LYRICS_BYTES = 2L * 1024L * 1024L

        private const val ICON_DEFAULT = "default"
        private const val ICON_ALT1 = "alt1"
        private const val ALIAS_DEFAULT = "com.vyra.music.MainActivityDefault"
        private const val ALIAS_ALT1 = "com.vyra.music.MainActivityAlt1"

        private val KNOWN_AUDIO_EXTS = setOf("MP3", "M4A", "FLAC", "AAC", "OGG", "OPUS", "WAV", "WMA", "ALAC", "AIFF")
        private val RECORDING_KEYWORDS = listOf(
            "/recordings/",
            "/call recordings/",
            "/callrec/",
            "/voice recorder/",
            "/voice_notes/",
            "/whatsapp voice notes/",
            "/telegram audio/",
            "/record/",
            "audiorecorder"
        )
    }
}
