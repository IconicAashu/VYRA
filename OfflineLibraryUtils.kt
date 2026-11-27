package com.vyra.music.data.local

import com.vyra.music.core.model.Album
import com.vyra.music.core.model.Artist
import com.vyra.music.core.model.ArtistSummary
import com.vyra.music.core.model.ComposerSummary
import com.vyra.music.core.model.FolderSummary
import com.vyra.music.core.model.GenreSummary
import com.vyra.music.core.model.LibrarySortOption
import com.vyra.music.core.model.Playlist
import com.vyra.music.core.model.SmartMix
import com.vyra.music.core.model.Song
import com.vyra.music.core.model.StorageStats
import java.text.Normalizer
import java.util.Locale

sealed interface SearchTopResult {
    data class SongHit(val song: Song) : SearchTopResult
    data class ArtistHit(val artist: ArtistSummary) : SearchTopResult
    data class AlbumHit(val album: Album) : SearchTopResult
    data class PlaylistHit(val playlist: Playlist) : SearchTopResult
}

data class OfflineSearchBundle(
    val topResult: SearchTopResult? = null,
    val songs: List<Song> = emptyList(),
    val artists: List<ArtistSummary> = emptyList(),
    val albums: List<Album> = emptyList(),
    val playlists: List<Playlist> = emptyList(),
    val genres: List<GenreSummary> = emptyList()
) {
    val isEmpty: Boolean
        get() = topResult == null &&
            songs.isEmpty() &&
            artists.isEmpty() &&
            albums.isEmpty() &&
            playlists.isEmpty() &&
            genres.isEmpty()
}

object OfflineLibraryUtils {

    private val combiningMarksRegex = Regex("\\p{InCombiningDiacriticalMarks}+")

    fun normalizeForSearch(text: String): String {
        if (text.isBlank()) return ""
        val decomposed = Normalizer.normalize(text, Normalizer.Form.NFD)
        return combiningMarksRegex.replace(decomposed, "").lowercase(Locale.ROOT).trim()
    }

    fun matchesQuery(candidate: String, normalizedQuery: String): Boolean {
        if (normalizedQuery.isEmpty()) return false
        return normalizeForSearch(candidate).contains(normalizedQuery)
    }

    fun firstIndexLetter(label: String): String {
        val first = normalizeForSearch(label).firstOrNull()?.uppercaseChar() ?: return "#"
        return if (first in 'A'..'Z') first.toString() else "#"
    }

    fun sortSongs(songs: List<Song>, sort: LibrarySortOption): List<Song> = when (sort) {
        LibrarySortOption.TITLE_ASC -> songs.sortedBy { normalizeForSearch(it.title) }
        LibrarySortOption.ARTIST_ASC -> songs.sortedWith(
            compareBy<Song> { normalizeForSearch(it.artist) }
                .thenBy { normalizeForSearch(it.album) }
                .thenBy { it.discNumber }
                .thenBy { it.trackNumber }
                .thenBy { normalizeForSearch(it.title) }
        )
        LibrarySortOption.DATE_ADDED_DESC -> songs.sortedByDescending { it.dateAddedSeconds }
        LibrarySortOption.DURATION_DESC -> songs.sortedByDescending { it.durationSeconds }
        LibrarySortOption.MOST_PLAYED -> songs.sortedWith(
            compareByDescending<Song> { it.playCount }
                .thenBy { normalizeForSearch(it.title) }
        )
    }

    fun buildAlbums(songs: List<Song>, savedAlbumIds: Set<String> = emptySet()): List<Album> =
        songs.groupBy { it.albumId.ifBlank { it.album.ifBlank { "Unknown Album" } } }
            .map { (albumKey, tracks) ->
                val sortedTracks = tracks.sortedWith(
                    compareBy<Song> { it.discNumber }
                        .thenBy { if (it.trackNumber > 0) it.trackNumber else Int.MAX_VALUE }
                        .thenBy { normalizeForSearch(it.title) }
                )
                val first = sortedTracks.first()
                val distinctArtists = sortedTracks.map { it.artist }.distinct()
                val resolvedAlbumArtist = first.albumArtist.ifBlank {
                    if (distinctArtists.size > 1) "Various Artists" else first.artist.ifBlank { "Unknown Artist" }
                }
                val yearVal = sortedTracks.firstNotNullOfOrNull { it.year.takeIf { y -> y > 0 } }
                val genreVal = sortedTracks.firstNotNullOfOrNull { it.genre.takeIf { g -> g.isNotBlank() } }.orEmpty()
                Album(
                    id = albumKey,
                    title = first.album.ifBlank { "Unknown Album" },
                    artist = resolvedAlbumArtist,
                    artistId = first.artistId,
                    releaseYear = yearVal?.toString().orEmpty(),
                    genre = genreVal,
                    artworkUrl = sortedTracks.firstNotNullOfOrNull { it.artworkUrl },
                    tracks = sortedTracks,
                    isSaved = albumKey in savedAlbumIds
                )
            }
            .sortedBy { normalizeForSearch(it.title) }

    fun buildArtists(songs: List<Song>): List<ArtistSummary> =
        songs.groupBy { it.artistId.ifBlank { it.artist.ifBlank { "Unknown Artist" } } }
            .map { (artistKey, tracks) ->
                val first = tracks.first()
                ArtistSummary(
                    id = artistKey,
                    name = first.artist.ifBlank { "Unknown Artist" },
                    artworkUrl = tracks.firstNotNullOfOrNull { it.artworkUrl }
                )
            }
            .sortedBy { normalizeForSearch(it.name) }

    fun buildArtistDetails(
        artistId: String,
        nameHint: String,
        songs: List<Song>,
        savedAlbumIds: Set<String> = emptySet()
    ): Artist? {
        val artistSongs = songs.filter {
            it.artistId == artistId ||
                (nameHint.isNotBlank() && it.artist.equals(nameHint, ignoreCase = true))
        }
        if (artistSongs.isEmpty()) return null
        val displayName = artistSongs.first().artist.ifBlank { nameHint.ifBlank { "Unknown Artist" } }
        val albums = buildAlbums(artistSongs, savedAlbumIds)
        return Artist(
            id = artistId,
            name = displayName,
            description = "${artistSongs.size} local ${if (artistSongs.size == 1) "track" else "tracks"} • ${albums.size} ${if (albums.size == 1) "album" else "albums"}",
            artworkUrl = artistSongs.firstNotNullOfOrNull { it.artworkUrl },
            monthlyListeners = "${artistSongs.size} tracks on device",
            popularSongs = artistSongs.sortedByDescending { it.playCount },
            albums = albums
        )
    }

    fun buildFolders(songs: List<Song>): List<FolderSummary> =
        songs.groupBy { it.folderPath.ifBlank { it.folderName } }
            .map { (path, tracks) ->
                FolderSummary(
                    name = tracks.first().folderName.ifBlank { "Device Storage" },
                    path = path.ifBlank { "Device Storage" },
                    songs = tracks.sortedBy { normalizeForSearch(it.title) }
                )
            }
            .sortedBy { normalizeForSearch(it.name) }

    fun buildGenres(songs: List<Song>): List<GenreSummary> =
        songs.filter { it.genre.isNotBlank() }
            .groupBy { it.genre }
            .map { (genre, tracks) ->
                GenreSummary(
                    name = genre,
                    songs = tracks.sortedBy { normalizeForSearch(it.title) }
                )
            }
            .sortedBy { normalizeForSearch(it.name) }

    fun buildComposers(songs: List<Song>): List<ComposerSummary> =
        songs.filter { it.composer.isNotBlank() }
            .groupBy { it.composer }
            .map { (composer, tracks) ->
                ComposerSummary(
                    name = composer,
                    songs = tracks.sortedBy { normalizeForSearch(it.title) }
                )
            }
            .sortedBy { normalizeForSearch(it.name) }

    fun buildStorageStats(songs: List<Song>, playlistCount: Int): StorageStats =
        StorageStats(
            totalTracks = songs.size,
            totalAlbums = songs.map { it.albumId.ifBlank { it.album } }.distinct().size,
            totalArtists = songs.map { it.artistId.ifBlank { it.artist } }.distinct().size,
            totalPlaylists = playlistCount,
            totalSizeBytes = songs.sumOf { it.sizeBytes.coerceAtLeast(0L) }
        )

    fun searchLibrary(
        query: String,
        songs: List<Song>,
        playlists: List<Playlist>,
        savedAlbumIds: Set<String> = emptySet()
    ): OfflineSearchBundle {
        val normQuery = normalizeForSearch(query)
        if (normQuery.isEmpty()) return OfflineSearchBundle()

        val matchedSongs = songs.filter { song ->
            matchesQuery(song.title, normQuery) ||
                matchesQuery(song.artist, normQuery) ||
                matchesQuery(song.album, normQuery) ||
                matchesQuery(song.genre, normQuery) ||
                matchesQuery(song.composer, normQuery)
        }
        val matchedArtists = buildArtists(songs).filter {
            matchesQuery(it.name, normQuery)
        }
        val matchedAlbums = buildAlbums(songs, savedAlbumIds).filter {
            matchesQuery(it.title, normQuery) ||
                matchesQuery(it.artist, normQuery)
        }
        val matchedPlaylists = playlists.filter {
            matchesQuery(it.title, normQuery) ||
                matchesQuery(it.subtitle, normQuery)
        }
        val matchedGenres = buildGenres(songs).filter {
            matchesQuery(it.name, normQuery)
        }

        val topResult: SearchTopResult? = when {
            matchedArtists.any { normalizeForSearch(it.name).startsWith(normQuery) } ->
                SearchTopResult.ArtistHit(matchedArtists.first { normalizeForSearch(it.name).startsWith(normQuery) })
            matchedAlbums.any { normalizeForSearch(it.title).startsWith(normQuery) } ->
                SearchTopResult.AlbumHit(matchedAlbums.first { normalizeForSearch(it.title).startsWith(normQuery) })
            matchedSongs.any { normalizeForSearch(it.title).startsWith(normQuery) } ->
                SearchTopResult.SongHit(matchedSongs.first { normalizeForSearch(it.title).startsWith(normQuery) })
            matchedSongs.isNotEmpty() -> SearchTopResult.SongHit(matchedSongs.first())
            matchedArtists.isNotEmpty() -> SearchTopResult.ArtistHit(matchedArtists.first())
            matchedAlbums.isNotEmpty() -> SearchTopResult.AlbumHit(matchedAlbums.first())
            matchedPlaylists.isNotEmpty() -> SearchTopResult.PlaylistHit(matchedPlaylists.first())
            else -> null
        }

        return OfflineSearchBundle(
            topResult = topResult,
            songs = matchedSongs,
            artists = matchedArtists,
            albums = matchedAlbums,
            playlists = matchedPlaylists,
            genres = matchedGenres
        )
    }

    fun formatStorageSize(bytes: Long): String {
        if (bytes <= 0L) return "0 MB"
        val mb = bytes / (1024.0 * 1024.0)
        return if (mb >= 1024.0) {
            String.format(Locale.US, "%.2f GB", mb / 1024.0)
        } else {
            String.format(Locale.US, "%.1f MB", mb)
        }
    }

    fun buildSmartMixes(
        allSongs: List<Song>,
        lastPlayedAtMs: Map<String, Long>,
        nowMs: Long = System.currentTimeMillis()
    ): List<SmartMix> {
        if (allSongs.isEmpty()) return emptyList()
        val mixes = mutableListOf<SmartMix>()

        val favorites = allSongs.filter { it.isFavorite }
        if (favorites.isNotEmpty()) {
            mixes += SmartMix(
                id = "mix_favorites",
                title = "Favorites Mix",
                subtitle = "${favorites.size} loved tracks",
                accentHex = 0xFFFA2D48L,
                songs = favorites.take(25)
            )
        }

        val thirtyDaysMs = 30L * 24L * 60L * 60L * 1000L
        val throwback = allSongs.filter { song ->
            val lastPlayed = lastPlayedAtMs[song.id]
            lastPlayed == null || (nowMs - lastPlayed) > thirtyDaysMs
        }
        if (throwback.size >= 3) {
            mixes += SmartMix(
                id = "mix_throwback",
                title = "Throwback Mix",
                subtitle = "Rediscover tracks you haven't played lately",
                accentHex = 0xFF5856D6L,
                songs = throwback.sortedBy { lastPlayedAtMs[it.id] ?: 0L }.take(25)
            )
        }

        val chillKeywords = listOf("chill", "acoustic", "ambient", "jazz", "lo-fi", "lofi", "indie", "classical", "ballad", "folk", "soul")
        val chillMatched = allSongs.filter { s ->
            val g = s.genre.lowercase(Locale.US)
            chillKeywords.any { g.contains(it) }
        }.ifEmpty {
            allSongs.sortedByDescending { it.durationSeconds }.take(15)
        }
        if (chillMatched.isNotEmpty()) {
            mixes += SmartMix(
                id = "mix_chill",
                title = "Chill Mix",
                subtitle = "Laid-back local tracks",
                accentHex = 0xFF32ADE6L,
                songs = chillMatched.take(25)
            )
        }

        val energyKeywords = listOf("rock", "pop", "dance", "edm", "electronic", "hip", "rap", "metal", "workout", "funk", "house")
        val energyMatched = allSongs.filter { s ->
            val g = s.genre.lowercase(Locale.US)
            energyKeywords.any { g.contains(it) }
        }.ifEmpty {
            allSongs.filter { it.durationSeconds in 90..260 }.take(15)
        }
        if (energyMatched.isNotEmpty()) {
            mixes += SmartMix(
                id = "mix_energy",
                title = "Energy Mix",
                subtitle = "Upbeat tracks to keep moving",
                accentHex = 0xFFFF9500L,
                songs = energyMatched.take(25)
            )
        }

        return mixes
    }
}
