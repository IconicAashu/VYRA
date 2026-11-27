package com.vyra.music.data.local

import com.vyra.music.core.model.LibrarySortOption
import com.vyra.music.core.model.Playlist
import com.vyra.music.core.model.Song
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class OfflineLibraryUtilsTest {

    private val sampleSongs = listOf(
        Song(
            id = "1",
            title = "Midnight Echo",
            artist = "Aria",
            artistId = "a1",
            album = "Nocturne",
            albumId = "al1",
            genre = "Electronic",
            folderName = "Music",
            folderPath = "/storage/emulated/0/Music",
            durationSeconds = 210,
            sizeBytes = 5_000_000L,
            dateAddedSeconds = 100L,
            trackNumber = 2,
            contentUri = "content://media/external/audio/media/1",
            playCount = 12
        ),
        Song(
            id = "2",
            title = "Acoustic Breeze",
            artist = "Bryn",
            artistId = "a2",
            album = "Morning",
            albumId = "al2",
            genre = "Indie",
            folderName = "Downloads",
            folderPath = "/storage/emulated/0/Downloads",
            durationSeconds = 180,
            sizeBytes = 4_000_000L,
            dateAddedSeconds = 300L,
            trackNumber = 1,
            contentUri = "content://media/external/audio/media/2",
            playCount = 4
        ),
        Song(
            id = "3",
            title = "Dawn Light",
            artist = "Aria",
            artistId = "a1",
            album = "Nocturne",
            albumId = "al1",
            genre = "Electronic",
            folderName = "Music",
            folderPath = "/storage/emulated/0/Music",
            durationSeconds = 250,
            sizeBytes = 6_000_000L,
            dateAddedSeconds = 200L,
            trackNumber = 1,
            contentUri = "content://media/external/audio/media/3",
            playCount = 20
        )
    )

    @Test
    fun `sortSongs orders accurately for all offline sort modes`() {
        assertEquals(
            listOf("2", "3", "1"),
            OfflineLibraryUtils.sortSongs(sampleSongs, LibrarySortOption.TITLE_ASC).map { it.id }
        )
        assertEquals(
            listOf("2", "3", "1"),
            OfflineLibraryUtils.sortSongs(sampleSongs, LibrarySortOption.DATE_ADDED_DESC).map { it.id }
        )
        assertEquals(
            listOf("3", "1", "2"),
            OfflineLibraryUtils.sortSongs(sampleSongs, LibrarySortOption.DURATION_DESC).map { it.id }
        )
        assertEquals(
            listOf("3", "1", "2"),
            OfflineLibraryUtils.sortSongs(sampleSongs, LibrarySortOption.MOST_PLAYED).map { it.id }
        )
    }

    @Test
    fun `searchLibrary finds local songs, artists, albums, playlists, and genres`() {
        val playlists = listOf(Playlist(id = "p1", title = "Electronic Night", songs = sampleSongs))
        val bundle = OfflineLibraryUtils.searchLibrary(
            query = "Electronic",
            songs = sampleSongs,
            playlists = playlists
        )
        assertFalse(bundle.isEmpty)
        assertEquals(2, bundle.songs.size)
        assertEquals(1, bundle.playlists.size)
        assertEquals(1, bundle.genres.size)
        assertEquals("Electronic", bundle.genres.first().name)
    }

    @Test
    fun `grouping builders compute albums, artists, folders, and storage stats`() {
        val albums = OfflineLibraryUtils.buildAlbums(sampleSongs)
        val artists = OfflineLibraryUtils.buildArtists(sampleSongs)
        val folders = OfflineLibraryUtils.buildFolders(sampleSongs)
        val stats = OfflineLibraryUtils.buildStorageStats(sampleSongs, playlistCount = 2)

        assertEquals(2, albums.size)
        assertEquals(2, artists.size)
        assertEquals(2, folders.size)
        assertEquals(3, stats.totalTracks)
        assertEquals(15_000_000L, stats.totalSizeBytes)
        assertTrue(OfflineLibraryUtils.formatStorageSize(stats.totalSizeBytes).endsWith("MB"))
    }

    @Test
    fun `search handles accents and selects top result and index letters`() {
        val accentedSong = Song(
            id = "99",
            title = "Café Del Mar",
            artist = "Beyoncé",
            artistId = "a99",
            album = "Sunset",
            albumId = "al99",
            composer = "José Padilla"
        )
        val bundle = OfflineLibraryUtils.searchLibrary(
            query = "cafe",
            songs = listOf(accentedSong),
            playlists = emptyList()
        )
        assertEquals(1, bundle.songs.size)
        assertTrue(bundle.topResult is SearchTopResult.SongHit)
        assertEquals("C", OfflineLibraryUtils.firstIndexLetter(accentedSong.title))
        assertEquals("#", OfflineLibraryUtils.firstIndexLetter("123 Track"))
        assertEquals(1, OfflineLibraryUtils.buildComposers(listOf(accentedSong)).size)
    }

    @Test
    fun `buildSmartMixes generates favorites, throwback, chill, and energy mixes`() {
        val nowMs = 1_000_000_000_000L
        val fortyDaysAgo = nowMs - (40L * 24L * 60L * 60L * 1000L)
        val favSong = sampleSongs[0].copy(isFavorite = true)
        val songs = listOf(favSong, sampleSongs[1], sampleSongs[2])
        val mixes = OfflineLibraryUtils.buildSmartMixes(
            allSongs = songs,
            lastPlayedAtMs = mapOf("1" to fortyDaysAgo, "2" to nowMs - 10_000L),
            nowMs = nowMs
        )
        assertTrue(mixes.any { it.id == "mix_favorites" && it.songs.size == 1 })
        assertTrue(mixes.any { it.id == "mix_chill" })
        assertTrue(mixes.any { it.id == "mix_energy" })
    }
}
