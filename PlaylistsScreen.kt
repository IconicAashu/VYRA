package com.vyra.music.ui.screens.playlists

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.QueueMusic
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.MoreHoriz
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.vyra.music.R
import com.vyra.music.core.model.Playlist
import com.vyra.music.theme.VyraTheme
import com.vyra.music.ui.components.AppleCollapsingTopBar
import com.vyra.music.ui.components.VyraArtworkImage
import com.vyra.music.ui.components.VyraEmptyOrErrorCard
import com.vyra.music.ui.components.VyraPrimaryButton
import com.vyra.music.ui.components.VyraTextField

@Composable
fun PlaylistsScreen(
    playlists: List<Playlist>,
    onPlaylistClick: (Playlist) -> Unit,
    onCreatePlaylist: (String) -> Unit,
    onRenamePlaylist: (String, String) -> Unit,
    onDuplicatePlaylist: (String) -> Unit,
    onDeletePlaylist: (String) -> Unit,
    modifier: Modifier = Modifier,
    bottomClearance: Dp? = null,
    scrollToTopTrigger: Int = 0
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    val shapes = VyraTheme.shapes
    val listState = rememberLazyListState()
    val navBarBottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    val resolvedBottomPadding = (bottomClearance ?: spacing.dockWithMiniPlayerClearance) + navBarBottom

    var showCreateDialog by remember { mutableStateOf(false) }
    var newPlaylistTitle by remember { mutableStateOf("") }
    var playlistToRename by remember { mutableStateOf<Playlist?>(null) }
    var renameText by remember { mutableStateOf("") }
    var playlistToDelete by remember { mutableStateOf<Playlist?>(null) }

    LaunchedEffect(scrollToTopTrigger) {
        if (scrollToTopTrigger > 0) {
            listState.animateScrollToItem(0)
        }
    }

    val isTitleCollapsed by remember {
        derivedStateOf {
            listState.firstVisibleItemIndex > 0 || listState.firstVisibleItemScrollOffset > 72
        }
    }

    Box(
        modifier = modifier
            .fillMaxSize()
            .background(colors.background)
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
        ) {
            AppleCollapsingTopBar(
                title = "Playlists",
                isCollapsed = isTitleCollapsed,
                trailingAction = {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier
                            .clip(CircleShape)
                            .background(colors.primaryTint)
                            .clickable { showCreateDialog = true }
                            .padding(horizontal = spacing.md, vertical = spacing.xs + 2.dp)
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.Add,
                            contentDescription = "New Playlist",
                            tint = colors.primary,
                            modifier = Modifier.size(18.dp)
                        )
                        Spacer(modifier = Modifier.width(spacing.xs))
                        Text(
                            text = "New",
                            style = typography.caption.copy(fontWeight = FontWeight.SemiBold),
                            color = colors.primary
                        )
                    }
                }
            )

            LazyColumn(
                state = listState,
                contentPadding = PaddingValues(
                    start = spacing.screenHorizontal,
                    end = spacing.screenHorizontal,
                    bottom = resolvedBottomPadding
                ),
                verticalArrangement = Arrangement.spacedBy(spacing.itemSpacing),
                modifier = Modifier.fillMaxSize()
            ) {
                item(key = "playlists_header") {
                    Column(verticalArrangement = Arrangement.spacedBy(spacing.xs)) {
                        Text(
                            text = "Playlists",
                            style = typography.heroTitle,
                            color = colors.textPrimary
                        )
                        Text(
                            text = if (playlists.size == 1) "1 playlist" else "${playlists.size} playlists",
                            style = typography.caption,
                            color = colors.textSecondary
                        )
                    }
                }

                if (playlists.isEmpty()) {
                    item(key = "playlists_empty") {
                        Column(verticalArrangement = Arrangement.spacedBy(spacing.md)) {
                            VyraEmptyOrErrorCard(
                                title = "No Playlists Yet",
                                message = "Group your favorite local tracks into custom collections."
                            )
                            VyraPrimaryButton(
                                text = "Create Playlist",
                                onClick = { showCreateDialog = true }
                            )
                        }
                    }
                } else {
                    val rows = playlists.chunked(2)
                    itemsIndexed(rows, key = { idx, pair -> "pl_row_${idx}_${pair.first().id}" }) { _, pair ->
                        Row(
                            horizontalArrangement = Arrangement.spacedBy(spacing.md),
                            modifier = Modifier
                                .fillMaxWidth()
                                .animateItem()
                        ) {
                            pair.forEach { playlist ->
                                PlaylistGridCard(
                                    playlist = playlist,
                                    onClick = { onPlaylistClick(playlist) },
                                    onRename = {
                                        playlistToRename = playlist
                                        renameText = playlist.title
                                    },
                                    onDuplicate = { onDuplicatePlaylist(playlist.id) },
                                    onDelete = { playlistToDelete = playlist },
                                    modifier = Modifier.weight(1f)
                                )
                            }
                            if (pair.size == 1) {
                                Spacer(modifier = Modifier.weight(1f))
                            }
                        }
                    }
                }
            }
        }
    }

    if (showCreateDialog) {
        AlertDialog(
            onDismissRequest = {
                showCreateDialog = false
                newPlaylistTitle = ""
            },
            containerColor = colors.surface,
            title = {
                Text(
                    text = "New Playlist",
                    style = typography.sectionTitle,
                    color = colors.textPrimary
                )
            },
            text = {
                VyraTextField(
                    value = newPlaylistTitle,
                    onValueChange = { newPlaylistTitle = it },
                    placeholder = "Playlist name"
                )
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        val trimmed = newPlaylistTitle.trim()
                        if (trimmed.isNotEmpty()) {
                            onCreatePlaylist(trimmed)
                        }
                        showCreateDialog = false
                        newPlaylistTitle = ""
                    }
                ) {
                    Text("Create", style = typography.button, color = colors.primary)
                }
            },
            dismissButton = {
                TextButton(
                    onClick = {
                        showCreateDialog = false
                        newPlaylistTitle = ""
                    }
                ) {
                    Text("Cancel", style = typography.button, color = colors.textSecondary)
                }
            }
        )
    }

    playlistToRename?.let { target ->
        AlertDialog(
            onDismissRequest = { playlistToRename = null },
            containerColor = colors.surface,
            title = {
                Text(
                    text = "Rename Playlist",
                    style = typography.sectionTitle,
                    color = colors.textPrimary
                )
            },
            text = {
                VyraTextField(
                    value = renameText,
                    onValueChange = { renameText = it },
                    placeholder = "Playlist name"
                )
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        val trimmed = renameText.trim()
                        if (trimmed.isNotEmpty()) {
                            onRenamePlaylist(target.id, trimmed)
                        }
                        playlistToRename = null
                    }
                ) {
                    Text("Save", style = typography.button, color = colors.primary)
                }
            },
            dismissButton = {
                TextButton(onClick = { playlistToRename = null }) {
                    Text("Cancel", style = typography.button, color = colors.textSecondary)
                }
            }
        )
    }

    playlistToDelete?.let { target ->
        AlertDialog(
            onDismissRequest = { playlistToDelete = null },
            containerColor = colors.surface,
            title = {
                Text(
                    text = "Delete Playlist?",
                    style = typography.sectionTitle,
                    color = colors.textPrimary
                )
            },
            text = {
                Text(
                    text = "\"${target.title}\" will be deleted. Your audio files will remain on your device.",
                    style = typography.body,
                    color = colors.textSecondary
                )
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        onDeletePlaylist(target.id)
                        playlistToDelete = null
                    }
                ) {
                    Text("Delete", style = typography.button, color = colors.error)
                }
            },
            dismissButton = {
                TextButton(onClick = { playlistToDelete = null }) {
                    Text("Cancel", style = typography.button, color = colors.textSecondary)
                }
            }
        )
    }
}

@Composable
private fun PlaylistGridCard(
    playlist: Playlist,
    onClick: () -> Unit,
    onRename: () -> Unit,
    onDuplicate: () -> Unit,
    onDelete: () -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    val shapes = VyraTheme.shapes
    var showMenu by remember { mutableStateOf(false) }

    Column(
        modifier = modifier
            .clip(shapes.playlistCard)
            .clickable(onClick = onClick)
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .aspectRatio(1f)
                .clip(shapes.playlistCard)
                .background(colors.surface)
                .border(0.5.dp, colors.divider, shapes.playlistCard)
        ) {
            PlaylistArtworkGrid(playlist = playlist)
        }

        Spacer(modifier = Modifier.height(spacing.sm))

        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier.fillMaxWidth()
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = playlist.title,
                    style = typography.homeCardTitle,
                    color = colors.textPrimary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
                Text(
                    text = if (playlist.songs.size == 1) "1 song" else "${playlist.songs.size} songs",
                    style = typography.homeCardSubtitle,
                    color = colors.textSecondary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
            Box {
                IconButton(
                    onClick = { showMenu = true },
                    modifier = Modifier.size(32.dp)
                ) {
                    Icon(
                        imageVector = Icons.Rounded.MoreHoriz,
                        contentDescription = "Playlist options",
                        tint = colors.textSecondary,
                        modifier = Modifier.size(18.dp)
                    )
                }
                DropdownMenu(
                    expanded = showMenu,
                    onDismissRequest = { showMenu = false },
                    containerColor = colors.surface
                ) {
                    DropdownMenuItem(
                        text = { Text("Rename", style = typography.body, color = colors.textPrimary) },
                        onClick = {
                            showMenu = false
                            onRename()
                        }
                    )
                    DropdownMenuItem(
                        text = { Text("Duplicate", style = typography.body, color = colors.textPrimary) },
                        onClick = {
                            showMenu = false
                            onDuplicate()
                        }
                    )
                    DropdownMenuItem(
                        text = { Text("Delete", style = typography.body, color = colors.error) },
                        onClick = {
                            showMenu = false
                            onDelete()
                        }
                    )
                }
            }
        }
    }
}

@Composable
private fun PlaylistArtworkGrid(playlist: Playlist) {
    val colors = VyraTheme.colors
    val songs = playlist.songs.take(4)
    when {
        songs.size >= 4 -> {
            Column(modifier = Modifier.fillMaxSize()) {
                Row(modifier = Modifier.weight(1f).fillMaxWidth()) {
                    songs.take(2).forEach { song ->
                        VyraArtworkImage(
                            imageUrl = song.artworkUrl,
                            fallbackRes = song.fallbackArtworkRes ?: R.drawable.cover_midnight,
                            contentDescription = null,
                            shape = RectangleShape,
                            modifier = Modifier.weight(1f).fillMaxHeight()
                        )
                    }
                }
                Row(modifier = Modifier.weight(1f).fillMaxWidth()) {
                    songs.drop(2).take(2).forEach { song ->
                        VyraArtworkImage(
                            imageUrl = song.artworkUrl,
                            fallbackRes = song.fallbackArtworkRes ?: R.drawable.cover_acoustic,
                            contentDescription = null,
                            shape = RectangleShape,
                            modifier = Modifier.weight(1f).fillMaxHeight()
                        )
                    }
                }
            }
        }
        songs.size >= 2 -> {
            Row(modifier = Modifier.fillMaxSize()) {
                songs.take(2).forEach { song ->
                    VyraArtworkImage(
                        imageUrl = song.artworkUrl,
                        fallbackRes = song.fallbackArtworkRes ?: R.drawable.cover_midnight,
                        contentDescription = null,
                        shape = RectangleShape,
                        modifier = Modifier.weight(1f).fillMaxHeight()
                    )
                }
            }
        }
        songs.size == 1 -> {
            val lead = songs.first()
            VyraArtworkImage(
                imageUrl = lead.artworkUrl,
                fallbackRes = lead.fallbackArtworkRes ?: R.drawable.cover_midnight,
                contentDescription = playlist.title,
                shape = RectangleShape,
                modifier = Modifier.fillMaxSize()
            )
        }
        else -> {
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .fillMaxSize()
                    .background(colors.panel)
            ) {
                Icon(
                    imageVector = Icons.AutoMirrored.Rounded.QueueMusic,
                    contentDescription = playlist.title,
                    tint = colors.primary,
                    modifier = Modifier.size(40.dp)
                )
            }
        }
    }
}
