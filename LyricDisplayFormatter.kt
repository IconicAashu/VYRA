package com.vyra.music.ui.screens.lyrics

import com.vyra.music.core.model.LyricsLine

data class VisualLyricGroup(
    val sourceLineIndex: Int,
    val text: String,
    val timestampMs: Long?
)

/**
 * Splits long lyric lines into balanced 3-4 word visual phrase groups without
 * altering wording, punctuation, or inventing inaccurate word-level timestamps.
 * All groups from a line share [sourceLineIndex] and the original [timestampMs].
 */
fun formatLyricsIntoVisualGroups(
    lines: List<LyricsLine>,
    maxWordsPerGroup: Int = 4
): List<VisualLyricGroup> {
    if (lines.isEmpty()) return emptyList()
    val groups = mutableListOf<VisualLyricGroup>()
    lines.forEachIndexed { lineIndex, line ->
        val trimmed = line.text.trim()
        if (trimmed.isEmpty()) return@forEachIndexed
        val words = trimmed.split(Regex("\\s+")).filter { it.isNotEmpty() }
        if (words.size <= maxWordsPerGroup) {
            groups += VisualLyricGroup(
                sourceLineIndex = lineIndex,
                text = words.joinToString(" "),
                timestampMs = line.timestampMs
            )
            return@forEachIndexed
        }

        var cursor = 0
        while (cursor < words.size) {
            val remaining = words.size - cursor
            val takeCount = when {
                remaining <= maxWordsPerGroup -> remaining
                remaining == 5 -> 3
                remaining == 6 -> 3
                else -> {
                    // Prefer breaking on natural punctuation at word 3 or 4 if available
                    val lastChar = words[cursor + 2].lastOrNull()
                    val thirdEndsPunct = lastChar != null && lastChar in charArrayOf(',', ';', '.', '!', '?', ')')
                    if (thirdEndsPunct) 3 else 4
                }
            }
            val chunk = words.subList(cursor, cursor + takeCount).joinToString(" ")
            groups += VisualLyricGroup(
                sourceLineIndex = lineIndex,
                text = chunk,
                timestampMs = line.timestampMs
            )
            cursor += takeCount
        }
    }
    return groups
}
