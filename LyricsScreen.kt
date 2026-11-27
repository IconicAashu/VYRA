package com.vyra.music.ui.screens.lyrics

import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.background
import androidx.compose.foundation.basicMarquee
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
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.FileOpen
import androidx.compose.material.icons.rounded.Lyrics
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Sync
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.vyra.music.R
import com.vyra.music.core.model.LyricsData
import com.vyra.music.core.model.OnlineLyricsResult
import com.vyra.music.core.model.PlaybackUiState
import com.vyra.music.core.model.UiState
import com.vyra.music.core.model.formatTimeMs
import com.vyra.music.theme.VyraTheme
import com.vyra.music.ui.components.SkeletonBox
import com.vyra.music.ui.components.VyraArtworkImage
import com.vyra.music.ui.components.VyraPreviewData
import com.vyra.music.ui.components.rememberDynamicArtworkBackground
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.math.abs

@Composable
fun LyricsScreen(
    playbackState: PlaybackUiState,
    lyricsState: UiState<LyricsData>,
    isFavorite: Boolean,
    onBackClick: () -> Unit,
    onToggleFavorite: () -> Unit,
    onPlayPauseClick: () -> Unit,
    onSeekToLine: (Long) -> Unit,
    onRetryLyrics: () -> Unit,
    onImportLrcUri: (Uri) -> Unit = {},
    onlineSearchState: UiState<List<OnlineLyricsResult>>? = null,
    lyricsSyncEnabled: Boolean = true,
    onlineLyricsSearchEnabled: Boolean = true,
    onSearchOnlineLyrics: () -> Unit = {},
    onSelectOnlineLyrics: (OnlineLyricsResult) -> Unit = {},
    onDismissOnlineLyrics: () -> Unit = {},
    modifier: Modifier = Modifier
) {
    val song = playbackState.currentSong ?: VyraPreviewData.sampleSongs[1]
    val colors = VyraTheme.colors
    val shapes = VyraTheme.shapes
    val listState = rememberLazyListState()
    val scope = rememberCoroutineScope()

    val lrcPickerLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri != null) {
            onImportLrcUri(uri)
        }
    }

    val dynamicBackground = rememberDynamicArtworkBackground(
        artworkUrl = song.artworkUrl,
        fallbackRes = song.fallbackArtworkRes ?: R.drawable.cover_midnight
    )

    val visualGroups = remember(lyricsState) {
        val lines = (lyricsState as? UiState.Success)?.data?.lines.orEmpty()
        formatLyricsIntoVisualGroups(lines)
    }

    val activeSourceIndex = remember(lyricsState, playbackState.positionMs, lyricsSyncEnabled) {
        val data = (lyricsState as? UiState.Success)?.data ?: return@remember -1
        if (!data.isSynced || !lyricsSyncEnabled) return@remember -1
        var current = -1
        for (i in data.lines.indices) {
            val ts = data.lines[i].timestampMs ?: continue
            if (ts <= playbackState.positionMs) {
                current = i
            } else {
                break
            }
        }
        current
    }

    val firstActiveGroupIndex = remember(visualGroups, activeSourceIndex) {
        if (activeSourceIndex < 0) -1
        else visualGroups.indexOfFirst { it.sourceLineIndex == activeSourceIndex }
    }

    var userScrolledAway by remember(song.id) { mutableStateOf(false) }
    var lastUserScrollMs by remember(song.id) { mutableLongStateOf(0L) }
    val userScrollConnection = remember(song.id) {
        object : NestedScrollConnection {
            override fun onPreScroll(available: Offset, source: NestedScrollSource): Offset {
                if (source == NestedScrollSource.UserInput && abs(available.y) > 0.5f) {
                    userScrolledAway = true
                    lastUserScrollMs = System.currentTimeMillis()
                }
                return Offset.Zero
            }
        }
    }

    LaunchedEffect(userScrolledAway, lastUserScrollMs) {
        if (userScrolledAway) {
            delay(4_000L)
            userScrolledAway = false
        }
    }

    LaunchedEffect(song.id, firstActiveGroupIndex, userScrolledAway, lyricsSyncEnabled) {
        if (lyricsSyncEnabled && firstActiveGroupIndex >= 0 && !userScrolledAway) {
            val viewportH = listState.layoutInfo.viewportSize.height
            val centerOffset = if (viewportH > 0) -(viewportH * 0.34f).toInt() else 0
            listState.animateScrollToItem(
                index = firstActiveGroupIndex,
                scrollOffset = centerOffset
            )
        }
    }

    val topScrimTint = if (colors.isDark) {
        dynamicBackground.copy(alpha = 0.65f)
    } else {
        colors.primaryTint.copy(alpha = 0.25f)
    }

    Box(
        modifier = modifier
            .fillMaxSize()
            .background(colors.background)
            .background(
                Brush.verticalGradient(
                    colors = listOf(
                        topScrimTint,
                        colors.background
                    )
                )
            )
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
                .navigationBarsPadding()
                .imePadding()
        ) {
            // Apple Music-style compact track header
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 14.dp)
            ) {
                VyraArtworkImage(
                    imageUrl = song.artworkUrl,
                    fallbackRes = song.fallbackArtworkRes ?: R.drawable.cover_midnight,
                    contentDescription = song.title,
                    shape = shapes.listArtwork,
                    modifier = Modifier.size(44.dp)
                )
                Spacer(modifier = Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = song.title,
                        style = VyraTheme.typography.songTitle.copy(fontWeight = FontWeight.Bold),
                        color = colors.textPrimary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.basicMarquee()
                    )
                    Text(
                        text = song.artist,
                        style = VyraTheme.typography.songSubtitle,
                        color = colors.textSecondary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
                IconButton(
                    onClick = { lrcPickerLauncher.launch(arrayOf("text/*", "application/octet-stream", "*/*")) }
                ) {
                    Icon(
                        imageVector = Icons.Rounded.FileOpen,
                        contentDescription = "Import .lrc lyrics file",
                        tint = colors.textSecondary,
                        modifier = Modifier.size(21.dp)
                    )
                }
                IconButton(onClick = onToggleFavorite) {
                    Icon(
                        imageVector = if (isFavorite) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder,
                        contentDescription = if (isFavorite) "Remove from favorites" else "Save to favorites",
                        tint = if (isFavorite) colors.primary else colors.textSecondary,
                        modifier = Modifier.size(22.dp)
                    )
                }
                IconButton(onClick = onBackClick) {
                    Icon(
                        imageVector = Icons.Rounded.Close,
                        contentDescription = "Close lyrics",
                        tint = colors.textPrimary,
                        modifier = Modifier.size(24.dp)
                    )
                }
            }

            // Main lyrics viewport
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .weight(1f)
            ) {
                when (lyricsState) {
                    is UiState.Loading -> {
                        Column(
                            verticalArrangement = Arrangement.spacedBy(22.dp),
                            modifier = Modifier
                                .fillMaxSize()
                                .padding(horizontal = 24.dp, vertical = 32.dp)
                        ) {
                            repeat(7) { idx ->
                                SkeletonBox(
                                    modifier = Modifier
                                        .fillMaxWidth(if (idx % 2 == 0) 0.82f else 0.58f)
                                        .height(26.dp)
                                )
                            }
                        }
                    }

                    is UiState.Empty, is UiState.Error -> {
                        val message = when (lyricsState) {
                            is UiState.Empty -> lyricsState.message
                            is UiState.Error -> lyricsState.message
                            else -> ""
                        }
                        if (onlineSearchState != null) {
                            Box(
                                contentAlignment = Alignment.Center,
                                modifier = Modifier
                                    .fillMaxSize()
                                    .padding(horizontal = 20.dp)
                            ) {
                                OnlineLyricsSearchPanel(
                                    searchState = onlineSearchState,
                                    textColor = colors.textPrimary,
                                    mutedColor = colors.textSecondary,
                                    surfaceColor = colors.surface,
                                    accentColor = colors.primary,
                                    onSelectResult = onSelectOnlineLyrics,
                                    onRetry = onSearchOnlineLyrics,
                                    onDismiss = onDismissOnlineLyrics
                                )
                            }
                        } else {
                            EmptyLyricsView(
                                message = message,
                                onlineSearchEnabled = onlineLyricsSearchEnabled,
                                onSearchOnlineClick = onSearchOnlineLyrics,
                                onImportLrcClick = {
                                    lrcPickerLauncher.launch(arrayOf("text/*", "application/octet-stream", "*/*"))
                                },
                                onRetryClick = onRetryLyrics,
                                modifier = Modifier
                                    .fillMaxSize()
                                    .padding(horizontal = 28.dp)
                            )
                        }
                    }

                    is UiState.Success -> {
                        val lines = lyricsState.data.lines
                        if (lines.isEmpty()) {
                            EmptyLyricsView(
                                message = "No lyrics found for this track.",
                                onlineSearchEnabled = onlineLyricsSearchEnabled,
                                onSearchOnlineClick = onSearchOnlineLyrics,
                                onImportLrcClick = {
                                    lrcPickerLauncher.launch(arrayOf("text/*", "application/octet-stream", "*/*"))
                                },
                                onRetryClick = onRetryLyrics,
                                modifier = Modifier
                                    .fillMaxSize()
                                    .padding(horizontal = 28.dp)
                            )
                        } else {
                            Column(modifier = Modifier.fillMaxSize()) {
                                LyricsStatusBanner(
                                    isSynced = lyricsState.data.isSynced,
                                    syncEnabled = lyricsSyncEnabled,
                                    provider = lyricsState.data.provider,
                                    canSearchOnline = onlineLyricsSearchEnabled,
                                    onSearchOnline = onSearchOnlineLyrics,
                                    textColor = colors.textPrimary,
                                    mutedColor = colors.textSecondary,
                                    accentColor = colors.primary,
                                    modifier = Modifier.padding(horizontal = 24.dp)
                                )
                                if (onlineSearchState != null) {
                                    Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 6.dp)) {
                                        OnlineLyricsSearchPanel(
                                            searchState = onlineSearchState,
                                            textColor = colors.textPrimary,
                                            mutedColor = colors.textSecondary,
                                            surfaceColor = colors.surface,
                                            accentColor = colors.primary,
                                            onSelectResult = onSelectOnlineLyrics,
                                            onRetry = onSearchOnlineLyrics,
                                            onDismiss = onDismissOnlineLyrics
                                        )
                                    }
                                }
                                Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
                                    LazyColumn(
                                        state = listState,
                                        horizontalAlignment = Alignment.CenterHorizontally,
                                        contentPadding = PaddingValues(
                                            start = 28.dp,
                                            end = 28.dp,
                                            top = 24.dp,
                                            bottom = 140.dp
                                        ),
                                        verticalArrangement = Arrangement.spacedBy(18.dp),
                                        modifier = Modifier
                                            .fillMaxSize()
                                            .nestedScroll(userScrollConnection)
                                    ) {
                                        itemsIndexed(
                                            items = visualGroups,
                                            key = { index, group -> "${index}_${group.sourceLineIndex}_${group.timestampMs ?: -1L}" }
                                        ) { _, group ->
                                            val isSynced = lyricsState.data.isSynced && lyricsSyncEnabled
                                            val isActive = isSynced && group.sourceLineIndex == activeSourceIndex
                                            val distance = if (activeSourceIndex >= 0) abs(group.sourceLineIndex - activeSourceIndex) else 1
                                            val targetAlpha = when {
                                                !isSynced -> 0.92f
                                                isActive -> 1f
                                                distance == 1 -> 0.56f
                                                distance == 2 -> 0.38f
                                                else -> 0.24f
                                            }
                                            val lineAlpha by animateFloatAsState(
                                                targetValue = targetAlpha,
                                                animationSpec = tween(240),
                                                label = "lyricAlpha"
                                            )
                                            val lineScale by animateFloatAsState(
                                                targetValue = if (isActive || !isSynced) 1f else 0.97f,
                                                animationSpec = tween(220),
                                                label = "lyricScale"
                                            )
                                            val lineColor by animateColorAsState(
                                                targetValue = if (isActive) colors.primary else colors.textPrimary,
                                                animationSpec = tween(220),
                                                label = "lyricColor"
                                            )

                                            Text(
                                                text = group.text,
                                                style = VyraTheme.typography.lyricsActive.copy(
                                                    fontSize = 24.sp,
                                                    lineHeight = 32.sp,
                                                    fontWeight = FontWeight.Bold
                                                ),
                                                softWrap = true,
                                                color = lineColor,
                                                textAlign = TextAlign.Center,
                                                modifier = Modifier
                                                    .widthIn(max = 500.dp)
                                                    .fillMaxWidth()
                                                    .graphicsLayer {
                                                        alpha = lineAlpha
                                                        scaleX = lineScale
                                                        scaleY = lineScale
                                                        transformOrigin = TransformOrigin.Center
                                                    }
                                                    .clip(RoundedCornerShape(12.dp))
                                                    .clickable(enabled = isSynced && group.timestampMs != null) {
                                                        userScrolledAway = false
                                                        group.timestampMs?.let(onSeekToLine)
                                                    }
                                                    .padding(vertical = 4.dp, horizontal = 8.dp)
                                            )
                                        }
                                    }

                                    androidx.compose.animation.AnimatedVisibility(
                                        visible = userScrolledAway && lyricsState.data.isSynced && lyricsSyncEnabled && firstActiveGroupIndex >= 0,
                                        enter = fadeIn(),
                                        exit = fadeOut(),
                                        modifier = Modifier
                                            .align(Alignment.BottomCenter)
                                            .padding(bottom = 18.dp)
                                    ) {
                                        Button(
                                            onClick = {
                                                userScrolledAway = false
                                                scope.launch {
                                                    val viewportH = listState.layoutInfo.viewportSize.height
                                                    val centerOffset = if (viewportH > 0) -(viewportH * 0.34f).toInt() else 0
                                                    listState.animateScrollToItem(firstActiveGroupIndex, centerOffset)
                                                }
                                            },
                                            shape = CircleShape,
                                            colors = ButtonDefaults.buttonColors(
                                                containerColor = colors.surface.copy(alpha = 0.94f),
                                                contentColor = colors.textPrimary
                                            ),
                                            contentPadding = PaddingValues(horizontal = 16.dp, vertical = 8.dp)
                                        ) {
                                            Icon(
                                                imageVector = Icons.Rounded.Sync,
                                                contentDescription = null,
                                                tint = colors.primary,
                                                modifier = Modifier.size(16.dp)
                                            )
                                            Spacer(modifier = Modifier.width(6.dp))
                                            Text(
                                                text = "Follow Lyrics",
                                                style = VyraTheme.typography.caption.copy(fontWeight = FontWeight.SemiBold)
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Minimal bottom playback bar inside full-screen lyrics
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 24.dp, vertical = 14.dp)
            ) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(3.dp)
                        .clip(CircleShape)
                        .background(colors.textPrimary.copy(alpha = 0.16f))
                ) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth(playbackState.progressFraction.coerceIn(0f, 1f))
                            .height(3.dp)
                            .clip(CircleShape)
                            .background(colors.primary)
                    )
                }
                Spacer(modifier = Modifier.height(8.dp))
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween,
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Text(
                        text = playbackState.positionMs.formatTimeMs(),
                        style = VyraTheme.typography.caption.copy(fontFeatureSettings = "tnum"),
                        color = colors.textSecondary
                    )
                    IconButton(
                        onClick = onPlayPauseClick,
                        modifier = Modifier
                            .size(48.dp)
                            .clip(CircleShape)
                            .background(colors.surface.copy(alpha = 0.72f))
                    ) {
                        Icon(
                            imageVector = if (playbackState.isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                            contentDescription = if (playbackState.isPlaying) "Pause" else "Play",
                            tint = colors.textPrimary,
                            modifier = Modifier.size(28.dp)
                        )
                    }
                    val remainingMs = (playbackState.durationMs - playbackState.positionMs).coerceAtLeast(0L)
                    Text(
                        text = "-${remainingMs.formatTimeMs()}",
                        style = VyraTheme.typography.caption.copy(fontFeatureSettings = "tnum"),
                        color = colors.textSecondary
                    )
                }
            }
        }
    }
}

@Composable
private fun EmptyLyricsView(
    message: String,
    onlineSearchEnabled: Boolean,
    onSearchOnlineClick: () -> Unit,
    onImportLrcClick: () -> Unit,
    onRetryClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = VyraTheme.colors
    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
        modifier = modifier
    ) {
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier
                .size(64.dp)
                .clip(CircleShape)
                .background(colors.primaryTint)
        ) {
            Icon(
                imageVector = Icons.Rounded.Lyrics,
                contentDescription = null,
                tint = colors.primary,
                modifier = Modifier.size(30.dp)
            )
        }
        Spacer(modifier = Modifier.height(16.dp))
        Text(
            text = "Lyrics Unavailable",
            style = VyraTheme.typography.sectionTitle,
            color = colors.textPrimary,
            textAlign = TextAlign.Center
        )
        Spacer(modifier = Modifier.height(6.dp))
        Text(
            text = message,
            style = VyraTheme.typography.songSubtitle,
            color = colors.textSecondary,
            textAlign = TextAlign.Center
        )
        Spacer(modifier = Modifier.height(22.dp))
        if (onlineSearchEnabled) {
            Button(
                onClick = onSearchOnlineClick,
                shape = RoundedCornerShape(14.dp),
                colors = ButtonDefaults.buttonColors(
                    containerColor = colors.primary,
                    contentColor = colors.onPrimary
                )
            ) {
                Text("Search Lyrics Online", fontWeight = FontWeight.SemiBold)
            }
            Spacer(modifier = Modifier.height(10.dp))
        }
        OutlinedButton(
            onClick = onImportLrcClick,
            shape = RoundedCornerShape(14.dp)
        ) {
            Icon(
                imageVector = Icons.Rounded.FileOpen,
                contentDescription = null,
                tint = colors.textPrimary,
                modifier = Modifier.size(18.dp)
            )
            Spacer(modifier = Modifier.width(8.dp))
            Text("Import .lrc File", color = colors.textPrimary, fontWeight = FontWeight.SemiBold)
        }
        Spacer(modifier = Modifier.height(10.dp))
        OutlinedButton(
            onClick = onRetryClick,
            shape = RoundedCornerShape(14.dp)
        ) {
            Icon(
                imageVector = Icons.Rounded.Refresh,
                contentDescription = null,
                tint = colors.textPrimary,
                modifier = Modifier.size(18.dp)
            )
            Spacer(modifier = Modifier.width(8.dp))
            Text("Rescan Local Folder", color = colors.textPrimary)
        }
    }
}

@Preview(showBackground = true, widthDp = 390, heightDp = 844)
@Composable
private fun LyricsScreenPreview() {
    VyraTheme {
        LyricsScreen(
            playbackState = PlaybackUiState(
                currentSong = VyraPreviewData.sampleSongs[1],
                isPlaying = true,
                positionMs = 64_000L,
                durationMs = 166_000L
            ),
            lyricsState = UiState.Success(VyraPreviewData.sampleLyrics),
            isFavorite = true,
            onBackClick = {},
            onToggleFavorite = {},
            onPlayPauseClick = {},
            onSeekToLine = {},
            onRetryLyrics = {}
        )
    }
}
