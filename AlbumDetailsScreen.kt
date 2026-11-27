package com.vyra.music.ui.screens.album

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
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
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Bookmark
import androidx.compose.material.icons.rounded.BookmarkBorder
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.vyra.music.R
import com.vyra.music.navigation.vyraSharedElement
import com.vyra.music.core.model.Album
import com.vyra.music.core.model.PlaybackUiState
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
import com.vyra.music.ui.components.VyraPreviewData
import com.vyra.music.ui.components.VyraTopBar
import com.vyra.music.ui.components.formatTracksFooterSummary

@Composable
fun AlbumDetailsScreen(
    albumState: UiState<Album>,
    playbackState: PlaybackUiState,
    onBackClick: () -> Unit,
    onToggleSaveAlbum: (Album) -> Unit,
    onPlayAll: (List<Song>) -> Unit,
    onShuffleAll: (List<Song>) -> Unit,
    onSongClick: (Song, List<Song>) -> Unit,
    onSongMoreClick: (Song) -> Unit,
    onArtistClick: (String) -> Unit,
    onMiniPlayerClick: () -> Unit,
    onMiniPlayerPlayPause: () -> Unit,
    onRetry: () -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = VyraTheme.colors
    val currentAlbum = (albumState as? UiState.Success)?.data

    Box(
        modifier = modifier
            .fillMaxSize()
            .background(colors.background)
    ) {
        Column(modifier = Modifier.fillMaxSize()) {
            VyraTopBar(
                title = "Album",
                onBackClick = onBackClick,
                actions = {
                    if (currentAlbum != null) {
                        IconButton(onClick = { onToggleSaveAlbum(currentAlbum) }) {
                            Icon(
                                imageVector = if (currentAlbum.isSaved) {
                                    Icons.Rounded.Bookmark
                                } else {
                                    Icons.Rounded.BookmarkBorder
                                },
                                contentDescription = if (currentAlbum.isSaved) "Remove saved album" else "Save album",
                                tint = if (currentAlbum.isSaved) colors.primary else colors.textPrimary
                            )
                        }
                    }
                }
            )

            when (albumState) {
                is UiState.Loading -> {
                    Column(
                        horizontalAlignment = Alignment.CenterHorizontally,
                        modifier = Modifier
                            .fillMaxSize()
                            .padding(horizontal = 20.dp)
                    ) {
                        Spacer(modifier = Modifier.height(12.dp))
                        SkeletonBox(modifier = Modifier.size(210.dp), shape = VyraTheme.shapes.artwork)
                        Spacer(modifier = Modifier.height(18.dp))
                        SkeletonBox(modifier = Modifier.fillMaxWidth(0.55f).height(22.dp))
                        Spacer(modifier = Modifier.height(8.dp))
                        SkeletonBox(modifier = Modifier.fillMaxWidth(0.35f).height(14.dp))
                        Spacer(modifier = Modifier.height(24.dp))
                        SongListSkeleton(count = 5)
                    }
                }

                is UiState.Empty -> {
                    Box(modifier = Modifier.padding(20.dp)) {
                        VyraEmptyOrErrorCard(
                            title = "Album unavailable",
                            message = albumState.message,
                            onRetry = onRetry
                        )
                    }
                }

                is UiState.Error -> {
                    Box(modifier = Modifier.padding(20.dp)) {
                        VyraEmptyOrErrorCard(
                            title = if (albumState.isNetworkError) "Offline" else "Unable to load album",
                            message = albumState.message,
                            isNetworkError = albumState.isNetworkError,
                            onRetry = onRetry
                        )
                    }
                }

                is UiState.Success -> {
                    val album = albumState.data
                    val listState = rememberLazyListState()
                    val headerParallaxOffset by remember {
                        derivedStateOf {
                            if (listState.firstVisibleItemIndex == 0) {
                                listState.firstVisibleItemScrollOffset * 0.35f
                            } else {
                                0f
                            }
                        }
                    }
                    LazyColumn(
                        state = listState,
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
                                        .size(216.dp)
                                        .graphicsLayer {
                                            translationY = headerParallaxOffset
                                        }
                                        .shadow(
                                            elevation = 16.dp,
                                            shape = VyraTheme.shapes.artwork,
                                            ambientColor = colors.cardShadow,
                                            spotColor = colors.cardShadow
                                        )
                                ) {
                                    VyraArtworkImage(
                                        imageUrl = album.artworkUrl,
                                        fallbackRes = album.fallbackArtworkRes ?: R.drawable.cover_midnight,
                                        contentDescription = album.title,
                                        shape = VyraTheme.shapes.artwork,
                                        modifier = Modifier
                                            .fillMaxSize()
                                            .vyraSharedElement("album_${album.id}")
                                    )
                                }

                                Spacer(modifier = Modifier.height(20.dp))

                                Text(
                                    text = album.title,
                                    style = VyraTheme.typography.screenTitle,
                                    color = colors.textPrimary,
                                    textAlign = TextAlign.Center
                                )

                                Spacer(modifier = Modifier.height(4.dp))

                                Text(
                                    text = album.artist,
                                    style = VyraTheme.typography.body.copy(fontWeight = FontWeight.Medium),
                                    color = colors.primary,
                                    textAlign = TextAlign.Center,
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(8.dp))
                                        .clickable(enabled = album.artistId.isNotBlank()) {
                                            onArtistClick(album.artistId)
                                        }
                                        .padding(horizontal = 8.dp, vertical = 2.dp)
                                )

                                val albumGenre = album.tracks.firstOrNull { it.genre.isNotBlank() }?.genre.orEmpty()
                                val albumYear = album.tracks.firstOrNull { it.year > 0 }?.year?.toString()
                                    ?: album.releaseYear
                                val releaseParts = buildList {
                                    if (albumGenre.isNotBlank()) add(albumGenre)
                                    if (albumYear.isNotBlank()) add(albumYear)
                                }.joinToString(" • ")

                                if (releaseParts.isNotBlank()) {
                                    Spacer(modifier = Modifier.height(2.dp))
                                    Text(
                                        text = releaseParts,
                                        style = VyraTheme.typography.caption,
                                        color = colors.textSecondary
                                    )
                                }

                                Spacer(modifier = Modifier.height(20.dp))

                                ApplePlayShuffleButtonRow(
                                    onPlayClick = { onPlayAll(album.tracks) },
                                    onShuffleClick = { onShuffleAll(album.tracks) },
                                    enabled = album.tracks.isNotEmpty()
                                )
                            }
                            Spacer(modifier = Modifier.height(14.dp))
                        }

                        if (album.tracks.isEmpty()) {
                            item {
                                Box(modifier = Modifier.padding(horizontal = 20.dp)) {
                                    VyraEmptyOrErrorCard(
                                        title = "No tracks found",
                                        message = "This album has no playable tracks available right now."
                                    )
                                }
                            }
                        } else {
                            itemsIndexed(album.tracks, key = { _, it -> it.id }) { idx, song ->
                                val isActive = playbackState.currentSong?.id == song.id
                                Box(modifier = Modifier.padding(horizontal = 20.dp)) {
                                    AppleLiteTrackRow(
                                        song = song,
                                        isCurrent = isActive,
                                        isPlaying = isActive && playbackState.isPlaying,
                                        showDivider = idx < album.tracks.lastIndex,
                                        trackNumber = if (song.trackNumber > 0) song.trackNumber else idx + 1,
                                        onClick = { onSongClick(song, album.tracks) },
                                        onMoreClick = { onSongMoreClick(song) }
                                    )
                                }
                            }
                            item(key = "album_footer") {
                                Text(
                                    text = formatTracksFooterSummary(album.tracks),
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

@Preview(showBackground = true, widthDp = 390, heightDp = 844)
@Composable
private fun AlbumDetailsScreenPreview() {
    VyraTheme {
        AlbumDetailsScreen(
            albumState = UiState.Success(VyraPreviewData.sampleArtist.albums.first()),
            playbackState = PlaybackUiState(),
            onBackClick = {},
            onToggleSaveAlbum = {},
            onPlayAll = {},
            onShuffleAll = {},
            onSongClick = { _, _ -> },
            onSongMoreClick = {},
            onArtistClick = {},
            onMiniPlayerClick = {},
            onMiniPlayerPlayPause = {},
            onRetry = {}
        )
    }
}
