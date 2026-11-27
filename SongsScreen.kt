package com.vyra.music.ui.screens.songs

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
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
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
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Sort
import androidx.compose.material.icons.outlined.Search
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.vyra.music.core.model.LibrarySortOption
import com.vyra.music.core.model.PlaybackUiState
import com.vyra.music.core.model.Song
import com.vyra.music.data.local.OfflineLibraryUtils
import com.vyra.music.theme.VyraTheme
import com.vyra.music.ui.components.AlphabetFastScroller
import com.vyra.music.ui.components.AppleCollapsingTopBar
import com.vyra.music.ui.components.AppleLiteTrackRow
import com.vyra.music.ui.components.SongListSkeleton
import com.vyra.music.ui.components.VyraEmptyOrErrorCard
import kotlinx.coroutines.launch

private enum class SongsFilter(val label: String) {
    ALL("All"),
    FAVORITES("Favorites"),
    PINNED("Pinned")
}

@Composable
fun SongsScreen(
    allSongs: List<Song>,
    favoriteIds: Set<String>,
    pinnedSongIds: Set<String>,
    sortOption: LibrarySortOption,
    playbackState: PlaybackUiState,
    isScanning: Boolean,
    onSortChange: (LibrarySortOption) -> Unit,
    onOpenSearch: () -> Unit,
    onSongClick: (Song, List<Song>) -> Unit,
    onSongMoreClick: (Song) -> Unit,
    onSongSwipePlayNext: (Song) -> Unit,
    onSongSwipeAddToPlaylist: (Song) -> Unit,
    modifier: Modifier = Modifier,
    bottomClearance: Dp? = null,
    scrollToTopTrigger: Int = 0
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    val scope = rememberCoroutineScope()
    val listState = rememberLazyListState()
    val navBarBottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    val resolvedBottomPadding = (bottomClearance ?: spacing.dockWithMiniPlayerClearance) + navBarBottom

    var selectedFilter by remember { mutableStateOf(SongsFilter.ALL) }
    var showSortMenu by remember { mutableStateOf(false) }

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

    val filteredSongs = remember(allSongs, selectedFilter, favoriteIds, pinnedSongIds) {
        when (selectedFilter) {
            SongsFilter.ALL -> allSongs
            SongsFilter.FAVORITES -> allSongs.filter { it.id in favoriteIds }
            SongsFilter.PINNED -> allSongs.filter { it.id in pinnedSongIds }
        }
    }

    val indexLetters = remember(filteredSongs, sortOption) {
        if (sortOption == LibrarySortOption.TITLE_ASC || sortOption == LibrarySortOption.ARTIST_ASC) {
            filteredSongs.map {
                val key = if (sortOption == LibrarySortOption.ARTIST_ASC) it.artist else it.title
                OfflineLibraryUtils.firstIndexLetter(key)
            }.distinct()
        } else {
            emptyList()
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
                title = "Songs",
                isCollapsed = isTitleCollapsed,
                trailingAction = {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        IconButton(onClick = onOpenSearch) {
                            Icon(
                                imageVector = Icons.Outlined.Search,
                                contentDescription = "Search songs",
                                tint = colors.textPrimary
                            )
                        }
                        Box {
                            IconButton(onClick = { showSortMenu = true }) {
                                Icon(
                                    imageVector = Icons.AutoMirrored.Rounded.Sort,
                                    contentDescription = "Sort songs",
                                    tint = colors.textPrimary
                                )
                            }
                            DropdownMenu(
                                expanded = showSortMenu,
                                onDismissRequest = { showSortMenu = false },
                                containerColor = colors.surface
                            ) {
                                LibrarySortOption.entries.forEach { option ->
                                    DropdownMenuItem(
                                        text = {
                                            Text(
                                                text = option.label,
                                                style = typography.body,
                                                color = if (option == sortOption) colors.primary else colors.textPrimary
                                            )
                                        },
                                        trailingIcon = if (option == sortOption) {
                                            {
                                                Icon(
                                                    imageVector = Icons.Rounded.Check,
                                                    contentDescription = null,
                                                    tint = colors.primary,
                                                    modifier = Modifier.size(18.dp)
                                                )
                                            }
                                        } else null,
                                        onClick = {
                                            showSortMenu = false
                                            onSortChange(option)
                                        }
                                    )
                                }
                            }
                        }
                    }
                }
            )

            LazyColumn(
                state = listState,
                contentPadding = PaddingValues(
                    start = spacing.screenHorizontal,
                    end = if (indexLetters.isNotEmpty()) spacing.panelPadding + spacing.sm else spacing.screenHorizontal,
                    bottom = resolvedBottomPadding
                ),
                modifier = Modifier.fillMaxSize()
            ) {
                item(key = "songs_header") {
                    Column(
                        verticalArrangement = Arrangement.spacedBy(spacing.xs),
                        modifier = Modifier.padding(bottom = spacing.md)
                    ) {
                        Text(
                            text = "Songs",
                            style = typography.heroTitle,
                            color = colors.textPrimary
                        )
                        Text(
                            text = "${filteredSongs.size} tracks • ${sortOption.label}",
                            style = typography.caption,
                            color = colors.textSecondary
                        )
                    }
                }

                item(key = "songs_filters") {
                    LazyRow(
                        horizontalArrangement = Arrangement.spacedBy(spacing.sm),
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(bottom = spacing.md)
                    ) {
                        items(SongsFilter.entries, key = { it.name }) { filter ->
                            val selected = filter == selectedFilter
                            Box(
                                contentAlignment = Alignment.Center,
                                modifier = Modifier
                                    .clip(CircleShape)
                                    .background(if (selected) colors.primary else colors.surface)
                                    .border(
                                        width = 0.5.dp,
                                        color = if (selected) colors.primary else colors.divider,
                                        shape = CircleShape
                                    )
                                    .clickable { selectedFilter = filter }
                                    .padding(horizontal = spacing.itemSpacing, vertical = spacing.sm)
                            ) {
                                Text(
                                    text = filter.label,
                                    style = typography.caption.copy(fontWeight = FontWeight.SemiBold),
                                    color = if (selected) colors.onPrimary else colors.textPrimary
                                )
                            }
                        }
                    }
                }

                if (isScanning && allSongs.isEmpty()) {
                    item(key = "songs_loading") {
                        SongListSkeleton()
                    }
                } else if (filteredSongs.isEmpty()) {
                    item(key = "songs_empty") {
                        Spacer(modifier = Modifier.height(spacing.md))
                        VyraEmptyOrErrorCard(
                            title = when (selectedFilter) {
                                SongsFilter.ALL -> "No Local Songs"
                                SongsFilter.FAVORITES -> "No Favorite Songs"
                                SongsFilter.PINNED -> "No Pinned Songs"
                            },
                            message = when (selectedFilter) {
                                SongsFilter.ALL -> "Scan your device storage in Settings to load your music library."
                                SongsFilter.FAVORITES -> "Tap the heart on any song to save it to Favorites."
                                SongsFilter.PINNED -> "Long-press any song to pin it to your Home screen."
                            }
                        )
                    }
                } else {
                    itemsIndexed(filteredSongs, key = { _, song -> "song_${song.id}" }) { idx, song ->
                        val isCurrent = playbackState.currentSong?.id == song.id
                        Box(
                            modifier = Modifier
                                .animateItem()
                                .then(
                                    if (isCurrent) {
                                        Modifier
                                            .clip(VyraTheme.shapes.songCard)
                                            .background(colors.primaryTint)
                                            .padding(horizontal = spacing.xs)
                                    } else {
                                        Modifier
                                    }
                                )
                        ) {
                            AppleLiteTrackRow(
                                song = song,
                                isCurrent = isCurrent,
                                isPlaying = playbackState.isPlaying,
                                subtitleOverride = if (song.album.isNotBlank()) "${song.artist} • ${song.album}" else song.artist,
                                showDivider = idx < filteredSongs.lastIndex && !isCurrent,
                                onClick = { onSongClick(song, filteredSongs) },
                                onMoreClick = { onSongMoreClick(song) },
                                onSwipePlayNext = { onSongSwipePlayNext(song) },
                                onSwipeAddToPlaylist = { onSongSwipeAddToPlaylist(song) }
                            )
                        }
                    }
                }
            }
        }

        if (indexLetters.size > 3) {
            AlphabetFastScroller(
                letters = indexLetters,
                onLetterSelected = { letter ->
                    val idx = filteredSongs.indexOfFirst {
                        val key = if (sortOption == LibrarySortOption.ARTIST_ASC) it.artist else it.title
                        OfflineLibraryUtils.firstIndexLetter(key) == letter
                    }
                    if (idx >= 0) {
                        scope.launch {
                            listState.scrollToItem(idx + 2)
                        }
                    }
                },
                modifier = Modifier
                    .align(Alignment.CenterEnd)
                    .padding(end = spacing.xs, bottom = spacing.panelPadding)
            )
        }
    }
}
