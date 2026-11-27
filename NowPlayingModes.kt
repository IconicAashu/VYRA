package com.vyra.music.ui.screens.nowplaying

import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.background
import androidx.compose.foundation.basicMarquee
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AllInclusive
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.DragHandle
import androidx.compose.material.icons.rounded.FileOpen
import androidx.compose.material.icons.rounded.Lyrics
import androidx.compose.material.icons.rounded.MoreHoriz
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Repeat
import androidx.compose.material.icons.rounded.RepeatOne
import androidx.compose.material.icons.rounded.Shuffle
import androidx.compose.material.icons.rounded.Sync
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import com.vyra.music.R
import com.vyra.music.core.model.LyricsData
import com.vyra.music.core.model.OnlineLyricsResult
import com.vyra.music.core.model.PlaybackUiState
import com.vyra.music.core.model.RepeatMode
import com.vyra.music.core.model.Song
import com.vyra.music.core.model.UiState
import com.vyra.music.theme.VyraTheme
import com.vyra.music.ui.components.SkeletonBox
import com.vyra.music.ui.components.VyraArtworkImage
import com.vyra.music.ui.screens.lyrics.LyricsStatusBanner
import com.vyra.music.ui.screens.lyrics.OnlineLyricsSearchPanel
import com.vyra.music.ui.screens.lyrics.formatLyricsIntoVisualGroups
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.math.abs
import kotlin.math.roundToInt

@Composable
internal fun NowPlayingCompactHeader(
    song: Song,
    foregroundColor: Color,
    mutedColor: Color,
    circleBgColor: Color,
    onMoreClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val shapes = VyraTheme.shapes
    val typography = VyraTheme.typography
    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = modifier.fillMaxWidth()
    ) {
        VyraArtworkImage(
            imageUrl = song.artworkUrl,
            fallbackRes = song.fallbackArtworkRes ?: R.drawable.cover_midnight,
            contentDescription = song.title,
            shape = shapes.listArtwork,
            modifier = Modifier.size(48.dp)
        )
        Spacer(modifier = Modifier.width(12.dp))
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = song.title,
                style = typography.songTitle.copy(fontWeight = FontWeight.Bold),
                color = foregroundColor,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.basicMarquee()
            )
            Text(
                text = song.artist,
                style = typography.songSubtitle,
                color = mutedColor,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }
        Spacer(modifier = Modifier.width(10.dp))
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier
                .size(34.dp)
                .clip(CircleShape)
                .background(circleBgColor)
                .clickable(onClick = onMoreClick)
        ) {
            Icon(
                imageVector = Icons.Rounded.MoreHoriz,
                contentDescription = "More options",
                tint = foregroundColor,
                modifier = Modifier.size(20.dp)
            )
        }
    }
}

@Composable
internal fun InPlayerLyricsView(
    song: Song,
    positionMs: Long,
    lyricsState: UiState<LyricsData>,
    foregroundColor: Color,
    mutedColor: Color,
    onSeekToLine: (Long) -> Unit,
    onRetryLyrics: () -> Unit,
    onImportLrcUri: (Uri) -> Unit,
    onlineSearchState: UiState<List<OnlineLyricsResult>>? = null,
    lyricsSyncEnabled: Boolean = true,
    onlineLyricsSearchEnabled: Boolean = true,
    onSearchOnline: () -> Unit = {},
    onSelectOnlineResult: (OnlineLyricsResult) -> Unit = {},
    onDismissOnlineSearch: () -> Unit = {},
    modifier: Modifier = Modifier
) {
    val typography = VyraTheme.typography
    val accentColor = VyraTheme.colors.primary
    val listState = rememberLazyListState()
    val scope = rememberCoroutineScope()
    val haptic = LocalHapticFeedback.current

    val lrcPickerLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri != null) onImportLrcUri(uri)
    }

    val visualGroups = remember(lyricsState) {
        val lines = (lyricsState as? UiState.Success)?.data?.lines.orEmpty()
        formatLyricsIntoVisualGroups(lines)
    }

    val activeSourceIndex = remember(lyricsState, positionMs, lyricsSyncEnabled) {
        val data = (lyricsState as? UiState.Success)?.data ?: return@remember -1
        if (!data.isSynced || !lyricsSyncEnabled) return@remember -1
        var current = -1
        for (i in data.lines.indices) {
            val ts = data.lines[i].timestampMs ?: continue
            if (ts <= positionMs) current = i else break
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
            listState.animateScrollToItem(index = firstActiveGroupIndex, scrollOffset = centerOffset)
        }
    }

    Box(modifier = modifier.fillMaxSize()) {
        when (lyricsState) {
            is UiState.Loading -> {
                Column(
                    verticalArrangement = Arrangement.spacedBy(20.dp),
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(vertical = 24.dp)
                ) {
                    repeat(6) { idx ->
                        SkeletonBox(
                            modifier = Modifier
                                .fillMaxWidth(if (idx % 2 == 0) 0.82f else 0.56f)
                                .height(28.dp)
                        )
                    }
                }
            }

            is UiState.Empty, is UiState.Error -> {
                val msg = when (lyricsState) {
                    is UiState.Empty -> lyricsState.message
                    is UiState.Error -> lyricsState.message
                    else -> ""
                }
                Column(
                    verticalArrangement = Arrangement.Center,
                    modifier = Modifier.fillMaxSize()
                ) {
                    if (onlineSearchState != null) {
                        OnlineLyricsSearchPanel(
                            searchState = onlineSearchState,
                            textColor = foregroundColor,
                            mutedColor = mutedColor,
                            surfaceColor = Color.Black.copy(alpha = 0.56f),
                            accentColor = accentColor,
                            onSelectResult = onSelectOnlineResult,
                            onRetry = onSearchOnline,
                            onDismiss = onDismissOnlineSearch
                        )
                    } else {
                        InPlayerLyricsEmpty(
                            message = msg,
                            foregroundColor = foregroundColor,
                            mutedColor = mutedColor,
                            onlineSearchEnabled = onlineLyricsSearchEnabled,
                            onSearchOnlineClick = onSearchOnline,
                            onImportLrcClick = {
                                lrcPickerLauncher.launch(arrayOf("text/*", "application/octet-stream", "*/*"))
                            },
                            onRetryClick = onRetryLyrics
                        )
                    }
                }
            }

            is UiState.Success -> {
                val lines = lyricsState.data.lines
                if (lines.isEmpty()) {
                    InPlayerLyricsEmpty(
                        message = "No lyrics found for this track.",
                        foregroundColor = foregroundColor,
                        mutedColor = mutedColor,
                        onlineSearchEnabled = onlineLyricsSearchEnabled,
                        onSearchOnlineClick = onSearchOnline,
                        onImportLrcClick = {
                            lrcPickerLauncher.launch(arrayOf("text/*", "application/octet-stream", "*/*"))
                        },
                        onRetryClick = onRetryLyrics
                    )
                } else {
                    Column(modifier = Modifier.fillMaxSize()) {
                        LyricsStatusBanner(
                            isSynced = lyricsState.data.isSynced,
                            syncEnabled = lyricsSyncEnabled,
                            provider = lyricsState.data.provider,
                            canSearchOnline = onlineLyricsSearchEnabled,
                            onSearchOnline = onSearchOnline,
                            textColor = foregroundColor,
                            mutedColor = mutedColor,
                            accentColor = accentColor
                        )
                        if (onlineSearchState != null) {
                            Spacer(modifier = Modifier.height(6.dp))
                            OnlineLyricsSearchPanel(
                                searchState = onlineSearchState,
                                textColor = foregroundColor,
                                mutedColor = mutedColor,
                                surfaceColor = Color.Black.copy(alpha = 0.56f),
                                accentColor = accentColor,
                                onSelectResult = onSelectOnlineResult,
                                onRetry = onSearchOnline,
                                onDismiss = onDismissOnlineSearch
                            )
                            Spacer(modifier = Modifier.height(8.dp))
                        }
                        Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
                            LazyColumn(
                                state = listState,
                                horizontalAlignment = Alignment.CenterHorizontally,
                                contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 18.dp, bottom = 96.dp),
                                verticalArrangement = Arrangement.spacedBy(16.dp),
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
                                    val targetAlpha = when {
                                        !isSynced -> 0.92f
                                        isActive -> 1.0f
                                        else -> 0.44f
                                    }
                                    val lineAlpha by animateFloatAsState(
                                        targetValue = targetAlpha,
                                        animationSpec = tween(220),
                                        label = "inPlayerLyricAlpha"
                                    )
                                    val lineScale by animateFloatAsState(
                                        targetValue = if (isActive || !isSynced) 1f else 0.97f,
                                        animationSpec = tween(200),
                                        label = "inPlayerLyricScale"
                                    )
                                    val lineColor by animateColorAsState(
                                        targetValue = if (isActive) accentColor else foregroundColor,
                                        animationSpec = tween(220),
                                        label = "inPlayerLyricColor"
                                    )

                                    Text(
                                        text = group.text,
                                        style = typography.lyricsActive,
                                        softWrap = true,
                                        color = lineColor,
                                        textAlign = TextAlign.Center,
                                        modifier = Modifier
                                            .widthIn(max = 480.dp)
                                            .fillMaxWidth()
                                            .graphicsLayer {
                                                alpha = lineAlpha
                                                scaleX = lineScale
                                                scaleY = lineScale
                                                transformOrigin = TransformOrigin.Center
                                            }
                                            .clip(RoundedCornerShape(10.dp))
                                            .clickable(enabled = isSynced && group.timestampMs != null) {
                                                userScrolledAway = false
                                                haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                                group.timestampMs?.let(onSeekToLine)
                                            }
                                            .padding(vertical = 2.dp, horizontal = 6.dp)
                                    )
                                }
                            }

                            androidx.compose.animation.AnimatedVisibility(
                                visible = userScrolledAway && lyricsState.data.isSynced && lyricsSyncEnabled && firstActiveGroupIndex >= 0,
                                enter = fadeIn(),
                                exit = fadeOut(),
                                modifier = Modifier
                                    .align(Alignment.BottomCenter)
                                    .padding(bottom = 10.dp)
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
                                        containerColor = foregroundColor.copy(alpha = 0.22f),
                                        contentColor = foregroundColor
                                    ),
                                    contentPadding = PaddingValues(horizontal = 16.dp, vertical = 8.dp)
                                ) {
                                    Icon(
                                        imageVector = Icons.Rounded.Sync,
                                        contentDescription = null,
                                        modifier = Modifier.size(16.dp)
                                    )
                                    Spacer(modifier = Modifier.width(6.dp))
                                    Text(
                                        text = "Follow Lyrics",
                                        style = typography.caption.copy(fontWeight = FontWeight.SemiBold)
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun InPlayerLyricsEmpty(
    message: String,
    foregroundColor: Color,
    mutedColor: Color,
    onlineSearchEnabled: Boolean,
    onSearchOnlineClick: () -> Unit,
    onImportLrcClick: () -> Unit,
    onRetryClick: () -> Unit
) {
    val typography = VyraTheme.typography
    val accentColor = VyraTheme.colors.primary
    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
        modifier = Modifier
            .fillMaxSize()
            .padding(horizontal = 16.dp)
    ) {
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier
                .size(56.dp)
                .clip(CircleShape)
                .background(foregroundColor.copy(alpha = 0.14f))
        ) {
            Icon(
                imageVector = Icons.Rounded.Lyrics,
                contentDescription = null,
                tint = foregroundColor,
                modifier = Modifier.size(28.dp)
            )
        }
        Spacer(modifier = Modifier.height(14.dp))
        Text(
            text = "Lyrics Not Available",
            style = typography.sectionTitle,
            color = foregroundColor,
            textAlign = TextAlign.Center
        )
        Spacer(modifier = Modifier.height(6.dp))
        Text(
            text = message,
            style = typography.songSubtitle,
            color = mutedColor,
            textAlign = TextAlign.Center
        )
        Spacer(modifier = Modifier.height(20.dp))
        if (onlineSearchEnabled) {
            Button(
                onClick = onSearchOnlineClick,
                shape = CircleShape,
                colors = ButtonDefaults.buttonColors(
                    containerColor = accentColor,
                    contentColor = VyraTheme.colors.onPrimary
                )
            ) {
                Text("Search Lyrics Online", fontWeight = FontWeight.SemiBold)
            }
            Spacer(modifier = Modifier.height(8.dp))
        }
        Button(
            onClick = onImportLrcClick,
            shape = CircleShape,
            colors = ButtonDefaults.buttonColors(
                containerColor = foregroundColor.copy(alpha = 0.18f),
                contentColor = foregroundColor
            )
        ) {
            Icon(
                imageVector = Icons.Rounded.FileOpen,
                contentDescription = null,
                modifier = Modifier.size(18.dp)
            )
            Spacer(modifier = Modifier.width(8.dp))
            Text("Import .lrc File", fontWeight = FontWeight.SemiBold)
        }
        Spacer(modifier = Modifier.height(8.dp))
        OutlinedButton(
            onClick = onRetryClick,
            shape = CircleShape
        ) {
            Icon(
                imageVector = Icons.Rounded.Refresh,
                contentDescription = null,
                tint = foregroundColor,
                modifier = Modifier.size(18.dp)
            )
            Spacer(modifier = Modifier.width(8.dp))
            Text("Rescan Local", color = foregroundColor)
        }
    }
}

@Composable
internal fun InPlayerQueueView(
    playbackState: PlaybackUiState,
    autoplayEnabled: Boolean,
    foregroundColor: Color,
    mutedColor: Color,
    onToggleShuffle: () -> Unit,
    onCycleRepeat: () -> Unit,
    onToggleAutoplay: () -> Unit,
    onPlayAt: (Int) -> Unit,
    onMoveItem: (Int, Int) -> Unit,
    onRemoveAt: (Int) -> Unit,
    modifier: Modifier = Modifier
) {
    val shapes = VyraTheme.shapes
    val typography = VyraTheme.typography
    val haptic = LocalHapticFeedback.current
    val scope = rememberCoroutineScope()
    val density = LocalDensity.current
    val rowHeightPx = with(density) { 64.dp.toPx() }
    val removeThresholdPx = with(density) { 84.dp.toPx() }
    var draggingIndex by remember { mutableIntStateOf(-1) }
    var dragOffsetY by remember { mutableFloatStateOf(0f) }

    val queue = playbackState.queue
    val currentIndex = playbackState.currentIndex
    val upcomingStart = (currentIndex + 1).coerceAtMost(queue.size)
    val upcomingSongs = if (upcomingStart < queue.size) queue.subList(upcomingStart, queue.size) else emptyList()

    Column(modifier = modifier.fillMaxSize()) {
        Spacer(modifier = Modifier.height(14.dp))
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
            modifier = Modifier.fillMaxWidth()
        ) {
            Text(
                text = "Playing Next",
                style = typography.sectionTitle,
                color = foregroundColor
            )
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                QueueToggleCircle(
                    icon = Icons.Rounded.Shuffle,
                    contentDescription = "Shuffle",
                    isActive = playbackState.isShuffleEnabled,
                    foregroundColor = foregroundColor,
                    onClick = {
                        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onToggleShuffle()
                    }
                )
                QueueToggleCircle(
                    icon = if (playbackState.repeatMode == RepeatMode.ONE) Icons.Rounded.RepeatOne else Icons.Rounded.Repeat,
                    contentDescription = "Repeat",
                    isActive = playbackState.repeatMode != RepeatMode.OFF,
                    foregroundColor = foregroundColor,
                    onClick = {
                        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onCycleRepeat()
                    }
                )
                QueueToggleCircle(
                    icon = Icons.Rounded.AllInclusive,
                    contentDescription = "Autoplay",
                    isActive = autoplayEnabled,
                    foregroundColor = foregroundColor,
                    onClick = {
                        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onToggleAutoplay()
                    }
                )
            }
        }
        Spacer(modifier = Modifier.height(10.dp))

        if (upcomingSongs.isEmpty()) {
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .fillMaxWidth()
                    .weight(1f)
            ) {
                Text(
                    text = if (autoplayEnabled) "Autoplay will queue similar local tracks next" else "No upcoming tracks in queue",
                    style = typography.songSubtitle,
                    color = mutedColor,
                    textAlign = TextAlign.Center
                )
            }
        } else {
            LazyColumn(
                contentPadding = PaddingValues(bottom = 24.dp),
                modifier = Modifier
                    .fillMaxWidth()
                    .weight(1f)
            ) {
                itemsIndexed(upcomingSongs, key = { idx, s -> "${s.id}_$idx" }) { relIdx, song ->
                    val absIndex = upcomingStart + relIdx
                    val isDragging = draggingIndex == absIndex
                    val swipeX = remember(absIndex, song.id) { Animatable(0f) }

                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .zIndex(if (isDragging) 1f else 0f)
                    ) {
                        if (swipeX.value < -8f) {
                            Box(
                                contentAlignment = Alignment.CenterEnd,
                                modifier = Modifier
                                    .matchParentSize()
                                    .clip(shapes.listArtwork)
                                    .background(VyraTheme.colors.error.copy(alpha = 0.25f))
                                    .padding(horizontal = 16.dp)
                            ) {
                                Icon(
                                    imageVector = Icons.Rounded.DeleteOutline,
                                    contentDescription = "Remove from queue",
                                    tint = foregroundColor
                                )
                            }
                        }

                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(64.dp)
                                .offset {
                                    IntOffset(
                                        x = swipeX.value.roundToInt(),
                                        y = if (isDragging) dragOffsetY.roundToInt() else 0
                                    )
                                }
                                .clip(shapes.listArtwork)
                                .pointerInput(absIndex, song.id) {
                                    detectHorizontalDragGestures(
                                        onHorizontalDrag = { change, dragAmount ->
                                            change.consume()
                                            scope.launch {
                                                swipeX.snapTo((swipeX.value + dragAmount).coerceIn(-removeThresholdPx * 1.4f, 0f))
                                            }
                                        },
                                        onDragEnd = {
                                            scope.launch {
                                                if (swipeX.value <= -removeThresholdPx) {
                                                    haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                                                    onRemoveAt(absIndex)
                                                }
                                                swipeX.animateTo(0f, spring(0.8f, 440f))
                                            }
                                        },
                                        onDragCancel = {
                                            scope.launch { swipeX.animateTo(0f, spring(0.8f, 440f)) }
                                        }
                                    )
                                }
                                .clickable { onPlayAt(absIndex) }
                                .padding(vertical = 8.dp)
                        ) {
                            VyraArtworkImage(
                                imageUrl = song.artworkUrl,
                                fallbackRes = song.fallbackArtworkRes ?: R.drawable.cover_midnight,
                                contentDescription = song.title,
                                shape = shapes.miniPlayerArtwork,
                                modifier = Modifier.size(44.dp)
                            )
                            Spacer(modifier = Modifier.width(12.dp))
                            Column(modifier = Modifier.weight(1f)) {
                                Text(
                                    text = song.title,
                                    style = typography.songTitle,
                                    color = foregroundColor,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                                Text(
                                    text = song.artist,
                                    style = typography.songSubtitle,
                                    color = mutedColor,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                            Icon(
                                imageVector = Icons.Rounded.DragHandle,
                                contentDescription = "Reorder ${song.title}",
                                tint = mutedColor,
                                modifier = Modifier
                                    .size(40.dp)
                                    .pointerInput(absIndex) {
                                        detectDragGestures(
                                            onDragStart = {
                                                draggingIndex = absIndex
                                                dragOffsetY = 0f
                                            },
                                            onDragEnd = {
                                                draggingIndex = -1
                                                dragOffsetY = 0f
                                            },
                                            onDragCancel = {
                                                draggingIndex = -1
                                                dragOffsetY = 0f
                                            },
                                            onDrag = { change, dragAmount ->
                                                change.consume()
                                                dragOffsetY += dragAmount.y
                                                val steps = (dragOffsetY / rowHeightPx).toInt()
                                                if (steps != 0) {
                                                    val target = (draggingIndex + steps).coerceIn(upcomingStart, queue.lastIndex)
                                                    if (target != draggingIndex) {
                                                        onMoveItem(draggingIndex, target)
                                                        draggingIndex = target
                                                        dragOffsetY -= steps * rowHeightPx
                                                    }
                                                }
                                            }
                                        )
                                    }
                                    .padding(8.dp)
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun QueueToggleCircle(
    icon: ImageVector,
    contentDescription: String,
    isActive: Boolean,
    foregroundColor: Color,
    onClick: () -> Unit
) {
    val inverseColor = if (foregroundColor == Color.White) VyraTheme.colors.playerDarkForeground else Color.White
    val bgColor by animateColorAsState(
        targetValue = if (isActive) foregroundColor else foregroundColor.copy(alpha = 0.18f),
        animationSpec = tween(180),
        label = "queueToggleBg"
    )
    val iconColor by animateColorAsState(
        targetValue = if (isActive) inverseColor else foregroundColor,
        animationSpec = tween(180),
        label = "queueToggleIcon"
    )
    Box(
        contentAlignment = Alignment.Center,
        modifier = Modifier
            .size(34.dp)
            .clip(CircleShape)
            .background(bgColor)
            .clickable(onClick = onClick)
    ) {
        Icon(
            imageVector = icon,
            contentDescription = contentDescription,
            tint = iconColor,
            modifier = Modifier.size(18.dp)
        )
    }
}
