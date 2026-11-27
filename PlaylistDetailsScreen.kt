package com.vyra.music.ui.screens.playlist

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.vyra.music.R
import com.vyra.music.navigation.vyraSharedElement
import com.vyra.music.core.model.PlaybackUiState
import com.vyra.music.core.model.Playlist
import com.vyra.music.core.model.Song
import com.vyra.music.core.model.UiState
import com.vyra.music.theme.VyraTheme
import com.vyra.music.ui.components.AppleLiteTrackRow
import com.vyra.music.ui.components.ApplePlayShuffleButtonRow
import com.vyra.music.ui.components.MiniPlayerBar
import com.vyra.music.ui.components.SkeletonBox
import com.vyra.music.ui.components.SongListSkeleton
import com.vyra.music.ui.components.VyraArtworkImage
import com.vyra.music.ui.components.VyraEmptyOrErrorCard
import com.vyra.music.ui.components.VyraTopBar
import com.vyra.music.ui.components.formatTracksFooterSummary

@Composable
fun PlaylistDetailsScreen(
    playlistState: UiState<Playlist>,
    playbackState: PlaybackUiState,
    onBackClick: () -> Unit,
    onPlayAll: (List<Song>) -> Unit,
    onShuffleAll: (List<Song>) -> Unit,
    onSongClick: (Song, List<Song>) -> Unit,
    onSongMoreClick: (Song) -> Unit,
    onMiniPlayerClick: () -> Unit,
    onMiniPlayerPlayPause: () -> Unit,
    onRetry: () -> Unit = {},
    modifier: Modifier = Modifier
) {
    val colors = VyraTheme.colors

    Box(
        modifier = modifier
            .fillMaxSize()
            .background(colors.background)
    ) {
        Column(modifier = Modifier.fillMaxSize()) {
            VyraTopBar(
                title = "Playlist",
                onBackClick = onBackClick
            )

            when (playlistState) {
                is UiState.Loading -> {
                    Column(
                        horizontalAlignment = Alignment.CenterHorizontally,
                        modifier = Modifier
                            .fillMaxSize()
                            .padding(horizontal = 20.dp)
                    ) {
                        Spacer(modifier = Modifier.height(12.dp))
                        SkeletonBox(modifier = Modifier.size(200.dp), shape = VyraTheme.shapes.artwork)
                        Spacer(modifier = Modifier.height(18.dp))
                        SkeletonBox(modifier = Modifier.fillMaxWidth(0.55f).height(22.dp))
                        Spacer(modifier = Modifier.height(22.dp))
                        SongListSkeleton(count = 5)
                    }
                }

                is UiState.Empty -> {
                    Box(modifier = Modifier.padding(20.dp)) {
                        VyraEmptyOrErrorCard(
                            title = "Playlist not found",
                            message = playlistState.message,
                            onRetry = onRetry
                        )
                    }
                }

                is UiState.Error -> {
                    Box(modifier = Modifier.padding(20.dp)) {
                        VyraEmptyOrErrorCard(
                            title = if (playlistState.isNetworkError) "Offline" else "Couldn't load playlist",
                            message = playlistState.message,
                            isNetworkError = playlistState.isNetworkError,
                            onRetry = onRetry
                        )
                    }
                }

                is UiState.Success -> {
                    val playlist = playlistState.data
                    LazyColumn(
                        contentPadding = PaddingValues(
                            bottom = if (playbackState.currentSong != null) 110.dp else 32.dp
                        ),
                        modifier = Modifier.fillMaxSize()
                    ) {
                        item {
                            Column(
                                horizontalAlignment = Alignment.CenterHorizontally,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(horizontal = 24.dp, vertical = 10.dp)
                            ) {
                                Box(
                                    modifier = Modifier
                                        .size(200.dp)
                                        .shadow(
                                            elevation = 16.dp,
                                            shape = VyraTheme.shapes.artwork,
                                            ambientColor = colors.cardShadow,
                                            spotColor = colors.cardShadow
                                        )
                                ) {
                                    VyraArtworkImage(
                                        imageUrl = playlist.artworkUrl ?: playlist.songs.firstOrNull()?.artworkUrl,
                                        fallbackRes = playlist.fallbackArtworkRes ?: R.drawable.cover_happiness,
                                        contentDescription = playlist.title,
                                        shape = VyraTheme.shapes.artwork,
                                        modifier = Modifier
                                            .fillMaxSize()
                                            .vyraSharedElement("playlist_${playlist.id}")
                                    )
                                }
                                Spacer(modifier = Modifier.height(18.dp))
                                Text(
                                    text = playlist.title,
                                    style = VyraTheme.typography.screenTitle,
                                    color = colors.textPrimary,
                                    textAlign = TextAlign.Center
                                )
                                if (playlist.subtitle.isNotBlank()) {
                                    Spacer(modifier = Modifier.height(4.dp))
                                    Text(
                                        text = playlist.subtitle,
                                        style = VyraTheme.typography.artistDescription,
                                        color = colors.textSecondary,
                                        textAlign = TextAlign.Center
                                    )
                                }
                                Spacer(modifier = Modifier.height(4.dp))
                                Text(
                                    text = "${playlist.songs.size} tracks",
                                    style = VyraTheme.typography.caption,
                                    color = colors.textSecondary
                                )
                                Spacer(modifier = Modifier.height(18.dp))

                                ApplePlayShuffleButtonRow(
                                    onPlayClick = { onPlayAll(playlist.songs) },
                                    onShuffleClick = { onShuffleAll(playlist.songs) },
                                    enabled = playlist.songs.isNotEmpty()
                                )
                            }
                            Spacer(modifier = Modifier.height(12.dp))
                        }

                        if (playlist.songs.isEmpty()) {
                            item {
                                Box(modifier = Modifier.padding(horizontal = 20.dp)) {
                                    VyraEmptyOrErrorCard(
                                        title = "Playlist is empty",
                                        message = "Use the options menu on any song to add tracks here."
                                    )
                                }
                            }
                        } else {
                            itemsIndexed(playlist.songs, key = { _, it -> it.id }) { idx, song ->
                                val isActive = playbackState.currentSong?.id == song.id
                                Box(modifier = Modifier.padding(horizontal = 20.dp)) {
                                    AppleLiteTrackRow(
                                        song = song,
                                        isCurrent = isActive,
                                        isPlaying = isActive && playbackState.isPlaying,
                                        showDivider = idx < playlist.songs.lastIndex,
                                        trackNumber = idx + 1,
                                        onClick = { onSongClick(song, playlist.songs) },
                                        onMoreClick = { onSongMoreClick(song) }
                                    )
                                }
                            }
                            item(key = "playlist_footer") {
                                Text(
                                    text = formatTracksFooterSummary(playlist.songs),
                                    style = VyraTheme.typography.caption,
                                    color = colors.textSecondary,
                                    modifier = Modifier.padding(horizontal = 20.dp, vertical = 16.dp)
                                )
                            }
                        }
                    }
                }
            }
        }

        if (playbackState.currentSong != null) {
            MiniPlayerBar(
                playbackState = playbackState,
                onBarClick = onMiniPlayerClick,
                onPlayPauseClick = onMiniPlayerPlayPause,
                modifier = Modifier.align(Alignment.BottomCenter)
            )
        }
    }
}
