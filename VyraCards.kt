package com.vyra.music.ui.components

import androidx.annotation.DrawableRes
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.basicMarquee
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectVerticalDragGestures
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.FastForward
import androidx.compose.material.icons.rounded.FastRewind
import androidx.compose.material.icons.rounded.MoreVert
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.WifiOff
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.boundsInRoot
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import coil.compose.AsyncImage
import coil.request.CachePolicy
import coil.request.ImageRequest
import com.vyra.music.R
import com.vyra.music.core.model.PlaybackUiState
import com.vyra.music.core.model.Playlist
import com.vyra.music.core.model.Song
import com.vyra.music.theme.VyraMotion
import com.vyra.music.theme.VyraTheme

@Composable
fun VyraArtworkImage(
    imageUrl: String?,
    @DrawableRes fallbackRes: Int? = null,
    contentDescription: String?,
    modifier: Modifier = Modifier,
    shape: Shape = VyraTheme.shapes.artwork
) {
    val colors = VyraTheme.colors
    val context = LocalContext.current

    Box(
        contentAlignment = Alignment.Center,
        modifier = modifier
            .clip(shape)
            .background(colors.primaryTint)
    ) {
        if (!imageUrl.isNullOrBlank()) {
            AsyncImage(
                model = ImageRequest.Builder(context)
                    .data(imageUrl)
                    .memoryCachePolicy(CachePolicy.ENABLED)
                    .diskCachePolicy(CachePolicy.ENABLED)
                    .crossfade(true)
                    .build(),
                placeholder = fallbackRes?.let { painterResource(it) },
                error = fallbackRes?.let { painterResource(it) },
                contentDescription = contentDescription,
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize()
            )
        } else if (fallbackRes != null) {
            Image(
                painter = painterResource(fallbackRes),
                contentDescription = contentDescription,
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize()
            )
        } else {
            Icon(
                imageVector = Icons.Rounded.MusicNote,
                contentDescription = contentDescription,
                tint = colors.primary,
                modifier = Modifier.size(28.dp)
            )
        }
    }
}

@Composable
fun PlaylistHeroCard(
    playlist: Playlist,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = VyraTheme.colors
    val shapes = VyraTheme.shapes

    Box(
        modifier = modifier
            .width(120.dp)
            .height(156.dp)
            .shadow(
                elevation = 10.dp,
                shape = shapes.playlistCard,
                ambientColor = colors.cardShadow,
                spotColor = colors.cardShadow
            )
            .clip(shapes.playlistCard)
            .clickable(onClick = onClick)
    ) {
        VyraArtworkImage(
            imageUrl = playlist.artworkUrl,
            fallbackRes = playlist.fallbackArtworkRes ?: R.drawable.cover_happiness,
            contentDescription = playlist.title,
            shape = shapes.playlistCard,
            modifier = Modifier.fillMaxSize()
        )
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(60.dp)
                .background(
                    Brush.verticalGradient(
                        colors = if (playlist.overlayTextDark) {
                            listOf(Color.White.copy(alpha = 0.45f), Color.Transparent)
                        } else {
                            listOf(Color.Black.copy(alpha = 0.36f), Color.Transparent)
                        }
                    )
                )
        )
        Text(
            text = playlist.title,
            style = VyraTheme.typography.songTitle.copy(
                fontWeight = FontWeight.SemiBold
            ),
            color = if (playlist.overlayTextDark) Color(0xFF1F3828) else Color.White,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            textAlign = TextAlign.Center,
            modifier = Modifier
                .align(Alignment.TopCenter)
                .padding(top = 14.dp, start = 10.dp, end = 10.dp)
        )
    }
}

@Composable
fun SongListCard(
    song: Song,
    isActive: Boolean,
    isPlaying: Boolean,
    onClick: () -> Unit,
    onMoreClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = VyraTheme.colors
    val shapes = VyraTheme.shapes

    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = modifier
            .fillMaxWidth()
            .shadow(
                elevation = if (isActive) 10.dp else 6.dp,
                shape = shapes.songCard,
                ambientColor = if (isActive) colors.primaryGlow else colors.cardShadow,
                spotColor = if (isActive) colors.primaryGlow else colors.cardShadow
            )
            .clip(shapes.songCard)
            .background(colors.surface)
            .clickable(onClick = onClick)
            .padding(horizontal = 14.dp, vertical = 12.dp)
    ) {
        // Circular album artwork with active play/pause indicator badge
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier.size(46.dp)
        ) {
            VyraArtworkImage(
                imageUrl = song.artworkUrl,
                fallbackRes = song.fallbackArtworkRes ?: R.drawable.cover_midnight,
                contentDescription = song.title,
                shape = CircleShape,
                modifier = Modifier.fillMaxSize()
            )
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .fillMaxSize()
                    .clip(CircleShape)
                    .background(
                        if (isActive) colors.primary.copy(alpha = 0.80f)
                        else colors.primaryTint.copy(alpha = 0.72f)
                    )
            ) {
                Icon(
                    imageVector = if (isActive && isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                    contentDescription = if (isActive && isPlaying) "Playing" else "Play ${song.title}",
                    tint = if (isActive) colors.onPrimary else colors.primary,
                    modifier = Modifier.size(22.dp)
                )
            }
        }

        Spacer(modifier = Modifier.width(14.dp))

        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = song.title,
                style = VyraTheme.typography.songTitle.copy(
                    fontSize = VyraTheme.typography.body.fontSize,
                    fontWeight = FontWeight.SemiBold
                ),
                color = if (isActive) colors.primary else colors.textPrimary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            Spacer(modifier = Modifier.height(2.dp))
            Text(
                text = song.artist,
                style = VyraTheme.typography.artistDescription.copy(
                    fontSize = VyraTheme.typography.caption.fontSize
                ),
                color = colors.textSecondary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }

        Spacer(modifier = Modifier.width(8.dp))

        if (song.durationSeconds > 0) {
            Text(
                text = song.formattedDuration,
                style = VyraTheme.typography.caption,
                color = if (isActive) colors.primary else colors.textSecondary
            )
        }

        IconButton(
            onClick = onMoreClick,
            modifier = Modifier.size(32.dp)
        ) {
            Icon(
                imageVector = Icons.Rounded.MoreVert,
                contentDescription = "More options for ${song.title}",
                tint = colors.textSecondary,
                modifier = Modifier.size(18.dp)
            )
        }
    }
}

@Composable
fun MiniPlayerBar(
    playbackState: PlaybackUiState,
    onBarClick: () -> Unit,
    onPlayPauseClick: () -> Unit,
    modifier: Modifier = Modifier,
    isFloating: Boolean = false,
    onArtworkBoundsChanged: ((Rect) -> Unit)? = null,
    onBoundsChanged: ((Rect) -> Unit)? = null,
    onSwipeUpToExpand: (() -> Unit)? = null,
    onNextClick: (() -> Unit)? = null,
    onPreviousClick: (() -> Unit)? = null
) {
    val song = playbackState.currentSong ?: return
    val colors = VyraTheme.colors
    val shapes = VyraTheme.shapes
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    val targetShape = shapes.miniPlayerDock
    var swipeDragY by remember { mutableFloatStateOf(0f) }
    var swipeDragXAcc by remember { mutableFloatStateOf(0f) }
    var slideDirection by remember { mutableStateOf(1) }

    val interactionSource = remember { MutableInteractionSource() }
    val isPressed by interactionSource.collectIsPressedAsState()
    val cardScale by animateFloatAsState(
        targetValue = if (isPressed) 0.985f else 1f,
        animationSpec = tween(VyraMotion.playerControlPressDurationMs),
        label = "miniCardScale"
    )

    Box(
        modifier = modifier
            .then(
                if (isFloating) {
                    Modifier
                        .padding(horizontal = spacing.miniPlayerHorizontalMargin)
                        .widthIn(max = spacing.miniPlayerMaxWidth)
                        .fillMaxWidth()
                } else {
                    Modifier.fillMaxWidth()
                }
            )
            .onGloballyPositioned { coords ->
                onBoundsChanged?.invoke(coords.boundsInRoot())
            }
            .scale(cardScale)
            .shadow(
                elevation = if (isFloating) spacing.dockShadowElevation else 0.dp,
                shape = targetShape,
                ambientColor = colors.cardShadow,
                spotColor = colors.cardShadow
            )
            .clip(targetShape)
            .background(colors.surface)
            .border(spacing.miniPlayerBorderWidth, colors.divider, targetShape)
            .pointerInput(onSwipeUpToExpand) {
                detectVerticalDragGestures(
                    onDragStart = { swipeDragY = 0f },
                    onVerticalDrag = { _, dragAmount ->
                        if (dragAmount < 0f) {
                            swipeDragY += dragAmount
                        }
                    },
                    onDragEnd = {
                        if (swipeDragY < -36f) onSwipeUpToExpand?.invoke()
                        swipeDragY = 0f
                    },
                    onDragCancel = { swipeDragY = 0f }
                )
            }
            .pointerInput(onNextClick, onPreviousClick) {
                detectHorizontalDragGestures(
                    onDragStart = { swipeDragXAcc = 0f },
                    onHorizontalDrag = { _, dragAmount -> swipeDragXAcc += dragAmount },
                    onDragEnd = {
                        when {
                            swipeDragXAcc < -56f && onNextClick != null -> {
                                slideDirection = 1
                                onNextClick()
                            }
                            swipeDragXAcc > 56f && onPreviousClick != null -> {
                                slideDirection = -1
                                onPreviousClick()
                            }
                        }
                        swipeDragXAcc = 0f
                    },
                    onDragCancel = { swipeDragXAcc = 0f }
                )
            }
            .clickable(
                interactionSource = interactionSource,
                indication = null,
                onClick = onBarClick
            )
            .then(if (isFloating) Modifier else Modifier.navigationBarsPadding())
            .height(spacing.miniPlayerHeight)
    ) {
        AnimatedContent(
            targetState = song,
            transitionSpec = {
                (slideInHorizontally(tween(220)) { width -> slideDirection * (width / 3) } + fadeIn(tween(220)))
                    .togetherWith(slideOutHorizontally(tween(180)) { width -> -slideDirection * (width / 3) } + fadeOut(tween(160)))
            },
            label = "miniSongSlide",
            modifier = Modifier.fillMaxSize()
        ) { activeSong ->
            BoxWithConstraints(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(horizontal = spacing.miniPlayerPadding)
            ) {
                val showArtistSubtitle = maxHeight >= 52.dp
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.fillMaxSize()
                ) {
                    VyraArtworkImage(
                        imageUrl = activeSong.artworkUrl,
                        fallbackRes = activeSong.fallbackArtworkRes ?: R.drawable.cover_midnight,
                        contentDescription = activeSong.title,
                        shape = shapes.miniPlayerArtwork,
                        modifier = Modifier
                            .size(spacing.miniPlayerArtworkSize)
                            .onGloballyPositioned { coords ->
                                onArtworkBoundsChanged?.invoke(coords.boundsInRoot())
                            }
                    )

                    Spacer(modifier = Modifier.width(spacing.md))

                    Column(
                        verticalArrangement = Arrangement.Center,
                        modifier = Modifier.weight(1f)
                    ) {
                        Text(
                            text = activeSong.title,
                            style = typography.miniPlayerTitle,
                            color = colors.textPrimary,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                        if (showArtistSubtitle && activeSong.artist.isNotBlank()) {
                            Text(
                                text = activeSong.artist,
                                style = typography.miniPlayerSubtitle,
                                color = colors.textSecondary,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                        }
                    }

                    Spacer(modifier = Modifier.width(spacing.xs))

                    if (onPreviousClick != null) {
                        MiniTransportButton(
                            contentDescription = "Previous track",
                            onClick = {
                                slideDirection = -1
                                onPreviousClick()
                            },
                            size = 38.dp
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.FastRewind,
                                contentDescription = null,
                                tint = colors.textPrimary,
                                modifier = Modifier.size(22.dp)
                            )
                        }
                    }

                    MiniTransportButton(
                        contentDescription = if (playbackState.isPlaying) "Pause" else "Play",
                        onClick = onPlayPauseClick,
                        size = 40.dp
                    ) {
                        AnimatedContent(
                            targetState = playbackState.isPlaying,
                            transitionSpec = {
                                (fadeIn(tween(130)) + scaleIn(initialScale = 0.80f, animationSpec = tween(130)))
                                    .togetherWith(fadeOut(tween(100)) + scaleOut(targetScale = 0.80f, animationSpec = tween(100)))
                            },
                            label = "miniPlayPause"
                        ) { playing ->
                            Icon(
                                imageVector = if (playing) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                                contentDescription = null,
                                tint = colors.textPrimary,
                                modifier = Modifier.size(spacing.miniPlayerIconSize)
                            )
                        }
                    }

                    if (onNextClick != null) {
                        MiniTransportButton(
                            contentDescription = "Next track",
                            onClick = {
                                slideDirection = 1
                                onNextClick()
                            },
                            size = 38.dp
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.FastForward,
                                contentDescription = null,
                                tint = colors.textPrimary,
                                modifier = Modifier.size(22.dp)
                            )
                        }
                    }
                }
            }
        }

        // Thin progress line along the very bottom of the mini player
        if (playbackState.durationMs > 0L) {
            Box(
                modifier = Modifier
                    .align(Alignment.BottomStart)
                    .fillMaxWidth()
                    .height(spacing.miniPlayerProgressHeight)
            ) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(spacing.miniPlayerProgressHeight)
                        .background(colors.divider.copy(alpha = 0.35f))
                )
                Box(
                    modifier = Modifier
                        .fillMaxWidth(playbackState.progressFraction.coerceIn(0f, 1f))
                        .height(spacing.miniPlayerProgressHeight)
                        .background(colors.primary)
                )
            }
        }
    }
}

@Composable
private fun MiniTransportButton(
    contentDescription: String,
    onClick: () -> Unit,
    size: androidx.compose.ui.unit.Dp,
    modifier: Modifier = Modifier,
    content: @Composable () -> Unit
) {
    val interactionSource = remember { MutableInteractionSource() }
    val isPressed by interactionSource.collectIsPressedAsState()
    val pressScale by animateFloatAsState(
        targetValue = if (isPressed) VyraMotion.playerControlPressedScale else 1f,
        animationSpec = tween(VyraMotion.playerControlPressDurationMs),
        label = "miniTransportPressScale"
    )
    Box(
        contentAlignment = Alignment.Center,
        modifier = modifier
            .size(size)
            .scale(pressScale)
            .clip(CircleShape)
            .semantics { this.contentDescription = contentDescription }
            .clickable(
                interactionSource = interactionSource,
                indication = null,
                role = Role.Button,
                onClick = onClick
            )
    ) {
        content()
    }
}

@Composable
fun SkeletonBox(
    modifier: Modifier = Modifier,
    shape: Shape = RoundedCornerShape(12.dp)
) {
    val colors = VyraTheme.colors
    val infiniteTransition = rememberInfiniteTransition(label = "skeleton")
    val alpha by infiniteTransition.animateFloat(
        initialValue = 0.35f,
        targetValue = 0.75f,
        animationSpec = infiniteRepeatable(
            animation = tween(900),
            repeatMode = RepeatMode.Reverse
        ),
        label = "skeletonAlpha"
    )
    Box(
        modifier = modifier
            .clip(shape)
            .background(colors.divider.copy(alpha = alpha))
    )
}

@Composable
fun SongListSkeleton(count: Int = 5) {
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        repeat(count) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(VyraTheme.shapes.songCard)
                    .background(VyraTheme.colors.surface)
                    .padding(horizontal = 14.dp, vertical = 12.dp)
            ) {
                SkeletonBox(modifier = Modifier.size(46.dp), shape = CircleShape)
                Spacer(modifier = Modifier.width(14.dp))
                Column(modifier = Modifier.weight(1f)) {
                    SkeletonBox(modifier = Modifier.fillMaxWidth(0.65f).height(14.dp))
                    Spacer(modifier = Modifier.height(6.dp))
                    SkeletonBox(modifier = Modifier.fillMaxWidth(0.42f).height(11.dp))
                }
                Spacer(modifier = Modifier.width(12.dp))
                SkeletonBox(modifier = Modifier.width(34.dp).height(12.dp))
            }
        }
    }
}

@Composable
fun VyraEmptyOrErrorCard(
    title: String,
    message: String,
    isNetworkError: Boolean = false,
    onRetry: (() -> Unit)? = null,
    modifier: Modifier = Modifier
) {
    val colors = VyraTheme.colors
    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
        modifier = modifier
            .fillMaxWidth()
            .shadow(
                elevation = 6.dp,
                shape = VyraTheme.shapes.card,
                ambientColor = colors.cardShadow,
                spotColor = colors.cardShadow
            )
            .clip(VyraTheme.shapes.card)
            .background(colors.surface)
            .padding(24.dp)
    ) {
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier
                .size(56.dp)
                .clip(CircleShape)
                .background(colors.primaryTint)
        ) {
            Icon(
                imageVector = if (isNetworkError) Icons.Rounded.WifiOff else Icons.Rounded.MusicNote,
                contentDescription = null,
                tint = colors.primary,
                modifier = Modifier.size(28.dp)
            )
        }
        Spacer(modifier = Modifier.height(14.dp))
        Text(
            text = title,
            style = VyraTheme.typography.sectionTitle,
            color = colors.textPrimary,
            textAlign = TextAlign.Center
        )
        Spacer(modifier = Modifier.height(6.dp))
        Text(
            text = message,
            style = VyraTheme.typography.artistDescription,
            color = colors.textSecondary,
            textAlign = TextAlign.Center
        )
        if (onRetry != null) {
            Spacer(modifier = Modifier.height(18.dp))
            VyraPrimaryButton(
                text = "Try Again",
                onClick = onRetry,
                modifier = Modifier.width(160.dp)
            )
        }
    }
}
