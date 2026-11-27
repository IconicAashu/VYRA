package com.vyra.music.ui.screens.nowplaying

import com.vyra.music.core.model.formatTimeMs
import org.junit.Assert.assertEquals
import org.junit.Test

class PlayerSeekMathTest {

    @Test
    fun `calculateSeekFraction clamps within 0 and 1 and guards non-positive widths`() {
        assertEquals(0f, calculateSeekFraction(50f, 0f), 0.0001f)
        assertEquals(0f, calculateSeekFraction(-25f, 200f), 0.0001f)
        assertEquals(0.5f, calculateSeekFraction(100f, 200f), 0.0001f)
        assertEquals(1f, calculateSeekFraction(260f, 200f), 0.0001f)
    }

    @Test
    fun `calculateSeekPositionMs scales duration accurately and handles empty durations`() {
        assertEquals(0L, calculateSeekPositionMs(0.5f, 0L))
        assertEquals(0L, calculateSeekPositionMs(-0.2f, 180_000L))
        assertEquals(90_000L, calculateSeekPositionMs(0.5f, 180_000L))
        assertEquals(180_000L, calculateSeekPositionMs(1.2f, 180_000L))
    }

    @Test
    fun `remaining time calculation is accurate and clamps to zero`() {
        // Normal case: 3 minutes 45 seconds remaining out of 4 minutes total
        val durationMs = 240_000L
        val positionMs = 15_000L
        val remainingMs = (durationMs - positionMs).coerceAtLeast(0L)
        assertEquals(225_000L, remainingMs)

        // Edge: position past duration clamps remaining to 0
        val overMs = (durationMs - 300_000L).coerceAtLeast(0L)
        assertEquals(0L, overMs)

        // Edge: exactly at the end
        val atEndMs = (durationMs - durationMs).coerceAtLeast(0L)
        assertEquals(0L, atEndMs)

        // formatTimeMs produces m:ss format
        val formatted = remainingMs.formatTimeMs()
        assertEquals("3:45", formatted)
    }

    @Test
    fun `progressFraction stays in 0 to 1 range for edge inputs`() {
        // Zero duration guard
        assertEquals(0f, calculateSeekFraction(0f, 0f), 0.0001f)
        // Large position still clamps to 1
        assertEquals(1f, calculateSeekFraction(999_999f, 400f), 0.0001f)
        // Negative offset clamps to 0
        assertEquals(0f, calculateSeekFraction(-1f, 400f), 0.0001f)
    }
}
