package com.vyra.music.ui.screens.library

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGestures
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
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBackIos
import androidx.compose.material.icons.automirrored.rounded.QueueMusic
import androidx.compose.material.icons.automirrored.rounded.Sort
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Album
import androidx.compose.material.icons.rounded.ArrowDownward
import androidx.compose.material.icons.rounded.ArrowUpward
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.DownloadDone
import androidx.compose.material.icons.rounded.DragHandle
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.LibraryMusic
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.Piano
import androidx.compose.material.icons.rounded.RadioButtonUnchecked
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import com.vyra.music.R
import com.vyra.music.core.model.Album
import com.vyra.music.core.model.ArtistSummary
import com.vyra.music.core.model.ComposerSummary
import com.vyra.music.core.model.GenreSummary
import com.vyra.music.core.model.LibraryRowConfig
import com.vyra.music.core.model.LibraryRowType
import com.vyra.music.core.model.LibrarySortOption
import com.vyra.music.core.model.PlaybackUiState
import com.vyra.music.core.model.Playlist
import com.vyra.music.core.model.Song
import com.vyra.music.data.local.OfflineLibraryUtils
import com.vyra.music.navigation.vyraSharedElement
import com.vyra.music.theme.VyraTheme
import com.vyra.music.ui.components.AlphabetFastScroller
import com.vyra.music.ui.components.AppleLiteTrackRow
import com.vyra.music.ui.components.ApplePlayShuffleButtonRow
import com.vyra.music.ui.components.MiniPlayerBar
import kotlin.math.roundToInt
import com.vyra.music.ui.components.OfflineSectionHeader
import com.vyra.music.ui.components.VyraArtworkImage
import com.vyra.music.ui.components.VyraEmptyOrErrorCard
import com.vyra.music.ui.components.VyraPreviewData
import com.vyra.music.ui.components.VyraTextField
import kotlinx.coroutines.launch

@Composable
fun LibraryScreen(
    allSongs: List<Song>,
    playlists: List<Playlist>,
    albums: List<Album>,
    artists: List<ArtistSummary>,
    genres: List<GenreSummary>,
    composers: List<ComposerSummary>,
    favoriteSongs: List<Song>,
    recentlyAdded: List<Song>,
    rowsConfig: List<LibraryRowConfig>,
    sortOption: LibrarySortOption,
    playbackState: PlaybackUiState,
    onBackClick: (() -> Unit)?,
    onSortChange: (LibrarySortOption) -> Unit,
    onToggleRowVisibility: (LibraryRowType) -> Unit,
    onMoveRow: (Int, Int) -> Unit,
    onCreatePlaylist: (String) -> Unit,
    onRenamePlaylist: (String, String) -> Unit,
    onDeletePlaylist: (String) -> Unit,
    onDuplicatePlaylist: (String) -> Unit,
    onPlaylistClick: (Playlist) -> Unit,
    onAlbumClick: (Album) -> Unit,
    onArtistClick: (ArtistSummary) -> Unit,
    onSongClick: (Song, List<Song>) -> Unit,
    onSongMoreClick: (Song) -> Unit,
    onSongSwipePlayNext: ((Song) -> Unit)? = null,
    onSongSwipeFavorite: ((Song) -> Unit)? = null,
    onSongSwipeAddToPlaylist: ((Song) -> Unit)? = null,
    onMiniPlayerClick: () -> Unit,
    onMiniPlayerPlayPause: () -> Unit,
    modifier: Modifier = Modifier,
    showInlineMiniPlayer: Boolean = true,
    bottomClearance: Dp? = null,
    scrollToTopTrigger: Int = 0,
    fixedCategory: LibraryRowType? = null
) {
    val colors = VyraTheme.colors
    var activeCategory by remember(fixedCategory) { mutableStateOf(fixedCategory) }
    var isEditing by remember { mutableStateOf(false) }
    var showSortMenu by remember { mutableStateOf(false) }

    var showCreatePlaylistDialog by remember { mutableStateOf(false) }
    var newPlaylistName by remember { mutableStateOf("") }
    var playlistToRename by remember { mutableStateOf<Playlist?>(null) }
    var renameText by remember { mutableStateOf("") }
    var playlistToDelete by remember { mutableStateOf<Playlist?>(null) }

    val navBarBottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    val resolvedBottomPadding = (bottomClearance ?: if (playbackState.currentSong != null) 110.dp else 32.dp) + navBarBottom

    val listState = rememberLazyListState()
    val scope = rememberCoroutineScope()

    LaunchedEffect(scrollToTopTrigger) {
        if (scrollToTopTrigger > 0) {
            listState.animateScrollToItem(0)
        }
    }

    val activeLetters = remember(activeCategory, allSongs, albums, artists, playlists) {
        when (activeCategory) {
            LibraryRowType.SONGS, LibraryRowType.DOWNLOADED ->
                allSongs.map { OfflineLibraryUtils.firstIndexLetter(it.title) }.distinct()
            LibraryRowType.ALBUMS ->
                albums.map { OfflineLibraryUtils.firstIndexLetter(it.title) }.distinct()
            LibraryRowType.ARTISTS ->
                artists.map { OfflineLibraryUtils.firstIndexLetter(it.name) }.distinct()
            LibraryRowType.PLAYLISTS ->
                playlists.map { OfflineLibraryUtils.firstIndexLetter(it.title) }.distinct()
            else -> emptyList()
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
            // Top bar for sub-category or root Library
            if (activeCategory != null) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 12.dp, vertical = 8.dp)
                ) {
                    if (fixedCategory == null) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier
                                .clip(VyraTheme.shapes.button)
                                .clickable { activeCategory = null }
                                .padding(horizontal = 8.dp, vertical = 6.dp)
                        ) {
                            Icon(
                                imageVector = Icons.AutoMirrored.Rounded.ArrowBackIos,
                                contentDescription = "Back to Library",
                                tint = colors.primary,
                                modifier = Modifier.size(18.dp)
                            )
                            Text(
                                text = "Library",
                                style = VyraTheme.typography.body.copy(fontWeight = FontWeight.Medium),
                                color = colors.primary
                            )
                        }
                    } else {
                        Spacer(modifier = Modifier.width(8.dp))
                    }

                    Row(verticalAlignment = Alignment.CenterVertically) {
                        if (activeCategory in listOf(
                                LibraryRowType.SONGS,
                                LibraryRowType.ALBUMS,
                                LibraryRowType.ARTISTS,
                                LibraryRowType.PLAYLISTS
                            )
                        ) {
                            Box {
                                IconButton(onClick = { showSortMenu = true }) {
                                    Icon(
                                        imageVector = Icons.AutoMirrored.Rounded.Sort,
                                        contentDescription = "Sort",
                                        tint = colors.primary
                                    )
                                }
                                DropdownMenu(
                                    expanded = showSortMenu,
                                    onDismissRequest = { showSortMenu = false }
                                ) {
                                    LibrarySortOption.entries.forEach { option ->
                                        DropdownMenuItem(
                                            text = {
                                                Text(
                                                    text = option.label,
                                                    color = if (option == sortOption) colors.primary else colors.textPrimary
                                                )
                                            },
                                            onClick = {
                                                onSortChange(option)
                                                showSortMenu = false
                                            }
                                        )
                                    }
                                }
                            }
                        }
                        if (activeCategory == LibraryRowType.PLAYLISTS) {
                            IconButton(onClick = { showCreatePlaylistDialog = true }) {
                                Icon(
                                    imageVector = Icons.Rounded.Add,
                                    contentDescription = "New playlist",
                                    tint = colors.primary
                                )
                            }
                        }
                    }
                }
            } else {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = VyraTheme.spacing.screenHorizontal, vertical = 10.dp)
                ) {
                    Text(
                        text = "Library",
                        style = VyraTheme.typography.heroTitle,
                        color = colors.textPrimary
                    )
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        TextButton(onClick = { isEditing = !isEditing }) {
                            Text(
                                text = if (isEditing) "Done" else "Edit",
                                style = VyraTheme.typography.body.copy(fontWeight = FontWeight.SemiBold),
                                color = colors.primary
                            )
                        }
                        if (onBackClick != null) {
                            TextButton(onClick = onBackClick) {
                                Text("Close", color = colors.primary)
                            }
                        }
                    }
                }
            }

            Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
                val rowHeightPx = with(LocalDensity.current) { 54.dp.toPx() }
                var draggingRowIndex by remember { mutableIntStateOf(-1) }
                var dragRowOffsetY by remember { mutableFloatStateOf(0f) }

                LazyColumn(
                    state = listState,
                    contentPadding = PaddingValues(
                        start = VyraTheme.spacing.screenHorizontal,
                        end = if (activeLetters.isNotEmpty()) 34.dp else VyraTheme.spacing.screenHorizontal,
                        bottom = resolvedBottomPadding
                    ),
                    modifier = Modifier.fillMaxSize()
                ) {
                    if (activeCategory == null) {
                        val visibleRows = if (isEditing) rowsConfig else rowsConfig.filter { it.isVisible }

                        itemsIndexed(visibleRows, key = { _, item -> item.type.name }) { index, rowCfg ->
                            val isDragging = draggingRowIndex == index
                            LibraryNavigationRow(
                                type = rowCfg.type,
                                count = when (rowCfg.type) {
                                    LibraryRowType.PLAYLISTS -> playlists.size
                                    LibraryRowType.ARTISTS -> artists.size
                                    LibraryRowType.ALBUMS -> albums.size
                                    LibraryRowType.SONGS, LibraryRowType.DOWNLOADED -> allSongs.size
                                    LibraryRowType.GENRES -> genres.size
                                    LibraryRowType.COMPOSERS -> composers.size
                                    LibraryRowType.RECENTLY_ADDED -> recentlyAdded.size
                                    LibraryRowType.FAVORITES -> favoriteSongs.size
                                },
                                isEditing = isEditing,
                                isVisible = rowCfg.isVisible,
                                showDivider = index < visibleRows.lastIndex,
                                onToggleVisible = { onToggleRowVisibility(rowCfg.type) },
                                onClick = {
                                    if (!isEditing) {
                                        activeCategory = rowCfg.type
                                    }
                                },
                                dragHandleModifier = if (isEditing) {
                                    Modifier.pointerInput(rowCfg.type.name, visibleRows.size) {
                                        detectDragGestures(
                                            onDragStart = {
                                                draggingRowIndex = index
                                                dragRowOffsetY = 0f
                                            },
                                            onDragEnd = {
                                                draggingRowIndex = -1
                                                dragRowOffsetY = 0f
                                            },
                                            onDragCancel = {
                                                draggingRowIndex = -1
                                                dragRowOffsetY = 0f
                                            },
                                            onDrag = { change, dragAmount ->
                                                change.consume()
                                                dragRowOffsetY += dragAmount.y
                                                val steps = (dragRowOffsetY / rowHeightPx).toInt()
                                                if (steps != 0) {
                                                    val target = (draggingRowIndex + steps).coerceIn(0, visibleRows.lastIndex)
                                                    if (target != draggingRowIndex) {
                                                        onMoveRow(draggingRowIndex, target)
                                                        draggingRowIndex = target
                                                        dragRowOffsetY -= steps * rowHeightPx
                                                    }
                                                }
                                            }
                                        )
                                    }
                                } else {
                                    Modifier
                                },
                                modifier = Modifier
                                    .zIndex(if (isDragging) 1f else 0f)
                                    .offset { IntOffset(0, if (isDragging) dragRowOffsetY.roundToInt() else 0) }
                            )
                        }

                        if (!isEditing && albums.isNotEmpty()) {
                            item(key = "recent_added_grid_header") {
                                Spacer(modifier = Modifier.height(VyraTheme.spacing.sectionGap))
                                OfflineSectionHeader(title = "Recently Added")
                                Spacer(modifier = Modifier.height(12.dp))
                            }
                            val recentAlbums = albums.sortedByDescending { alb ->
                                alb.tracks.maxOfOrNull { it.dateAddedSeconds } ?: 0L
                            }.take(10)
                            val chunked = recentAlbums.chunked(2)
                            items(chunked, key = { pair -> "grid_${pair.first().id}" }) { rowPair ->
                                Row(
                                    horizontalArrangement = Arrangement.spacedBy(14.dp),
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(bottom = 18.dp)
                                ) {
                                    rowPair.forEach { album ->
                                        Column(
                                            modifier = Modifier
                                                .weight(1f)
                                                .clip(VyraTheme.shapes.card)
                                                .clickable { onAlbumClick(album) }
                                        ) {
                                            VyraArtworkImage(
                                                imageUrl = album.artworkUrl,
                                                fallbackRes = album.fallbackArtworkRes ?: R.drawable.cover_midnight,
                                                contentDescription = album.title,
                                                shape = VyraTheme.shapes.card,
                                                modifier = Modifier
                                                    .fillMaxWidth()
                                                    .aspectRatio(1f)
                                            )
                                            Spacer(modifier = Modifier.height(6.dp))
                                            Text(
                                                text = album.title,
                                                style = VyraTheme.typography.songTitle,
                                                color = colors.textPrimary,
                                                maxLines = 1,
                                                overflow = TextOverflow.Ellipsis
                                            )
                                            Text(
                                                text = album.artist,
                                                style = VyraTheme.typography.songSubtitle,
                                                color = colors.textSecondary,
                                                maxLines = 1,
                                                overflow = TextOverflow.Ellipsis
                                            )
                                        }
                                    }
                                    if (rowPair.size == 1) {
                                        Spacer(modifier = Modifier.weight(1f))
                                    }
                                }
                            }
                        }
                    } else {
                        item(key = "cat_title") {
                            Text(
                                text = activeCategory!!.defaultTitle,
                                style = VyraTheme.typography.heroTitle,
                                color = colors.textPrimary,
                                modifier = Modifier.padding(bottom = 12.dp)
                            )
                            val cat = activeCategory!!
                            if (cat == LibraryRowType.DOWNLOADED) {
                                ApplePlayShuffleButtonRow(
                                    onPlayClick = { allSongs.firstOrNull()?.let { onSongClick(it, allSongs) } },
                                    onShuffleClick = {
                                        if (allSongs.isNotEmpty()) {
                                            val shuffled = allSongs.shuffled()
                                            onSongClick(shuffled.first(), shuffled)
                                        }
                                    },
                                    enabled = allSongs.isNotEmpty(),
                                    modifier = Modifier.padding(bottom = 12.dp)
                                )
                            } else if (cat == LibraryRowType.ALBUMS && albums.isNotEmpty()) {
                                val albumSongs = albums.flatMap { it.tracks }
                                ApplePlayShuffleButtonRow(
                                    onPlayClick = { albumSongs.firstOrNull()?.let { onSongClick(it, albumSongs) } },
                                    onShuffleClick = {
                                        if (albumSongs.isNotEmpty()) {
                                            val shuffled = albumSongs.shuffled()
                                            onSongClick(shuffled.first(), shuffled)
                                        }
                                    },
                                    modifier = Modifier.padding(bottom = 12.dp)
                                )
                            } else if (cat == LibraryRowType.ARTISTS && artists.isNotEmpty()) {
                                val artistSongs = allSongs.filter { s -> artists.any { it.id == s.artistId } }
                                ApplePlayShuffleButtonRow(
                                    onPlayClick = { artistSongs.firstOrNull()?.let { onSongClick(it, artistSongs) } },
                                    onShuffleClick = {
                                        if (artistSongs.isNotEmpty()) {
                                            val shuffled = artistSongs.shuffled()
                                            onSongClick(shuffled.first(), shuffled)
                                        }
                                    },
                                    enabled = artistSongs.isNotEmpty(),
                                    modifier = Modifier.padding(bottom = 12.dp)
                                )
                            }
                        }

                        when (activeCategory!!) {
                            LibraryRowType.SONGS, LibraryRowType.DOWNLOADED -> {
                                if (allSongs.isEmpty()) {
                                    item(key = "empty_songs") {
                                        VyraEmptyOrErrorCard(
                                            title = "No Local Songs",
                                            message = "Scan your device storage from Listen Now or Settings."
                                        )
                                    }
                                } else {
                                    itemsIndexed(allSongs, key = { _, s -> "ls_${s.id}" }) { idx, song ->
                                        AppleLiteTrackRow(
                                            song = song,
                                            isCurrent = playbackState.currentSong?.id == song.id,
                                            isPlaying = playbackState.isPlaying,
                                            showDivider = idx < allSongs.lastIndex,
                                            onClick = { onSongClick(song, allSongs) },
                                            onMoreClick = { onSongMoreClick(song) },
                                            onSwipePlayNext = onSongSwipePlayNext?.let { cb -> { cb(song) } },
                                            onSwipeFavorite = onSongSwipeFavorite?.let { cb -> { cb(song) } },
                                            onSwipeAddToPlaylist = onSongSwipeAddToPlaylist?.let { cb -> { cb(song) } },
                                            modifier = Modifier.animateItem()
                                        )
                                    }
                                }
                            }

                            LibraryRowType.PLAYLISTS -> {
                                if (playlists.isEmpty()) {
                                    item(key = "empty_pl") {
                                        VyraEmptyOrErrorCard(
                                            title = "No Playlists Yet",
                                            message = "Tap + above to create your first local playlist."
                                        )
                                    }
                                } else {
                                    itemsIndexed(playlists, key = { _, pl -> "lpl_${pl.id}" }) { idx, playlist ->
                                        Column {
                                            Row(
                                                verticalAlignment = Alignment.CenterVertically,
                                                modifier = Modifier
                                                    .fillMaxWidth()
                                                    .clickable { onPlaylistClick(playlist) }
                                                    .padding(vertical = 10.dp)
                                            ) {
                                                VyraArtworkImage(
                                                    imageUrl = playlist.artworkUrl,
                                                    fallbackRes = playlist.fallbackArtworkRes ?: R.drawable.cover_midnight,
                                                    contentDescription = playlist.title,
                                                    shape = VyraTheme.shapes.listArtwork,
                                                    modifier = Modifier.size(56.dp)
                                                )
                                                Spacer(modifier = Modifier.width(12.dp))
                                                Column(modifier = Modifier.weight(1f)) {
                                                    Text(
                                                        text = playlist.title,
                                                        style = VyraTheme.typography.songTitle,
                                                        color = colors.textPrimary,
                                                        maxLines = 1,
                                                        overflow = TextOverflow.Ellipsis
                                                    )
                                                    Text(
                                                        text = "${playlist.songs.size} tracks",
                                                        style = VyraTheme.typography.songSubtitle,
                                                        color = colors.textSecondary
                                                    )
                                                }
                                                IconButton(onClick = {
                                                    playlistToRename = playlist
                                                    renameText = playlist.title
                                                }) {
                                                    Icon(
                                                        imageVector = Icons.Rounded.Edit,
                                                        contentDescription = "Rename",
                                                        tint = colors.textSecondary,
                                                        modifier = Modifier.size(19.dp)
                                                    )
                                                }
                                                IconButton(onClick = { onDuplicatePlaylist(playlist.id) }) {
                                                    Icon(
                                                        imageVector = Icons.Rounded.ContentCopy,
                                                        contentDescription = "Duplicate",
                                                        tint = colors.textSecondary,
                                                        modifier = Modifier.size(19.dp)
                                                    )
                                                }
                                                IconButton(onClick = { playlistToDelete = playlist }) {
                                                    Icon(
                                                        imageVector = Icons.Rounded.DeleteOutline,
                                                        contentDescription = "Delete",
                                                        tint = colors.error,
                                                        modifier = Modifier.size(19.dp)
                                                    )
                                                }
                                            }
                                            if (idx < playlists.lastIndex) {
                                                HorizontalDivider(
                                                    color = colors.divider,
                                                    thickness = 0.5.dp,
                                                    modifier = Modifier.padding(start = 68.dp)
                                                )
                                            }
                                        }
                                    }
                                }
                            }

                            LibraryRowType.ALBUMS -> {
                                if (albums.isEmpty()) {
                                    item(key = "empty_alb") {
                                        VyraEmptyOrErrorCard(
                                            title = "No Albums",
                                            message = "Local albums appear here automatically."
                                        )
                                    }
                                } else {
                                    val albumRows = albums.chunked(2)
                                    itemsIndexed(albumRows, key = { idx, row -> "lalb_row_${idx}_${row.first().id}" }) { _, pair ->
                                        Row(
                                            horizontalArrangement = Arrangement.spacedBy(VyraTheme.spacing.md),
                                            modifier = Modifier
                                                .fillMaxWidth()
                                                .animateItem()
                                                .padding(vertical = VyraTheme.spacing.xs)
                                        ) {
                                            pair.forEach { album ->
                                                Column(
                                                    modifier = Modifier
                                                        .weight(1f)
                                                        .clip(VyraTheme.shapes.card)
                                                        .clickable { onAlbumClick(album) }
                                                        .padding(bottom = VyraTheme.spacing.xs)
                                                ) {
                                                    VyraArtworkImage(
                                                        imageUrl = album.artworkUrl,
                                                        fallbackRes = album.fallbackArtworkRes ?: R.drawable.cover_stay_cool,
                                                        contentDescription = album.title,
                                                        shape = VyraTheme.shapes.card,
                                                        modifier = Modifier
                                                            .fillMaxWidth()
                                                            .aspectRatio(1f)
                                                            .vyraSharedElement("album_${album.id}")
                                                    )
                                                    Spacer(modifier = Modifier.height(VyraTheme.spacing.sm))
                                                    Text(
                                                        text = album.title,
                                                        style = VyraTheme.typography.homeCardTitle,
                                                        color = colors.textPrimary,
                                                        maxLines = 1,
                                                        overflow = TextOverflow.Ellipsis
                                                    )
                                                    Text(
                                                        text = album.artist,
                                                        style = VyraTheme.typography.homeCardSubtitle,
                                                        color = colors.textSecondary,
                                                        maxLines = 1,
                                                        overflow = TextOverflow.Ellipsis
                                                    )
                                                }
                                            }
                                            if (pair.size == 1) {
                                                Spacer(modifier = Modifier.weight(1f))
                                            }
                                        }
                                    }
                                }
                            }

                            LibraryRowType.ARTISTS -> {
                                if (artists.isEmpty()) {
                                    item(key = "empty_art") {
                                        VyraEmptyOrErrorCard(
                                            title = "No Artists",
                                            message = "Local artists appear here automatically."
                                        )
                                    }
                                } else {
                                    itemsIndexed(artists, key = { _, art -> "lart_${art.id}" }) { idx, artist ->
                                        val songCount = remember(artist.id, allSongs) {
                                            allSongs.count { it.artistId == artist.id || it.artist.equals(artist.name, ignoreCase = true) }
                                        }
                                        val albumCount = remember(artist.name, albums) {
                                            albums.count { it.artist.equals(artist.name, ignoreCase = true) }
                                        }
                                        Column(modifier = Modifier.animateItem()) {
                                            Row(
                                                verticalAlignment = Alignment.CenterVertically,
                                                modifier = Modifier
                                                    .fillMaxWidth()
                                                    .clickable { onArtistClick(artist) }
                                                    .padding(vertical = 10.dp)
                                            ) {
                                                VyraArtworkImage(
                                                    imageUrl = artist.artworkUrl,
                                                    fallbackRes = artist.fallbackArtworkRes ?: R.drawable.cover_happiness,
                                                    contentDescription = artist.name,
                                                    shape = CircleShape,
                                                    modifier = Modifier
                                                        .size(48.dp)
                                                        .vyraSharedElement("artist_${artist.id}")
                                                )
                                                Spacer(modifier = Modifier.width(12.dp))
                                                Column(modifier = Modifier.weight(1f)) {
                                                    Text(
                                                        text = artist.name,
                                                        style = VyraTheme.typography.songTitle,
                                                        color = colors.textPrimary,
                                                        maxLines = 1,
                                                        overflow = TextOverflow.Ellipsis
                                                    )
                                                    Text(
                                                        text = "$songCount songs • $albumCount albums",
                                                        style = VyraTheme.typography.songSubtitle,
                                                        color = colors.textSecondary,
                                                        maxLines = 1,
                                                        overflow = TextOverflow.Ellipsis
                                                    )
                                                }
                                                Icon(
                                                    imageVector = Icons.Rounded.ChevronRight,
                                                    contentDescription = null,
                                                    tint = colors.textSecondary
                                                )
                                            }
                                            if (idx < artists.lastIndex) {
                                                HorizontalDivider(
                                                    color = colors.divider,
                                                    thickness = 0.5.dp,
                                                    modifier = Modifier.padding(start = 60.dp)
                                                )
                                            }
                                        }
                                    }
                                }
                            }

                            LibraryRowType.GENRES -> {
                                if (genres.isEmpty()) {
                                    item(key = "empty_gen") {
                                        VyraEmptyOrErrorCard(
                                            title = "No Genres Tagged",
                                            message = "Tracks with genre metadata appear grouped here."
                                        )
                                    }
                                } else {
                                    itemsIndexed(genres, key = { _, g -> "lgen_${g.name}" }) { idx, genre ->
                                        Column {
                                            Row(
                                                verticalAlignment = Alignment.CenterVertically,
                                                modifier = Modifier
                                                    .fillMaxWidth()
                                                    .clickable {
                                                        genre.songs.firstOrNull()?.let { onSongClick(it, genre.songs) }
                                                    }
                                                    .padding(vertical = 14.dp)
                                            ) {
                                                Text(
                                                    text = genre.name,
                                                    style = VyraTheme.typography.songTitle,
                                                    color = colors.textPrimary,
                                                    modifier = Modifier.weight(1f)
                                                )
                                                Text(
                                                    text = "${genre.songs.size} tracks",
                                                    style = VyraTheme.typography.songSubtitle,
                                                    color = colors.textSecondary
                                                )
                                            }
                                            if (idx < genres.lastIndex) {
                                                HorizontalDivider(color = colors.divider, thickness = 0.5.dp)
                                            }
                                        }
                                    }
                                }
                            }

                            LibraryRowType.COMPOSERS -> {
                                if (composers.isEmpty()) {
                                    item(key = "empty_comp") {
                                        VyraEmptyOrErrorCard(
                                            title = "No Composers Tagged",
                                            message = "Audio files with composer metadata appear here."
                                        )
                                    }
                                } else {
                                    itemsIndexed(composers, key = { _, c -> "lcomp_${c.name}" }) { idx, comp ->
                                        Column {
                                            Row(
                                                verticalAlignment = Alignment.CenterVertically,
                                                modifier = Modifier
                                                    .fillMaxWidth()
                                                    .clickable {
                                                        comp.songs.firstOrNull()?.let { onSongClick(it, comp.songs) }
                                                    }
                                                    .padding(vertical = 14.dp)
                                            ) {
                                                Text(
                                                    text = comp.name,
                                                    style = VyraTheme.typography.songTitle,
                                                    color = colors.textPrimary,
                                                    modifier = Modifier.weight(1f)
                                                )
                                                Text(
                                                    text = "${comp.songs.size} tracks",
                                                    style = VyraTheme.typography.songSubtitle,
                                                    color = colors.textSecondary
                                                )
                                            }
                                            if (idx < composers.lastIndex) {
                                                HorizontalDivider(color = colors.divider, thickness = 0.5.dp)
                                            }
                                        }
                                    }
                                }
                            }

                            LibraryRowType.RECENTLY_ADDED -> {
                                itemsIndexed(recentlyAdded, key = { _, s -> "lra_${s.id}" }) { idx, song ->
                                    AppleLiteTrackRow(
                                        song = song,
                                        isCurrent = playbackState.currentSong?.id == song.id,
                                        isPlaying = playbackState.isPlaying,
                                        showDivider = idx < recentlyAdded.lastIndex,
                                        onClick = { onSongClick(song, recentlyAdded) },
                                        onMoreClick = { onSongMoreClick(song) },
                                        onSwipePlayNext = onSongSwipePlayNext?.let { cb -> { cb(song) } },
                                        onSwipeFavorite = onSongSwipeFavorite?.let { cb -> { cb(song) } }
                                    )
                                }
                            }

                            LibraryRowType.FAVORITES -> {
                                if (favoriteSongs.isEmpty()) {
                                    item(key = "empty_fav") {
                                        VyraEmptyOrErrorCard(
                                            title = "No Favorites Yet",
                                            message = "Favorite tracks you mark with the star or heart appear here."
                                        )
                                    }
                                } else {
                                    itemsIndexed(favoriteSongs, key = { _, s -> "lfav_${s.id}" }) { idx, song ->
                                        AppleLiteTrackRow(
                                            song = song,
                                            isCurrent = playbackState.currentSong?.id == song.id,
                                            isPlaying = playbackState.isPlaying,
                                            showDivider = idx < favoriteSongs.lastIndex,
                                            onClick = { onSongClick(song, favoriteSongs) },
                                            onMoreClick = { onSongMoreClick(song) },
                                            onSwipePlayNext = onSongSwipePlayNext?.let { cb -> { cb(song) } },
                                            onSwipeFavorite = onSongSwipeFavorite?.let { cb -> { cb(song) } },
                                            onSwipeAddToPlaylist = onSongSwipeAddToPlaylist?.let { cb -> { cb(song) } }
                                        )
                                    }
                                }
                            }
                        }
                    }
                }

                if (activeLetters.isNotEmpty()) {
                    AlphabetFastScroller(
                        letters = activeLetters,
                        onLetterSelected = { letter ->
                            val targetOffset = when (activeCategory) {
                                LibraryRowType.SONGS, LibraryRowType.DOWNLOADED ->
                                    allSongs.indexOfFirst { OfflineLibraryUtils.firstIndexLetter(it.title) == letter }
                                LibraryRowType.ALBUMS ->
                                    albums.indexOfFirst { OfflineLibraryUtils.firstIndexLetter(it.title) == letter }
                                LibraryRowType.ARTISTS ->
                                    artists.indexOfFirst { OfflineLibraryUtils.firstIndexLetter(it.name) == letter }
                                LibraryRowType.PLAYLISTS ->
                                    playlists.indexOfFirst { OfflineLibraryUtils.firstIndexLetter(it.title) == letter }
                                else -> -1
                            }
                            if (targetOffset >= 0) {
                                scope.launch { listState.scrollToItem(targetOffset + 1) }
                            }
                        },
                        modifier = Modifier
                            .align(Alignment.CenterEnd)
                            .fillMaxHeight(0.72f)
                            .padding(end = 4.dp)
                    )
                }
            }
        }

        if (showInlineMiniPlayer && playbackState.currentSong != null) {
            MiniPlayerBar(
                playbackState = playbackState,
                onBarClick = onMiniPlayerClick,
                onPlayPauseClick = onMiniPlayerPlayPause,
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .padding(bottom = navBarBottom)
            )
        }
    }

    if (showCreatePlaylistDialog) {
        AlertDialog(
            onDismissRequest = { showCreatePlaylistDialog = false },
            title = { Text("New Playlist") },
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
                            newPlaylistName = ""
                            showCreatePlaylistDialog = false
                        }
                    }
                ) { Text("Create", color = colors.primary) }
            },
            dismissButton = {
                TextButton(onClick = { showCreatePlaylistDialog = false }) {
                    Text("Cancel", color = colors.textSecondary)
                }
            }
        )
    }

    playlistToRename?.let { target ->
        AlertDialog(
            onDismissRequest = { playlistToRename = null },
            title = { Text("Rename Playlist") },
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
                            playlistToRename = null
                        }
                    }
                ) { Text("Save", color = colors.primary) }
            },
            dismissButton = {
                TextButton(onClick = { playlistToRename = null }) {
                    Text("Cancel", color = colors.textSecondary)
                }
            }
        )
    }

    playlistToDelete?.let { target ->
        AlertDialog(
            onDismissRequest = { playlistToDelete = null },
            title = { Text("Delete Playlist?") },
            text = { Text("Remove \"${target.title}\" from your playlists?") },
            confirmButton = {
                TextButton(
                    onClick = {
                        onDeletePlaylist(target.id)
                        playlistToDelete = null
                    }
                ) { Text("Delete", color = colors.error) }
            },
            dismissButton = {
                TextButton(onClick = { playlistToDelete = null }) {
                    Text("Cancel", color = colors.textSecondary)
                }
            }
        )
    }
}

@Composable
private fun LibraryNavigationRow(
    type: LibraryRowType,
    count: Int,
    isEditing: Boolean,
    isVisible: Boolean,
    showDivider: Boolean,
    onToggleVisible: () -> Unit,
    onClick: () -> Unit,
    dragHandleModifier: Modifier = Modifier,
    modifier: Modifier = Modifier
) {
    val colors = VyraTheme.colors
    val icon: ImageVector = when (type) {
        LibraryRowType.PLAYLISTS -> Icons.AutoMirrored.Rounded.QueueMusic
        LibraryRowType.ARTISTS -> Icons.Rounded.Person
        LibraryRowType.ALBUMS -> Icons.Rounded.Album
        LibraryRowType.SONGS -> Icons.Rounded.MusicNote
        LibraryRowType.GENRES -> Icons.Rounded.LibraryMusic
        LibraryRowType.COMPOSERS -> Icons.Rounded.Piano
        LibraryRowType.DOWNLOADED -> Icons.Rounded.DownloadDone
        LibraryRowType.RECENTLY_ADDED -> Icons.Rounded.History
        LibraryRowType.FAVORITES -> Icons.Rounded.FavoriteBorder
    }

    Column(modifier = modifier) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier
                .fillMaxWidth()
                .clickable(onClick = if (isEditing) onToggleVisible else onClick)
                .padding(vertical = 13.dp)
        ) {
            if (isEditing) {
                IconButton(onClick = onToggleVisible, modifier = Modifier.size(32.dp)) {
                    Icon(
                        imageVector = if (isVisible) Icons.Rounded.CheckCircle else Icons.Rounded.RadioButtonUnchecked,
                        contentDescription = if (isVisible) "Hide ${type.defaultTitle}" else "Show ${type.defaultTitle}",
                        tint = if (isVisible) colors.primary else colors.textSecondary,
                        modifier = Modifier.size(22.dp)
                    )
                }
                Spacer(modifier = Modifier.width(6.dp))
            }

            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = colors.primary,
                modifier = Modifier.size(24.dp)
            )
            Spacer(modifier = Modifier.width(14.dp))
            Text(
                text = type.defaultTitle,
                style = VyraTheme.typography.libraryRowTitle,
                color = if (!isEditing || isVisible) colors.textPrimary else colors.textSecondary,
                modifier = Modifier.weight(1f)
            )

            if (isEditing) {
                Icon(
                    imageVector = Icons.Rounded.DragHandle,
                    contentDescription = "Reorder ${type.defaultTitle}",
                    tint = colors.textSecondary,
                    modifier = dragHandleModifier
                        .size(32.dp)
                        .padding(4.dp)
                )
            } else {
                if (count > 0) {
                    Text(
                        text = count.toString(),
                        style = VyraTheme.typography.songSubtitle,
                        color = colors.textSecondary
                    )
                    Spacer(modifier = Modifier.width(4.dp))
                }
                Icon(
                    imageVector = Icons.Rounded.ChevronRight,
                    contentDescription = null,
                    tint = colors.textSecondary
                )
            }
        }
        if (showDivider) {
            HorizontalDivider(
                color = colors.divider,
                thickness = 0.5.dp,
                modifier = Modifier.padding(start = 38.dp)
            )
        }
    }
}

@Preview(showBackground = true)
@Composable
private fun LibraryScreenPreview() {
    VyraTheme {
        LibraryScreen(
            allSongs = VyraPreviewData.sampleSongs,
            playlists = VyraPreviewData.samplePlaylists,
            albums = emptyList(),
            artists = emptyList(),
            genres = emptyList(),
            composers = emptyList(),
            favoriteSongs = VyraPreviewData.sampleSongs,
            recentlyAdded = VyraPreviewData.sampleSongs,
            rowsConfig = LibraryRowType.entries.map { LibraryRowConfig(it, true) },
            sortOption = LibrarySortOption.TITLE_ASC,
            playbackState = PlaybackUiState(),
            onBackClick = null,
            onSortChange = {},
            onToggleRowVisibility = {},
            onMoveRow = { _, _ -> },
            onCreatePlaylist = {},
            onRenamePlaylist = { _, _ -> },
            onDeletePlaylist = {},
            onDuplicatePlaylist = {},
            onPlaylistClick = {},
            onAlbumClick = {},
            onArtistClick = {},
            onSongClick = { _, _ -> },
            onSongMoreClick = {},
            onMiniPlayerClick = {},
            onMiniPlayerPlayPause = {},
            showInlineMiniPlayer = false
        )
    }
}
