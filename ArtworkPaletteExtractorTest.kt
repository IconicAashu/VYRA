package com.vyra.music.ui.components

import androidx.compose.ui.graphics.Color
import com.vyra.music.theme.DarkVyraColors
import com.vyra.music.theme.LightVyraColors
import org.junit.Assert.assertTrue
import org.junit.Test

class ArtworkPaletteExtractorTest {

    @Test
    fun `light mode dynamic background stays bright and restrained for dark text contrast`() {
        val neonSeed = Color(0xFFFF0055)
        val adapted = adaptSeedToThemeBackground(
            seed = neonSeed,
            baseBackground = LightVyraColors.background,
            isDarkTheme = false
        )
        val luminance = (0.299f * adapted.red + 0.587f * adapted.green + 0.114f * adapted.blue)
        assertTrue("Expected bright light background luminance >= 0.72, was $luminance", luminance >= 0.72f)
    }

    @Test
    fun `dark mode dynamic background stays deep and restrained for white text contrast`() {
        val brightSeed = Color(0xFF00FFAA)
        val adapted = adaptSeedToThemeBackground(
            seed = brightSeed,
            baseBackground = DarkVyraColors.background,
            isDarkTheme = true
        )
        val luminance = (0.299f * adapted.red + 0.587f * adapted.green + 0.114f * adapted.blue)
        assertTrue("Expected dark background luminance <= 0.25, was $luminance", luminance <= 0.25f)
    }
}
