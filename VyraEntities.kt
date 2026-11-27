package com.vyra.music.database

import androidx.room.Entity
import androidx.room.PrimaryKey
import com.vyra.music.core.model.Album
import com.vyra.music.core.model.Song

@Entity(tableName = "favorite_songs")
data class FavoriteSongEntity(
    @PrimaryKey val songId: String,
    val title: String,
    val artist: String,
    val artistId: String,
    val album: String,
    val albumId: String,
    val durationSeconds: Int,
    val artworkUrl: String?,
    val contentUri: String = "",
    val folderName: String = "",
    val genre: String = "",
    val sizeBytes: Long = 0L,
    val addedAtMs: Long
) {
    fun toSong() = Song(
        id = songId,
        title = title,
        artist = artist,
        artistId = artistId,
        album = album,
        albumId = albumId,
        genre = genre,
        folderName = folderName,
        durationSeconds = durationSeconds,
        sizeBytes = sizeBytes,
        contentUri = contentUri,
        artworkUrl = artworkUrl,
        isFavorite = true
    )
}

@Entity(tableName = "recent_songs")
data class RecentSongEntity(
    @PrimaryKey val songId: String,
    val title: String,
    val artist: String,
    val artistId: String,
    val album: String,
    val albumId: String,
    val durationSeconds: Int,
    val artworkUrl: String?,
    val contentUri: String = "",
    val folderName: String = "",
    val genre: String = "",
    val sizeBytes: Long = 0L,
    val playedAtMs: Long,
    val playCount: Int = 1
) {
    fun toSong(isFavorite: Boolean = false) = Song(
        id = songId,
        title = title,
        artist = artist,
        artistId = artistId,
        album = album,
        albumId = albumId,
        genre = genre,
        folderName = folderName,
        durationSeconds = durationSeconds,
        sizeBytes = sizeBytes,
        contentUri = contentUri,
        artworkUrl = artworkUrl,
        isFavorite = isFavorite,
        playCount = playCount
    )
}

@Entity(tableName = "user_playlists")
data class PlaylistEntity(
    @PrimaryKey val playlistId: String,
    val title: String,
    val subtitle: String,
    val artworkUrl: String?,
    val createdAtMs: Long
)

@Entity(
    tableName = "playlist_songs",
    primaryKeys = ["playlistId", "songId"]
)
data class PlaylistSongEntity(
    val playlistId: String,
    val songId: String,
    val title: String,
    val artist: String,
    val artistId: String,
    val album: String,
    val albumId: String,
    val durationSeconds: Int,
    val artworkUrl: String?,
    val contentUri: String = "",
    val folderName: String = "",
    val genre: String = "",
    val sizeBytes: Long = 0L,
    val addedAtMs: Long
) {
    fun toSong(isFavorite: Boolean = false) = Song(
        id = songId,
        title = title,
        artist = artist,
        artistId = artistId,
        album = album,
        albumId = albumId,
        genre = genre,
        folderName = folderName,
        durationSeconds = durationSeconds,
        sizeBytes = sizeBytes,
        contentUri = contentUri,
        artworkUrl = artworkUrl,
        isFavorite = isFavorite
    )
}

@Entity(tableName = "saved_albums")
data class SavedAlbumEntity(
    @PrimaryKey val albumId: String,
    val title: String,
    val artist: String,
    val artistId: String,
    val releaseYear: String,
    val artworkUrl: String?,
    val savedAtMs: Long
) {
    fun toAlbum() = Album(
        id = albumId,
        title = title,
        artist = artist,
        artistId = artistId,
        releaseYear = releaseYear,
        artworkUrl = artworkUrl,
        isSaved = true
    )
}

@Entity(tableName = "search_history")
data class SearchHistoryEntity(
    @PrimaryKey val query: String,
    val searchedAtMs: Long
)

@Entity(tableName = "local_tracks")
data class LocalTrackEntity(
    @PrimaryKey val songId: String,
    val title: String,
    val artist: String,
    val artistId: String,
    val albumArtist: String = "",
    val album: String,
    val albumId: String,
    val genre: String,
    val composer: String = "",
    val year: Int = 0,
    val folderName: String,
    val folderPath: String,
    val durationSeconds: Int,
    val sizeBytes: Long,
    val dateAddedSeconds: Long,
    val trackNumber: Int,
    val discNumber: Int = 1,
    val bitrateKbps: Int = 0,
    val sampleRateHz: Int = 0,
    val mimeType: String = "",
    val isVideo: Boolean = false,
    val contentUri: String,
    val filePath: String,
    val artworkUrl: String?,
    val isTagEdited: Boolean = false
) {
    fun toSong(isFavorite: Boolean = false, playCount: Int = 0) = Song(
        id = songId,
        title = title,
        artist = artist,
        artistId = artistId,
        albumArtist = albumArtist,
        album = album,
        albumId = albumId,
        genre = genre,
        composer = composer,
        year = year,
        folderName = folderName,
        folderPath = folderPath,
        durationSeconds = durationSeconds,
        sizeBytes = sizeBytes,
        dateAddedSeconds = dateAddedSeconds,
        trackNumber = trackNumber,
        discNumber = discNumber,
        bitrateKbps = bitrateKbps,
        sampleRateHz = sampleRateHz,
        mimeType = mimeType,
        isVideo = isVideo,
        contentUri = contentUri,
        filePath = filePath,
        artworkUrl = artworkUrl,
        isFavorite = isFavorite,
        playCount = playCount
    )
}

@Entity(tableName = "pinned_songs")
data class PinnedSongEntity(
    @PrimaryKey val songId: String,
    val title: String,
    val artist: String,
    val artistId: String,
    val album: String,
    val albumId: String,
    val durationSeconds: Int,
    val artworkUrl: String?,
    val contentUri: String = "",
    val folderName: String = "",
    val genre: String = "",
    val sizeBytes: Long = 0L,
    val pinnedAtMs: Long
) {
    fun toSong(isFavorite: Boolean = false) = Song(
        id = songId,
        title = title,
        artist = artist,
        artistId = artistId,
        album = album,
        albumId = albumId,
        genre = genre,
        folderName = folderName,
        durationSeconds = durationSeconds,
        sizeBytes = sizeBytes,
        contentUri = contentUri,
        artworkUrl = artworkUrl,
        isFavorite = isFavorite
    )
}
