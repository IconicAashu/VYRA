package com.vyra.music.ui.viewmodel

import android.net.Uri
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.vyra.music.core.model.ArtworkStyle
import com.vyra.music.core.model.FolderSummary
import com.vyra.music.core.model.LibrarySortOption
import com.vyra.music.core.model.PlaybackUiState
import com.vyra.music.core.model.Playlist
import com.vyra.music.core.model.Song
import com.vyra.music.core.model.StorageStats
import com.vyra.music.data.repository.VyraMusicRepository
import com.vyra.music.database.UserPreferencesManager
import com.vyra.music.player.EqualizerUiState
import com.vyra.music.player.VyraEqualizerManager
import com.vyra.music.player.VyraPlaybackController
import com.vyra.music.theme.AccentColorPreset
import com.vyra.music.theme.ThemeMode
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.FlowPreview
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.debounce
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import javax.inject.Inject

@OptIn(FlowPreview::class)
@HiltViewModel
class MainSessionViewModel @Inject constructor(
    private val preferencesManager: UserPreferencesManager,
    private val repository: VyraMusicRepository,
    private val playbackController: VyraPlaybackController,
    private val equalizerManager: VyraEqualizerManager
) : ViewModel() {

    val themeMode: StateFlow<ThemeMode> = preferencesManager.themeMode
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), ThemeMode.DARK)

    val accentColor: StateFlow<AccentColorPreset> = preferencesManager.accentColor
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), AccentColorPreset.VIOLET)

    val artworkStyle: StateFlow<ArtworkStyle> = preferencesManager.artworkStyle
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), ArtworkStyle.ROUNDED)

    val librarySort: StateFlow<LibrarySortOption> = preferencesManager.librarySort
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), LibrarySortOption.TITLE_ASC)

    val minTrackDurationSec: StateFlow<Int> = preferencesManager.minTrackDurationSec
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), 15)

    val autoplayEnabled: StateFlow<Boolean> = preferencesManager.autoplayEnabled
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), true)

    val crossfadeSeconds: StateFlow<Int> = preferencesManager.crossfadeSeconds
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), 0)

    val soundCheckEnabled: StateFlow<Boolean> = preferencesManager.soundCheckEnabled
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), false)

    val excludedFolderPaths: StateFlow<Set<String>> = preferencesManager.excludedFolderPaths
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptySet())

    val showWelcomeOnLaunch: StateFlow<Boolean> = preferencesManager.showWelcomeOnLaunch
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), false)

    val shouldShowWelcomeOnStartup: StateFlow<Boolean?> = preferencesManager.shouldShowWelcomeOnStartup
        .stateIn(viewModelScope, SharingStarted.Eagerly, null)

    val lyricsSyncEnabled: StateFlow<Boolean> = preferencesManager.lyricsSyncEnabled
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), true)

    val onlineLyricsSearchEnabled: StateFlow<Boolean> = preferencesManager.onlineLyricsSearchEnabled
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), true)

    val allDiscoveredFolders: StateFlow<List<FolderSummary>> = repository.observeAllDiscoveredFolders()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    val hasAudioPermission: StateFlow<Boolean> = repository.hasAudioPermission
    val isScanning: StateFlow<Boolean> = repository.isScanning

    val storageStats: StateFlow<StorageStats> = repository.observeStorageStats()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), StorageStats())

    val playbackState: StateFlow<PlaybackUiState> = playbackController.playbackState
    val equalizerState: StateFlow<EqualizerUiState> = equalizerManager.state

    val favoriteIds: StateFlow<Set<String>> = repository.observeFavoriteIds()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptySet())

    val pinnedSongIds: StateFlow<Set<String>> = repository.observePinnedSongIds()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptySet())

    val userPlaylists: StateFlow<List<Playlist>> = repository.observeUserPlaylists()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    init {
        viewModelScope.launch {
            kotlinx.coroutines.delay(180L)
            if (repository.syncPermissionState()) {
                rescanLibrary()
            }
        }
        viewModelScope.launch {
            preferencesManager.soundCheckEnabled.collect { enabled ->
                equalizerManager.setSoundCheckEnabled(enabled)
            }
        }
        viewModelScope.launch {
            repository.observeMediaStoreChanges()
                .debounce(1_200L)
                .collect {
                    if (repository.syncPermissionState()) {
                        repository.refreshLibrary()
                    }
                }
        }
    }

    fun requiredAudioPermission(): String = repository.requiredAudioPermission()

    fun onAudioPermissionResult(granted: Boolean) {
        repository.syncPermissionState()
        if (granted) {
            rescanLibrary()
        }
    }

    fun rescanLibrary() {
        viewModelScope.launch { repository.refreshLibrary() }
    }

    fun setThemeMode(mode: ThemeMode) {
        viewModelScope.launch { preferencesManager.setThemeMode(mode) }
    }

    fun setAccentColor(preset: AccentColorPreset) {
        viewModelScope.launch { preferencesManager.setAccentColor(preset) }
    }

    fun setArtworkStyle(style: ArtworkStyle) {
        viewModelScope.launch { preferencesManager.setArtworkStyle(style) }
    }

    fun setLibrarySort(sort: LibrarySortOption) {
        viewModelScope.launch { preferencesManager.setLibrarySort(sort) }
    }

    fun setMinTrackDurationSec(seconds: Int) {
        viewModelScope.launch {
            preferencesManager.setMinTrackDurationSec(seconds)
            repository.refreshLibrary()
        }
    }

    fun setAutoplayEnabled(enabled: Boolean) {
        viewModelScope.launch { preferencesManager.setAutoplayEnabled(enabled) }
    }

    fun setCrossfadeSeconds(seconds: Int) {
        viewModelScope.launch { preferencesManager.setCrossfadeSeconds(seconds) }
    }

    fun setSoundCheckEnabled(enabled: Boolean) {
        viewModelScope.launch {
            preferencesManager.setSoundCheckEnabled(enabled)
            equalizerManager.setSoundCheckEnabled(enabled)
        }
    }

    fun setShowWelcomeOnLaunch(enabled: Boolean) {
        viewModelScope.launch { preferencesManager.setShowWelcomeOnLaunch(enabled) }
    }

    fun completeWelcome() {
        viewModelScope.launch {
            withContext(NonCancellable) {
                preferencesManager.markWelcomeCompleted()
            }
        }
    }

    fun setLyricsSyncEnabled(enabled: Boolean) {
        viewModelScope.launch { preferencesManager.setLyricsSyncEnabled(enabled) }
    }

    fun setOnlineLyricsSearchEnabled(enabled: Boolean) {
        viewModelScope.launch { preferencesManager.setOnlineLyricsSearchEnabled(enabled) }
    }

    fun clearCachedLyrics() {
        viewModelScope.launch { repository.clearCachedLyrics() }
    }

    fun toggleFolderInclusion(folderPath: String, included: Boolean) {
        viewModelScope.launch {
            preferencesManager.toggleFolderExclusion(folderPath, included)
        }
    }

    fun clearCache() {
        viewModelScope.launch { repository.clearCachedData() }
    }

    fun playSong(song: Song, queue: List<Song>) = playbackController.playSong(song, queue)
    fun enqueueSong(song: Song) = playbackController.enqueueSong(song)
    fun playNext(song: Song) = playbackController.playNext(song)
    fun playQueueItemAt(index: Int) = playbackController.playQueueItemAt(index)
    fun moveQueueItem(fromIndex: Int, toIndex: Int) = playbackController.moveQueueItem(fromIndex, toIndex)
    fun removeFromQueue(index: Int) = playbackController.removeFromQueue(index)
    fun clearUpcomingQueue() = playbackController.clearUpcomingQueue()

    fun togglePlayPause() = playbackController.togglePlayPause()
    fun seekTo(positionMs: Long) = playbackController.seekTo(positionMs)
    fun skipToNext() = playbackController.skipToNext()
    fun skipToPrevious() = playbackController.skipToPrevious()
    fun toggleShuffle() = playbackController.toggleShuffle()
    fun cycleRepeatMode() = playbackController.cycleRepeatMode()
    fun setPlaybackSpeed(speed: Float) = playbackController.setPlaybackSpeed(speed)
    fun startSleepTimer(minutes: Int) = playbackController.startSleepTimer(minutes)
    fun cancelSleepTimer() = playbackController.cancelSleepTimer()

    fun setEqualizerEnabled(enabled: Boolean) = equalizerManager.setEnabled(enabled)
    fun selectEqualizerPreset(index: Int) = equalizerManager.selectPreset(index)
    fun setEqualizerBandLevel(bandIndex: Int, levelMb: Int) = equalizerManager.setBandLevel(bandIndex, levelMb)

    fun toggleFavorite(song: Song) {
        viewModelScope.launch { repository.toggleFavorite(song) }
    }

    fun togglePinSong(song: Song) {
        viewModelScope.launch { repository.togglePinSong(song) }
    }

    fun deleteSong(song: Song) {
        viewModelScope.launch { repository.deleteSong(song) }
    }

    fun createPlaylist(title: String) {
        viewModelScope.launch { repository.createPlaylist(title) }
    }

    fun addSongToPlaylist(playlistId: String, song: Song) {
        viewModelScope.launch { repository.addSongToPlaylist(playlistId, song) }
    }

    fun createAndAddToPlaylist(title: String, song: Song) {
        viewModelScope.launch {
            val id = repository.createPlaylist(title)
            repository.addSongToPlaylist(id, song)
        }
    }

    fun updateSongTags(
        songId: String,
        title: String,
        artist: String,
        album: String,
        albumArtist: String,
        genre: String,
        composer: String,
        year: Int
    ) {
        viewModelScope.launch {
            repository.updateSongTags(
                songId = songId,
                title = title,
                artist = artist,
                album = album,
                albumArtist = albumArtist,
                genre = genre,
                composer = composer,
                year = year
            )
        }
    }
}
