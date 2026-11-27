package com.vyra.music.data.local

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class LrcParserTest {

    @Test
    fun `parses synced LRC timestamps accurately and sorts lines`() {
        val rawLrc = """
            [00:14.73] All we know
            [00:16.69] Left untold
            [01:02.50] The skyline reminds us
        """.trimIndent()

        val result = LrcParser.parse(
            songId = "track-1",
            syncedLyrics = rawLrc,
            plainLyrics = null,
            provider = "Local"
        )

        assertNotNull(result)
        assertTrue(result!!.isSynced)
        assertEquals(3, result.lines.size)
        assertEquals(14_730L, result.lines[0].timestampMs)
        assertEquals("All we know", result.lines[0].text)
        assertEquals(16_690L, result.lines[1].timestampMs)
        assertEquals(62_500L, result.lines[2].timestampMs)
    }

    @Test
    fun `falls back to plain lyrics when synced lyrics absent`() {
        val result = LrcParser.parse(
            songId = "track-2",
            syncedLyrics = null,
            plainLyrics = "Line one\n\nLine two",
            provider = "Local"
        )

        assertNotNull(result)
        assertFalse(result!!.isSynced)
        assertEquals(2, result.lines.size)
        assertNull(result.lines[0].timestampMs)
        assertEquals("Line one", result.lines[0].text)
        assertEquals("Line two", result.lines[1].text)
    }

    @Test
    fun `returns null when both synced and plain lyrics are empty`() {
        val result = LrcParser.parse(
            songId = "track-3",
            syncedLyrics = "   ",
            plainLyrics = "",
            provider = "Local"
        )
        assertNull(result)
    }
}
