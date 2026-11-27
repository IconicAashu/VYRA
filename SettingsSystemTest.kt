package com.vyra.music.ui.screens.settings

import com.vyra.music.core.model.ArtworkStyle
import com.vyra.music.navigation.VyraRoute
import com.vyra.music.theme.AccentColorPreset
import com.vyra.music.theme.DarkVyraColors
import com.vyra.music.theme.LightVyraColors
import com.vyra.music.theme.ThemeMode
import com.vyra.music.theme.withAccent
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class SettingsSystemTest {

    @Test
    fun `all six accent color presets apply cleanly in light and dark themes`() {
        assertEquals(6, AccentColorPreset.entries.size)
        AccentColorPreset.entries.forEach { preset ->
            val light = LightVyraColors.withAccent(preset)
            val dark = DarkVyraColors.withAccent(preset)
            assertEquals(preset.lightAccent, light.primary)
            assertEquals(preset.darkAccent, dark.primary)
            assertEquals(preset.lightPillFill, light.dockActivePillLavender)
            assertEquals(preset.darkPillFill, dark.dockActivePillLavender)
        }
    }

    @Test
    fun `theme mode and artwork style expose expected options`() {
        assertEquals(listOf(ThemeMode.SYSTEM, ThemeMode.LIGHT, ThemeMode.DARK), ThemeMode.entries)
        assertEquals(listOf(ArtworkStyle.ROUNDED, ArtworkStyle.IMMERSIVE), ArtworkStyle.entries)
    }

    @Test
    fun `confirmed developer and support constants match specification`() {
        assertEquals("Aashu Kumar", VyraDeveloperInfo.DEVELOPER_NAME)
        assertEquals("aashu@hilmail.co", VyraDeveloperInfo.DEVELOPER_EMAIL)
        assertEquals("https://github.com/IconicAashu", VyraDeveloperInfo.GITHUB_PROFILE_URL)
        assertEquals("https://t.me/VCDevlopement", VyraDeveloperInfo.TELEGRAM_URL)
        assertEquals("Aashu Kumar", VyraDeveloperInfo.UPI_PAYEE_NAME)
        assertEquals("iconic-aashu@ybl", VyraDeveloperInfo.UPI_ID)
        assertNull(VyraDeveloperInfo.PROJECT_REPO_URL)
    }

    @Test
    fun `all settings subpage routes are distinct`() {
        val routes = listOf(
            VyraRoute.Settings.route,
            VyraRoute.SettingsPersonalization.route,
            VyraRoute.SettingsPlaybackLyrics.route,
            VyraRoute.SettingsAppExperience.route,
            VyraRoute.SettingsAbout.route,
            VyraRoute.SettingsAppearance.route,
            VyraRoute.SettingsAccentColor.route,
            VyraRoute.SettingsArtworkStyle.route,
            VyraRoute.SettingsWelcome.route,
            VyraRoute.SettingsAboutApp.route,
            VyraRoute.SettingsAboutDeveloper.route,
            VyraRoute.SettingsSupport.route,
            VyraRoute.SettingsPlayback.route,
            VyraRoute.SettingsLibrary.route
        )
        assertEquals(routes.size, routes.toSet().size)
        assertTrue(routes.all { it.startsWith("settings") })
    }
}
