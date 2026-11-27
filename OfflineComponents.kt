package com.vyra.music.ui.components

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.gestures.detectVerticalDragGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.PlaylistAdd
import androidx.compose.material.icons.automirrored.rounded.PlaylistPlay
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.FolderOpen
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.LibraryMusic
import androidx.compose.material.icons.rounded.MoreHoriz
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Shuffle
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import kotlin.math.roundToInt
import com.vyra.music.R
import com.vyra.music.core.model.Song
import com.vyra.music.data.local.OfflineLibraryUtils
import com.vyra.music.theme.VyraTheme

@Composable
fun ApplePlayShuffleButtonRow(
    onPlayClick: () -> Unit,
    onShuffleClick: () -> Unit,
    enabled: Boolean = true,
    modifier: Modifier = Modifier
) {
    val colors = VyraTheme.colors
    val shapes = VyraTheme.shapes
    val typography = VyraTheme.typography
    Row(
        horizontalArrangement = Arrangement.spacedBy(14.dp),
        modifier = modifier.fillMaxWidth()
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.Center,
            modifier = Modifier
                .weight(1f)
                .height(46.dp)
                .clip(shapes.button)
                .background(colors.surface)
                .clickable(enabled = enabled, onClick = onPlayClick)
        ) {
            Icon(
                imageVector = Icons.Rounded.PlayArrow,
                contentDescription = null,
                tint = if (enabled) colors.primary else colors.textDisabled,
                modifier = Modifier.size(20.dp)
            )
            Spacer(modifier = Modifier.width(6.dp))
            Text(
                text = "Play",
                style = typography.button,
                color = if (enabled) colors.primary else colors.textDisabled
            )
        }
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.Center,
            modifier = Modifier
                .weight(1f)
                .height(46.dp)
                .clip(shapes.button)
                .background(colors.surface)
                .clickable(enabled = enabled, onClick = onShuffleClick)
        ) {
            Icon(
                imageVector = Icons.Rounded.Shuffle,
                contentDescription = null,
                tint = if (enabled) colors.primary else colors.textDisabled,
                modifier = Modifier.size(20.dp)
            )
            Spacer(modifier = Modifier.width(6.dp))
            Text(
                text = "Shuffle",
                style = typography.button,
                color = if (enabled) colors.primary else colors.textDisabled
            )
        }
    }
}

fun formatTracksFooterSummary(songs: List<Song>): String {
    val count = songs.size
    val totalSeconds = songs.sumOf { it.durationSeconds.coerceAtLeast(0) }
    val totalMinutes = (totalSeconds / 60).coerceAtLeast(1)
    val songLabel = if (count == 1) "1 song" else "$count songs"
    val minLabel = if (totalMinutes == 1) "1 minute" else "$totalMinutes minutes"
    return "$songLabel, $minLabel"
}

@Composable
fun AnimatedEqualizerBars(
    color: Color,
    modifier: Modifier = Modifier
) {
    val transition = rememberInfiniteTransition(label = "eqBars")
    val bar1 by transition.animateFloat(
        initialValue = 0.3f,
        targetValue = 1.0f,
        animationSpec = infiniteRepeatable(tween(340), RepeatMode.Reverse),
        label = "eqBar1"
    )
    val bar2 by transition.animateFloat(
        initialValue = 0.9f,
        targetValue = 0.25f,
        animationSpec = infiniteRepeatable(tween(420), RepeatMode.Reverse),
        label = "eqBar2"
    )
    val bar3 by transition.animateFloat(
        initialValue = 0.45f,
        targetValue = 0.95f,
        animationSpec = infiniteRepeatable(tween(300), RepeatMode.Reverse),
        label = "eqBar3"
    )
    Row(
        horizontalArrangement = Arrangement.spacedBy(2.5.dp),
        verticalAlignment = Alignment.Bottom,
        modifier = modifier.height(16.dp)
    ) {
        listOf(bar1, bar2, bar3).forEach { fraction ->
            Box(
                modifier = Modifier
                    .width(3.dp)
                    .height((16.dp * fraction).coerceAtLeast(4.dp))
                    .clip(CircleShape)
                    .background(color)
            )
        }
    }
}

@Composable
fun OfflineSectionHeader(
    title: String,
    modifier: Modifier = Modifier,
    actionLabel: String? = null,
    showChevron: Boolean = false,
    onActionClick: (() -> Unit)? = null
) {
    val colors = VyraTheme.colors
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween,
        modifier = modifier
            .fillMaxWidth()
            .then(
                if (onActionClick != null && showChevron && actionLabel == null) {
                    Modifier
                        .clip(RoundedCornerShape(8.dp))
                        .clickable(onClick = onActionClick)
                } else {
                    Modifier
                }
            )
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier.weight(1f)
        ) {
            Text(
                text = title,
                style = VyraTheme.typography.sectionTitle,
                color = colors.textPrimary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            if (showChevron && onActionClick != null && actionLabel == null) {
                Icon(
                    imageVector = Icons.Rounded.ChevronRight,
                    contentDescription = "See all $title",
                    tint = colors.textSecondary,
                    modifier = Modifier.size(22.dp)
                )
            }
        }
        if (actionLabel != null && onActionClick != null) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier
                    .clip(RoundedCornerShape(8.dp))
                    .clickable(onClick = onActionClick)
                    .padding(horizontal = 6.dp, vertical = 4.dp)
            ) {
                Text(
                    text = actionLabel,
                    style = VyraTheme.typography.caption.copy(fontWeight = FontWeight.SemiBold),
                    color = colors.primary
                )
                if (showChevron) {
                    Icon(
                        imageVector = Icons.Rounded.ChevronRight,
                        contentDescription = null,
                        tint = colors.primary,
                        modifier = Modifier.size(16.dp)
                    )
                }
            }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
fun AppleLiteTrackRow(
    song: Song,
    isCurrent: Boolean,
    isPlaying: Boolean,
    onClick: () -> Unit,
    onMoreClick: () -> Unit,
    modifier: Modifier = Modifier,
    subtitleOverride: String? = null,
    showDivider: Boolean = true,
    trackNumber: Int? = null,
    onSwipePlayNext: (() -> Unit)? = null,
    onSwipeFavorite: (() -> Unit)? = null,
    onSwipeAddToPlaylist: (() -> Unit)? = null
) {
    val colors = VyraTheme.colors
    val shapes = VyraTheme.shapes
    val spacing = VyraTheme.spacing
    val density = LocalDensity.current
    val haptic = LocalHapticFeedback.current
    val scope = rememberCoroutineScope()
    val swipeOffsetX = remember(song.id) { Animatable(0f) }
    val maxSwipePx = with(density) { 88.dp.toPx() }
    val triggerThresholdPx = with(density) { 58.dp.toPx() }
    val leftSwipeAction = onSwipeAddToPlaylist ?: onSwipeFavorite
    val swipeEnabled = onSwipePlayNext != null || leftSwipeAction != null

    Column(modifier = modifier.fillMaxWidth()) {
        Box(modifier = Modifier.fillMaxWidth()) {
            if (swipeEnabled && swipeOffsetX.value > 4f && onSwipePlayNext != null) {
                Box(
                    contentAlignment = Alignment.CenterStart,
                    modifier = Modifier
                        .matchParentSize()
                        .clip(shapes.listArtwork)
                        .background(colors.primary.copy(alpha = 0.16f))
                        .padding(horizontal = 16.dp)
                ) {
                    Icon(
                        imageVector = Icons.AutoMirrored.Rounded.PlaylistPlay,
                        contentDescription = "Play Next",
                        tint = colors.primary,
                        modifier = Modifier.size(24.dp)
                    )
                }
            } else if (swipeEnabled && swipeOffsetX.value < -4f && leftSwipeAction != null) {
                Box(
                    contentAlignment = Alignment.CenterEnd,
                    modifier = Modifier
                        .matchParentSize()
                        .clip(shapes.listArtwork)
                        .background(colors.primary.copy(alpha = 0.16f))
                        .padding(horizontal = 16.dp)
                ) {
                    Icon(
                        imageVector = if (onSwipeAddToPlaylist != null) {
                            Icons.AutoMirrored.Rounded.PlaylistAdd
                        } else if (song.isFavorite) {
                            Icons.Rounded.Favorite
                        } else {
                            Icons.Rounded.FavoriteBorder
                        },
                        contentDescription = if (onSwipeAddToPlaylist != null) "Add to Playlist" else "Toggle Favorite",
                        tint = colors.primary,
                        modifier = Modifier.size(22.dp)
                    )
                }
            }

            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier
                    .fillMaxWidth()
                    .offset { IntOffset(swipeOffsetX.value.roundToInt(), 0) }
                    .heightIn(min = spacing.listRowHeight)
                    .background(colors.background)
                    .then(
                        if (swipeEnabled) {
                            Modifier.pointerInput(song.id, onSwipePlayNext, leftSwipeAction) {
                                detectHorizontalDragGestures(
                                    onHorizontalDrag = { change, dragAmount ->
                                        change.consume()
                                        scope.launch {
                                            val minX = if (leftSwipeAction != null) -maxSwipePx else 0f
                                            val maxX = if (onSwipePlayNext != null) maxSwipePx else 0f
                                            swipeOffsetX.snapTo((swipeOffsetX.value + dragAmount).coerceIn(minX, maxX))
                                        }
                                    },
                                    onDragEnd = {
                                        val current = swipeOffsetX.value
                                        scope.launch {
                                            when {
                                                current >= triggerThresholdPx && onSwipePlayNext != null -> {
                                                    haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                                                    onSwipePlayNext()
                                                }
                                                current <= -triggerThresholdPx && leftSwipeAction != null -> {
                                                    haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                                                    leftSwipeAction()
                                                }
                                            }
                                            swipeOffsetX.animateTo(0f, spring(dampingRatio = 0.78f, stiffness = 480f))
                                        }
                                    },
                                    onDragCancel = {
                                        scope.launch {
                                            swipeOffsetX.animateTo(0f, spring(dampingRatio = 0.8f, stiffness = 480f))
                                        }
                                    }
                                )
                            }
                        } else {
                            Modifier
                        }
                    )
                    .combinedClickable(
                        onClick = onClick,
                        onLongClick = {
                            haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                            onMoreClick()
                        }
                    )
                    .padding(vertical = 8.dp)
            ) {
            if (trackNumber != null) {
                Text(
                    text = trackNumber.toString(),
                    style = VyraTheme.typography.songSubtitle.copy(fontFeatureSettings = "tnum"),
                    color = if (isCurrent) colors.primary else colors.textSecondary,
                    textAlign = TextAlign.Center,
                    modifier = Modifier.width(28.dp)
                )
                Spacer(modifier = Modifier.width(8.dp))
            }
            Box(contentAlignment = Alignment.Center) {
                VyraArtworkImage(
                    imageUrl = song.artworkUrl,
                    fallbackRes = song.fallbackArtworkRes ?: R.drawable.cover_midnight,
                    contentDescription = song.title,
                    shape = shapes.listArtwork,
                    modifier = Modifier.size(spacing.listArtworkSize)
                )
                if (isCurrent) {
                    Box(
                        contentAlignment = Alignment.Center,
                        modifier = Modifier
                            .size(spacing.listArtworkSize)
                            .clip(shapes.listArtwork)
                            .background(colors.primary.copy(alpha = 0.72f))
                    ) {
                        if (isPlaying) {
                            AnimatedEqualizerBars(color = colors.onPrimary)
                        } else {
                            Icon(
                                imageVector = Icons.Rounded.PlayArrow,
                                contentDescription = "Paused",
                                tint = colors.onPrimary,
                                modifier = Modifier.size(22.dp)
                            )
                        }
                    }
                }
            }

            Spacer(modifier = Modifier.width(12.dp))

            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = song.title,
                    style = VyraTheme.typography.songTitle,
                    color = if (isCurrent) colors.primary else colors.textPrimary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
                Spacer(modifier = Modifier.height(2.dp))
                Text(
                    text = subtitleOverride ?: buildString {
                        append(song.artist)
                        if (song.album.isNotBlank() && song.album != "Unknown Album") {
                            append(" • ")
                            append(song.album)
                        }
                    },
                    style = VyraTheme.typography.songSubtitle,
                    color = colors.textSecondary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }

            Spacer(modifier = Modifier.width(8.dp))

            Text(
                text = song.formattedDuration,
                style = VyraTheme.typography.caption,
                color = colors.textSecondary
            )

            IconButton(
                onClick = onMoreClick,
                modifier = Modifier.size(48.dp)
            ) {
                Icon(
                    imageVector = Icons.Rounded.MoreHoriz,
                    contentDescription = "More options for ${song.title}",
                    tint = colors.textSecondary,
                    modifier = Modifier.size(20.dp)
                )
            }
            }
        }
        if (showDivider) {
            HorizontalDivider(
                color = colors.divider,
                thickness = 0.5.dp,
                modifier = Modifier.padding(start = 60.dp)
            )
        }
    }
}

@Composable
fun AppleHighlightedText(
    text: String,
    query: String,
    style: TextStyle,
    baseColor: Color,
    highlightColor: Color,
    maxLines: Int = 1,
    modifier: Modifier = Modifier
) {
    val normQuery = OfflineLibraryUtils.normalizeForSearch(query)
    val annotated = remember(text, normQuery, baseColor, highlightColor) {
        if (normQuery.isEmpty()) {
            buildAnnotatedString { append(text) }
        } else {
            val normText = OfflineLibraryUtils.normalizeForSearch(text)
            val idx = normText.indexOf(normQuery)
            if (idx < 0 || idx + normQuery.length > text.length) {
                buildAnnotatedString { append(text) }
            } else {
                buildAnnotatedString {
                    append(text.substring(0, idx))
                    withStyle(SpanStyle(color = highlightColor, fontWeight = FontWeight.SemiBold)) {
                        append(text.substring(idx, idx + normQuery.length))
                    }
                    append(text.substring(idx + normQuery.length))
                }
            }
        }
    }
    Text(
        text = annotated,
        style = style,
        color = baseColor,
        maxLines = maxLines,
        overflow = TextOverflow.Ellipsis,
        modifier = modifier
    )
}

@Composable
fun AlphabetFastScroller(
    letters: List<String>,
    onLetterSelected: (String) -> Unit,
    modifier: Modifier = Modifier
) {
    if (letters.isEmpty()) return
    val colors = VyraTheme.colors
    var containerHeightPx by remember { mutableIntStateOf(0) }

    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.SpaceEvenly,
        modifier = modifier
            .onSizeChanged { containerHeightPx = it.height }
            .pointerInput(letters) {
                detectVerticalDragGestures(
                    onDragStart = { offset ->
                        if (containerHeightPx > 0) {
                            val idx = ((offset.y / containerHeightPx) * letters.size)
                                .toInt()
                                .coerceIn(0, letters.lastIndex)
                            onLetterSelected(letters[idx])
                        }
                    },
                    onVerticalDrag = { change, _ ->
                        change.consume()
                        if (containerHeightPx > 0) {
                            val idx = ((change.position.y / containerHeightPx) * letters.size)
                                .toInt()
                                .coerceIn(0, letters.lastIndex)
                            onLetterSelected(letters[idx])
                        }
                    }
                )
            }
            .padding(vertical = 4.dp, horizontal = 2.dp)
    ) {
        letters.forEach { letter ->
            Text(
                text = letter,
                color = colors.primary,
                style = VyraTheme.typography.dockLabel,
                fontWeight = FontWeight.SemiBold,
                modifier = Modifier
                    .clip(CircleShape)
                    .clickable { onLetterSelected(letter) }
                    .padding(horizontal = 4.dp, vertical = 0.5.dp)
            )
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
fun SquareArtworkTile(
    title: String,
    subtitle: String,
    artworkUrl: String?,
    fallbackRes: Int,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    onLongClick: (() -> Unit)? = null
) {
    val colors = VyraTheme.colors
    val shapes = VyraTheme.shapes
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    val haptic = LocalHapticFeedback.current
    Column(
        modifier = modifier
            .width(spacing.homeCardSize)
            .clip(RoundedCornerShape(12.dp))
            .combinedClickable(
                onClick = onClick,
                onLongClick = onLongClick?.let { cb ->
                    {
                        haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                        cb()
                    }
                }
            )
            .padding(bottom = 4.dp)
    ) {
        VyraArtworkImage(
            imageUrl = artworkUrl,
            fallbackRes = fallbackRes,
            contentDescription = title,
            shape = shapes.card,
            modifier = Modifier.size(spacing.homeCardSize)
        )
        Spacer(modifier = Modifier.height(spacing.sm))
        Text(
            text = title,
            style = typography.homeCardTitle,
            color = colors.textPrimary,
            maxLines = 2,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.padding(horizontal = 2.dp)
        )
        Spacer(modifier = Modifier.height(2.dp))
        Text(
            text = subtitle,
            style = typography.homeCardSubtitle,
            color = colors.textSecondary,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.padding(horizontal = 2.dp)
        )
    }
}

@Composable
fun ArtistCircleTile(
    name: String,
    artworkUrl: String?,
    fallbackRes: Int,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = VyraTheme.colors
    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        modifier = modifier
            .width(96.dp)
            .clip(RoundedCornerShape(12.dp))
            .clickable(onClick = onClick)
            .padding(vertical = 4.dp)
    ) {
        VyraArtworkImage(
            imageUrl = artworkUrl,
            fallbackRes = fallbackRes,
            contentDescription = name,
            shape = CircleShape,
            modifier = Modifier.size(84.dp)
        )
        Spacer(modifier = Modifier.height(8.dp))
        Text(
            text = name,
            style = VyraTheme.typography.caption.copy(fontWeight = FontWeight.Medium),
            color = colors.textPrimary,
            textAlign = TextAlign.Center,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
    }
}

@Composable
fun AudioPermissionPromptCard(
    onGrantPermissionClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = VyraTheme.colors
    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        modifier = modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(22.dp))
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
                imageVector = Icons.Rounded.LibraryMusic,
                contentDescription = null,
                tint = colors.primary,
                modifier = Modifier.size(28.dp)
            )
        }
        Spacer(modifier = Modifier.height(14.dp))
        Text(
            text = "Access Local Audio",
            style = VyraTheme.typography.sectionTitle,
            color = colors.textPrimary,
            textAlign = TextAlign.Center
        )
        Spacer(modifier = Modifier.height(6.dp))
        Text(
            text = "VYRA plays music stored directly on your device without an internet connection. Allow audio access to scan your local library.",
            style = VyraTheme.typography.body,
            color = colors.textSecondary,
            textAlign = TextAlign.Center
        )
        Spacer(modifier = Modifier.height(18.dp))
        Button(
            onClick = onGrantPermissionClick,
            shape = RoundedCornerShape(14.dp),
            colors = ButtonDefaults.buttonColors(
                containerColor = colors.primary,
                contentColor = colors.onPrimary
            )
        ) {
            Text(
                text = "Grant Audio Access",
                style = VyraTheme.typography.button
            )
        }
    }
}

@Composable
fun OfflineEmptyLibraryCard(
    isScanning: Boolean,
    onRescanClick: () -> Unit,
    modifier: Modifier = Modifier,
    onPickFolderClick: (() -> Unit)? = null
) {
    val colors = VyraTheme.colors
    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        modifier = modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(22.dp))
            .background(colors.surface)
            .padding(24.dp)
    ) {
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier
                .size(56.dp)
                .clip(CircleShape)
                .background(colors.panel)
        ) {
            Icon(
                imageVector = Icons.Rounded.MusicNote,
                contentDescription = null,
                tint = colors.primary,
                modifier = Modifier.size(28.dp)
            )
        }
        Spacer(modifier = Modifier.height(14.dp))
        Text(
            text = if (isScanning) "Scanning Device Audio…" else "No Local Music Found",
            style = VyraTheme.typography.sectionTitle,
            color = colors.textPrimary,
            textAlign = TextAlign.Center
        )
        Spacer(modifier = Modifier.height(6.dp))
        Text(
            text = if (isScanning) {
                "Indexing audio files, albums, and artists from your storage."
            } else {
                "Pick a folder with MP3, FLAC, M4A, or WAV files or rescan your device storage."
            },
            style = VyraTheme.typography.body,
            color = colors.textSecondary,
            textAlign = TextAlign.Center
        )
        if (!isScanning) {
            Spacer(modifier = Modifier.height(16.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                if (onPickFolderClick != null) {
                    Button(
                        onClick = onPickFolderClick,
                        shape = RoundedCornerShape(14.dp),
                        colors = ButtonDefaults.buttonColors(
                            containerColor = colors.primary,
                            contentColor = colors.onPrimary
                        )
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.FolderOpen,
                            contentDescription = null,
                            modifier = Modifier.size(18.dp)
                        )
                        Spacer(modifier = Modifier.width(6.dp))
                        Text(
                            text = "Pick Music Folder",
                            style = VyraTheme.typography.button
                        )
                    }
                }
                Button(
                    onClick = onRescanClick,
                    shape = RoundedCornerShape(14.dp),
                    colors = ButtonDefaults.buttonColors(
                        containerColor = if (onPickFolderClick != null) colors.panel else colors.primary,
                        contentColor = if (onPickFolderClick != null) colors.textPrimary else colors.onPrimary
                    )
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Refresh,
                        contentDescription = null,
                        modifier = Modifier.size(18.dp)
                    )
                    Spacer(modifier = Modifier.width(6.dp))
                    Text(
                        text = "Rescan",
                        style = VyraTheme.typography.button
                    )
                }
            }
        }
    }
}

@Composable
fun AppleCollapsingTopBar(
    title: String,
    isCollapsed: Boolean,
    modifier: Modifier = Modifier,
    trailingAction: @Composable () -> Unit = {}
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    Column(
        modifier = modifier
            .fillMaxWidth()
            .background(if (isCollapsed) colors.surface.copy(alpha = 0.94f) else Color.Transparent)
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(48.dp)
                .padding(horizontal = spacing.screenHorizontal)
        ) {
            if (isCollapsed) {
                Text(
                    text = title,
                    style = typography.screenTitle,
                    color = colors.textPrimary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.align(Alignment.Center)
                )
            }
            Box(modifier = Modifier.align(Alignment.CenterEnd)) {
                trailingAction()
            }
        }
        if (isCollapsed) {
            HorizontalDivider(
                color = colors.divider,
                thickness = spacing.dockDividerThickness
            )
        }
    }
}

@Composable
fun HomeShimmerPlaceholder(modifier: Modifier = Modifier) {
    val spacing = VyraTheme.spacing
    val shapes = VyraTheme.shapes
    Column(
        verticalArrangement = Arrangement.spacedBy(spacing.sectionGap),
        modifier = modifier.fillMaxWidth()
    ) {
        SkeletonBox(
            modifier = Modifier
                .fillMaxWidth(0.86f)
                .height(340.dp),
            shape = shapes.card
        )
        SkeletonBox(modifier = Modifier.width(160.dp).height(22.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            repeat(2) {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    SkeletonBox(modifier = Modifier.size(spacing.homeCardSize), shape = shapes.card)
                    SkeletonBox(modifier = Modifier.width(120.dp).height(14.dp))
                    SkeletonBox(modifier = Modifier.width(84.dp).height(12.dp))
                }
            }
        }
    }
}
