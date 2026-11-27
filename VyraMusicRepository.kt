package com.vyra.music.data.repository

import android.content.Context
import android.net.Uri
import coil.imageLoader
import com.vyra.music.core.model.Album
import com.vyra.music.core.model.Artist
import com.vyra.music.core.model.ArtistSummary
import com.vyra.music.core.model.ComposerSummary
import com.vyra.music.core.model.FolderSummary
import com.vyra.music.core.model.GenreSummary
import com.vyra.music.core.model.LyricsData
import com.vyra.music.core.model.Playlist
import com.vyra.music.core.model.SmartMix
import com.vyra.music.core.model.Song
import com.vyra.music.core.model.StorageStats
import com.vyra.music.data.local.LocalAudioScanner
import com.vyra.music.data.local.LocalLyricsReader
import com.vyra.music.data.local.OfflineLibraryUtils
import com.vyra.music.data.local.OfflineSearchBundle
import com.vyra.music.database.FavoriteSongEntity
import com.vyra.music.database.FavoritesDao
import com.vyra.music.database.LocalTrackEntity
import com.vyra.music.database.LocalTracksDao
import com.vyra.music.database.PinnedSongEntity
import com.vyra.music.database.PinnedSongsDao
import com.vyra.music.database.PlaylistDao
import com.vyra.music.database.PlaylistEntity
import com.vyra.music.database.PlaylistSongEntity
import com.vyra.music.database.RecentSongEntity
import com.vyra.music.database.RecentSongsDao
import com.vyra.music.database.SavedAlbumDao
import com.vyra.music.database.SavedAlbumEntity
import com.vyra.music.database.SearchHistoryDao
import com.vyra.music.core.model.OnlineLyricsResult
import com.vyra.music.database.SearchHistoryEntity
import com.vyra.music.database.UserPreferencesManager
import com.vyra.music.domain.provider.LyricsProvider
import com.vyra.music.domain.provider.OnlineLyricsProvider
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map
import java.util.UUID
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class VyraMusicRepository @Inject constructor(
    @ApplicationContext private val context: Context,
    private val scanner: LocalAudioScanner,
    private val lyricsProvider: LyricsProvider,
    private val onlineLyricsProvider: OnlineLyricsProvider,
    private val localLyricsReader: LocalLyricsReader,
    private val preferencesManager: UserPreferencesManager,
    private val favoritesDao: FavoritesDao,
    private val recentSongsDao: RecentSongsDao,
    private val playlistDao: PlaylistDao,
    private val savedAlbumDao: SavedAlbumDao,
    private val searchHistoryDao: SearchHistoryDao,
    private val localTracksDao: LocalTracksDao,
    private val pinnedSongsDao: PinnedSongsDao
) {
    private val _hasAudioPermission = MutableStateFlow(scanner.hasAudioPermission())
    val hasAudioPermission: StateFlow<Boolean> = _hasAudioPermission.asStateFlow()

    private val _isScanning = MutableStateFlow(false)
    val isScanning: StateFlow<Boolean> = _isScanning.asStateFlow()

    fun requiredAudioPermission(): String = scanner.requiredAudioPermission()

    fun syncPermissionState(): Boolean {
        val granted = scanner.hasAudioPermission()
        _hasAudioPermission.value = granted
        return granted
    }

    suspend fun refreshLibrary(): List<Song> {
        val granted = syncPermissionState()
        if (!granted) return emptyList()

        _isScanning.value = true
        return try {
            val minDuration = preferencesManager.minTrackDurationSec.first()
            val editedById = localTracksDao.getAll()
                .filter { it.isTagEdited }
                .associateBy { it.songId }
            val scanned = scanner.scanDeviceAudio(minDurationSec = minDuration)
            localTracksDao.replaceAll(
                scanned.map { s ->
                    val edited = editedById[s.id]
                    LocalTrackEntity(
                        songId = s.id,
                        title = edited?.title ?: s.title,
                        artist = edited?.artist ?: s.artist,
                        artistId = s.artistId,
                        albumArtist = edited?.albumArtist ?: s.albumArtist,
                        album = edited?.album ?: s.album,
                        albumId = s.albumId,
                        genre = edited?.genre ?: s.genre,
                        composer = edited?.composer ?: s.composer,
                        year = edited?.year ?: s.year,
                        folderName = s.folderName,
                        folderPath = s.folderPath,
                        durationSeconds = s.durationSeconds,
                        sizeBytes = s.sizeBytes,
                        dateAddedSeconds = s.dateAddedSeconds,
                        trackNumber = s.trackNumber,
                        discNumber = s.discNumber,
                        bitrateKbps = s.bitrateKbps,
                        sampleRateHz = s.sampleRateHz,
                        mimeType = s.mimeType,
                        isVideo = s.isVideo,
                        contentUri = s.contentUri,
                        filePath = s.filePath,
                        artworkUrl = s.artworkUrl,
                        isTagEdited = edited != null
                    )
                }
            )
            scanned
        } finally {
            _isScanning.value = false
        }
    }

    fun observeFavoriteIds(): Flow<Set<String>> =
        favoritesDao.observeFavoriteIds().map { it.toSet() }

    fun observeAllSongs(): Flow<List<Song>> =
        combine(
            localTracksDao.observeAll(),
            observeFavoriteIds(),
            recentSongsDao.observeAllHistory(),
            preferencesManager.excludedFolderPaths
        ) { tracks, favIds, history, excludedFolders ->
            val playCounts = history.associate { it.songId to it.playCount }
            tracks
                .filter { it.folderPath !in excludedFolders }
                .map { track ->
                    track.toSong(
                        isFavorite = track.songId in favIds,
                        playCount = playCounts[track.songId] ?: 0
                    )
                }
        }

    fun observeAllDiscoveredFolders(): Flow<List<FolderSummary>> =
        localTracksDao.observeAll().map { tracks ->
            OfflineLibraryUtils.buildFolders(tracks.map { it.toSong() })
        }

    fun observeSmartMixes(): Flow<List<SmartMix>> =
        combine(observeAllSongs(), recentSongsDao.observeAllHistory()) { songs, history ->
            val lastPlayedMap = history.associate { it.songId to it.playedAtMs }
            OfflineLibraryUtils.buildSmartMixes(songs, lastPlayedMap)
        }

    fun observeFavorites(): Flow<List<Song>> =
        combine(favoritesDao.observeFavorites(), observeAllSongs()) { favs, allSongs ->
            val byId = allSongs.associateBy { it.id }
            favs.mapNotNull { fav ->
                byId[fav.songId]?.copy(isFavorite = true) ?: fav.toSong().takeIf {
                    it.contentUri.isNotBlank() && scanner.isContentUriReadable(it.contentUri)
                }
            }
        }

    fun observeRecentSongs(): Flow<List<Song>> =
        combine(recentSongsDao.observeRecent(), observeAllSongs(), observeFavoriteIds()) { recents, allSongs, favIds ->
            val byId = allSongs.associateBy { it.id }
            recents.mapNotNull { recent ->
                val live = byId[recent.songId]
                live?.copy(isFavorite = live.id in favIds, playCount = recent.playCount)
                    ?: recent.toSong(isFavorite = recent.songId in favIds).takeIf {
                        it.contentUri.isNotBlank() && scanner.isContentUriReadable(it.contentUri)
                    }
            }
        }

    fun observeMostPlayedSongs(): Flow<List<Song>> =
        combine(recentSongsDao.observeMostPlayed(), observeAllSongs(), observeFavoriteIds()) { most, allSongs, favIds ->
            val byId = allSongs.associateBy { it.id }
            most.mapNotNull { recent ->
                val live = byId[recent.songId]
                live?.copy(isFavorite = live.id in favIds, playCount = recent.playCount)
                    ?: recent.toSong(isFavorite = recent.songId in favIds).takeIf {
                        it.contentUri.isNotBlank() && scanner.isContentUriReadable(it.contentUri)
                    }
            }
        }

    fun observeRecentlyAddedSongs(): Flow<List<Song>> =
        observeAllSongs().map { songs ->
            songs.sortedByDescending { it.dateAddedSeconds }.take(25)
        }

    fun observeAlbums(): Flow<List<Album>> =
        combine(observeAllSongs(), savedAlbumDao.observeSavedAlbums()) { songs, saved ->
            val savedIds = saved.map { it.albumId }.toSet()
            OfflineLibraryUtils.buildAlbums(songs, savedIds)
        }

    fun observeArtists(): Flow<List<ArtistSummary>> =
        observeAllSongs().map { OfflineLibraryUtils.buildArtists(it) }

    fun observeFolders(): Flow<List<FolderSummary>> =
        observeAllSongs().map { OfflineLibraryUtils.buildFolders(it) }

    fun observeGenres(): Flow<List<GenreSummary>> =
        observeAllSongs().map { OfflineLibraryUtils.buildGenres(it) }

    fun observeComposers(): Flow<List<ComposerSummary>> =
        observeAllSongs().map { OfflineLibraryUtils.buildComposers(it) }

    fun observeMediaStoreChanges(): Flow<Unit> =
        scanner.observeMediaStoreChanges()

    fun observeStorageStats(): Flow<StorageStats> =
        combine(observeAllSongs(), observeUserPlaylists()) { songs, playlists ->
            OfflineLibraryUtils.buildStorageStats(songs, playlists.size)
        }

    fun observeUserPlaylists(): Flow<List<Playlist>> =
        combine(
            playlistDao.observePlaylists(),
            playlistDao.observeAllPlaylistSongs(),
            observeAllSongs(),
            observeFavoriteIds()
        ) { playlists, allPlaylistSongs, liveSongs, favIds ->
            val liveById = liveSongs.associateBy { it.id }
            val grouped = allPlaylistSongs.groupBy { it.playlistId }
            playlists.map { p ->
                val songs = grouped[p.playlistId].orEmpty().mapNotNull { entry ->
                    liveById[entry.songId]?.copy(isFavorite = entry.songId in favIds)
                        ?: entry.toSong(entry.songId in favIds).takeIf {
                            it.contentUri.isNotBlank() && scanner.isContentUriReadable(it.contentUri)
                        }
                }
                Playlist(
                    id = p.playlistId,
                    title = p.title,
                    subtitle = p.subtitle,
                    artworkUrl = p.artworkUrl ?: songs.firstNotNullOfOrNull { it.artworkUrl },
                    songs = songs,
                    isUserCreated = true
                )
            }
        }

    fun observeSavedAlbums(): Flow<List<Album>> =
        combine(savedAlbumDao.observeSavedAlbums(), observeAlbums()) { saved, allAlbums ->
            val byId = allAlbums.associateBy { it.id }
            saved.map { entity -> byId[entity.albumId] ?: entity.toAlbum() }
        }

    fun observeSearchHistory(): Flow<List<String>> =
        searchHistoryDao.observeRecentQueries()

    suspend fun search(query: String): OfflineSearchBundle {
        val songs = observeAllSongs().first()
        val playlists = observeUserPlaylists().first()
        val savedIds = savedAlbumDao.observeSavedAlbums().first().map { it.albumId }.toSet()
        return OfflineLibraryUtils.searchLibrary(
            query = query,
            songs = songs,
            playlists = playlists,
            savedAlbumIds = savedIds
        )
    }

    suspend fun getArtistDetails(artistId: String, nameHint: String = ""): Artist? {
        val songs = observeAllSongs().first()
        val savedIds = savedAlbumDao.observeSavedAlbums().first().map { it.albumId }.toSet()
        return OfflineLibraryUtils.buildArtistDetails(
            artistId = artistId,
            nameHint = nameHint,
            songs = songs,
            savedAlbumIds = savedIds
        )
    }

    suspend fun getAlbumDetails(albumId: String, titleHint: String = ""): Album? {
        val albums = observeAlbums().first()
        return albums.firstOrNull { it.id == albumId }
            ?: albums.firstOrNull { titleHint.isNotBlank() && it.title.equals(titleHint, ignoreCase = true) }
    }

    suspend fun getPlaylistDetails(playlistId: String): Playlist? =
        observeUserPlaylists().first().firstOrNull { it.id == playlistId }

    fun isPlayable(song: Song): Boolean =
        song.contentUri.isNotBlank() && scanner.isContentUriReadable(song.contentUri)

    suspend fun getLyrics(song: Song): Result<LyricsData> =
        lyricsProvider.getLyrics(song)

    suspend fun importLyricsFile(song: Song, uri: Uri): Result<LyricsData> =
        localLyricsReader.importLrcFromUri(song, uri)

    suspend fun searchLyricsOnline(song: Song): Result<List<OnlineLyricsResult>> =
        onlineLyricsProvider.searchLyrics(
            title = song.title,
            artist = song.artist,
            album = song.album.takeIf { it.isNotBlank() },
            durationSec = song.durationSeconds.takeIf { it > 0 }
        )

    suspend fun applyOnlineLyrics(song: Song, result: OnlineLyricsResult): Result<LyricsData> =
        localLyricsReader.cacheOnlineResult(song, result)

    suspend fun clearCachedLyrics() {
        localLyricsReader.clearAllCachedLyrics()
    }

    suspend fun updateSongTags(
        songId: String,
        title: String,
        artist: String,
        album: String,
        albumArtist: String,
        genre: String,
        composer: String,
        year: Int
    ) {
        localTracksDao.updateSongTags(
            songId = songId,
            title = title.trim().ifBlank { "Unknown Title" },
            artist = artist.trim().ifBlank { "Unknown Artist" },
            album = album.trim().ifBlank { "Unknown Album" },
            albumArtist = albumArtist.trim(),
            genre = genre.trim(),
            composer = composer.trim(),
            year = year.coerceAtLeast(0)
        )
    }

    suspend fun toggleFavorite(song: Song): Boolean {
        val currentlyFav = favoritesDao.isFavorite(song.id)
        if (currentlyFav) {
            favoritesDao.deleteById(song.id)
            return false
        } else {
            favoritesDao.upsert(
                FavoriteSongEntity(
                    songId = song.id,
                    title = song.title,
                    artist = song.artist,
                    artistId = song.artistId,
                    album = song.album,
                    albumId = song.albumId,
                    durationSeconds = song.durationSeconds,
                    artworkUrl = song.artworkUrl,
                    contentUri = song.contentUri,
                    folderName = song.folderName,
                    genre = song.genre,
                    sizeBytes = song.sizeBytes,
                    addedAtMs = System.currentTimeMillis()
                )
            )
            return true
        }
    }

    fun observePinnedSongs(): Flow<List<Song>> =
        combine(
            pinnedSongsDao.observePinnedSongs(),
            observeAllSongs()
        ) { pinned, allSongs ->
            val byId = allSongs.associateBy { it.id }
            pinned.map { entity -> byId[entity.songId] ?: entity.toSong() }
        }

    fun observePinnedSongIds(): Flow<Set<String>> =
        pinnedSongsDao.observePinnedIds().map { it.toSet() }

    suspend fun togglePinSong(song: Song): Boolean {
        val currentlyPinned = pinnedSongsDao.isPinned(song.id)
        if (currentlyPinned) {
            pinnedSongsDao.deleteById(song.id)
            return false
        } else {
            pinnedSongsDao.upsert(
                PinnedSongEntity(
                    songId = song.id,
                    title = song.title,
                    artist = song.artist,
                    artistId = song.artistId,
                    album = song.album,
                    albumId = song.albumId,
                    durationSeconds = song.durationSeconds,
                    artworkUrl = song.artworkUrl,
                    contentUri = song.contentUri,
                    folderName = song.folderName,
                    genre = song.genre,
                    sizeBytes = song.sizeBytes,
                    pinnedAtMs = System.currentTimeMillis()
                )
            )
            return true
        }
    }

    suspend fun recordRecentPlay(song: Song) {
        val existingCount = recentSongsDao.getById(song.id)?.playCount ?: 0
        recentSongsDao.upsert(
            RecentSongEntity(
                songId = song.id,
                title = song.title,
                artist = song.artist,
                artistId = song.artistId,
                album = song.album,
                albumId = song.albumId,
                durationSeconds = song.durationSeconds,
                artworkUrl = song.artworkUrl,
                contentUri = song.contentUri,
                folderName = song.folderName,
                genre = song.genre,
                sizeBytes = song.sizeBytes,
                playedAtMs = System.currentTimeMillis(),
                playCount = existingCount + 1
            )
        )
    }

    suspend fun createPlaylist(title: String): String {
        val cleanTitle = title.trim().ifBlank { "My Playlist" }
        val id = "user-${UUID.randomUUID()}"
        playlistDao.insertPlaylist(
            PlaylistEntity(
                playlistId = id,
                title = cleanTitle,
                subtitle = "Local playlist",
                artworkUrl = null,
                createdAtMs = System.currentTimeMillis()
            )
        )
        return id
    }

    suspend fun renamePlaylist(playlistId: String, newTitle: String) {
        val trimmed = newTitle.trim()
        if (trimmed.isNotEmpty()) {
            playlistDao.renamePlaylist(playlistId, trimmed)
        }
    }

    suspend fun deletePlaylist(playlistId: String) {
        playlistDao.deletePlaylistWithSongs(playlistId)
    }

    suspend fun duplicatePlaylist(playlistId: String): String? {
        val original = getPlaylistDetails(playlistId) ?: return null
        val newId = createPlaylist("${original.title} Copy")
        original.songs.forEach { song ->
            addSongToPlaylist(newId, song)
        }
        return newId
    }

    suspend fun addSongToPlaylist(playlistId: String, song: Song) {
        playlistDao.addSongToPlaylist(
            PlaylistSongEntity(
                playlistId = playlistId,
                songId = song.id,
                title = song.title,
                artist = song.artist,
                artistId = song.artistId,
                album = song.album,
                albumId = song.albumId,
                durationSeconds = song.durationSeconds,
                artworkUrl = song.artworkUrl,
                contentUri = song.contentUri,
                folderName = song.folderName,
                genre = song.genre,
                sizeBytes = song.sizeBytes,
                addedAtMs = System.currentTimeMillis()
            )
        )
    }

    suspend fun removeSongFromPlaylist(playlistId: String, songId: String) {
        playlistDao.removeSongFromPlaylist(playlistId, songId)
    }

    suspend fun toggleSaveAlbum(album: Album): Boolean {
        val saved = savedAlbumDao.isSaved(album.id)
        if (saved) {
            savedAlbumDao.deleteById(album.id)
            return false
        } else {
            savedAlbumDao.upsert(
                SavedAlbumEntity(
                    albumId = album.id,
                    title = album.title,
                    artist = album.artist,
                    artistId = album.artistId,
                    releaseYear = album.releaseYear,
                    artworkUrl = album.artworkUrl,
                    savedAtMs = System.currentTimeMillis()
                )
            )
            return true
        }
    }

    suspend fun saveSearchQuery(query: String) {
        val trimmed = query.trim()
        if (trimmed.isNotEmpty()) {
            searchHistoryDao.insert(SearchHistoryEntity(trimmed, System.currentTimeMillis()))
        }
    }

    suspend fun removeSearchQuery(query: String) {
        searchHistoryDao.deleteQuery(query)
    }

    suspend fun clearSearchHistory() {
        searchHistoryDao.clearAll()
    }

    @Suppress("OPT_IN_USAGE")
    suspend fun clearCachedData() {
        searchHistoryDao.clearAll()
        context.imageLoader.memoryCache?.clear()
        context.imageLoader.diskCache?.clear()
    }

    suspend fun deleteSong(song: Song) {
        localTracksDao.deleteById(song.id)
        favoritesDao.deleteById(song.id)
        pinnedSongsDao.deleteById(song.id)
        if (song.contentUri.isNotBlank()) {
            runCatching {
                context.contentResolver.delete(Uri.parse(song.contentUri), null, null)
            }
        }
    }
}
