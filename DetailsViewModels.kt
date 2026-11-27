package com.vyra.music.ui.viewmodel

import android.net.Uri
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.vyra.music.core.model.Album
import com.vyra.music.core.model.Artist
import com.vyra.music.core.model.ArtistSummary
import com.vyra.music.core.model.ComposerSummary
import com.vyra.music.core.model.FolderSummary
import com.vyra.music.core.model.GenreSummary
import com.vyra.music.core.model.LibraryRowConfig
import com.vyra.music.core.model.LibraryRowType
import com.vyra.music.core.model.LibrarySortOption
import com.vyra.music.core.model.LyricsData
import com.vyra.music.core.model.OnlineLyricsResult
import com.vyra.music.core.model.Playlist
import com.vyra.music.core.model.Song
import com.vyra.music.core.model.UiState
import com.vyra.music.data.local.OfflineLibraryUtils
import com.vyra.music.data.repository.VyraMusicRepository
import com.vyra.music.database.UserPreferencesManager
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import javax.inject.Inject

@HiltViewModel
class LyricsViewModel @Inject constructor(
    private val repository: VyraMusicRepository
) : ViewModel() {

    private val _lyricsState = MutableStateFlow<UiState<LyricsData>>(UiState.Loading)
    val lyricsState: StateFlow<UiState<LyricsData>> = _lyricsState.asStateFlow()

    private val _onlineSearchState = MutableStateFlow<UiState<List<OnlineLyricsResult>>?>(null)
    val onlineSearchState: StateFlow<UiState<List<OnlineLyricsResult>>?> = _onlineSearchState.asStateFlow()

    private var loadedSongId: String? = null

    fun loadForSong(song: Song?, force: Boolean = false) {
        if (song == null) {
            _lyricsState.value = UiState.Empty("No active track selected.")
            _onlineSearchState.value = null
            return
        }
        if (!force && loadedSongId == song.id && _lyricsState.value is UiState.Success) return
        loadedSongId = song.id
        _onlineSearchState.value = null

        viewModelScope.launch {
            _lyricsState.value = UiState.Loading
            repository.getLyrics(song)
                .onSuccess { data ->
                    _lyricsState.value = if (data.lines.isEmpty()) {
                        UiState.Empty("No local lyrics found for \"${song.title}\".")
                    } else {
                        UiState.Success(data)
                    }
                }
                .onFailure {
                    _lyricsState.value = UiState.Empty(
                        "No embedded or local .lrc lyrics found for \"${song.title}\"."
                    )
                }
        }
    }

    fun searchOnline(song: Song?) {
        if (song == null) return
        loadedSongId = song.id
        viewModelScope.launch {
            _onlineSearchState.value = UiState.Loading
            repository.searchLyricsOnline(song)
                .onSuccess { results ->
                    _onlineSearchState.value = if (results.isEmpty()) {
                        UiState.Empty("No matching lyrics found online for \"${song.title}\" by ${song.artist}.")
                    } else {
                        UiState.Success(results)
                    }
                }
                .onFailure { err ->
                    _onlineSearchState.value = UiState.Error(
                        err.message ?: "Unable to reach online lyrics service. Check your connection."
                    )
                }
        }
    }

    fun applyOnlineResult(song: Song?, result: OnlineLyricsResult) {
        if (song == null) return
        viewModelScope.launch {
            _lyricsState.value = UiState.Loading
            repository.applyOnlineLyrics(song, result)
                .onSuccess { data ->
                    _onlineSearchState.value = null
                    _lyricsState.value = if (data.lines.isEmpty()) {
                        UiState.Empty("Selected result contained no lyrics lines.")
                    } else {
                        UiState.Success(data)
                    }
                }
                .onFailure { err ->
                    _lyricsState.value = UiState.Empty(
                        err.message ?: "Could not apply selected online lyrics."
                    )
                }
        }
    }

    fun dismissOnlineSearch() {
        _onlineSearchState.value = null
    }

    fun importLrcFile(song: Song?, uri: Uri) {
        if (song == null) return
        loadedSongId = song.id
        viewModelScope.launch {
            _lyricsState.value = UiState.Loading
            repository.importLyricsFile(song, uri)
                .onSuccess { data ->
                    _onlineSearchState.value = null
                    _lyricsState.value = if (data.lines.isEmpty()) {
                        UiState.Empty("Selected .lrc file contained no lyrics lines.")
                    } else {
                        UiState.Success(data)
                    }
                }
                .onFailure { err ->
                    _lyricsState.value = UiState.Empty(
                        err.message ?: "Could not read selected .lrc file."
                    )
                }
        }
    }
}

@HiltViewModel
class ArtistDetailsViewModel @Inject constructor(
    private val repository: VyraMusicRepository
) : ViewModel() {

    private val _artistState = MutableStateFlow<UiState<Artist>>(UiState.Loading)
    val artistState: StateFlow<UiState<Artist>> = _artistState.asStateFlow()

    private var currentId: String = ""
    private var currentHint: String = ""

    fun load(artistId: String, nameHint: String) {
        if (artistId == currentId && _artistState.value is UiState.Success) return
        currentId = artistId
        currentHint = nameHint
        retry()
    }

    fun retry() {
        if (currentId.isBlank() && currentHint.isBlank()) {
            _artistState.value = UiState.Empty("Artist details unavailable.")
            return
        }
        viewModelScope.launch {
            _artistState.value = UiState.Loading
            val artist = repository.getArtistDetails(currentId, currentHint)
            _artistState.value = if (artist != null) {
                UiState.Success(artist)
            } else {
                UiState.Empty("No local tracks found for this artist.")
            }
        }
    }

    fun toggleFollow(artist: Artist) {
        _artistState.value = UiState.Success(artist.copy(isFollowed = !artist.isFollowed))
    }
}

@HiltViewModel
class AlbumDetailsViewModel @Inject constructor(
    private val repository: VyraMusicRepository
) : ViewModel() {

    private val _albumState = MutableStateFlow<UiState<Album>>(UiState.Loading)
    val albumState: StateFlow<UiState<Album>> = _albumState.asStateFlow()

    private var currentId: String = ""
    private var currentTitleHint: String = ""

    fun load(albumId: String, titleHint: String, @Suppress("UNUSED_PARAMETER") artistHint: String) {
        if (albumId == currentId && _albumState.value is UiState.Success) return
        currentId = albumId
        currentTitleHint = titleHint
        retry()
    }

    fun retry() {
        if (currentId.isBlank() && currentTitleHint.isBlank()) {
            _albumState.value = UiState.Empty("Album details unavailable.")
            return
        }
        viewModelScope.launch {
            _albumState.value = UiState.Loading
            val album = repository.getAlbumDetails(currentId, currentTitleHint)
            _albumState.value = if (album != null) {
                UiState.Success(album)
            } else {
                UiState.Empty("No local tracks found for this album.")
            }
        }
    }

    fun toggleSaveAlbum(album: Album) {
        viewModelScope.launch {
            val saved = repository.toggleSaveAlbum(album)
            _albumState.value = UiState.Success(album.copy(isSaved = saved))
        }
    }
}

@HiltViewModel
class LibraryViewModel @Inject constructor(
    private val repository: VyraMusicRepository,
    private val preferencesManager: UserPreferencesManager
) : ViewModel() {

    val sortOption: StateFlow<LibrarySortOption> = preferencesManager.librarySort
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(30_000), LibrarySortOption.TITLE_ASC)

    val libraryRowsConfig: StateFlow<List<LibraryRowConfig>> = preferencesManager.libraryRowsConfig
        .stateIn(
            viewModelScope,
            SharingStarted.WhileSubscribed(30_000),
            LibraryRowType.entries.map { LibraryRowConfig(it, true) }
        )

    val allSongs: StateFlow<List<Song>> = combine(
        repository.observeAllSongs(),
        sortOption
    ) { songs, sort ->
        OfflineLibraryUtils.sortSongs(songs, sort)
    }.flowOn(Dispatchers.Default)
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(30_000), emptyList())

    val albums: StateFlow<List<Album>> = repository.observeAlbums()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(30_000), emptyList())

    val artists: StateFlow<List<ArtistSummary>> = repository.observeArtists()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(30_000), emptyList())

    val genres: StateFlow<List<GenreSummary>> = repository.observeGenres()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    val composers: StateFlow<List<ComposerSummary>> = repository.observeComposers()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    val folders: StateFlow<List<FolderSummary>> = repository.observeFolders()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    val playlists: StateFlow<List<Playlist>> = repository.observeUserPlaylists()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    val favoriteSongs: StateFlow<List<Song>> = repository.observeFavorites()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    val recentlyAdded: StateFlow<List<Song>> = repository.observeRecentlyAddedSongs()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    val recentlyPlayed: StateFlow<List<Song>> = repository.observeRecentSongs()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    val mostPlayed: StateFlow<List<Song>> = repository.observeMostPlayedSongs()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    val savedAlbums: StateFlow<List<Album>> = repository.observeSavedAlbums()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    fun setSortOption(option: LibrarySortOption) {
        viewModelScope.launch { preferencesManager.setLibrarySort(option) }
    }

    fun toggleLibraryRowVisibility(type: LibraryRowType) {
        val updated = libraryRowsConfig.value.map {
            if (it.type == type) it.copy(isVisible = !it.isVisible) else it
        }
        viewModelScope.launch { preferencesManager.setLibraryRowsConfig(updated) }
    }

    fun moveLibraryRow(fromIndex: Int, toIndex: Int) {
        val list = libraryRowsConfig.value.toMutableList()
        if (fromIndex !in list.indices || toIndex !in list.indices || fromIndex == toIndex) return
        val item = list.removeAt(fromIndex)
        list.add(toIndex, item)
        viewModelScope.launch { preferencesManager.setLibraryRowsConfig(list) }
    }

    fun createPlaylist(title: String) {
        viewModelScope.launch { repository.createPlaylist(title) }
    }

    fun renamePlaylist(playlistId: String, newTitle: String) {
        viewModelScope.launch { repository.renamePlaylist(playlistId, newTitle) }
    }

    fun deletePlaylist(playlistId: String) {
        viewModelScope.launch { repository.deletePlaylist(playlistId) }
    }

    fun duplicatePlaylist(playlistId: String) {
        viewModelScope.launch { repository.duplicatePlaylist(playlistId) }
    }

    fun removeSongFromPlaylist(playlistId: String, songId: String) {
        viewModelScope.launch { repository.removeSongFromPlaylist(playlistId, songId) }
    }

    suspend fun loadPlaylistById(playlistId: String): Playlist? =
        repository.getPlaylistDetails(playlistId)
}
