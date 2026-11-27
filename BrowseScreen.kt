package com.vyra.music.ui.screens.browse

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.gestures.snapping.rememberSnapFlingBehavior
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.TrendingUp
import androidx.compose.material.icons.outlined.Search
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.LibraryAdd
import androidx.compose.material.icons.rounded.PushPin
import androidx.compose.material.icons.rounded.Shuffle
import androidx.compose.material3.AlertDialog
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
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.vyra.music.R
import com.vyra.music.core.model.Album
import com.vyra.music.core.model.ArtistSummary
import com.vyra.music.core.model.PlaybackUiState
import com.vyra.music.core.model.Playlist
import com.vyra.music.core.model.SmartMix
import com.vyra.music.core.model.Song
import com.vyra.music.navigation.vyraSharedElement
import com.vyra.music.theme.VyraTheme
import com.vyra.music.ui.components.AppleCollapsingTopBar
import com.vyra.music.ui.components.ArtistCircleTile
import com.vyra.music.ui.components.AudioPermissionPromptCard
import com.vyra.music.ui.components.HomeShimmerPlaceholder
import com.vyra.music.ui.components.MiniPlayerBar
import com.vyra.music.ui.components.OfflineEmptyLibraryCard
import com.vyra.music.ui.components.OfflineSectionHeader
import com.vyra.music.ui.components.SquareArtworkTile
import com.vyra.music.ui.components.VyraArtworkImage
import com.vyra.music.ui.components.VyraPreviewData
import com.vyra.music.ui.components.VyraTextField
import com.vyra.music.ui.components.rememberAnimatedMeshGradientColors

private data class QuickShortcut(
    val id: String,
    val label: String,
    val icon: ImageVector,
    val count: Int,
    val onClick: () -> Unit
)

@Composable
fun BrowseScreen(
    greeting: String,
    hasAudioPermission: Boolean,
    isScanning: Boolean,
    allSongs: List<Song>,
    pinnedSongs: List<Song> = emptyList(),
    favoriteSongs: List<Song> = emptyList(),
    recentlyPlayed: List<Song>,
    recentlyAdded: List<Song>,
    mostPlayed: List<Song>,
    albums: List<Album>,
    artists: List<ArtistSummary>,
    playlists: List<Playlist>,
    playbackState: PlaybackUiState,
    smartMixes: List<SmartMix> = emptyList(),
    onSmartMixClick: (SmartMix) -> Unit = {},
    onRequestAudioPermission: () -> Unit,
    onRescanLibrary: () -> Unit,
    onSongClick: (Song, List<Song>) -> Unit,
    onSongMoreClick: (Song) -> Unit,
    onAlbumClick: (Album) -> Unit,
    onArtistClick: (ArtistSummary) -> Unit,
    onPlaylistClick: (Playlist) -> Unit,
    onCreatePlaylist: (String) -> Unit = {},
    onPlayAllSongs: () -> Unit,
    onShuffleAllSongs: () -> Unit,
    onResumeCurrent: () -> Unit,
    onOpenNowPlaying: () -> Unit,
    onOpenLibraryTab: () -> Unit,
    onOpenSearch: () -> Unit = {},
    onOpenSettings: () -> Unit = {},
    modifier: Modifier = Modifier,
    showInlineMiniPlayer: Boolean = true,
    bottomClearance: Dp? = null,
    scrollToTopTrigger: Int = 0
) {
    val colors = VyraTheme.colors
    val shapes = VyraTheme.shapes
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    val navBarBottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    val statusBarTop = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    val resolvedBottomPadding = (bottomClearance ?: spacing.dockWithMiniPlayerClearance) + navBarBottom
    val listState = rememberLazyListState()

    var showCreatePlaylistDialog by remember { mutableStateOf(false) }
    var newPlaylistName by remember { mutableStateOf("") }

    val folderPickerLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.OpenDocumentTree()
    ) { uri ->
        if (uri != null) {
            onRescanLibrary()
        }
    }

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

    val topHistoryArtists = remember(recentlyPlayed, artists) {
        val counts = recentlyPlayed
            .groupBy { it.artist }
            .mapValues { (_, list) -> list.sumOf { it.playCount.coerceAtLeast(1) } }
        artists.sortedByDescending { counts[it.name] ?: 0 }.take(10)
    }

    val topHistoryAlbums = remember(recentlyPlayed, albums) {
        val counts = recentlyPlayed
            .groupBy { it.albumId }
            .mapValues { (_, list) -> list.sumOf { it.playCount.coerceAtLeast(1) } }
        albums.sortedByDescending { counts[it.id] ?: 0 }.take(10)
    }

    val shortcuts = remember(recentlyPlayed, recentlyAdded, mostPlayed, favoriteSongs, allSongs) {
        listOf(
            QuickShortcut("sc_shuffle", "Shuffle All", Icons.Rounded.Shuffle, allSongs.size, onShuffleAllSongs),
            QuickShortcut("sc_recent", "Recently Played", Icons.Rounded.History, recentlyPlayed.size) {
                recentlyPlayed.firstOrNull()?.let { onSongClick(it, recentlyPlayed) }
            },
            QuickShortcut("sc_added", "Recently Added", Icons.Rounded.LibraryAdd, recentlyAdded.size) {
                recentlyAdded.firstOrNull()?.let { onSongClick(it, recentlyAdded) }
            },
            QuickShortcut("sc_most", "Most Played", Icons.AutoMirrored.Rounded.TrendingUp, mostPlayed.size) {
                mostPlayed.firstOrNull()?.let { onSongClick(it, mostPlayed) }
            },
            QuickShortcut("sc_fav", "Favorites", Icons.Rounded.Favorite, favoriteSongs.size) {
                favoriteSongs.firstOrNull()?.let { onSongClick(it, favoriteSongs) }
            }
        ).filter { it.count > 0 }
    }

    Box(
        modifier = modifier
            .fillMaxSize()
            .background(colors.background)
    ) {
        LazyColumn(
            state = listState,
            contentPadding = PaddingValues(
                top = statusBarTop + 10.dp,
                bottom = resolvedBottomPadding
            ),
            verticalArrangement = Arrangement.spacedBy(spacing.sectionGap),
            modifier = Modifier.fillMaxSize()
        ) {
            item(key = "home_header") {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = spacing.screenHorizontal)
                ) {
                    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        Text(
                            text = greeting.uppercase(),
                            style = typography.labelUppercase,
                            color = colors.primary
                        )
                        Text(
                            text = "Home",
                            style = typography.heroTitle,
                            color = colors.textPrimary
                        )
                    }
                    IconButton(onClick = onOpenSearch) {
                        Icon(
                            imageVector = Icons.Outlined.Search,
                            contentDescription = "Search",
                            tint = colors.textPrimary
                        )
                    }
                }
            }

                if (!hasAudioPermission) {
                    item(key = "home_permission") {
                        Box(modifier = Modifier.padding(horizontal = spacing.screenHorizontal)) {
                            AudioPermissionPromptCard(onGrantPermissionClick = onRequestAudioPermission)
                        }
                    }
                } else if (isScanning && allSongs.isEmpty()) {
                    item(key = "home_shimmer") {
                        HomeShimmerPlaceholder(
                            modifier = Modifier.padding(horizontal = spacing.screenHorizontal)
                        )
                    }
                } else if (allSongs.isEmpty()) {
                    item(key = "home_empty") {
                        Box(modifier = Modifier.padding(horizontal = spacing.screenHorizontal)) {
                            OfflineEmptyLibraryCard(
                                isScanning = isScanning,
                                onRescanClick = onRescanLibrary,
                                onPickFolderClick = { folderPickerLauncher.launch(null) }
                            )
                        }
                    }
                } else {
                    // Quick Access compact horizontal pill strip
                    if (shortcuts.isNotEmpty()) {
                        item(key = "home_shortcuts") {
                            LazyRow(
                                contentPadding = PaddingValues(horizontal = spacing.screenHorizontal),
                                horizontalArrangement = Arrangement.spacedBy(spacing.sm)
                            ) {
                                items(shortcuts, key = { it.id }) { shortcut ->
                                    QuickShortcutPill(shortcut = shortcut)
                                }
                            }
                        }
                    }

                    // Pinned Songs (compact tiles or understated 1-line hint)
                    item(key = "home_pinned") {
                        if (pinnedSongs.isEmpty()) {
                            PinnedHintPill(
                                modifier = Modifier.padding(horizontal = spacing.screenHorizontal)
                            )
                        } else {
                            Column(verticalArrangement = Arrangement.spacedBy(spacing.md)) {
                                OfflineSectionHeader(
                                    title = "Pinned Songs",
                                    modifier = Modifier.padding(horizontal = spacing.screenHorizontal)
                                )
                                val pinnedState = rememberLazyListState()
                                LazyRow(
                                    state = pinnedState,
                                    flingBehavior = rememberSnapFlingBehavior(pinnedState),
                                    contentPadding = PaddingValues(horizontal = spacing.screenHorizontal),
                                    horizontalArrangement = Arrangement.spacedBy(spacing.md)
                                ) {
                                    items(pinnedSongs, key = { "pin_${it.id}" }) { song ->
                                        PinnedSongTile(
                                            song = song,
                                            onClick = { onSongClick(song, pinnedSongs) },
                                            onLongPress = { onSongMoreClick(song) }
                                        )
                                    }
                                }
                            }
                        }
                    }

                    // Made For You (editorial artwork-tinted matte cards)
                    if (smartMixes.isNotEmpty()) {
                        item(key = "home_made_for_you") {
                            Column(verticalArrangement = Arrangement.spacedBy(spacing.md)) {
                                OfflineSectionHeader(
                                    title = "Made For You",
                                    modifier = Modifier.padding(horizontal = spacing.screenHorizontal)
                                )
                                val mixState = rememberLazyListState()
                                LazyRow(
                                    state = mixState,
                                    flingBehavior = rememberSnapFlingBehavior(mixState),
                                    contentPadding = PaddingValues(horizontal = spacing.screenHorizontal),
                                    horizontalArrangement = Arrangement.spacedBy(spacing.md)
                                ) {
                                    items(smartMixes, key = { "mix_${it.id}" }) { mix ->
                                        EditorialMixCard(
                                            mix = mix,
                                            onClick = { onSmartMixClick(mix) }
                                        )
                                    }
                                }
                            }
                        }
                    }

                    // Jump Back In (compact list rows)
                    if (recentlyPlayed.isNotEmpty()) {
                        item(key = "home_recently_played") {
                            val recentTracks = recentlyPlayed.take(6)
                            Column(verticalArrangement = Arrangement.spacedBy(spacing.sm)) {
                                OfflineSectionHeader(
                                    title = "Jump Back In",
                                    modifier = Modifier.padding(horizontal = spacing.screenHorizontal)
                                )
                                Column(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(horizontal = spacing.screenHorizontal)
                                        .clip(shapes.card)
                                        .background(colors.surface)
                                        .border(0.5.dp, colors.divider, shapes.card)
                                ) {
                                    recentTracks.forEachIndexed { index, song ->
                                        CompactHomeSongRow(
                                            song = song,
                                            isCurrent = playbackState.currentSong?.id == song.id,
                                            onClick = { onSongClick(song, recentlyPlayed) },
                                            onLongClick = { onSongMoreClick(song) }
                                        )
                                        if (index < recentTracks.lastIndex) {
                                            androidx.compose.material3.HorizontalDivider(
                                                color = colors.divider,
                                                thickness = 0.5.dp,
                                                modifier = Modifier.padding(start = 72.dp, end = spacing.md)
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Recently Added (compact list rows)
                    if (recentlyAdded.isNotEmpty()) {
                        item(key = "home_recently_added") {
                            val addedTracks = recentlyAdded.take(6)
                            Column(verticalArrangement = Arrangement.spacedBy(spacing.sm)) {
                                OfflineSectionHeader(
                                    title = "Recently Added",
                                    modifier = Modifier.padding(horizontal = spacing.screenHorizontal)
                                )
                                Column(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(horizontal = spacing.screenHorizontal)
                                        .clip(shapes.card)
                                        .background(colors.surface)
                                        .border(0.5.dp, colors.divider, shapes.card)
                                ) {
                                    addedTracks.forEachIndexed { index, song ->
                                        CompactHomeSongRow(
                                            song = song,
                                            isCurrent = playbackState.currentSong?.id == song.id,
                                            onClick = { onSongClick(song, recentlyAdded) },
                                            onLongClick = { onSongMoreClick(song) }
                                        )
                                        if (index < addedTracks.lastIndex) {
                                            androidx.compose.material3.HorizontalDivider(
                                                color = colors.divider,
                                                thickness = 0.5.dp,
                                                modifier = Modifier.padding(start = 72.dp, end = spacing.md)
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Top Artists
                    if (topHistoryArtists.isNotEmpty()) {
                        item(key = "home_artists") {
                            Column(verticalArrangement = Arrangement.spacedBy(spacing.md)) {
                                OfflineSectionHeader(
                                    title = "Artists",
                                    modifier = Modifier.padding(horizontal = spacing.screenHorizontal)
                                )
                                val artistRowState = rememberLazyListState()
                                LazyRow(
                                    state = artistRowState,
                                    flingBehavior = rememberSnapFlingBehavior(artistRowState),
                                    contentPadding = PaddingValues(horizontal = spacing.screenHorizontal),
                                    horizontalArrangement = Arrangement.spacedBy(spacing.itemSpacing)
                                ) {
                                    items(topHistoryArtists, key = { "hart_${it.id}" }) { artist ->
                                        ArtistCircleTile(
                                            name = artist.name,
                                            artworkUrl = artist.artworkUrl,
                                            fallbackRes = artist.fallbackArtworkRes ?: R.drawable.cover_midnight,
                                            onClick = { onArtistClick(artist) }
                                        )
                                    }
                                }
                            }
                        }
                    }

                    // Top Albums
                    if (topHistoryAlbums.isNotEmpty()) {
                        item(key = "home_albums") {
                            Column(verticalArrangement = Arrangement.spacedBy(spacing.md)) {
                                OfflineSectionHeader(
                                    title = "Albums",
                                    modifier = Modifier.padding(horizontal = spacing.screenHorizontal)
                                )
                                val albumRowState = rememberLazyListState()
                                LazyRow(
                                    state = albumRowState,
                                    flingBehavior = rememberSnapFlingBehavior(albumRowState),
                                    contentPadding = PaddingValues(horizontal = spacing.screenHorizontal),
                                    horizontalArrangement = Arrangement.spacedBy(spacing.md)
                                ) {
                                    items(topHistoryAlbums, key = { "halb_${it.id}" }) { album ->
                                        SquareArtworkTile(
                                            title = album.title,
                                            subtitle = album.artist,
                                            artworkUrl = album.artworkUrl,
                                            fallbackRes = album.fallbackArtworkRes ?: R.drawable.cover_stay_cool,
                                            onClick = { onAlbumClick(album) }
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }

        // Non-interactive top status bar scrim so scrolled content fades cleanly under system icons.
        Box(
            modifier = Modifier
                .align(Alignment.TopCenter)
                .fillMaxWidth()
                .height(statusBarTop + 12.dp)
                .background(
                    Brush.verticalGradient(
                        colors = listOf(
                            colors.background.copy(alpha = 0.88f),
                            Color.Transparent
                        )
                    )
                )
        )

        if (showInlineMiniPlayer && playbackState.currentSong != null) {
            MiniPlayerBar(
                playbackState = playbackState,
                onBarClick = onOpenNowPlaying,
                onPlayPauseClick = onResumeCurrent,
                isFloating = true,
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .navigationBarsPadding()
                    .padding(bottom = spacing.md)
            )
        }
    }

    if (showCreatePlaylistDialog) {
        AlertDialog(
            onDismissRequest = {
                showCreatePlaylistDialog = false
                newPlaylistName = ""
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
                    value = newPlaylistName,
                    onValueChange = { newPlaylistName = it },
                    placeholder = "Playlist name"
                )
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        val trimmed = newPlaylistName.trim()
                        if (trimmed.isNotEmpty()) {
                            onCreatePlaylist(trimmed)
                        }
                        showCreatePlaylistDialog = false
                        newPlaylistName = ""
                    }
                ) {
                    Text("Create", style = typography.button, color = colors.primary)
                }
            },
            dismissButton = {
                TextButton(
                    onClick = {
                        showCreatePlaylistDialog = false
                        newPlaylistName = ""
                    }
                ) {
                    Text("Cancel", style = typography.button, color = colors.textSecondary)
                }
            }
        )
    }
}

@Composable
private fun QuickShortcutPill(shortcut: QuickShortcut) {
    val colors = VyraTheme.colors
    val shapes = VyraTheme.shapes
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(spacing.xs + 2.dp),
        modifier = Modifier
            .height(40.dp)
            .clip(CircleShape)
            .background(colors.surface)
            .border(0.5.dp, colors.divider, CircleShape)
            .clickable(onClick = shortcut.onClick)
            .padding(horizontal = spacing.md + 2.dp)
    ) {
        Icon(
            imageVector = shortcut.icon,
            contentDescription = null,
            tint = colors.primary,
            modifier = Modifier.size(16.dp)
        )
        Text(
            text = shortcut.label,
            style = typography.caption.copy(fontWeight = FontWeight.SemiBold),
            color = colors.textPrimary,
            maxLines = 1
        )
    }
}

@Composable
private fun PinnedHintPill(modifier: Modifier = Modifier) {
    val colors = VyraTheme.colors
    val shapes = VyraTheme.shapes
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = modifier
            .fillMaxWidth()
            .clip(VyraTheme.shapes.songCard)
            .background(colors.surface)
            .border(0.5.dp, colors.divider, VyraTheme.shapes.songCard)
            .padding(horizontal = spacing.md + 2.dp, vertical = spacing.md)
    ) {
        Icon(
            imageVector = Icons.Rounded.PushPin,
            contentDescription = null,
            tint = colors.primary,
            modifier = Modifier.size(16.dp)
        )
        Spacer(modifier = Modifier.width(spacing.sm))
        Text(
            text = "Long-press any song to pin it here for quick playback",
            style = typography.caption,
            color = colors.textSecondary,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun PinnedSongTile(
    song: Song,
    onClick: () -> Unit,
    onLongPress: () -> Unit
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    val shapes = VyraTheme.shapes
    Column(
        modifier = Modifier
            .width(spacing.homePinnedTileSize)
            .clip(RoundedCornerShape(12.dp))
            .combinedClickable(
                onClick = onClick,
                onLongClick = onLongPress
            )
            .padding(bottom = 4.dp)
    ) {
        Box(
            modifier = Modifier
                .size(spacing.homePinnedTileSize)
                .clip(shapes.card)
                .border(0.5.dp, colors.divider, shapes.card)
        ) {
            VyraArtworkImage(
                imageUrl = song.artworkUrl,
                fallbackRes = song.fallbackArtworkRes ?: R.drawable.cover_midnight,
                contentDescription = song.title,
                shape = shapes.card,
                modifier = Modifier.fillMaxSize()
            )
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .align(Alignment.TopEnd)
                    .padding(spacing.xs + 2.dp)
                    .size(22.dp)
                    .clip(CircleShape)
                    .background(colors.surface.copy(alpha = 0.88f))
            ) {
                Icon(
                    imageVector = Icons.Rounded.PushPin,
                    contentDescription = "Pinned",
                    tint = colors.primary,
                    modifier = Modifier.size(12.dp)
                )
            }
        }
        Spacer(modifier = Modifier.height(spacing.xs + 2.dp))
        Text(
            text = song.title,
            style = typography.homeCardTitle,
            color = colors.textPrimary,
            maxLines = 2,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.padding(horizontal = 2.dp)
        )
        Text(
            text = song.artist,
            style = typography.homeCardSubtitle,
            color = colors.textSecondary,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.padding(horizontal = 2.dp)
        )
    }
}

@Composable
private fun EditorialMixCard(
    mix: SmartMix,
    onClick: () -> Unit
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val shapes = VyraTheme.shapes
    val typography = VyraTheme.typography
    val leadSong = mix.songs.firstOrNull()
    val secondSong = mix.songs.getOrNull(1)
    val fallbackAccent = Color(mix.accentHex)
    val paletteColors = rememberAnimatedMeshGradientColors(
        artworkUrl = leadSong?.artworkUrl,
        fallbackRes = leadSong?.fallbackArtworkRes ?: R.drawable.cover_midnight,
        defaultPrimary = fallbackAccent,
        defaultSecondary = colors.primary,
        defaultTertiary = colors.surface
    )

    Column(
        verticalArrangement = Arrangement.SpaceBetween,
        modifier = Modifier
            .width(224.dp)
            .heightIn(min = 148.dp)
            .clip(shapes.card)
            .background(colors.surface)
            .background(
                Brush.linearGradient(
                    colors = listOf(
                        paletteColors.primary.copy(alpha = 0.18f),
                        colors.surface
                    )
                )
            )
            .border(0.5.dp, colors.divider, shapes.card)
            .clickable(onClick = onClick)
            .padding(spacing.itemSpacing)
    ) {
        Row(
            horizontalArrangement = Arrangement.spacedBy(spacing.xs),
            modifier = Modifier.align(Alignment.End)
        ) {
            if (secondSong != null) {
                VyraArtworkImage(
                    imageUrl = secondSong.artworkUrl,
                    fallbackRes = secondSong.fallbackArtworkRes ?: R.drawable.cover_acoustic,
                    contentDescription = null,
                    shape = shapes.listArtwork,
                    modifier = Modifier.size(38.dp)
                )
            }
            if (leadSong != null) {
                VyraArtworkImage(
                    imageUrl = leadSong.artworkUrl,
                    fallbackRes = leadSong.fallbackArtworkRes ?: R.drawable.cover_midnight,
                    contentDescription = mix.title,
                    shape = shapes.listArtwork,
                    modifier = Modifier.size(46.dp)
                )
            }
        }

        Spacer(modifier = Modifier.height(spacing.sm))

        Column(
            verticalArrangement = Arrangement.spacedBy(2.dp)
        ) {
            Text(
                text = "MADE FOR YOU",
                style = typography.labelUppercase,
                color = colors.primary
            )
            Text(
                text = mix.title,
                style = typography.sectionTitle,
                color = colors.textPrimary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            Text(
                text = "${mix.songs.size} tracks • ${mix.subtitle}",
                style = typography.caption,
                color = colors.textSecondary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun CompactHomeSongRow(
    song: Song,
    isCurrent: Boolean,
    onClick: () -> Unit,
    onLongClick: () -> Unit
) {
    val colors = VyraTheme.colors
    val shapes = VyraTheme.shapes
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography

    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier
            .fillMaxWidth()
            .combinedClickable(
                onClick = onClick,
                onLongClick = onLongClick
            )
            .padding(horizontal = spacing.md, vertical = 8.dp)
    ) {
        VyraArtworkImage(
            imageUrl = song.artworkUrl,
            fallbackRes = song.fallbackArtworkRes ?: R.drawable.cover_midnight,
            contentDescription = song.title,
            shape = shapes.listArtwork,
            modifier = Modifier.size(48.dp)
        )
        Spacer(modifier = Modifier.width(spacing.md))
        Column(
            verticalArrangement = Arrangement.spacedBy(2.dp),
            modifier = Modifier.weight(1f)
        ) {
            Text(
                text = song.title,
                style = typography.songTitle,
                color = if (isCurrent) colors.primary else colors.textPrimary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            Text(
                text = buildString {
                    append(song.artist)
                    if (song.album.isNotBlank() && song.album != "Unknown Album") {
                        append(" • ")
                        append(song.album)
                    }
                },
                style = typography.songSubtitle,
                color = colors.textSecondary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }
        Spacer(modifier = Modifier.width(spacing.sm))
        Text(
            text = song.formattedDuration,
            style = typography.caption,
            color = colors.textSecondary
        )
    }
}

@Composable
private fun NewPlaylistCard(onClick: () -> Unit) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val shapes = VyraTheme.shapes
    val typography = VyraTheme.typography
    Column(
        modifier = Modifier
            .width(spacing.homePlaylistCardSize)
            .clip(shapes.card)
            .clickable(onClick = onClick)
    ) {
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier
                .size(spacing.homePlaylistCardSize)
                .clip(shapes.card)
                .background(colors.surface)
                .border(0.5.dp, colors.divider, shapes.card)
        ) {
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .size(spacing.listArtworkSize)
                    .clip(CircleShape)
                    .background(colors.primaryTint)
            ) {
                Icon(
                    imageVector = Icons.Rounded.Add,
                    contentDescription = "New Playlist",
                    tint = colors.primary,
                    modifier = Modifier.size(26.dp)
                )
            }
        }
        Spacer(modifier = Modifier.height(spacing.sm))
        Text(
            text = "New Playlist",
            style = typography.homeCardTitle,
            color = colors.primary,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
        Text(
            text = "Create mix",
            style = typography.homeCardSubtitle,
            color = colors.textSecondary,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
    }
}

@Composable
private fun PlaylistCollageCard(
    playlist: Playlist,
    onClick: () -> Unit
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val shapes = VyraTheme.shapes
    val typography = VyraTheme.typography
    val collageSongs = playlist.songs.take(4)

    Column(
        modifier = Modifier
            .width(spacing.homePlaylistCardSize)
            .clip(shapes.card)
            .clickable(onClick = onClick)
    ) {
        Box(
            modifier = Modifier
                .size(spacing.homePlaylistCardSize)
                .vyraSharedElement("playlist_${playlist.id}")
                .clip(shapes.card)
                .background(colors.surface)
                .border(0.5.dp, colors.divider, shapes.card)
        ) {
            if (collageSongs.size >= 4) {
                Column(modifier = Modifier.fillMaxSize()) {
                    Row(modifier = Modifier.weight(1f).fillMaxWidth()) {
                        collageSongs.take(2).forEach { song ->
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
                        collageSongs.drop(2).take(2).forEach { song ->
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
            } else {
                val lead = collageSongs.firstOrNull()
                VyraArtworkImage(
                    imageUrl = lead?.artworkUrl ?: playlist.artworkUrl,
                    fallbackRes = lead?.fallbackArtworkRes ?: playlist.fallbackArtworkRes ?: R.drawable.cover_midnight,
                    contentDescription = playlist.title,
                    shape = shapes.card,
                    modifier = Modifier.fillMaxSize()
                )
            }
        }
        Spacer(modifier = Modifier.height(spacing.sm))
        Text(
            text = playlist.title,
            style = typography.homeCardTitle,
            color = colors.textPrimary,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
        Text(
            text = "${playlist.songs.size} songs",
            style = typography.homeCardSubtitle,
            color = colors.textSecondary,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
    }
}

@Preview(showBackground = true)
@Composable
private fun BrowseScreenPreview() {
    VyraTheme {
        BrowseScreen(
            greeting = "Good evening",
            hasAudioPermission = true,
            isScanning = false,
            allSongs = VyraPreviewData.sampleSongs,
            pinnedSongs = VyraPreviewData.sampleSongs.take(2),
            favoriteSongs = VyraPreviewData.sampleSongs.take(2),
            recentlyPlayed = VyraPreviewData.sampleSongs,
            recentlyAdded = VyraPreviewData.sampleSongs,
            mostPlayed = VyraPreviewData.sampleSongs,
            albums = emptyList(),
            artists = emptyList(),
            playlists = emptyList(),
            playbackState = PlaybackUiState(),
            onRequestAudioPermission = {},
            onRescanLibrary = {},
            onSongClick = { _, _ -> },
            onSongMoreClick = {},
            onAlbumClick = {},
            onArtistClick = {},
            onPlaylistClick = {},
            onPlayAllSongs = {},
            onShuffleAllSongs = {},
            onResumeCurrent = {},
            onOpenNowPlaying = {},
            onOpenLibraryTab = {}
        )
    }
}
