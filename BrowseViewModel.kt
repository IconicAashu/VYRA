package com.vyra.music.ui.viewmodel

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.vyra.music.core.model.Album
import com.vyra.music.core.model.ArtistSummary
import com.vyra.music.core.model.FolderSummary
import com.vyra.music.core.model.GenreSummary
import com.vyra.music.core.model.Playlist
import com.vyra.music.core.model.SmartMix
import com.vyra.music.core.model.Song
import com.vyra.music.data.repository.VyraMusicRepository
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import java.util.Calendar
import javax.inject.Inject

@HiltViewModel
class BrowseViewModel @Inject constructor(
    private val repository: VyraMusicRepository
) : ViewModel() {

    val allSongs: StateFlow<List<Song>> = repository.observeAllSongs()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(30_000), emptyList())

    val pinnedSongs: StateFlow<List<Song>> = repository.observePinnedSongs()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(30_000), emptyList())

    val favoriteSongs: StateFlow<List<Song>> = repository.observeFavorites()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(30_000), emptyList())

    val recentlyPlayed: StateFlow<List<Song>> = repository.observeRecentSongs()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(30_000), emptyList())

    val recentlyAdded: StateFlow<List<Song>> = repository.observeRecentlyAddedSongs()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(30_000), emptyList())

    val mostPlayed: StateFlow<List<Song>> = repository.observeMostPlayedSongs()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(30_000), emptyList())

    val albums: StateFlow<List<Album>> = repository.observeAlbums()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(30_000), emptyList())

    val artists: StateFlow<List<ArtistSummary>> = repository.observeArtists()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(30_000), emptyList())

    val topHistoryArtists: StateFlow<List<ArtistSummary>> = combine(recentlyPlayed, artists) { recent, allArtists ->
        val counts = recent
            .groupBy { it.artist }
            .mapValues { (_, list) -> list.sumOf { it.playCount.coerceAtLeast(1) } }
        allArtists.sortedByDescending { counts[it.name] ?: 0 }.take(10)
    }.flowOn(Dispatchers.Default)
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(30_000), emptyList())

    val topHistoryAlbums: StateFlow<List<Album>> = combine(recentlyPlayed, albums) { recent, allAlbums ->
        val counts = recent
            .groupBy { it.albumId }
            .mapValues { (_, list) -> list.sumOf { it.playCount.coerceAtLeast(1) } }
        allAlbums.sortedByDescending { counts[it.id] ?: 0 }.take(10)
    }.flowOn(Dispatchers.Default)
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(30_000), emptyList())

    val playlists: StateFlow<List<Playlist>> = repository.observeUserPlaylists()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(30_000), emptyList())

    val genres: StateFlow<List<GenreSummary>> = repository.observeGenres()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(30_000), emptyList())

    val folders: StateFlow<List<FolderSummary>> = repository.observeFolders()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(30_000), emptyList())

    val smartMixes: StateFlow<List<SmartMix>> = repository.observeSmartMixes()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(30_000), emptyList())

    val isScanning: StateFlow<Boolean> = repository.isScanning
    val hasAudioPermission: StateFlow<Boolean> = repository.hasAudioPermission

    fun rescanLibrary() {
        viewModelScope.launch { repository.refreshLibrary() }
    }

    fun buildGreeting(): String {
        val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
        return when (hour) {
            in 5..11 -> "Good morning"
            in 12..16 -> "Good afternoon"
            in 17..21 -> "Good evening"
            else -> "Late night"
        }
    }
}
