package com.vyra.music.core.model

import androidx.annotation.DrawableRes

enum class RepeatMode {
    OFF, ALL, ONE
}

enum class ArtworkStyle(val title: String, val subtitle: String) {
    ROUNDED("Rounded Artwork", "Framed square cover with clean spacing"),
    IMMERSIVE("Immersive Artwork", "Edge-to-edge blended artwork")
}

enum class LibrarySortOption(val label: String) {
    TITLE_ASC("Title (A–Z)"),
    ARTIST_ASC("Artist (A–Z)"),
    DATE_ADDED_DESC("Recently Added"),
    DURATION_DESC("Longest First"),
    MOST_PLAYED("Most Played")
}

enum class LibraryRowType(val defaultTitle: String) {
    PLAYLISTS("Playlists"),
    ARTISTS("Artists"),
    ALBUMS("Albums"),
    SONGS("Songs"),
    GENRES("Genres"),
    COMPOSERS("Composers"),
    DOWNLOADED("Downloaded"),
    RECENTLY_ADDED("Recently Added"),
    FAVORITES("Favorites")
}

data class LibraryRowConfig(
    val type: LibraryRowType,
    val isVisible: Boolean = true
)

data class Song(
    val id: String,
    val title: String,
    val artist: String,
    val artistId: String = "",
    val albumArtist: String = "",
    val album: String = "",
    val albumId: String = "",
    val genre: String = "",
    val composer: String = "",
    val year: Int = 0,
    val folderName: String = "",
    val folderPath: String = "",
    val durationSeconds: Int = 0,
    val sizeBytes: Long = 0L,
    val dateAddedSeconds: Long = 0L,
    val trackNumber: Int = 0,
    val discNumber: Int = 1,
    val bitrateKbps: Int = 0,
    val sampleRateHz: Int = 0,
    val mimeType: String = "",
    val isVideo: Boolean = false,
    val contentUri: String = "",
    val filePath: String = "",
    val artworkUrl: String? = null,
    @DrawableRes val fallbackArtworkRes: Int? = null,
    val isFavorite: Boolean = false,
    val playCount: Int = 0
) {
    val formattedDuration: String
        get() {
            val mins = durationSeconds / 60
            val secs = durationSeconds % 60
            return "$mins:${secs.toString().padStart(2, '0')}"
        }
}

data class Playlist(
    val id: String,
    val title: String,
    val subtitle: String = "",
    val artworkUrl: String? = null,
    @DrawableRes val fallbackArtworkRes: Int? = null,
    val songs: List<Song> = emptyList(),
    val isUserCreated: Boolean = false,
    val overlayTextDark: Boolean = false
)

data class Album(
    val id: String,
    val title: String,
    val artist: String,
    val artistId: String = "",
    val releaseYear: String = "",
    val genre: String = "",
    val artworkUrl: String? = null,
    @DrawableRes val fallbackArtworkRes: Int? = null,
    val tracks: List<Song> = emptyList(),
    val isSaved: Boolean = false
)

data class Artist(
    val id: String,
    val name: String,
    val description: String = "",
    val artworkUrl: String? = null,
    @DrawableRes val fallbackArtworkRes: Int? = null,
    val monthlyListeners: String = "",
    val isFollowed: Boolean = false,
    val popularSongs: List<Song> = emptyList(),
    val albums: List<Album> = emptyList(),
    val relatedArtists: List<ArtistSummary> = emptyList()
)

data class ArtistSummary(
    val id: String,
    val name: String,
    val artworkUrl: String? = null,
    @DrawableRes val fallbackArtworkRes: Int? = null
)

data class FolderSummary(
    val name: String,
    val path: String,
    val songs: List<Song>
)

data class GenreSummary(
    val name: String,
    val songs: List<Song>
)

data class ComposerSummary(
    val name: String,
    val songs: List<Song>
)

data class SmartMix(
    val id: String,
    val title: String,
    val subtitle: String,
    val accentHex: Long,
    val songs: List<Song>
)

data class StorageStats(
    val totalTracks: Int = 0,
    val totalAlbums: Int = 0,
    val totalArtists: Int = 0,
    val totalPlaylists: Int = 0,
    val totalSizeBytes: Long = 0L
)

data class LyricsLine(
    val timestampMs: Long? = null,
    val text: String
)

data class LyricsData(
    val songId: String,
    val isSynced: Boolean,
    val lines: List<LyricsLine>,
    val provider: String = "Local"
)

data class OnlineLyricsResult(
    val id: String,
    val trackName: String,
    val artistName: String,
    val albumName: String? = null,
    val durationSec: Int? = null,
    val syncedLyrics: String? = null,
    val plainLyrics: String? = null,
    val isInstrumental: Boolean = false,
    val provider: String = "LRCLIB"
) {
    val hasSynced: Boolean get() = !syncedLyrics.isNullOrBlank()
    val hasPlain: Boolean get() = !plainLyrics.isNullOrBlank()
}

data class PlaybackUiState(
    val currentSong: Song? = null,
    val queue: List<Song> = emptyList(),
    val currentIndex: Int = -1,
    val isPlaying: Boolean = false,
    val isBuffering: Boolean = false,
    val positionMs: Long = 0L,
    val durationMs: Long = 0L,
    val isShuffleEnabled: Boolean = false,
    val repeatMode: RepeatMode = RepeatMode.OFF,
    val playbackSpeed: Float = 1.0f,
    val sleepTimerRemainingMs: Long? = null,
    val errorMessage: String? = null
) {
    val progressFraction: Float
        get() = if (durationMs > 0L) (positionMs.toFloat() / durationMs.toFloat()).coerceIn(0f, 1f) else 0f
}
