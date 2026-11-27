package com.vyra.music.data.remote

import com.vyra.music.BuildConfig
import com.vyra.music.core.model.OnlineLyricsResult
import com.vyra.music.domain.provider.OnlineLyricsProvider
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.util.Locale
import javax.inject.Inject
import javax.inject.Singleton
import kotlin.math.abs

/**
 * Public LRCLIB client (https://lrclib.net) using official REST search API.
 * Requires no API key or secret, identifies client via User-Agent, and returns
 * candidate results for manual user review instead of blindly auto-applying mismatches.
 */
@Singleton
class LrclibOnlineLyricsProvider @Inject constructor() : OnlineLyricsProvider {

    override suspend fun searchLyrics(
        title: String,
        artist: String,
        album: String?,
        durationSec: Int?
    ): Result<List<OnlineLyricsResult>> = withContext(Dispatchers.IO) {
        runCatching {
            val cleanTitle = cleanTrackMetadata(title)
            val cleanArtist = cleanArtistMetadata(artist)
            require(cleanTitle.isNotBlank()) { "Track title is required for online lyrics search." }

            val params = buildList {
                add("track_name=${encode(cleanTitle)}")
                if (cleanArtist.isNotBlank() && !cleanArtist.equals("Unknown Artist", ignoreCase = true)) {
                    add("artist_name=${encode(cleanArtist)}")
                }
                if (!album.isNullOrBlank() && !album.equals("Unknown Album", ignoreCase = true)) {
                    add("album_name=${encode(album.trim())}")
                }
            }.joinToString("&")

            val url = URL("https://lrclib.net/api/search?$params")
            val connection = (url.openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 10_000
                readTimeout = 10_000
                setRequestProperty("User-Agent", "VYRA/${BuildConfig.VERSION_NAME} (https://github.com/IconicAashu)")
                setRequestProperty("Accept", "application/json")
            }

            try {
                val status = connection.responseCode
                if (status !in 200..299) {
                    error("Lyrics service returned HTTP $status")
                }
                val body = connection.inputStream.bufferedReader().use { it.readText() }
                parseAndRankResults(
                    rawJson = body,
                    targetTitle = cleanTitle,
                    targetArtist = cleanArtist,
                    targetDurationSec = durationSec
                )
            } finally {
                connection.disconnect()
            }
        }
    }

    internal fun parseAndRankResults(
        rawJson: String,
        targetTitle: String,
        targetArtist: String,
        targetDurationSec: Int?
    ): List<OnlineLyricsResult> {
        val objects = parseFlatJsonArray(rawJson)
        val candidates = mutableListOf<OnlineLyricsResult>()
        objects.forEachIndexed { i, obj ->
            val synced = obj["syncedLyrics"]?.takeIf { it.isNotBlank() }
            val plain = obj["plainLyrics"]?.takeIf { it.isNotBlank() }
            val instrumental = obj["instrumental"]?.toBooleanStrictOrNull() ?: false
            if (synced == null && plain == null && !instrumental) return@forEachIndexed

            val trackName = obj["trackName"]?.trim().orEmpty()
            val artistName = obj["artistName"]?.trim().orEmpty()
            if (trackName.isBlank()) return@forEachIndexed

            val duration = obj["duration"]?.toDoubleOrNull()?.takeIf { it > 0 }?.toInt()

            candidates += OnlineLyricsResult(
                id = obj["id"]?.takeIf { it.isNotBlank() } ?: i.toString(),
                trackName = trackName,
                artistName = artistName.ifBlank { "Unknown Artist" },
                albumName = obj["albumName"]?.takeIf { it.isNotBlank() },
                durationSec = duration,
                syncedLyrics = synced,
                plainLyrics = plain,
                isInstrumental = instrumental,
                provider = "LRCLIB"
            )
        }

        val normTitle = normalizeForMatch(targetTitle)
        val normArtist = normalizeForMatch(targetArtist)

        return candidates
            .filter { cand ->
                val cTitle = normalizeForMatch(cand.trackName)
                val titleMatch = cTitle == normTitle || cTitle.contains(normTitle) || normTitle.contains(cTitle)
                val artistMatch = if (normArtist.isBlank() || normArtist == "unknown artist") {
                    true
                } else {
                    val cArtist = normalizeForMatch(cand.artistName)
                    cArtist == normArtist || cArtist.contains(normArtist) || normArtist.contains(cArtist)
                }
                titleMatch && artistMatch
            }
            .sortedByDescending { cand ->
                var score = 0
                if (cand.hasSynced) score += 40
                if (normalizeForMatch(cand.trackName) == normTitle) score += 30
                if (normArtist.isNotBlank() && normalizeForMatch(cand.artistName) == normArtist) score += 30
                if (targetDurationSec != null && cand.durationSec != null) {
                    val diff = abs(targetDurationSec - cand.durationSec)
                    score += when {
                        diff <= 2 -> 25
                        diff <= 5 -> 15
                        diff <= 12 -> 5
                        else -> -15
                    }
                }
                score
            }
            .take(15)
    }

    private fun cleanTrackMetadata(raw: String): String =
        raw.replace(Regex("""\s*\((?:feat\.|ft\.|official|audio|lyrics|slowed|reverb).*?\)""", RegexOption.IGNORE_CASE), "")
            .replace(Regex("""\s*\[.*?]"""), "")
            .trim()

    private fun cleanArtistMetadata(raw: String): String =
        raw.split(",", "&", "feat.", "ft.", ignoreCase = true)
            .firstOrNull()
            ?.trim()
            .orEmpty()

    private fun normalizeForMatch(text: String): String =
        text.lowercase(Locale.ROOT)
            .replace(Regex("""[^a-z0-9\s]"""), " ")
            .replace(Regex("""\s+"""), " ")
            .trim()

    private fun encode(value: String): String = URLEncoder.encode(value, "UTF-8")

    private fun parseFlatJsonArray(raw: String): List<Map<String, String?>> {
        val result = mutableListOf<Map<String, String?>>()
        var i = 0
        val n = raw.length
        fun skipWs() {
            while (i < n && raw[i].isWhitespace()) i++
        }
        fun readString(): String {
            i++ // skip opening '"'
            val sb = StringBuilder()
            while (i < n) {
                val c = raw[i++]
                when (c) {
                    '"' -> return sb.toString()
                    '\\' -> if (i < n) {
                        when (val esc = raw[i++]) {
                            '"', '\\', '/' -> sb.append(esc)
                            'b' -> sb.append('\b')
                            'f' -> sb.append('\u000C')
                            'n' -> sb.append('\n')
                            'r' -> sb.append('\r')
                            't' -> sb.append('\t')
                            'u' -> if (i + 4 <= n) {
                                val code = raw.substring(i, i + 4).toIntOrNull(16)
                                if (code != null) sb.append(code.toChar())
                                i += 4
                            }
                            else -> sb.append(esc)
                        }
                    }
                    else -> sb.append(c)
                }
            }
            return sb.toString()
        }
        fun skipNested() {
            var depth = 0
            while (i < n) {
                when (raw[i]) {
                    '"' -> readString()
                    '{', '[' -> { depth++; i++ }
                    '}', ']' -> { depth--; i++; if (depth <= 0) return }
                    else -> i++
                }
            }
        }
        skipWs()
        if (i >= n || raw[i] != '[') return result
        i++
        while (i < n) {
            skipWs()
            if (i < n && raw[i] == ']') break
            if (i < n && raw[i] == ',') { i++; continue }
            if (i < n && raw[i] == '{') {
                i++
                val map = mutableMapOf<String, String?>()
                while (i < n) {
                    skipWs()
                    if (i < n && raw[i] == '}') { i++; break }
                    if (i < n && raw[i] == ',') { i++; continue }
                    if (i >= n || raw[i] != '"') { i++; continue }
                    val key = readString()
                    skipWs()
                    if (i < n && raw[i] == ':') i++
                    skipWs()
                    val value: String? = when {
                        i >= n -> null
                        raw[i] == '"' -> readString()
                        raw[i] == '{' || raw[i] == '[' -> { skipNested(); null }
                        else -> {
                            val start = i
                            while (i < n && raw[i] != ',' && raw[i] != '}' && !raw[i].isWhitespace()) i++
                            val token = raw.substring(start, i)
                            if (token == "null") null else token
                        }
                    }
                    map[key] = value
                }
                result += map
            } else {
                i++
            }
        }
        return result
    }
}
