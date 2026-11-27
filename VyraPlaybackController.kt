package com.vyra.music.player

import android.content.ComponentName
import android.content.Context
import android.net.Uri
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.session.MediaController
import androidx.media3.session.SessionToken
import com.google.common.util.concurrent.ListenableFuture
import com.google.common.util.concurrent.MoreExecutors
import com.vyra.music.core.model.PlaybackUiState
import com.vyra.music.core.model.RepeatMode
import com.vyra.music.core.model.Song
import com.vyra.music.data.repository.VyraMusicRepository
import com.vyra.music.database.UserPreferencesManager
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class VyraPlaybackController @Inject constructor(
    @ApplicationContext private val context: Context,
    private val repository: VyraMusicRepository,
    private val preferencesManager: UserPreferencesManager
) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    private val _playbackState = MutableStateFlow(PlaybackUiState())
    val playbackState: StateFlow<PlaybackUiState> = _playbackState.asStateFlow()

    private var controllerFuture: ListenableFuture<MediaController>? = null
    private var mediaController: MediaController? = null
    private var progressJob: Job? = null
    private var playJob: Job? = null
    private var sleepTimerJob: Job? = null

    private var autoplayEnabled: Boolean = true
    private var currentPlaybackSpeed: Float = 1.0f
    private var crossfadeSeconds: Int = 0
    private var hasRestoredSnapshot: Boolean = false

    init {
        scope.launch {
            preferencesManager.autoplayEnabled.collect { autoplayEnabled = it }
        }
        scope.launch {
            preferencesManager.crossfadeSeconds.collect { seconds ->
                crossfadeSeconds = seconds
                if (seconds == 0) {
                    mediaController?.volume = 1f
                }
            }
        }
        scope.launch {
            preferencesManager.playbackSpeed.collect { speed ->
                currentPlaybackSpeed = speed
                _playbackState.update { it.copy(playbackSpeed = speed) }
                mediaController?.setPlaybackSpeed(speed)
            }
        }
        scope.launch {
            repository.observeAllSongs().collect { songs ->
                if (!hasRestoredSnapshot && songs.isNotEmpty() && _playbackState.value.currentSong == null) {
                    hasRestoredSnapshot = true
                    restoreLastSnapshot(songs)
                }
            }
        }
        connectController()
    }

    private suspend fun restoreLastSnapshot(librarySongs: List<Song>) {
        val snapshot = preferencesManager.getLastPlaybackSnapshot()
        val targetSongId = snapshot.songId ?: return
        val byId = librarySongs.associateBy { it.id }
        val song = byId[targetSongId] ?: return
        val restoredQueue = snapshot.queueIds.mapNotNull { byId[it] }.ifEmpty { listOf(song) }
        val idx = restoredQueue.indexOfFirst { it.id == song.id }.coerceAtLeast(0)
        val durationMs = (song.durationSeconds * 1000L).coerceAtLeast(0L)
        val restoredPos = snapshot.positionMs.coerceIn(0L, durationMs.coerceAtLeast(snapshot.positionMs))
        _playbackState.update {
            it.copy(
                currentSong = song,
                queue = restoredQueue,
                currentIndex = idx,
                positionMs = restoredPos,
                durationMs = durationMs,
                isPlaying = false,
                isBuffering = false
            )
        }
    }

    private fun persistSnapshot() {
        val state = _playbackState.value
        scope.launch {
            preferencesManager.saveLastPlaybackSnapshot(
                songId = state.currentSong?.id,
                positionMs = state.positionMs,
                queueIds = state.queue.map { it.id }
            )
        }
    }

    private fun connectController() {
        val sessionToken = SessionToken(context, ComponentName(context, PlaybackService::class.java))
        val future = MediaController.Builder(context, sessionToken).buildAsync()
        controllerFuture = future
        future.addListener({
            val controller = runCatching { future.get() }.getOrNull() ?: return@addListener
            mediaController = controller
            controller.setPlaybackSpeed(currentPlaybackSpeed)
            attachPlayerListener(controller)
        }, MoreExecutors.directExecutor())
    }

    private fun attachPlayerListener(controller: MediaController) {
        controller.addListener(object : Player.Listener {
            override fun onIsPlayingChanged(isPlaying: Boolean) {
                _playbackState.update { it.copy(isPlaying = isPlaying) }
                if (isPlaying) {
                    startProgressPolling()
                } else {
                    stopProgressPolling()
                    persistSnapshot()
                }
            }

            override fun onPlaybackStateChanged(state: Int) {
                val buffering = state == Player.STATE_BUFFERING
                val duration = controller.duration.takeIf { it > 0L }
                    ?: ((_playbackState.value.currentSong?.durationSeconds ?: 0) * 1000L)
                _playbackState.update {
                    it.copy(
                        isBuffering = buffering,
                        durationMs = duration,
                        positionMs = controller.currentPosition.coerceAtLeast(0L)
                    )
                }
                if (state == Player.STATE_ENDED) {
                    handleTrackEnded()
                }
            }

            override fun onPlayerError(error: PlaybackException) {
                _playbackState.update {
                    it.copy(
                        isPlaying = false,
                        isBuffering = false,
                        errorMessage = "Unable to play this local audio file."
                    )
                }
            }
        })
    }

    fun playSong(song: Song, queue: List<Song>) {
        val effectiveQueue = if (queue.any { it.id == song.id }) queue else listOf(song) + queue
        val idx = effectiveQueue.indexOfFirst { it.id == song.id }.coerceAtLeast(0)
        _playbackState.update {
            it.copy(
                currentSong = song,
                queue = effectiveQueue,
                currentIndex = idx,
                positionMs = 0L,
                durationMs = song.durationSeconds * 1000L,
                isBuffering = true,
                errorMessage = null
            )
        }
        playSongInternal(song, startPositionMs = 0L)
    }

    fun enqueueSong(song: Song) {
        val current = _playbackState.value
        if (current.queue.isEmpty()) {
            playSong(song, listOf(song))
            return
        }
        val nextState = QueueMutator.enqueue(current.queue, current.currentIndex, song)
        _playbackState.update { it.copy(queue = nextState.queue, currentIndex = nextState.currentIndex) }
        persistSnapshot()
    }

    fun playNext(song: Song) {
        val current = _playbackState.value
        if (current.queue.isEmpty()) {
            playSong(song, listOf(song))
            return
        }
        val nextState = QueueMutator.playNext(current.queue, current.currentIndex, song)
        _playbackState.update { it.copy(queue = nextState.queue, currentIndex = nextState.currentIndex) }
        persistSnapshot()
    }

    fun playQueueItemAt(index: Int) {
        val queue = _playbackState.value.queue
        val target = queue.getOrNull(index) ?: return
        _playbackState.update {
            it.copy(
                currentSong = target,
                currentIndex = index,
                positionMs = 0L,
                durationMs = target.durationSeconds * 1000L,
                isBuffering = true,
                errorMessage = null
            )
        }
        playSongInternal(target, startPositionMs = 0L)
    }

    fun moveQueueItem(fromIndex: Int, toIndex: Int) {
        val current = _playbackState.value
        val updated = QueueMutator.moveItem(current.queue, current.currentIndex, fromIndex, toIndex)
        _playbackState.update {
            it.copy(queue = updated.queue, currentIndex = updated.currentIndex)
        }
        persistSnapshot()
    }

    fun removeFromQueue(index: Int) {
        val current = _playbackState.value
        val wasActive = index == current.currentIndex
        val updated = QueueMutator.removeAt(current.queue, current.currentIndex, index)
        if (updated.queue.isEmpty()) {
            mediaController?.stop()
            mediaController?.clearMediaItems()
            _playbackState.update {
                it.copy(
                    currentSong = null,
                    queue = emptyList(),
                    currentIndex = -1,
                    isPlaying = false,
                    isBuffering = false,
                    positionMs = 0L,
                    durationMs = 0L
                )
            }
            persistSnapshot()
            return
        }
        val nextSong = updated.queue[updated.currentIndex]
        _playbackState.update {
            it.copy(
                queue = updated.queue,
                currentIndex = updated.currentIndex,
                currentSong = if (wasActive) nextSong else it.currentSong
            )
        }
        if (wasActive) {
            playSongInternal(nextSong, startPositionMs = 0L)
        } else {
            persistSnapshot()
        }
    }

    fun clearUpcomingQueue() {
        val current = _playbackState.value
        val updated = QueueMutator.clearUpcoming(current.queue, current.currentIndex)
        _playbackState.update {
            it.copy(
                queue = updated.queue,
                currentIndex = updated.currentIndex
            )
        }
        persistSnapshot()
    }

    fun setPlaybackSpeed(speed: Float) {
        val clamped = speed.coerceIn(0.5f, 2.0f)
        currentPlaybackSpeed = clamped
        _playbackState.update { it.copy(playbackSpeed = clamped) }
        mediaController?.setPlaybackSpeed(clamped)
        scope.launch { preferencesManager.setPlaybackSpeed(clamped) }
    }

    fun startSleepTimer(minutes: Int) {
        val totalMs = (minutes.coerceIn(1, 240)) * 60_000L
        sleepTimerJob?.cancel()
        sleepTimerJob = scope.launch {
            var remaining = totalMs
            while (remaining > 0L && isActive) {
                _playbackState.update { it.copy(sleepTimerRemainingMs = remaining) }
                delay(1000L)
                remaining -= 1000L
            }
            if (isActive) {
                mediaController?.pause()
                _playbackState.update { it.copy(sleepTimerRemainingMs = null) }
            }
        }
    }

    fun cancelSleepTimer() {
        sleepTimerJob?.cancel()
        sleepTimerJob = null
        _playbackState.update { it.copy(sleepTimerRemainingMs = null) }
    }

    private fun playSongInternal(song: Song, startPositionMs: Long) {
        playJob?.cancel()
        playJob = scope.launch {
            _playbackState.update {
                it.copy(
                    currentSong = song,
                    isBuffering = true,
                    errorMessage = null
                )
            }

            if (!repository.isPlayable(song)) {
                _playbackState.update {
                    it.copy(
                        isPlaying = false,
                        isBuffering = false,
                        errorMessage = "Audio file was moved, deleted, or is inaccessible."
                    )
                }
                return@launch
            }

            repository.recordRecentPlay(song)

            val controller = mediaController ?: run {
                connectController()
                delay(300)
                mediaController
            }
            if (controller == null) {
                _playbackState.update {
                    it.copy(
                        isBuffering = false,
                        errorMessage = "Audio service is starting. Tap play to retry."
                    )
                }
                return@launch
            }

            val mediaItem = MediaItem.Builder()
                .setMediaId(song.id)
                .setUri(Uri.parse(song.contentUri))
                .setMediaMetadata(
                    MediaMetadata.Builder()
                        .setTitle(song.title)
                        .setArtist(song.artist)
                        .setAlbumTitle(song.album)
                        .setArtworkUri(song.artworkUrl?.let(Uri::parse))
                        .build()
                )
                .build()

            controller.setMediaItem(mediaItem, startPositionMs.coerceAtLeast(0L))
            controller.setPlaybackSpeed(currentPlaybackSpeed)
            controller.prepare()
            controller.playWhenReady = true
            persistSnapshot()
        }
    }

    fun togglePlayPause() {
        val controller = mediaController
        val currentSong = _playbackState.value.currentSong ?: return
        if (controller == null || controller.mediaItemCount == 0) {
            playSongInternal(currentSong, startPositionMs = _playbackState.value.positionMs)
            return
        }
        if (controller.isPlaying) {
            controller.pause()
        } else {
            if (controller.playbackState == Player.STATE_IDLE || controller.playerError != null) {
                playSongInternal(currentSong, startPositionMs = _playbackState.value.positionMs)
            } else {
                controller.play()
            }
        }
    }

    fun seekTo(positionMs: Long) {
        val clamped = positionMs.coerceAtLeast(0L)
        mediaController?.seekTo(clamped)
        _playbackState.update { it.copy(positionMs = clamped) }
        persistSnapshot()
    }

    fun skipToNext() {
        val state = _playbackState.value
        val queue = state.queue
        if (queue.isEmpty()) return

        val nextIndex = if (state.isShuffleEnabled && queue.size > 1) {
            val candidates = queue.indices.filter { it != state.currentIndex }
            candidates.random()
        } else {
            val candidate = state.currentIndex + 1
            if (candidate < queue.size) {
                candidate
            } else if (state.repeatMode == RepeatMode.ALL) {
                0
            } else {
                if (autoplayEnabled && state.currentSong != null) {
                    enqueueLibraryAutoplay(state.currentSong)
                }
                return
            }
        }

        val nextSong = queue[nextIndex]
        _playbackState.update {
            it.copy(
                currentSong = nextSong,
                currentIndex = nextIndex,
                positionMs = 0L,
                durationMs = nextSong.durationSeconds * 1000L
            )
        }
        playSongInternal(nextSong, startPositionMs = 0L)
    }

    fun skipToPrevious() {
        val state = _playbackState.value
        val queue = state.queue
        if (queue.isEmpty()) return

        if ((mediaController?.currentPosition ?: state.positionMs) > 3500L) {
            seekTo(0L)
            return
        }

        val prevIndex = if (state.currentIndex > 0) {
            state.currentIndex - 1
        } else if (state.repeatMode == RepeatMode.ALL) {
            queue.lastIndex
        } else {
            0
        }
        val prevSong = queue[prevIndex]
        _playbackState.update {
            it.copy(
                currentSong = prevSong,
                currentIndex = prevIndex,
                positionMs = 0L,
                durationMs = prevSong.durationSeconds * 1000L
            )
        }
        playSongInternal(prevSong, startPositionMs = 0L)
    }

    fun toggleShuffle() {
        _playbackState.update { it.copy(isShuffleEnabled = !it.isShuffleEnabled) }
    }

    fun cycleRepeatMode() {
        val next = when (_playbackState.value.repeatMode) {
            RepeatMode.OFF -> RepeatMode.ALL
            RepeatMode.ALL -> RepeatMode.ONE
            RepeatMode.ONE -> RepeatMode.OFF
        }
        _playbackState.update { it.copy(repeatMode = next) }
    }

    private fun handleTrackEnded() {
        val state = _playbackState.value
        if (state.repeatMode == RepeatMode.ONE) {
            seekTo(0L)
            mediaController?.play()
            return
        }
        skipToNext()
    }

    private fun enqueueLibraryAutoplay(seedSong: Song) {
        scope.launch {
            val allSongs = repository.observeAllSongs().first()
            val existingIds = _playbackState.value.queue.map { it.id }.toSet()
            val candidates = allSongs.filter { it.id !in existingIds }
            val ordered = candidates.sortedByDescending {
                when {
                    it.artistId == seedSong.artistId -> 2
                    it.genre.isNotBlank() && it.genre == seedSong.genre -> 1
                    else -> 0
                }
            }.take(10)

            if (ordered.isNotEmpty()) {
                val updatedQueue = _playbackState.value.queue + ordered
                val nextIndex = _playbackState.value.currentIndex + 1
                val nextSong = updatedQueue[nextIndex]
                _playbackState.update {
                    it.copy(
                        queue = updatedQueue,
                        currentIndex = nextIndex,
                        currentSong = nextSong,
                        positionMs = 0L
                    )
                }
                playSongInternal(nextSong, startPositionMs = 0L)
            } else {
                _playbackState.update { it.copy(isPlaying = false) }
            }
        }
    }

    private fun startProgressPolling() {
        progressJob?.cancel()
        progressJob = scope.launch {
            while (isActive) {
                val controller = mediaController
                if (controller != null && controller.isPlaying) {
                    val pos = controller.currentPosition.coerceAtLeast(0L)
                    val dur = controller.duration.takeIf { it > 0L }
                        ?: ((_playbackState.value.currentSong?.durationSeconds ?: 0) * 1000L)
                    val fadeMs = crossfadeSeconds * 1000L
                    if (fadeMs > 0L && dur > fadeMs * 2L) {
                        val remaining = (dur - pos).coerceAtLeast(0L)
                        val targetVolume = when {
                            pos < fadeMs -> (pos.toFloat() / fadeMs.toFloat()).coerceIn(0.12f, 1f)
                            remaining in 1L..fadeMs -> (remaining.toFloat() / fadeMs.toFloat()).coerceIn(0.12f, 1f)
                            else -> 1f
                        }
                        controller.volume = targetVolume
                    } else if (controller.volume != 1f) {
                        controller.volume = 1f
                    }
                    _playbackState.update {
                        it.copy(
                            positionMs = pos,
                            durationMs = dur
                        )
                    }
                }
                delay(250L)
            }
        }
    }

    private fun stopProgressPolling() {
        progressJob?.cancel()
        progressJob = null
    }
}
