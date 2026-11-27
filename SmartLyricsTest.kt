package com.vyra.music.data.local

import com.vyra.music.core.model.LyricsLine
import com.vyra.music.data.remote.LrclibOnlineLyricsProvider
import com.vyra.music.ui.screens.lyrics.formatLyricsIntoVisualGroups
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.charset.StandardCharsets

class SmartLyricsTest {

    @Test
    fun `embedded lyrics extractor reads ID3v2_3 USLT frame without modifying file`() {
        val tempFile = File.createTempFile("vyra_test_", ".mp3")
        try {
            val lyricsBody = "[00:05.00]Hello VYRA\n[00:10.00]Synced line"
            val framePayload = ByteArrayOutputStream().apply {
                write(3) // UTF-8
                write("eng".toByteArray(StandardCharsets.ISO_8859_1))
                write(0) // empty content descriptor null-terminator
                write(lyricsBody.toByteArray(StandardCharsets.UTF_8))
            }.toByteArray()

            val tagSize = 10 + framePayload.size
            val tagBytes = ByteArrayOutputStream().apply {
                write("ID3".toByteArray(StandardCharsets.ISO_8859_1))
                write(3) // v2.3
                write(0)
                write(0) // flags
                // sync-safe tag size
                write((tagSize shr 21) and 0x7F)
                write((tagSize shr 14) and 0x7F)
                write((tagSize shr 7) and 0x7F)
                write(tagSize and 0x7F)
                // USLT frame header
                write("USLT".toByteArray(StandardCharsets.ISO_8859_1))
                write((framePayload.size shr 24) and 0xFF)
                write((framePayload.size shr 16) and 0xFF)
                write((framePayload.size shr 8) and 0xFF)
                write(framePayload.size and 0xFF)
                write(0)
                write(0)
                write(framePayload)
            }.toByteArray()

            tempFile.writeBytes(tagBytes)
            val beforeLastModified = tempFile.lastModified()

            val extracted = EmbeddedLyricsExtractor.extract(tempFile.absolutePath)
            assertNotNull(extracted)
            assertTrue(extracted!!.plainText!!.contains("Hello VYRA"))
            assertEquals(beforeLastModified, tempFile.lastModified())
        } finally {
            tempFile.delete()
        }
    }

    @Test
    fun `embedded lyrics extractor returns null for missing file`() {
        assertNull(EmbeddedLyricsExtractor.extract("non_existent_track_12345.mp3"))
    }

    @Test
    fun `lrclib parser filters unrelated tracks and prioritizes synced match`() {
        val provider = LrclibOnlineLyricsProvider()
        val json = """
            [
              {
                "id": 101,
                "trackName": "Completely Different Song",
                "artistName": "Other Artist",
                "duration": 200,
                "syncedLyrics": "[00:01.00]Wrong song",
                "plainLyrics": "Wrong song",
                "instrumental": false
              },
              {
                "id": 102,
                "trackName": "Midnight Echo",
                "artistName": "Aashu",
                "duration": 180,
                "syncedLyrics": null,
                "plainLyrics": "Plain lyrics only",
                "instrumental": false
              },
              {
                "id": 103,
                "trackName": "Midnight Echo",
                "artistName": "Aashu",
                "duration": 181,
                "syncedLyrics": "[00:04.00]Midnight Echo line",
                "plainLyrics": "Midnight Echo line",
                "instrumental": false
              }
            ]
        """.trimIndent()

        val results = provider.parseAndRankResults(
            rawJson = json,
            targetTitle = "Midnight Echo",
            targetArtist = "Aashu",
            targetDurationSec = 180
        )

        assertEquals(2, results.size)
        assertEquals("103", results.first().id)
        assertTrue(results.first().hasSynced)
    }

    @Test
    fun `lrc parser handles colon centiseconds, offset tag, inline word tags and invalid seconds`() {
        val rawLrc = """
            [ti:Sample Track]
            [offset:500]
            [00:10:50] First <00:10.75>line
            [00:05.00][00:20.00] Repeated chorus
            [00:75.00] Invalid seconds ignored
        """.trimIndent()

        val parsed = LrcParser.parse(
            songId = "s1",
            syncedLyrics = rawLrc,
            plainLyrics = null,
            provider = "Local LRC"
        )

        assertNotNull(parsed)
        assertTrue(parsed!!.isSynced)
        assertEquals(3, parsed.lines.size)
        assertEquals(4_500L, parsed.lines[0].timestampMs)
        assertEquals("Repeated chorus", parsed.lines[0].text)
        assertEquals(10_000L, parsed.lines[1].timestampMs)
        assertEquals("First line", parsed.lines[1].text)
        assertEquals(19_500L, parsed.lines[2].timestampMs)
    }

    @Test
    fun `visual lyric formatter splits long lines into 3 to 4 word groups preserving timestamps`() {
        val groups = formatLyricsIntoVisualGroups(
            lines = listOf(
                LyricsLine(timestampMs = 12_000L, text = "Walking down the quiet midnight street alone"),
                LyricsLine(timestampMs = 18_500L, text = "Stay right here")
            )
        )

        assertEquals(3, groups.size)
        assertEquals(0, groups[0].sourceLineIndex)
        assertEquals(12_000L, groups[0].timestampMs)
        assertEquals("Walking down the quiet", groups[0].text)
        assertEquals(0, groups[1].sourceLineIndex)
        assertEquals(12_000L, groups[1].timestampMs)
        assertEquals("midnight street alone", groups[1].text)
        assertEquals(1, groups[2].sourceLineIndex)
        assertEquals(18_500L, groups[2].timestampMs)
        assertEquals("Stay right here", groups[2].text)
    }
}
