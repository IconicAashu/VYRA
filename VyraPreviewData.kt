package com.vyra.music.ui.components

import com.vyra.music.R
import com.vyra.music.core.model.Album
import com.vyra.music.core.model.Artist
import com.vyra.music.core.model.ArtistSummary
import com.vyra.music.core.model.LyricsData
import com.vyra.music.core.model.LyricsLine
import com.vyra.music.core.model.Playlist
import com.vyra.music.core.model.Song

/**
 * Preview-only sample catalog used exclusively for Jetpack Compose @Preview
 * annotations and initial Phase 2 UI layout verification.
 */
object VyraPreviewData {
    val sampleSongs = listOf(
        Song(
            id = "sample-1",
            title = "April",
            artist = "Fiersa Besari",
            artistId = "artist-1",
            album = "Konspirasi Alam Semesta",
            albumId = "album-1",
            durationSeconds = 264,
            fallbackArtworkRes = R.drawable.cover_acoustic
        ),
        Song(
            id = "sample-2",
            title = "Different World (feat. CORSAK)",
            artist = "Alan Walker, K-391 & Sofia Carson",
            artistId = "artist-2",
            album = "Different World",
            albumId = "album-2",
            durationSeconds = 166,
            fallbackArtworkRes = R.drawable.cover_midnight,
            isFavorite = true
        ),
        Song(
            id = "sample-3",
            title = "My Boo",
            artist = "Usher, Alicia Keys",
            artistId = "artist-3",
            album = "Confessions",
            albumId = "album-3",
            durationSeconds = 223,
            fallbackArtworkRes = R.drawable.cover_stay_cool
        ),
        Song(
            id = "sample-4",
            title = "Sunlit Echoes",
            artist = "Lana Del Rey",
            artistId = "artist-4",
            album = "Ocean Blvd",
            albumId = "album-4",
            durationSeconds = 205,
            fallbackArtworkRes = R.drawable.cover_happiness
        )
    )

    val samplePlaylists = listOf(
        Playlist(
            id = "pl-happiness",
            title = "Happiness",
            subtitle = "Feel-good upbeat tracks",
            fallbackArtworkRes = R.drawable.cover_happiness,
            songs = sampleSongs
        ),
        Playlist(
            id = "pl-stay-cool",
            title = "Stay Cool",
            subtitle = "Chill electronic & lo-fi",
            fallbackArtworkRes = R.drawable.cover_stay_cool,
            songs = sampleSongs.reversed(),
            overlayTextDark = true
        ),
        Playlist(
            id = "pl-acoustic",
            title = "Acoustic",
            subtitle = "Warm unplugged sessions",
            fallbackArtworkRes = R.drawable.cover_acoustic,
            songs = sampleSongs,
            overlayTextDark = true
        )
    )

    val sampleLyrics = LyricsData(
        songId = "sample-2",
        isSynced = true,
        lines = listOf(
            LyricsLine(0L, "We've been chasing our demons down"),
            LyricsLine(15000L, "an empty road"),
            LyricsLine(30000L, "Been watching our castle turning into"),
            LyricsLine(45000L, "dust"),
            LyricsLine(60000L, "Escaping our shadows just to end up"),
            LyricsLine(75000L, "here, once more"),
            LyricsLine(90000L, "And we both know"),
            LyricsLine(105000L, "This is not the world we had in mind"),
            LyricsLine(120000L, "But we got time"),
            LyricsLine(135000L, "We are stuck on answers we can't find"),
            LyricsLine(150000L, "But we got time")
        )
    )

    val sampleArtist = Artist(
        id = "artist-2",
        name = "Alan Walker",
        description = "Norwegian electronic DJ and record producer known for atmospheric synth leads and melodic dance anthems.",
        fallbackArtworkRes = R.drawable.cover_midnight,
        monthlyListeners = "34.2M monthly listeners",
        popularSongs = sampleSongs,
        albums = listOf(
            Album(
                id = "album-2",
                title = "Different World",
                artist = "Alan Walker",
                artistId = "artist-2",
                releaseYear = "2018",
                fallbackArtworkRes = R.drawable.cover_midnight,
                tracks = sampleSongs
            )
        ),
        relatedArtists = listOf(
            ArtistSummary("artist-1", "K-391", fallbackArtworkRes = R.drawable.cover_stay_cool),
            ArtistSummary("artist-3", "Sofia Carson", fallbackArtworkRes = R.drawable.cover_happiness),
            ArtistSummary("artist-4", "Martin Garrix", fallbackArtworkRes = R.drawable.cover_acoustic)
        )
    )
}
