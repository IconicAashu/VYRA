package com.vyra.music.ui.screens.artist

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
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ArrowBackIosNew
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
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
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.vyra.music.R
import com.vyra.music.navigation.vyraSharedElement
import com.vyra.music.core.model.Album
import com.vyra.music.core.model.Artist
import com.vyra.music.core.model.ArtistSummary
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
import com.vyra.music.ui.components.formatTracksFooterSummary

@Composable
fun ArtistDetailsScreen(
    artistState: UiState<Artist>,
    playbackState: PlaybackUiState,
    onBackClick: () -> Unit,
    onToggleFollow: (Artist) -> Unit,
    onSongClick: (Song, List<Song>) -> Unit,
    onSongMoreClick: (Song) -> Unit,
    onAlbumClick: (Album) -> Unit,
    onRelatedArtistClick: (ArtistSummary) -> Unit,
    onMiniPlayerClick: () -> Unit,
    onMiniPlayerPlayPause: () -> Unit,
    onRetry: () -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = VyraTheme.colors

    Box(
        modifier = modifier
            .fillMaxSize()
            .background(colors.background)
    ) {
        when (artistState) {
            is UiState.Loading -> {
                Column(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(bottom = 84.dp)
                ) {
                    SkeletonBox(
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(280.dp),
                        shape = RoundedCornerShape(bottomStart = 32.dp, bottomEnd = 32.dp)
                    )
                    Column(modifier = Modifier.padding(20.dp)) {
                        SkeletonBox(modifier = Modifier.fillMaxWidth(0.55f).height(24.dp))
                        Spacer(modifier = Modifier.height(10.dp))
                        SkeletonBox(modifier = Modifier.fillMaxWidth().height(14.dp))
                        Spacer(modifier = Modifier.height(6.dp))
                        SkeletonBox(modifier = Modifier.fillMaxWidth(0.8f).height(14.dp))
                        Spacer(modifier = Modifier.height(24.dp))
                        SongListSkeleton(count = 4)
                    }
                }
            }

            is UiState.Empty -> {
                Column(modifier = Modifier.fillMaxSize()) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .statusBarsPadding()
                            .padding(12.dp)
                    ) {
                        IconButton(onClick = onBackClick) {
                            Icon(Icons.Rounded.ArrowBackIosNew, contentDescription = "Back", tint = colors.textPrimary)
                        }
                    }
                    Box(modifier = Modifier.padding(20.dp)) {
                        VyraEmptyOrErrorCard(
                            title = "Artist unavailable",
                            message = artistState.message,
                            onRetry = onRetry
                        )
                    }
                }
            }

            is UiState.Error -> {
                Column(modifier = Modifier.fillMaxSize()) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .statusBarsPadding()
                            .padding(12.dp)
                    ) {
                        IconButton(onClick = onBackClick) {
                            Icon(Icons.Rounded.ArrowBackIosNew, contentDescription = "Back", tint = colors.textPrimary)
                        }
                    }
                    Box(modifier = Modifier.padding(20.dp)) {
                        VyraEmptyOrErrorCard(
                            title = if (artistState.isNetworkError) "Connection lost" else "Couldn't load artist",
                            message = artistState.message,
                            isNetworkError = artistState.isNetworkError,
                            onRetry = onRetry
                        )
                    }
                }
            }

            is UiState.Success -> {
                val artist = artistState.data
                val listState = rememberLazyListState()
                val headerParallaxOffset by remember {
                    derivedStateOf {
                        if (listState.firstVisibleItemIndex == 0) {
                            listState.firstVisibleItemScrollOffset * 0.42f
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
                    // Hero artist artwork header
                    item {
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(300.dp)
                                .clip(RoundedCornerShape(bottomStart = 32.dp, bottomEnd = 32.dp))
                        ) {
                            VyraArtworkImage(
                                imageUrl = artist.artworkUrl,
                                fallbackRes = artist.fallbackArtworkRes ?: R.drawable.cover_midnight,
                                contentDescription = artist.name,
                                shape = RoundedCornerShape(bottomStart = 32.dp, bottomEnd = 32.dp),
                                modifier = Modifier
                                    .fillMaxSize()
                                    .vyraSharedElement("artist_${artist.id}")
                                    .graphicsLayer {
                                        translationY = headerParallaxOffset
                                    }
                            )
                            Box(
                                modifier = Modifier
                                    .fillMaxSize()
                                    .background(
                                        Brush.verticalGradient(
                                            colors = listOf(
                                                Color.Black.copy(alpha = 0.45f),
                                                Color.Transparent,
                                                Color.Black.copy(alpha = 0.65f)
                                            )
                                        )
                                    )
                            )
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.SpaceBetween,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .statusBarsPadding()
                                    .padding(horizontal = 12.dp, vertical = 8.dp)
                            ) {
                                IconButton(onClick = onBackClick) {
                                    Icon(
                                        imageVector = Icons.Rounded.ArrowBackIosNew,
                                        contentDescription = "Back",
                                        tint = Color.White,
                                        modifier = Modifier.size(20.dp)
                                    )
                                }
                                Row(
                                    verticalAlignment = Alignment.CenterVertically,
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(20.dp))
                                        .background(
                                            if (artist.isFollowed) colors.primary else Color.White.copy(alpha = 0.22f)
                                        )
                                        .clickable { onToggleFollow(artist) }
                                        .padding(horizontal = 14.dp, vertical = 8.dp)
                                ) {
                                    Icon(
                                        imageVector = if (artist.isFollowed) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder,
                                        contentDescription = null,
                                        tint = Color.White,
                                        modifier = Modifier.size(16.dp)
                                    )
                                    Spacer(modifier = Modifier.width(6.dp))
                                    Text(
                                        text = if (artist.isFollowed) "Following" else "Follow",
                                        style = VyraTheme.typography.caption.copy(fontWeight = FontWeight.SemiBold),
                                        color = Color.White
                                    )
                                }
                            }

                            Column(
                                modifier = Modifier
                                    .align(Alignment.BottomStart)
                                    .padding(horizontal = 24.dp, vertical = 22.dp)
                            ) {
                                Text(
                                    text = artist.name,
                                    style = VyraTheme.typography.heroTitle,
                                    color = Color.White
                                )
                                if (artist.monthlyListeners.isNotBlank()) {
                                    Text(
                                        text = artist.monthlyListeners,
                                        style = VyraTheme.typography.caption,
                                        color = Color.White.copy(alpha = 0.85f)
                                    )
                                }
                            }
                        }
                    }

                    if (artist.description.isNotBlank()) {
                        item {
                            Column(
                                modifier = Modifier
                                    .padding(horizontal = 20.dp, vertical = 18.dp)
                                    .shadow(
                                        elevation = 6.dp,
                                        shape = VyraTheme.shapes.card,
                                        ambientColor = colors.cardShadow,
                                        spotColor = colors.cardShadow
                                    )
                                    .clip(VyraTheme.shapes.card)
                                    .background(colors.surface)
                                    .padding(20.dp)
                            ) {
                                Text(
                                    text = "About",
                                    style = VyraTheme.typography.sectionTitle,
                                    color = colors.textPrimary
                                )
                                Spacer(modifier = Modifier.height(6.dp))
                                Text(
                                    text = artist.description,
                                    style = VyraTheme.typography.artistDescription,
                                    color = colors.textSecondary
                                )
                            }
                        }
                    }

                    if (artist.popularSongs.isNotEmpty()) {
                        item {
                            ApplePlayShuffleButtonRow(
                                onPlayClick = { onSongClick(artist.popularSongs.first(), artist.popularSongs) },
                                onShuffleClick = {
                                    val shuffled = artist.popularSongs.shuffled()
                                    onSongClick(shuffled.first(), shuffled)
                                },
                                modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)
                            )
                        }
                        item {
                            Text(
                                text = "Top Songs",
                                style = VyraTheme.typography.sectionTitle,
                                color = colors.textPrimary,
                                modifier = Modifier.padding(horizontal = 20.dp, vertical = 8.dp)
                            )
                        }
                        itemsIndexed(artist.popularSongs, key = { _, it -> it.id }) { idx, song ->
                            val isActive = playbackState.currentSong?.id == song.id
                            Box(modifier = Modifier.padding(horizontal = 20.dp)) {
                                AppleLiteTrackRow(
                                    song = song,
                                    isCurrent = isActive,
                                    isPlaying = isActive && playbackState.isPlaying,
                                    showDivider = idx < artist.popularSongs.lastIndex,
                                    trackNumber = idx + 1,
                                    onClick = { onSongClick(song, artist.popularSongs) },
                                    onMoreClick = { onSongMoreClick(song) }
                                )
                            }
                        }
                        item(key = "artist_songs_footer") {
                            Text(
                                text = formatTracksFooterSummary(artist.popularSongs),
                                style = VyraTheme.typography.caption,
                                color = colors.textSecondary,
                                modifier = Modifier.padding(horizontal = 20.dp, vertical = 12.dp)
                            )
                        }
                    }

                    if (artist.albums.isNotEmpty()) {
                        item {
                            Spacer(modifier = Modifier.height(18.dp))
                            Text(
                                text = "Albums",
                                style = VyraTheme.typography.sectionTitle,
                                color = colors.textPrimary,
                                modifier = Modifier.padding(horizontal = 20.dp)
                            )
                            Spacer(modifier = Modifier.height(12.dp))
                            LazyRow(
                                contentPadding = PaddingValues(horizontal = 20.dp),
                                horizontalArrangement = Arrangement.spacedBy(14.dp)
                            ) {
                                items(artist.albums, key = { it.id }) { album ->
                                    Column(
                                        modifier = Modifier
                                            .width(146.dp)
                                            .shadow(
                                                elevation = 6.dp,
                                                shape = VyraTheme.shapes.songCard,
                                                ambientColor = colors.cardShadow,
                                                spotColor = colors.cardShadow
                                            )
                                            .clip(VyraTheme.shapes.songCard)
                                            .background(colors.surface)
                                            .clickable { onAlbumClick(album) }
                                            .padding(10.dp)
                                    ) {
                                        VyraArtworkImage(
                                            imageUrl = album.artworkUrl,
                                            fallbackRes = album.fallbackArtworkRes ?: R.drawable.cover_midnight,
                                            contentDescription = album.title,
                                            shape = RoundedCornerShape(14.dp),
                                            modifier = Modifier
                                                .fillMaxWidth()
                                                .height(122.dp)
                                        )
                                        Spacer(modifier = Modifier.height(8.dp))
                                        Text(
                                            text = album.title,
                                            style = VyraTheme.typography.caption.copy(fontWeight = FontWeight.SemiBold),
                                            color = colors.textPrimary,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis
                                        )
                                        if (album.releaseYear.isNotBlank()) {
                                            Text(
                                                text = album.releaseYear,
                                                style = VyraTheme.typography.caption,
                                                color = colors.textSecondary
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }

                    if (artist.relatedArtists.isNotEmpty()) {
                        item {
                            Spacer(modifier = Modifier.height(22.dp))
                            Text(
                                text = "Related Artists",
                                style = VyraTheme.typography.sectionTitle,
                                color = colors.textPrimary,
                                modifier = Modifier.padding(horizontal = 20.dp)
                            )
                            Spacer(modifier = Modifier.height(12.dp))
                            LazyRow(
                                contentPadding = PaddingValues(horizontal = 20.dp),
                                horizontalArrangement = Arrangement.spacedBy(14.dp)
                            ) {
                                items(artist.relatedArtists, key = { it.id }) { related ->
                                    Column(
                                        horizontalAlignment = Alignment.CenterHorizontally,
                                        modifier = Modifier
                                            .width(92.dp)
                                            .clip(RoundedCornerShape(14.dp))
                                            .clickable { onRelatedArtistClick(related) }
                                            .padding(vertical = 4.dp)
                                    ) {
                                        VyraArtworkImage(
                                            imageUrl = related.artworkUrl,
                                            fallbackRes = related.fallbackArtworkRes ?: R.drawable.cover_stay_cool,
                                            contentDescription = related.name,
                                            shape = CircleShape,
                                            modifier = Modifier.size(72.dp)
                                        )
                                        Spacer(modifier = Modifier.height(8.dp))
                                        Text(
                                            text = related.name,
                                            style = VyraTheme.typography.caption.copy(fontWeight = FontWeight.Medium),
                                            color = colors.textPrimary,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis,
                                            textAlign = TextAlign.Center
                                        )
                                    }
                                }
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
private fun ArtistDetailsScreenPreview() {
    VyraTheme {
        ArtistDetailsScreen(
            artistState = UiState.Success(VyraPreviewData.sampleArtist),
            playbackState = PlaybackUiState(),
            onBackClick = {},
            onToggleFollow = {},
            onSongClick = { _, _ -> },
            onSongMoreClick = {},
            onAlbumClick = {},
            onRelatedArtistClick = {},
            onMiniPlayerClick = {},
            onMiniPlayerPlayPause = {},
            onRetry = {}
        )
    }
}
