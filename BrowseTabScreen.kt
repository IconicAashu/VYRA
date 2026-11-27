package com.vyra.music.ui.screens.browse

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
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
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBackIos
import androidx.compose.material.icons.rounded.Folder
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Shuffle
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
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
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.vyra.music.R
import com.vyra.music.core.model.Album
import com.vyra.music.core.model.FolderSummary
import com.vyra.music.core.model.GenreSummary
import com.vyra.music.core.model.PlaybackUiState
import com.vyra.music.core.model.Song
import com.vyra.music.data.local.OfflineLibraryUtils
import com.vyra.music.theme.VyraTheme
import com.vyra.music.ui.components.AppleCollapsingTopBar
import com.vyra.music.ui.components.AppleLiteTrackRow
import com.vyra.music.ui.components.OfflineEmptyLibraryCard
import com.vyra.music.ui.components.OfflineSectionHeader
import com.vyra.music.ui.components.SquareArtworkTile
import com.vyra.music.ui.components.VyraArtworkImage
import kotlin.math.abs

private data class BrowseCategoryTileData(
    val id: String,
    val title: String,
    val color: Color,
    val songs: List<Song>
)

@Composable
fun BrowseTabScreen(
    genres: List<GenreSummary>,
    folders: List<FolderSummary>,
    recentlyAdded: List<Song>,
    allSongs: List<Song> = emptyList(),
    mostPlayed: List<Song> = emptyList(),
    favoriteSongs: List<Song> = emptyList(),
    playbackState: PlaybackUiState = PlaybackUiState(),
    isScanning: Boolean,
    onRescanLibrary: () -> Unit,
    onSongClick: (Song, List<Song>) -> Unit,
    onSongMoreClick: (Song) -> Unit = {},
    onAlbumClick: (Album) -> Unit = {},
    onGenreClick: (GenreSummary) -> Unit,
    onFolderClick: (FolderSummary) -> Unit,
    bottomClearance: Dp,
    modifier: Modifier = Modifier,
    scrollToTopTrigger: Int = 0
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    val navBarBottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    val listState = rememberLazyListState()
    var selectedCategory by remember { mutableStateOf<BrowseCategoryTileData?>(null) }

    BackHandler(enabled = selectedCategory != null) {
        selectedCategory = null
    }

    LaunchedEffect(scrollToTopTrigger) {
        if (scrollToTopTrigger > 0) {
            if (selectedCategory != null) {
                selectedCategory = null
            } else {
                listState.animateScrollToItem(0)
            }
        }
    }

    val activeDetail = selectedCategory
    if (activeDetail != null) {
        BrowseCategoryDetailView(
            category = activeDetail,
            playbackState = playbackState,
            bottomClearance = bottomClearance + navBarBottom,
            onBackClick = { selectedCategory = null },
            onSongClick = onSongClick,
            onSongMoreClick = onSongMoreClick,
            onAlbumClick = onAlbumClick,
            modifier = modifier
        )
        return
    }

    val isTitleCollapsed by remember {
        derivedStateOf {
            listState.firstVisibleItemIndex > 0 || listState.firstVisibleItemScrollOffset > 72
        }
    }

    val browseTilePalette = VyraTheme.colors.categoryPalette
    val categories = remember(genres, recentlyAdded, mostPlayed, favoriteSongs, allSongs, folders, browseTilePalette) {
        buildList {
            if (recentlyAdded.isNotEmpty()) {
                add(BrowseCategoryTileData("cat_recent", "Recently Added", browseTilePalette[0], recentlyAdded))
            }
            if (mostPlayed.isNotEmpty()) {
                add(BrowseCategoryTileData("cat_most", "Most Played", browseTilePalette[4], mostPlayed))
            }
            if (favoriteSongs.isNotEmpty()) {
                add(BrowseCategoryTileData("cat_fav", "Favorites", browseTilePalette[6], favoriteSongs))
            }
            genres.forEach { genre ->
                val color = browseTilePalette[abs(genre.name.hashCode()) % browseTilePalette.size]
                add(BrowseCategoryTileData("cat_genre_${genre.name}", genre.name, color, genre.songs))
            }
            val decades = allSongs
                .filter { it.year >= 1900 }
                .groupBy { (it.year / 10) * 10 }
                .toList()
                .sortedByDescending { it.first }
            decades.forEach { (decade, songs) ->
                val color = browseTilePalette[abs(decade) % browseTilePalette.size]
                add(BrowseCategoryTileData("cat_dec_$decade", "${decade}s", color, songs))
            }
            if (folders.isNotEmpty()) {
                val combinedFolderSongs = folders.flatMap { it.songs }.distinctBy { it.id }
                add(BrowseCategoryTileData("cat_folders", "Folders", browseTilePalette[2], combinedFolderSongs))
            }
        }
    }

    Column(
        modifier = modifier
            .fillMaxSize()
            .background(colors.background)
            .statusBarsPadding()
    ) {
        AppleCollapsingTopBar(
            title = "Browse",
            isCollapsed = isTitleCollapsed
        )

        LazyColumn(
            state = listState,
            contentPadding = PaddingValues(
                start = spacing.screenHorizontal,
                end = spacing.screenHorizontal,
                bottom = bottomClearance + navBarBottom
            ),
            verticalArrangement = Arrangement.spacedBy(spacing.sectionGap),
            modifier = Modifier.fillMaxSize()
        ) {
            item(key = "browse_title") {
                Text(
                    text = "Browse",
                    style = typography.heroTitle,
                    color = colors.textPrimary
                )
            }

            if (categories.isEmpty() && folders.isEmpty() && recentlyAdded.isEmpty()) {
                item(key = "browse_empty") {
                    OfflineEmptyLibraryCard(
                        isScanning = isScanning,
                        onRescanClick = onRescanLibrary
                    )
                }
            } else {
                if (categories.isNotEmpty()) {
                    item(key = "browse_categories_grid") {
                        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            OfflineSectionHeader(title = "Browse Categories")
                            val rows = remember(categories) { categories.chunked(2) }
                            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                                rows.forEach { pair ->
                                    Row(
                                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                                        modifier = Modifier.fillMaxWidth()
                                    ) {
                                        pair.forEach { category ->
                                            AppleBrowseCategoryTile(
                                                category = category,
                                                onClick = { selectedCategory = category },
                                                modifier = Modifier.weight(1f)
                                            )
                                        }
                                        if (pair.size == 1) {
                                            Box(modifier = Modifier.weight(1f))
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                if (folders.isNotEmpty()) {
                    item(key = "browse_folders_divider") {
                        HorizontalDivider(
                            color = colors.divider,
                            thickness = spacing.dockDividerThickness
                        )
                    }
                    item(key = "browse_folders_header") {
                        OfflineSectionHeader(title = "Folders")
                    }
                    items(folders, key = { "bf_${it.path}" }) { folder ->
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(12.dp),
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(VyraTheme.shapes.card)
                                .background(colors.surface)
                                .clickable {
                                    selectedCategory = BrowseCategoryTileData(
                                        id = "folder_${folder.path}",
                                        title = folder.name,
                                        color = browseTilePalette[abs(folder.name.hashCode()) % browseTilePalette.size],
                                        songs = folder.songs
                                    )
                                }
                                .padding(14.dp)
                        ) {
                            Box(
                                contentAlignment = Alignment.Center,
                                modifier = Modifier
                                    .size(44.dp)
                                    .clip(VyraTheme.shapes.listArtwork)
                                    .background(colors.primaryTint)
                            ) {
                                Icon(
                                    imageVector = Icons.Rounded.Folder,
                                    contentDescription = null,
                                    tint = colors.primary
                                )
                            }
                            Column(modifier = Modifier.weight(1f)) {
                                Text(
                                    text = folder.name,
                                    style = typography.songTitle,
                                    color = colors.textPrimary,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                                Text(
                                    text = "${folder.songs.size} tracks • ${folder.path}",
                                    style = typography.songSubtitle,
                                    color = colors.textSecondary,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun AppleBrowseCategoryTile(
    category: BrowseCategoryTileData,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val shapes = VyraTheme.shapes
    val typography = VyraTheme.typography
    val leadSong = category.songs.firstOrNull()

    Box(
        modifier = modifier
            .height(104.dp)
            .clip(shapes.card)
            .background(
                Brush.linearGradient(
                    colors = listOf(
                        category.color,
                        category.color.copy(alpha = 0.78f)
                    )
                )
            )
            .clickable(onClick = onClick)
    ) {
        if (leadSong != null) {
            VyraArtworkImage(
                imageUrl = leadSong.artworkUrl,
                fallbackRes = leadSong.fallbackArtworkRes ?: R.drawable.cover_midnight,
                contentDescription = null,
                shape = shapes.listArtwork,
                modifier = Modifier
                    .align(Alignment.BottomEnd)
                    .offset(x = 8.dp, y = 8.dp)
                    .size(54.dp)
                    .rotate(18f)
                    .shadow(elevation = 6.dp, shape = shapes.listArtwork)
            )
        }

        Column(
            modifier = Modifier
                .align(Alignment.BottomStart)
                .fillMaxWidth(0.76f)
                .padding(12.dp)
        ) {
            Text(
                text = category.title,
                style = typography.songTitle.copy(fontWeight = FontWeight.Bold),
                color = Color.White,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis
            )
        }
    }
}

@Composable
private fun BrowseCategoryDetailView(
    category: BrowseCategoryTileData,
    playbackState: PlaybackUiState,
    bottomClearance: Dp,
    onBackClick: () -> Unit,
    onSongClick: (Song, List<Song>) -> Unit,
    onSongMoreClick: (Song) -> Unit,
    onAlbumClick: (Album) -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val shapes = VyraTheme.shapes
    val typography = VyraTheme.typography
    val categoryAlbums = remember(category.songs) {
        OfflineLibraryUtils.buildAlbums(category.songs)
    }

    LazyColumn(
        contentPadding = PaddingValues(bottom = bottomClearance),
        modifier = modifier
            .fillMaxSize()
            .background(colors.background)
    ) {
        item(key = "cat_detail_header") {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(
                        Brush.verticalGradient(
                            colors = listOf(
                                category.color,
                                category.color.copy(alpha = 0.55f),
                                colors.background
                            )
                        )
                    )
                    .statusBarsPadding()
                    .padding(horizontal = spacing.screenHorizontal, vertical = 12.dp)
            ) {
                IconButton(
                    onClick = onBackClick,
                    modifier = Modifier.size(44.dp)
                ) {
                    Icon(
                        imageVector = Icons.AutoMirrored.Rounded.ArrowBackIos,
                        contentDescription = "Back to Browse",
                        tint = Color.White
                    )
                }
                Spacer(modifier = Modifier.height(10.dp))
                Text(
                    text = category.title,
                    style = typography.heroTitle,
                    color = Color.White
                )
                Spacer(modifier = Modifier.height(4.dp))
                Text(
                    text = "${category.songs.size} tracks",
                    style = typography.songSubtitle,
                    color = Color.White.copy(alpha = 0.84f)
                )
                Spacer(modifier = Modifier.height(16.dp))
                Row(
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.Center,
                        modifier = Modifier
                            .weight(1f)
                            .height(44.dp)
                            .clip(shapes.button)
                            .background(colors.surface.copy(alpha = 0.90f))
                            .clickable {
                                category.songs.firstOrNull()?.let { onSongClick(it, category.songs) }
                            }
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.PlayArrow,
                            contentDescription = null,
                            tint = colors.primary
                        )
                        Spacer(modifier = Modifier.width(6.dp))
                        Text(
                            text = "Play",
                            style = typography.button,
                            color = colors.primary
                        )
                    }
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.Center,
                        modifier = Modifier
                            .weight(1f)
                            .height(44.dp)
                            .clip(shapes.button)
                            .background(colors.surface.copy(alpha = 0.90f))
                            .clickable {
                                if (category.songs.isNotEmpty()) {
                                    val shuffled = category.songs.shuffled()
                                    onSongClick(shuffled.first(), shuffled)
                                }
                            }
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.Shuffle,
                            contentDescription = null,
                            tint = colors.primary
                        )
                        Spacer(modifier = Modifier.width(6.dp))
                        Text(
                            text = "Shuffle",
                            style = typography.button,
                            color = colors.primary
                        )
                    }
                }
            }
        }

        if (category.songs.isNotEmpty()) {
            item(key = "cat_top_songs_header") {
                OfflineSectionHeader(
                    title = "Top Songs",
                    modifier = Modifier.padding(
                        start = spacing.screenHorizontal,
                        end = spacing.screenHorizontal,
                        top = 8.dp,
                        bottom = 6.dp
                    )
                )
            }
            itemsIndexed(category.songs.take(25), key = { _, s -> "ct_${category.id}_${s.id}" }) { idx, song ->
                Box(modifier = Modifier.padding(horizontal = spacing.screenHorizontal)) {
                    AppleLiteTrackRow(
                        song = song,
                        isCurrent = playbackState.currentSong?.id == song.id,
                        isPlaying = playbackState.isPlaying,
                        showDivider = idx < category.songs.take(25).lastIndex,
                        onClick = { onSongClick(song, category.songs) },
                        onMoreClick = { onSongMoreClick(song) }
                    )
                }
            }
        }

        if (categoryAlbums.isNotEmpty()) {
            item(key = "cat_albums_section") {
                Column(
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                    modifier = Modifier.padding(top = 20.dp)
                ) {
                    OfflineSectionHeader(
                        title = "Albums",
                        modifier = Modifier.padding(horizontal = spacing.screenHorizontal)
                    )
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = spacing.screenHorizontal),
                        horizontalArrangement = Arrangement.spacedBy(14.dp)
                    ) {
                        items(categoryAlbums, key = { "calb_${it.id}" }) { album ->
                            SquareArtworkTile(
                                title = album.title,
                                subtitle = album.artist,
                                artworkUrl = album.artworkUrl,
                                fallbackRes = album.fallbackArtworkRes ?: R.drawable.cover_midnight,
                                onClick = { onAlbumClick(album) }
                            )
                        }
                    }
                }
            }
        }
    }
}
