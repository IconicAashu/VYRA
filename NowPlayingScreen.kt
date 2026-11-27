package com.vyra.music.ui.screens.nowplaying

import android.net.Uri
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectVerticalDragGestures
import androidx.compose.foundation.gestures.waitForUpOrCancellation
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.QueueMusic
import androidx.compose.material.icons.rounded.Bedtime
import androidx.compose.material.icons.rounded.BluetoothAudio
import androidx.compose.material.icons.rounded.Cast
import androidx.compose.material.icons.rounded.FastForward
import androidx.compose.material.icons.rounded.FastRewind
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.FormatQuote
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.MoreHoriz
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Repeat
import androidx.compose.material.icons.rounded.RepeatOne
import androidx.compose.material.icons.rounded.Shuffle
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChange
import androidx.compose.ui.input.pointer.util.VelocityTracker
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import coil.compose.AsyncImage
import coil.request.CachePolicy
import coil.request.ImageRequest
import com.vyra.music.R
import com.vyra.music.core.model.ArtworkStyle
import com.vyra.music.core.model.LyricsData
import com.vyra.music.core.model.OnlineLyricsResult
import com.vyra.music.core.model.PlaybackUiState
import com.vyra.music.core.model.RepeatMode
import com.vyra.music.core.model.Song
import com.vyra.music.core.model.UiState
import com.vyra.music.core.model.formatTimeMs
import com.vyra.music.player.AudioOutputHelper
import com.vyra.music.theme.VyraMotion
import com.vyra.music.theme.VyraTheme
import com.vyra.music.ui.components.VyraArtworkImage
import com.vyra.music.ui.components.VyraPreviewData
import com.vyra.music.ui.components.rememberAnimatedMeshGradientColors
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.math.abs
import kotlin.math.roundToInt
import kotlin.math.roundToLong

private enum class PlayerViewMode {
    ARTWORK,
    LYRICS
}

@Composable
fun NowPlayingScreen(
    playbackState: PlaybackUiState,
    artworkStyle: ArtworkStyle,
    lyricsState: UiState<LyricsData>,
    isFavorite: Boolean,
    onCollapseClick: () -> Unit,
    onToggleFavorite: () -> Unit,
    onPlayPauseClick: () -> Unit,
    onPreviousClick: () -> Unit,
    onNextClick: () -> Unit,
    onSeekTo: (Long) -> Unit,
    onToggleShuffle: () -> Unit,
    onCycleRepeat: () -> Unit,
    onOpenLyrics: () -> Unit,
    onOpenQueue: () -> Unit,
    onOpenEqualizer: () -> Unit,
    onOpenAudioOutput: () -> Unit,
    onOpenMoreOptions: (Song) -> Unit,
    onArtistClick: (String) -> Unit,
    modifier: Modifier = Modifier,
    expansionFraction: Float = 1f,
    miniArtworkBounds: Rect? = null,
    onVerticalDragDelta: ((Float) -> Unit)? = null,
    onVerticalDragEnd: ((velocityY: Float, totalDragY: Float) -> Unit)? = null,
    onOpenSleepTimer: () -> Unit = {},
    isLyricsActive: Boolean = false,
    isQueueActive: Boolean = false,
    autoplayEnabled: Boolean = true,
    onToggleAutoplay: () -> Unit = {},
    onPlayQueueItemAt: (Int) -> Unit = {},
    onMoveQueueItem: (Int, Int) -> Unit = { _, _ -> },
    onRemoveQueueItem: (Int) -> Unit = {},
    onRetryLyrics: () -> Unit = {},
    onImportLrcUri: (Uri) -> Unit = {},
    onlineSearchState: UiState<List<OnlineLyricsResult>>? = null,
    lyricsSyncEnabled: Boolean = true,
    onlineLyricsSearchEnabled: Boolean = true,
    onSearchOnlineLyrics: () -> Unit = {},
    onSelectOnlineLyrics: (OnlineLyricsResult) -> Unit = {},
    onDismissOnlineLyrics: () -> Unit = {}
) {
    val song = playbackState.currentSong ?: VyraPreviewData.sampleSongs.first()
    val colors = VyraTheme.colors
    val shapes = VyraTheme.shapes
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    val context = LocalContext.current
    val haptic = LocalHapticFeedback.current
    val reduceMotion = VyraTheme.reduceMotion

    val meshColors = rememberAnimatedMeshGradientColors(
        artworkUrl = song.artworkUrl,
        fallbackRes = song.fallbackArtworkRes ?: R.drawable.cover_midnight
    )

    var viewMode by remember { mutableStateOf(PlayerViewMode.ARTWORK) }
    val foregroundColor = Color.White
    val foregroundMuted = Color.White.copy(alpha = 0.72f)
    val foregroundSubtle = Color.White.copy(alpha = 0.60f)
    val glassFill = Color.White.copy(alpha = 0.14f)
    val glassBorder = Color.White.copy(alpha = 0.20f)

    var horizontalSwipeAcc by remember { mutableFloatStateOf(0f) }

    val statusBarTop = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    val navBarBottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()

    val audioRouteLabel = remember(playbackState.currentSong?.id) {
        AudioOutputHelper.getAvailableOutputs(context).firstOrNull()?.name ?: "This phone"
    }

    Box(
        modifier = modifier
            .fillMaxSize()
            .background(colors.playerDarkForeground)
            .pointerInput(onVerticalDragDelta, onVerticalDragEnd) {
                if (onVerticalDragDelta != null && onVerticalDragEnd != null) {
                    val edgeMarginPx = 24.dp.toPx()
                    val touchSlop = viewConfiguration.touchSlop
                    awaitEachGesture {
                        val down = awaitFirstDown(requireUnconsumed = false)
                        if (down.position.x < edgeMarginPx || down.position.x > size.width - edgeMarginPx) {
                            return@awaitEachGesture
                        }
                        val velocityTracker = VelocityTracker()
                        var lockedVertical = false
                        var totalDx = 0f
                        var totalDy = 0f
                        var pointerId = down.id

                        while (true) {
                            val event = awaitPointerEvent()
                            val change = event.changes.firstOrNull { it.id == pointerId } ?: break
                            if (!change.pressed) {
                                if (lockedVertical) {
                                    val velocityY = velocityTracker.calculateVelocity().y
                                    onVerticalDragEnd(velocityY, totalDy)
                                }
                                break
                            }
                            if (change.isConsumed) break
                            val delta = change.positionChange()
                            totalDx += delta.x
                            totalDy += delta.y

                            if (!lockedVertical) {
                                if (abs(totalDx) > touchSlop && abs(totalDx) > abs(totalDy)) {
                                    break
                                }
                                if (totalDy > touchSlop && totalDy > abs(totalDx) * 1.15f) {
                                    lockedVertical = true
                                    change.consume()
                                    velocityTracker.addPosition(change.uptimeMillis, change.position)
                                    onVerticalDragDelta(delta.y)
                                }
                            } else {
                                change.consume()
                                velocityTracker.addPosition(change.uptimeMillis, change.position)
                                onVerticalDragDelta(delta.y)
                            }
                        }
                    }
                }
            }
    ) {
        val isImmersiveArtwork = artworkStyle == ArtworkStyle.IMMERSIVE && viewMode == PlayerViewMode.ARTWORK

        // Background artwork layer (crisp full-bleed for IMMERSIVE, blurred backdrop for ROUNDED)
        AnimatedContent(
            targetState = song,
            transitionSpec = {
                fadeIn(tween(if (reduceMotion) 0 else VyraMotion.playerArtworkCrossfadeMs)) togetherWith
                    fadeOut(tween(if (reduceMotion) 0 else VyraMotion.playerArtworkCrossfadeMs))
            },
            label = "bgArtworkCrossfade",
            modifier = Modifier
                .fillMaxSize()
                .then(if (isImmersiveArtwork) Modifier else Modifier.blur(spacing.frostedBlurRadius))
        ) { activeSong ->
            if (!activeSong.artworkUrl.isNullOrBlank() || activeSong.fallbackArtworkRes != null) {
                VyraArtworkImage(
                    imageUrl = activeSong.artworkUrl,
                    fallbackRes = activeSong.fallbackArtworkRes ?: R.drawable.cover_midnight,
                    contentDescription = null,
                    shape = RectangleShape,
                    modifier = Modifier.fillMaxSize()
                )
            } else {
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(
                            Brush.linearGradient(
                                colors = listOf(
                                    meshColors.primary,
                                    meshColors.secondary,
                                    meshColors.tertiary
                                )
                            )
                        )
                )
            }
        }

        // Contrast scrim behind text and playback controls
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(
                    if (isImmersiveArtwork) {
                        Brush.verticalGradient(
                            0.0f to Color.Black.copy(alpha = 0.42f),
                            0.32f to Color.Black.copy(alpha = 0.14f),
                            0.60f to Color.Black.copy(alpha = 0.56f),
                            1.0f to Color.Black.copy(alpha = 0.88f)
                        )
                    } else {
                        Brush.verticalGradient(
                            0.0f to Color.Black.copy(alpha = 0.48f),
                            0.28f to Color.Black.copy(alpha = 0.34f),
                            0.60f to Color.Black.copy(alpha = 0.56f),
                            1.0f to Color.Black.copy(alpha = 0.86f)
                        )
                    }
                )
        )

        if (viewMode == PlayerViewMode.LYRICS) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(Color.Black.copy(alpha = 0.48f))
            )
        }

        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(top = statusBarTop, bottom = navBarBottom)
        ) {
            // Top bar: grabber + down arrow + audio output
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = spacing.screenHorizontal, vertical = spacing.sm)
            ) {
                // Grabber centered at top
                Box(
                    modifier = Modifier
                        .align(Alignment.TopCenter)
                        .size(width = spacing.playerGrabberWidth, height = spacing.playerGrabberHeight)
                        .clip(CircleShape)
                        .background(Color.White.copy(alpha = 0.44f))
                )

                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = spacing.sm)
                ) {
                    Box(
                        contentAlignment = Alignment.Center,
                        modifier = Modifier
                            .size(40.dp)
                            .clip(CircleShape)
                            .background(glassFill)
                            .border(spacing.dockBorderWidth, glassBorder, CircleShape)
                            .clickable(onClick = onCollapseClick)
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.KeyboardArrowDown,
                            contentDescription = "Collapse player",
                            tint = foregroundColor,
                            modifier = Modifier.size(26.dp)
                        )
                    }

                    Box(
                        contentAlignment = Alignment.Center,
                        modifier = Modifier
                            .clip(CircleShape)
                            .background(glassFill)
                            .border(spacing.dockBorderWidth, glassBorder, CircleShape)
                            .clickable(onClick = onOpenAudioOutput)
                            .padding(horizontal = spacing.md, vertical = spacing.xs + 2.dp)
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(spacing.xs)
                        ) {
                            Icon(
                                imageVector = if (audioRouteLabel.contains("phone", ignoreCase = true)) {
                                    Icons.Rounded.Cast
                                } else {
                                    Icons.Rounded.BluetoothAudio
                                },
                                contentDescription = "Audio output",
                                tint = foregroundColor,
                                modifier = Modifier.size(16.dp)
                            )
                            Text(
                                text = audioRouteLabel,
                                style = typography.caption,
                                color = foregroundColor,
                                maxLines = 1
                            )
                        }
                    }
                }
            }

            if (viewMode == PlayerViewMode.LYRICS) {
                NowPlayingCompactHeader(
                    song = song,
                    foregroundColor = foregroundColor,
                    mutedColor = foregroundMuted,
                    circleBgColor = glassFill,
                    onMoreClick = { onOpenMoreOptions(song) },
                    modifier = Modifier.padding(horizontal = spacing.screenHorizontal)
                )
                Spacer(modifier = Modifier.height(spacing.sm))
                InPlayerLyricsView(
                    song = song,
                    positionMs = playbackState.positionMs,
                    lyricsState = lyricsState,
                    foregroundColor = foregroundColor,
                    mutedColor = foregroundMuted,
                    onSeekToLine = onSeekTo,
                    onRetryLyrics = onRetryLyrics,
                    onImportLrcUri = onImportLrcUri,
                    onlineSearchState = onlineSearchState,
                    lyricsSyncEnabled = lyricsSyncEnabled,
                    onlineLyricsSearchEnabled = onlineLyricsSearchEnabled,
                    onSearchOnline = onSearchOnlineLyrics,
                    onSelectOnlineResult = onSelectOnlineLyrics,
                    onDismissOnlineSearch = onDismissOnlineLyrics,
                    modifier = Modifier
                        .weight(1f)
                        .fillMaxWidth()
                )
            } else {
                // Foreground artwork preserving original aspect ratio for ROUNDED, or open full-bleed canvas for IMMERSIVE
                Box(
                    contentAlignment = Alignment.Center,
                    modifier = Modifier
                        .weight(1f)
                        .fillMaxWidth()
                        .padding(horizontal = spacing.panelPadding, vertical = spacing.sm)
                        .pointerInput(song.id) {
                            detectHorizontalDragGestures(
                                onDragStart = { horizontalSwipeAcc = 0f },
                                onHorizontalDrag = { _, dragAmount ->
                                    horizontalSwipeAcc += dragAmount
                                },
                                onDragEnd = {
                                    when {
                                        horizontalSwipeAcc < -80f -> {
                                            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                            onNextClick()
                                        }
                                        horizontalSwipeAcc > 80f -> {
                                            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                            onPreviousClick()
                                        }
                                    }
                                    horizontalSwipeAcc = 0f
                                },
                                onDragCancel = { horizontalSwipeAcc = 0f }
                            )
                        }
                ) {
                    if (!isImmersiveArtwork) {
                        AnimatedContent(
                            targetState = song,
                            transitionSpec = {
                                fadeIn(tween(if (reduceMotion) 0 else VyraMotion.playerArtworkCrossfadeMs)) togetherWith
                                    fadeOut(tween(if (reduceMotion) 0 else VyraMotion.playerArtworkCrossfadeMs))
                            },
                            label = "fgArtworkCrossfade"
                        ) { activeSong ->
                            Box(
                                contentAlignment = Alignment.Center,
                                modifier = Modifier
                                    .fillMaxSize()
                                    .padding(spacing.xs)
                            ) {
                                when {
                                    !activeSong.artworkUrl.isNullOrBlank() -> {
                                        AsyncImage(
                                            model = ImageRequest.Builder(context)
                                                .data(activeSong.artworkUrl)
                                                .memoryCachePolicy(CachePolicy.ENABLED)
                                                .diskCachePolicy(CachePolicy.ENABLED)
                                                .crossfade(true)
                                                .build(),
                                            placeholder = activeSong.fallbackArtworkRes?.let { painterResource(it) },
                                            error = activeSong.fallbackArtworkRes?.let { painterResource(it) },
                                            contentDescription = activeSong.title,
                                            contentScale = ContentScale.Fit,
                                            modifier = Modifier
                                                .fillMaxSize()
                                                .clip(shapes.playerArtworkRounded)
                                        )
                                    }
                                    activeSong.fallbackArtworkRes != null -> {
                                        Image(
                                            painter = painterResource(activeSong.fallbackArtworkRes),
                                            contentDescription = activeSong.title,
                                            contentScale = ContentScale.Fit,
                                            modifier = Modifier
                                                .fillMaxSize()
                                                .clip(shapes.playerArtworkRounded)
                                        )
                                    }
                                    else -> {
                                        Box(
                                            contentAlignment = Alignment.Center,
                                            modifier = Modifier
                                                .size(220.dp)
                                                .shadow(16.dp, shapes.playerArtworkRounded)
                                                .clip(shapes.playerArtworkRounded)
                                                .background(glassFill)
                                        ) {
                                            Icon(
                                                imageVector = Icons.Rounded.MusicNote,
                                                contentDescription = activeSong.title,
                                                tint = foregroundColor.copy(alpha = 0.72f),
                                                modifier = Modifier.size(64.dp)
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Bottom third controls
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = spacing.panelPadding)
                    .padding(bottom = spacing.md)
            ) {
                if (viewMode == PlayerViewMode.ARTWORK) {
                    TitleAndActionsRow(
                        song = song,
                        isFavorite = isFavorite,
                        foregroundColor = foregroundColor,
                        foregroundMuted = foregroundMuted,
                        glassFill = glassFill,
                        glassBorder = glassBorder,
                        onArtistClick = {
                            if (song.artistId.isNotBlank()) onArtistClick(song.artistId)
                        },
                        onToggleFavorite = {
                            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            onToggleFavorite()
                        },
                        onMoreClick = { onOpenMoreOptions(song) }
                    )
                    Spacer(modifier = Modifier.height(spacing.md))
                }

                SeekSection(
                    song = song,
                    positionMs = playbackState.positionMs,
                    durationMs = playbackState.durationMs,
                    foregroundColor = foregroundColor,
                    foregroundSubtle = foregroundSubtle,
                    onSeekTo = onSeekTo
                )

                Spacer(modifier = Modifier.height(spacing.md))

                ImmersiveTransportRow(
                    isPlaying = playbackState.isPlaying,
                    isBuffering = playbackState.isBuffering,
                    shuffleEnabled = playbackState.isShuffleEnabled,
                    repeatMode = playbackState.repeatMode,
                    foregroundColor = foregroundColor,
                    accentColor = colors.primary,
                    glassFill = glassFill,
                    glassBorder = glassBorder,
                    onToggleShuffle = {
                        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onToggleShuffle()
                    },
                    onPreviousClick = {
                        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onPreviousClick()
                    },
                    onPlayPauseClick = {
                        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onPlayPauseClick()
                    },
                    onNextClick = {
                        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onNextClick()
                    },
                    onCycleRepeat = {
                        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onCycleRepeat()
                    },
                    onRewindStep = {
                        val target = (playbackState.positionMs - 4000L).coerceAtLeast(0L)
                        onSeekTo(target)
                    },
                    onFastForwardStep = {
                        val maxMs = playbackState.durationMs.coerceAtLeast(0L)
                        val target = (playbackState.positionMs + 4000L).coerceAtMost(maxMs)
                        onSeekTo(target)
                    }
                )

                Spacer(modifier = Modifier.height(spacing.itemSpacing))

                // Extras glass row: Lyrics, Queue, Sleep Timer, Equalizer
                ExtrasGlassRow(
                    isLyricsActive = viewMode == PlayerViewMode.LYRICS,
                    sleepTimerActive = (playbackState.sleepTimerRemainingMs ?: 0L) > 0L,
                    foregroundColor = foregroundColor,
                    accentColor = colors.primary,
                    glassFill = glassFill,
                    glassBorder = glassBorder,
                    onToggleLyrics = {
                        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        viewMode = if (viewMode == PlayerViewMode.LYRICS) {
                            PlayerViewMode.ARTWORK
                        } else {
                            PlayerViewMode.LYRICS
                        }
                    },
                    onOpenQueue = {
                        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onOpenQueue()
                    },
                    onOpenSleepTimer = {
                        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onOpenSleepTimer()
                    },
                    onOpenEqualizer = {
                        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onOpenEqualizer()
                    }
                )
            }
        }
    }
}

@Composable
private fun TitleAndActionsRow(
    song: Song,
    isFavorite: Boolean,
    foregroundColor: Color,
    foregroundMuted: Color,
    glassFill: Color,
    glassBorder: Color,
    onArtistClick: () -> Unit,
    onToggleFavorite: () -> Unit,
    onMoreClick: () -> Unit
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    val favScale = remember { Animatable(1f) }
    LaunchedEffect(isFavorite) {
        favScale.animateTo(
            1.22f,
            spring(
                dampingRatio = VyraMotion.playerHeartBounceDamping,
                stiffness = VyraMotion.playerHeartBounceStiffness
            )
        )
        favScale.animateTo(1f, spring(dampingRatio = 0.7f, stiffness = 400f))
    }

    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier.fillMaxWidth()
    ) {
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = song.title,
                style = typography.nowPlayingTitle,
                color = foregroundColor,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis
            )
            Spacer(modifier = Modifier.height(2.dp))
            Text(
                text = song.artist,
                style = typography.nowPlayingArtist,
                color = foregroundMuted,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.clickable(onClick = onArtistClick)
            )
        }

        Spacer(modifier = Modifier.width(spacing.sm))

        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier
                .size(40.dp)
                .clip(CircleShape)
                .background(glassFill)
                .border(spacing.dockBorderWidth, glassBorder, CircleShape)
                .clickable(onClick = onToggleFavorite)
                .scale(favScale.value)
        ) {
            Icon(
                imageVector = if (isFavorite) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder,
                contentDescription = if (isFavorite) "Remove from favorites" else "Save to favorites",
                tint = if (isFavorite) colors.primary else foregroundColor,
                modifier = Modifier.size(20.dp)
            )
        }

        Spacer(modifier = Modifier.width(spacing.sm))

        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier
                .size(40.dp)
                .clip(CircleShape)
                .background(glassFill)
                .border(spacing.dockBorderWidth, glassBorder, CircleShape)
                .clickable(onClick = onMoreClick)
        ) {
            Icon(
                imageVector = Icons.Rounded.MoreHoriz,
                contentDescription = "More song options",
                tint = foregroundColor,
                modifier = Modifier.size(20.dp)
            )
        }
    }
}

@Composable
private fun SeekSection(
    song: Song,
    positionMs: Long,
    durationMs: Long,
    foregroundColor: Color,
    foregroundSubtle: Color,
    onSeekTo: (Long) -> Unit
) {
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    var isDragging by remember { mutableStateOf(false) }
    var dragFraction by remember { mutableFloatStateOf(0f) }

    val safeDurationMs = durationMs.coerceAtLeast(1L)
    val rawFraction = if (isDragging) {
        dragFraction
    } else {
        (positionMs.toFloat() / safeDurationMs.toFloat()).coerceIn(0f, 1f)
    }

    val smoothFraction by animateFloatAsState(
        targetValue = rawFraction,
        animationSpec = if (isDragging) tween(0) else tween(120, easing = LinearEasing),
        label = "seekSmoothFraction"
    )

    val displayedPosMs = if (isDragging) {
        calculateSeekPositionMs(dragFraction, safeDurationMs)
    } else {
        positionMs
    }
    val remainingMs = (safeDurationMs - displayedPosMs).coerceAtLeast(0L)
    val formatBadge = remember(song.mimeType, song.filePath) {
        resolveAudioFormatBadge(song.mimeType, song.filePath)
    }

    Column(modifier = Modifier.fillMaxWidth()) {
        ImmersiveSeekBar(
            fraction = smoothFraction,
            isDragging = isDragging,
            timeBubbleText = displayedPosMs.formatTimeMs(),
            foregroundColor = foregroundColor,
            onDragStartFraction = { frac ->
                isDragging = true
                dragFraction = frac
            },
            onDragFraction = { frac ->
                dragFraction = frac
            },
            onDragEnd = {
                val targetMs = calculateSeekPositionMs(dragFraction, safeDurationMs)
                isDragging = false
                onSeekTo(targetMs)
            },
            onDragCancel = { isDragging = false }
        )
        Spacer(modifier = Modifier.height(spacing.xs))
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
            modifier = Modifier.fillMaxWidth()
        ) {
            Text(
                text = displayedPosMs.formatTimeMs(),
                style = typography.caption.copy(fontFeatureSettings = "tnum"),
                color = foregroundSubtle
            )
            if (formatBadge != null) {
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(4.dp))
                        .background(foregroundColor.copy(alpha = 0.14f))
                        .padding(horizontal = 6.dp, vertical = 2.dp)
                ) {
                    Text(
                        text = formatBadge,
                        style = typography.dockLabel,
                        color = foregroundColor.copy(alpha = 0.85f)
                    )
                }
            }
            Text(
                text = "-${remainingMs.formatTimeMs()}",
                style = typography.caption.copy(fontFeatureSettings = "tnum"),
                color = foregroundSubtle
            )
        }
    }
}

@Composable
private fun ImmersiveSeekBar(
    fraction: Float,
    isDragging: Boolean,
    timeBubbleText: String,
    foregroundColor: Color,
    onDragStartFraction: (Float) -> Unit,
    onDragFraction: (Float) -> Unit,
    onDragEnd: () -> Unit,
    onDragCancel: () -> Unit
) {
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    val accentColor = VyraTheme.colors.primary
    val haptic = LocalHapticFeedback.current
    var widthPx by remember { mutableFloatStateOf(1f) }
    var lastHapticBucket by remember { mutableStateOf(-1) }

    val trackHeight by animateDpAsState(
        targetValue = if (isDragging) spacing.playerSeekBarActiveTrackHeight else spacing.playerSeekBarTrackHeight,
        animationSpec = tween(VyraMotion.playerSeekTrackExpandMs),
        label = "seekTrackHeight"
    )
    val thumbRadius by animateDpAsState(
        targetValue = if (isDragging) 8.dp else 4.dp,
        animationSpec = spring(dampingRatio = 0.7f, stiffness = 450f),
        label = "seekThumbRadius"
    )

    Box(
        modifier = Modifier
            .fillMaxWidth()
            .height(spacing.playerSeekBarTouchHeight + 24.dp)
            .onSizeChanged { widthPx = it.width.toFloat().coerceAtLeast(1f) }
            .pointerInput(Unit) {
                detectTapGestures { offset ->
                    val f = calculateSeekFraction(offset.x, widthPx)
                    haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                    onDragStartFraction(f)
                    onDragEnd()
                }
            }
            .pointerInput(Unit) {
                detectHorizontalDragGestures(
                    onDragStart = { offset ->
                        val f = calculateSeekFraction(offset.x, widthPx)
                        lastHapticBucket = (f * 24f).roundToInt()
                        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onDragStartFraction(f)
                    },
                    onHorizontalDrag = { change, _ ->
                        change.consume()
                        val f = calculateSeekFraction(change.position.x, widthPx)
                        val bucket = (f * 24f).roundToInt()
                        if (bucket != lastHapticBucket) {
                            lastHapticBucket = bucket
                            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        }
                        onDragFraction(f)
                    },
                    onDragEnd = {
                        lastHapticBucket = -1
                        onDragEnd()
                    },
                    onDragCancel = {
                        lastHapticBucket = -1
                        onDragCancel()
                    }
                )
            }
    ) {
        // Floating time bubble while scrubbing
        AnimatedVisibility(
            visible = isDragging,
            enter = fadeIn(tween(120)) + scaleIn(initialScale = 0.85f),
            exit = fadeOut(tween(120)) + scaleOut(targetScale = 0.85f),
            modifier = Modifier
                .align(Alignment.TopStart)
                .offset {
                    val bubbleHalfPx = 24.dp.toPx()
                    val x = (fraction * widthPx - bubbleHalfPx)
                        .coerceIn(0f, (widthPx - bubbleHalfPx * 2f).coerceAtLeast(0f))
                    IntOffset(x.roundToInt(), 0)
                }
        ) {
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .clip(CircleShape)
                    .background(Color.Black.copy(alpha = 0.72f))
                    .border(spacing.dockBorderWidth, Color.White.copy(alpha = 0.25f), CircleShape)
                    .padding(horizontal = 8.dp, vertical = 3.dp)
            ) {
                Text(
                    text = timeBubbleText,
                    style = typography.dockLabel.copy(fontFeatureSettings = "tnum"),
                    color = Color.White
                )
            }
        }

        Canvas(
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .fillMaxWidth()
                .height(spacing.playerSeekBarTouchHeight)
        ) {
            val hPx = trackHeight.toPx()
            val centerY = size.height / 2f
            val cornerRadius = hPx / 2f

            drawRoundRect(
                color = foregroundColor.copy(alpha = 0.30f),
                topLeft = Offset(0f, centerY - hPx / 2f),
                size = androidx.compose.ui.geometry.Size(size.width, hPx),
                cornerRadius = androidx.compose.ui.geometry.CornerRadius(cornerRadius, cornerRadius)
            )

            val playedWidth = (size.width * fraction).coerceIn(0f, size.width)
            if (playedWidth > 0f) {
                drawRoundRect(
                    color = accentColor.copy(alpha = 0.95f),
                    topLeft = Offset(0f, centerY - hPx / 2f),
                    size = androidx.compose.ui.geometry.Size(playedWidth, hPx),
                    cornerRadius = androidx.compose.ui.geometry.CornerRadius(cornerRadius, cornerRadius)
                )
            }

            drawCircle(
                color = foregroundColor,
                radius = thumbRadius.toPx(),
                center = Offset(playedWidth, centerY)
            )
        }
    }
}

@Composable
private fun ImmersiveTransportRow(
    isPlaying: Boolean,
    isBuffering: Boolean,
    shuffleEnabled: Boolean,
    repeatMode: RepeatMode,
    foregroundColor: Color,
    accentColor: Color,
    glassFill: Color,
    glassBorder: Color,
    onToggleShuffle: () -> Unit,
    onPreviousClick: () -> Unit,
    onPlayPauseClick: () -> Unit,
    onNextClick: () -> Unit,
    onCycleRepeat: () -> Unit,
    onRewindStep: () -> Unit,
    onFastForwardStep: () -> Unit
) {
    val spacing = VyraTheme.spacing
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween,
        modifier = Modifier.fillMaxWidth()
    ) {
        Icon(
            imageVector = Icons.Rounded.Shuffle,
            contentDescription = "Shuffle",
            tint = if (shuffleEnabled) accentColor else foregroundColor.copy(alpha = 0.68f),
            modifier = Modifier
                .size(40.dp)
                .clip(CircleShape)
                .clickable(onClick = onToggleShuffle)
                .padding(9.dp)
        )

        RepeatableHoldTransportButton(
            icon = Icons.Rounded.FastRewind,
            contentDescription = "Previous or hold to rewind",
            tint = foregroundColor,
            buttonSize = spacing.playerSkipButtonSize,
            iconSize = spacing.playerSkipIconSize,
            onTap = onPreviousClick,
            onHoldStep = onRewindStep
        )

        ImmersivePlayPauseButton(
            isPlaying = isPlaying,
            isBuffering = isBuffering,
            tint = foregroundColor,
            glassFill = glassFill,
            glassBorder = glassBorder,
            onClick = onPlayPauseClick
        )

        RepeatableHoldTransportButton(
            icon = Icons.Rounded.FastForward,
            contentDescription = "Next or hold to fast forward",
            tint = foregroundColor,
            buttonSize = spacing.playerSkipButtonSize,
            iconSize = spacing.playerSkipIconSize,
            onTap = onNextClick,
            onHoldStep = onFastForwardStep
        )

        Icon(
            imageVector = if (repeatMode == RepeatMode.ONE) Icons.Rounded.RepeatOne else Icons.Rounded.Repeat,
            contentDescription = "Repeat",
            tint = if (repeatMode != RepeatMode.OFF) accentColor else foregroundColor.copy(alpha = 0.68f),
            modifier = Modifier
                .size(40.dp)
                .clip(CircleShape)
                .clickable(onClick = onCycleRepeat)
                .padding(9.dp)
        )
    }
}

@Composable
private fun ImmersivePlayPauseButton(
    isPlaying: Boolean,
    isBuffering: Boolean,
    tint: Color,
    glassFill: Color,
    glassBorder: Color,
    onClick: () -> Unit
) {
    val spacing = VyraTheme.spacing
    val interactionSource = remember { MutableInteractionSource() }
    val isPressed by interactionSource.collectIsPressedAsState()
    val scale by animateFloatAsState(
        targetValue = if (isPressed) VyraMotion.playerControlPressedScale else 1f,
        animationSpec = spring(dampingRatio = 0.65f, stiffness = 480f),
        label = "playPauseScale"
    )

    Box(
        contentAlignment = Alignment.Center,
        modifier = Modifier
            .size(spacing.playerPlayPauseButtonSize)
            .scale(scale)
            .clip(CircleShape)
            .background(glassFill)
            .border(spacing.dockBorderWidth, glassBorder, CircleShape)
            .semantics {
                contentDescription = if (isPlaying) "Pause" else "Play"
            }
            .clickable(
                interactionSource = interactionSource,
                indication = null,
                onClick = onClick
            )
    ) {
        if (isBuffering) {
            CircularProgressIndicator(
                color = tint,
                strokeWidth = 2.5.dp,
                modifier = Modifier.size(34.dp)
            )
        } else {
            AnimatedContent(
                targetState = isPlaying,
                transitionSpec = {
                    (scaleIn(initialScale = 0.65f, animationSpec = spring(dampingRatio = 0.7f, stiffness = 500f)) + fadeIn(tween(150)))
                        .togetherWith(scaleOut(targetScale = 0.65f, animationSpec = tween(110)) + fadeOut(tween(110)))
                },
                label = "playPauseMorph"
            ) { playing ->
                Icon(
                    imageVector = if (playing) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                    contentDescription = null,
                    tint = tint,
                    modifier = Modifier.size(spacing.playerPlayPauseIconSize)
                )
            }
        }
    }
}

@Composable
private fun ExtrasGlassRow(
    isLyricsActive: Boolean,
    sleepTimerActive: Boolean,
    foregroundColor: Color,
    accentColor: Color,
    glassFill: Color,
    glassBorder: Color,
    onToggleLyrics: () -> Unit,
    onOpenQueue: () -> Unit,
    onOpenSleepTimer: () -> Unit,
    onOpenEqualizer: () -> Unit
) {
    val spacing = VyraTheme.spacing
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceEvenly,
        modifier = Modifier
            .fillMaxWidth()
            .height(spacing.playerExtrasRowHeight)
            .clip(CircleShape)
            .background(glassFill)
            .border(spacing.dockBorderWidth, glassBorder, CircleShape)
            .padding(horizontal = spacing.md)
    ) {
        ExtrasActionIcon(
            icon = Icons.Rounded.FormatQuote,
            contentDescription = "Lyrics",
            active = isLyricsActive,
            foregroundColor = foregroundColor,
            accentColor = accentColor,
            onClick = onToggleLyrics
        )
        ExtrasActionIcon(
            icon = Icons.AutoMirrored.Rounded.QueueMusic,
            contentDescription = "Queue",
            active = false,
            foregroundColor = foregroundColor,
            accentColor = accentColor,
            onClick = onOpenQueue
        )
        ExtrasActionIcon(
            icon = Icons.Rounded.Bedtime,
            contentDescription = "Sleep Timer",
            active = sleepTimerActive,
            foregroundColor = foregroundColor,
            accentColor = accentColor,
            onClick = onOpenSleepTimer
        )
        ExtrasActionIcon(
            icon = Icons.Rounded.GraphicEq,
            contentDescription = "Equalizer",
            active = false,
            foregroundColor = foregroundColor,
            accentColor = accentColor,
            onClick = onOpenEqualizer
        )
    }
}

@Composable
private fun ExtrasActionIcon(
    icon: ImageVector,
    contentDescription: String,
    active: Boolean,
    foregroundColor: Color,
    accentColor: Color,
    onClick: () -> Unit
) {
    val spacing = VyraTheme.spacing
    Box(
        contentAlignment = Alignment.Center,
        modifier = Modifier
            .size(width = spacing.playerBottomActionWidth, height = spacing.playerBottomActionHeight)
            .clip(CircleShape)
            .background(if (active) foregroundColor.copy(alpha = 0.20f) else Color.Transparent)
            .clickable(onClick = onClick)
    ) {
        Icon(
            imageVector = icon,
            contentDescription = contentDescription,
            tint = if (active) accentColor else foregroundColor.copy(alpha = 0.85f),
            modifier = Modifier.size(spacing.playerSubtleModeIconSize)
        )
    }
}

@Composable
private fun RepeatableHoldTransportButton(
    icon: ImageVector,
    contentDescription: String,
    tint: Color,
    buttonSize: androidx.compose.ui.unit.Dp,
    iconSize: androidx.compose.ui.unit.Dp,
    onTap: () -> Unit,
    onHoldStep: () -> Unit
) {
    val scope = rememberCoroutineScope()
    val haptic = LocalHapticFeedback.current
    val currentOnTap by rememberUpdatedState(onTap)
    val currentOnHoldStep by rememberUpdatedState(onHoldStep)
    var isPressed by remember { mutableStateOf(false) }

    val scale by animateFloatAsState(
        targetValue = if (isPressed) VyraMotion.playerControlPressedScale else 1f,
        animationSpec = spring(dampingRatio = 0.65f, stiffness = 480f),
        label = "holdTransportScale"
    )

    Box(
        contentAlignment = Alignment.Center,
        modifier = Modifier
            .size(buttonSize)
            .scale(scale)
            .clip(CircleShape)
            .semantics {
                this.contentDescription = contentDescription
            }
            .pointerInput(Unit) {
                awaitEachGesture {
                    awaitFirstDown(requireUnconsumed = false)
                    isPressed = true
                    var didHold = false
                    val holdJob = scope.launch {
                        delay(380L)
                        didHold = true
                        haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                        while (true) {
                            currentOnHoldStep()
                            delay(240L)
                        }
                    }
                    val up = waitForUpOrCancellation()
                    holdJob.cancel()
                    isPressed = false
                    if (up != null && !didHold) {
                        currentOnTap()
                    }
                }
            }
    ) {
        Icon(
            imageVector = icon,
            contentDescription = null,
            tint = tint,
            modifier = Modifier.size(iconSize)
        )
    }
}

internal fun resolveAudioFormatBadge(mimeType: String, filePath: String): String? {
    val mime = mimeType.lowercase()
    val ext = filePath.substringAfterLast('.', "").lowercase()
    return when {
        "flac" in mime || ext == "flac" -> "Lossless • FLAC"
        "alac" in mime || ext == "alac" -> "Lossless"
        "wav" in mime || ext == "wav" -> "Lossless • WAV"
        "aac" in mime || "mp4" in mime || ext == "m4a" || ext == "aac" -> "AAC"
        "ogg" in mime || "opus" in mime || ext == "ogg" || ext == "opus" -> "OGG"
        "mpeg" in mime || ext == "mp3" -> "MP3"
        else -> null
    }
}

internal fun calculateSeekFraction(dragX: Float, widthPx: Float): Float {
    if (widthPx <= 0f) return 0f
    return (dragX / widthPx).coerceIn(0f, 1f)
}

internal fun calculateSeekPositionMs(fraction: Float, durationMs: Long): Long {
    val clamped = fraction.coerceIn(0f, 1f)
    return (clamped * durationMs.coerceAtLeast(0L)).roundToLong()
}

@Preview(showBackground = true)
@Composable
private fun NowPlayingScreenPreview() {
    VyraTheme {
        NowPlayingScreen(
            playbackState = PlaybackUiState(
                currentSong = VyraPreviewData.sampleSongs.first(),
                isPlaying = true,
                positionMs = 45_000L,
                durationMs = 240_000L
            ),
            artworkStyle = ArtworkStyle.ROUNDED,
            lyricsState = UiState.Empty("No lyrics"),
            isFavorite = true,
            onCollapseClick = {},
            onToggleFavorite = {},
            onPlayPauseClick = {},
            onPreviousClick = {},
            onNextClick = {},
            onSeekTo = {},
            onToggleShuffle = {},
            onCycleRepeat = {},
            onOpenLyrics = {},
            onOpenQueue = {},
            onOpenEqualizer = {},
            onOpenAudioOutput = {},
            onOpenMoreOptions = {},
            onArtistClick = {}
        )
    }
}
