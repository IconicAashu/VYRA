package com.vyra.music.ui.components

import com.vyra.music.navigation.VyraRoute
import com.vyra.music.theme.VyraMotion
import com.vyra.music.theme.VyraSpacingTokens
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class FloatingDockTest {

    @Test
    fun `dock has exactly four VIORA-style destinations in expected order`() {
        val entries = VyraDockDestination.entries
        assertEquals(4, entries.size)
        assertEquals(VyraRoute.ListenNow.route, entries[0].route)
        assertEquals("Home", entries[0].label)
        assertEquals(VyraRoute.Songs.route, entries[1].route)
        assertEquals("Songs", entries[1].label)
        assertEquals(VyraRoute.Playlists.route, entries[2].route)
        assertEquals("Playlists", entries[2].label)
        assertEquals(VyraRoute.Settings.route, entries[3].route)
        assertEquals("Settings", entries[3].label)
    }

    @Test
    fun `fromRoute returns null for non-dock destinations`() {
        assertNull(VyraDockDestination.fromRoute(VyraRoute.NowPlaying.route))
        assertNull(VyraDockDestination.fromRoute(VyraRoute.Lyrics.route))
        assertNull(VyraDockDestination.fromRoute(VyraRoute.Search.route))
        assertNull(VyraDockDestination.fromRoute(VyraRoute.ArtistDetails.route))
        assertNull(VyraDockDestination.fromRoute(VyraRoute.AlbumDetails.route))
    }

    @Test
    fun `viora dock proportions and motion tokens match spec`() {
        val spacing = VyraSpacingTokens()
        assertEquals(60f, spacing.dockHeight.value, 0.01f)
        assertEquals(360f, spacing.dockMaxWidth.value, 0.01f)
        assertEquals(24f, spacing.dockIconSize.value, 0.01f)
        assertEquals(1f, spacing.dockBorderWidth.value, 0.01f)
        assertEquals(240, VyraMotion.dockVioraDurationMs)
        val dockFootprint = spacing.dockHeight + spacing.dockBottomPadding
        assertTrue(spacing.dockBottomClearance > dockFootprint)
        assertTrue(spacing.dockWithMiniPlayerClearance > spacing.dockBottomClearance + spacing.miniPlayerHeight)
        assertTrue(VyraMotion.tabSlideEnterDurationMs in 180..280)
        assertTrue(VyraMotion.tabSlideDistanceFraction in 0.10f..0.35f)
    }
}
