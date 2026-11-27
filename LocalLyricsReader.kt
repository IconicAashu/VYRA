package com.vyra.music.data.local

import android.content.Context
import android.net.Uri
import com.vyra.music.core.model.LyricsData
import com.vyra.music.core.model.OnlineLyricsResult
import com.vyra.music.core.model.Song
import com.vyra.music.domain.provider.LyricsProvider
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File
import java.security.MessageDigest
import java.util.Locale
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class LocalLyricsReader @Inject constructor(
    @ApplicationContext private val context: Context
) : LyricsProvider {

    private fun lyricsCacheDir(): File {
        val dir = File(context.filesDir, "lyrics")
        if (!dir.exists()) dir.mkdirs()
        return dir
    }

    private fun importedLyricsFile(songId: String): File {
        val safeId = songId.replace(Regex("[^a-zA-Z0-9._-]"), "_")
        return File(lyricsCacheDir(), "$safeId.lrc")
    }

    /**
     * Secondary stable metadata cache key so renamed/moved files can still reuse
     * cached lyrics without matching a different track.
     */
    private fun metadataCacheFile(song: Song): File {
        val normTitle = song.title.trim().lowercase(Locale.ROOT)
        val normArtist = song.artist.trim().lowercase(Locale.ROOT)
        val durationBucket = (song.durationSeconds / 2) * 2
        val rawKey = "$normTitle|$normArtist|$durationBucket"
        val digest = MessageDigest.getInstance("SHA-256")
            .digest(rawKey.toByteArray())
            .take(12)
            .joinToString("") { "%02x".format(it) }
        return File(lyricsCacheDir(), "meta_$digest.lrc")
    }

    override suspend fun getLyrics(song: Song): Result<LyricsData> = withContext(Dispatchers.IO) {
        // 1. Cached or imported lyrics by song ID
        readCachedFile(importedLyricsFile(song.id), song.id, "Cached / Imported")
            ?.let { return@withContext Result.success(it) }

        // 2. Cached or imported lyrics by stable metadata key (survives file rename/move)
        readCachedFile(metadataCacheFile(song), song.id, "Cached Lyrics")
            ?.let { return@withContext Result.success(it) }

        // 3. Embedded audio file tags (ID3 USLT/SYLT, MP4 ©lyr)
        if (song.filePath.isNotBlank()) {
            val embedded = EmbeddedLyricsExtractor.extract(song.filePath)
            if (embedded != null) {
                val parsed = LrcParser.parse(
                    songId = song.id,
                    syncedLyrics = embedded.syncedLrc ?: embedded.plainText,
                    plainLyrics = embedded.plainText,
                    provider = "Embedded Tag"
                )
                if (parsed != null) return@withContext Result.success(parsed)
            }

            // 4. Local .lrc sidecar file next to audio file
            val audioFile = File(song.filePath)
            val parentDir = audioFile.parentFile
            if (parentDir != null) {
                val baseName = audioFile.nameWithoutExtension
                val lrcFile = File(parentDir, "$baseName.lrc")
                if (lrcFile.exists() && lrcFile.canRead()) {
                    val rawText = runCatching { lrcFile.readText() }.getOrNull()
                    val parsed = LrcParser.parse(
                        songId = song.id,
                        syncedLyrics = rawText,
                        plainLyrics = rawText,
                        provider = "Local LRC"
                    )
                    if (parsed != null) return@withContext Result.success(parsed)
                }

                // 5. Local .txt sidecar file (unsynchronized)
                val txtFile = File(parentDir, "$baseName.txt")
                if (txtFile.exists() && txtFile.canRead()) {
                    val rawText = runCatching { txtFile.readText() }.getOrNull()
                    val parsed = LrcParser.parse(
                        songId = song.id,
                        syncedLyrics = null,
                        plainLyrics = rawText,
                        provider = "Local Text"
                    )
                    if (parsed != null) return@withContext Result.success(parsed)
                }
            }
        }
        Result.failure(NoSuchElementException("No local lyrics found for ${song.title}"))
    }

    private fun readCachedFile(file: File, songId: String, defaultProvider: String): LyricsData? {
        if (!file.exists() || !file.canRead()) return null
        val rawText = runCatching { file.readText() }.getOrNull()?.takeIf { it.isNotBlank() } ?: return null
        val lines = rawText.lines()
        val provider = if (lines.firstOrNull()?.startsWith("#VYRA_PROVIDER:") == true) {
            lines.first().removePrefix("#VYRA_PROVIDER:").trim().ifBlank { defaultProvider }
        } else {
            defaultProvider
        }
        val cleanBody = if (lines.firstOrNull()?.startsWith("#VYRA_PROVIDER:") == true) {
            lines.drop(1).joinToString("\n")
        } else {
            rawText
        }
        return LrcParser.parse(
            songId = songId,
            syncedLyrics = cleanBody,
            plainLyrics = cleanBody,
            provider = provider
        )
    }

    suspend fun importLrcFromUri(song: Song, uri: Uri): Result<LyricsData> = withContext(Dispatchers.IO) {
        runCatching {
            val rawText = context.contentResolver.openInputStream(uri)?.use { stream ->
                stream.bufferedReader().readText()
            }?.takeIf { it.isNotBlank() }
                ?: error("Selected lyrics file is empty or unreadable.")

            val parsed = LrcParser.parse(
                songId = song.id,
                syncedLyrics = rawText,
                plainLyrics = rawText,
                provider = "Imported LRC"
            ) ?: error("Could not parse lyrics from selected file.")

            val payload = "#VYRA_PROVIDER:Imported LRC\n$rawText"
            importedLyricsFile(song.id).writeText(payload)
            metadataCacheFile(song).writeText(payload)
            parsed
        }
    }

    suspend fun cacheOnlineResult(song: Song, result: OnlineLyricsResult): Result<LyricsData> =
        withContext(Dispatchers.IO) {
            runCatching {
                val rawBody = result.syncedLyrics ?: result.plainLyrics
                    ?: error("Selected online result has no lyrics text.")
                val parsed = LrcParser.parse(
                    songId = song.id,
                    syncedLyrics = result.syncedLyrics,
                    plainLyrics = result.plainLyrics,
                    provider = result.provider
                ) ?: error("Could not parse selected online lyrics.")

                val payload = "#VYRA_PROVIDER:${result.provider}\n$rawBody"
                importedLyricsFile(song.id).writeText(payload)
                metadataCacheFile(song).writeText(payload)
                parsed
            }
        }

    suspend fun clearAllCachedLyrics(): Unit = withContext(Dispatchers.IO) {
        lyricsCacheDir().listFiles()?.forEach { file ->
            runCatching { file.delete() }
        }
    }
}
