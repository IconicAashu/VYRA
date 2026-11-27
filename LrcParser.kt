package com.vyra.music.data.local

import com.vyra.music.core.model.LyricsData
import com.vyra.music.core.model.LyricsLine

object LrcParser {
    private val timestampRegex = Regex("""\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?]""")
    private val offsetRegex = Regex("""^\[offset:\s*([+-]?\d+)\s*]$""", RegexOption.IGNORE_CASE)
    private val metadataTagRegex = Regex("""^\[[a-zA-Z]+:.*]$""")
    private val inlineWordTagRegex = Regex("""<\d{1,3}:\d{2}(?:[.:]\d{1,3})?>""")

    fun parse(
        songId: String,
        syncedLyrics: String?,
        plainLyrics: String?,
        provider: String = "Local"
    ): LyricsData? {
        if (!syncedLyrics.isNullOrBlank()) {
            var offsetMs = 0L
            val parsedLines = mutableListOf<LyricsLine>()

            syncedLyrics.lines().forEach { rawLine ->
                val trimmed = rawLine.trim()
                if (trimmed.isEmpty()) return@forEach

                val offsetMatch = offsetRegex.matchEntire(trimmed)
                if (offsetMatch != null) {
                    offsetMs = (offsetMatch.groupValues[1].toLongOrNull() ?: 0L).coerceIn(-15_000L, 15_000L)
                    return@forEach
                }

                val matches = timestampRegex.findAll(trimmed).toList()
                if (matches.isEmpty()) {
                    // Ignore non-timestamp metadata lines like [ti:...], [ar:...], [al:...]
                    if (metadataTagRegex.matches(trimmed)) return@forEach
                    return@forEach
                }

                val lyricText = inlineWordTagRegex
                    .replace(timestampRegex.replace(trimmed, ""), "")
                    .trim()
                if (lyricText.isEmpty()) return@forEach

                matches.forEach { match ->
                    val minutes = match.groupValues[1].toLongOrNull() ?: return@forEach
                    val seconds = match.groupValues[2].toLongOrNull() ?: return@forEach
                    if (seconds >= 60L) return@forEach
                    val millisStr = match.groupValues[3]
                    val millis = when (millisStr.length) {
                        0 -> 0L
                        1 -> (millisStr.toLongOrNull() ?: 0L) * 100L
                        2 -> (millisStr.toLongOrNull() ?: 0L) * 10L
                        else -> millisStr.take(3).toLongOrNull() ?: 0L
                    }
                    val timestampMs = ((minutes * 60L + seconds) * 1000L + millis - offsetMs).coerceAtLeast(0L)
                    parsedLines += LyricsLine(timestampMs = timestampMs, text = lyricText)
                }
            }

            if (parsedLines.isNotEmpty()) {
                return LyricsData(
                    songId = songId,
                    isSynced = true,
                    lines = parsedLines.sortedBy { it.timestampMs ?: 0L },
                    provider = provider
                )
            }
        }

        if (!plainLyrics.isNullOrBlank()) {
            val lines = plainLyrics.lines()
                .map { inlineWordTagRegex.replace(timestampRegex.replace(it, ""), "").trim() }
                .filter { it.isNotEmpty() && !metadataTagRegex.matches(it) }
                .map { LyricsLine(timestampMs = null, text = it) }
            if (lines.isNotEmpty()) {
                return LyricsData(
                    songId = songId,
                    isSynced = false,
                    lines = lines,
                    provider = provider
                )
            }
        }

        return null
    }
}
