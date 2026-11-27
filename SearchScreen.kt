package com.vyra.music.ui.screens.search

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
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
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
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
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.vyra.music.R
import com.vyra.music.core.model.Album
import com.vyra.music.core.model.ArtistSummary
import com.vyra.music.core.model.GenreSummary
import com.vyra.music.core.model.PlaybackUiState
import com.vyra.music.core.model.Playlist
import com.vyra.music.core.model.Song
import com.vyra.music.core.model.UiState
import com.vyra.music.data.local.OfflineSearchBundle
import com.vyra.music.data.local.SearchTopResult
import com.vyra.music.theme.VyraTheme
import com.vyra.music.ui.components.AppleHighlightedText
import com.vyra.music.ui.components.ArtistCircleTile
import com.vyra.music.ui.components.MiniPlayerBar
import com.vyra.music.ui.components.OfflineSectionHeader
import com.vyra.music.ui.components.SquareArtworkTile
import com.vyra.music.ui.components.VyraArtworkImage
import com.vyra.music.ui.components.VyraEmptyOrErrorCard
import com.vyra.music.ui.components.VyraPreviewData
import com.vyra.music.ui.components.VyraSearchBar
import com.vyra.music.ui.components.VyraTopBar

enum class SearchFilter(val label: String) {
    ALL("All"),
    SONGS("Songs"),
    ALBUMS("Albums"),
    ARTISTS("Artists"),
    PLAYLISTS("Playlists"),
    GENRES("Genres")
}

@OptIn(ExperimentalLayoutApi::class, ExperimentalFoundationApi::class)
@Composable
fun SearchScreen(
    query: String,
    selectedFilter: SearchFilter,
    recentSearches: List<String>,
    browseGenres: List<GenreSummary>,
    resultsState: UiState<OfflineSearchBundle>,
    playbackState: PlaybackUiState,
    onQueryChange: (String) -> Unit,
    onSearchSubmit: () -> Unit,
    onFilterSelected: (SearchFilter) -> Unit,
    onRecentSearchClick: (String) -> Unit,
    onRemoveRecentSearch: (String) -> Unit,
    onClearRecentSearches: () -> Unit,
    onSongClick: (Song, List<Song>) -> Unit,
    onSongMoreClick: (Song) -> Unit,
    onArtistClick: (ArtistSummary) -> Unit,
    onAlbumClick: (Album) -> Unit,
    onPlaylistClick: (Playlist) -> Unit,
    onGenreClick: (GenreSummary) -> Unit,
    onBackClick: (() -> Unit)?,
    onMiniPlayerClick: () -> Unit,
    onMiniPlayerPlayPause: () -> Unit,
    modifier: Modifier = Modifier,
    showInlineMiniPlayer: Boolean = true,
    bottomClearance: Dp? = null,
    scrollToTopTrigger: Int = 0
) {
    val colors = VyraTheme.colors
    val focusManager = LocalFocusManager.current
    val keyboardController = LocalSoftwareKeyboardController.current
    val navBarBottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    val resolvedBottomPadding = (bottomClearance ?: if (playbackState.currentSong != null) 110.dp else 32.dp) + navBarBottom
    val listState = rememberLazyListState()
    var isSearchFocused by remember { mutableStateOf(false) }

    LaunchedEffect(scrollToTopTrigger) {
        if (scrollToTopTrigger > 0) {
            listState.animateScrollToItem(0)
        }
    }

    Box(
        modifier = modifier
            .fillMaxSize()
            .background(colors.background)
    ) {
        Column(modifier = Modifier.fillMaxSize()) {
            if (onBackClick != null) {
                VyraTopBar(onBackClick = onBackClick)
            } else {
                Spacer(modifier = Modifier.statusBarsPadding().height(12.dp))
            }

            LazyColumn(
                state = listState,
                contentPadding = PaddingValues(
                    start = VyraTheme.spacing.screenHorizontal,
                    end = VyraTheme.spacing.screenHorizontal,
                    bottom = resolvedBottomPadding
                ),
                verticalArrangement = Arrangement.spacedBy(20.dp),
                modifier = Modifier.fillMaxSize()
            ) {
                item(key = "search_title") {
                    Text(
                        text = "Search",
                        style = VyraTheme.typography.heroTitle,
                        color = colors.textPrimary
                    )
                }

                stickyHeader(key = "search_bar") {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier
                            .fillMaxWidth()
                            .background(colors.background)
                            .padding(vertical = 6.dp)
                    ) {
                        VyraSearchBar(
                            query = query,
                            onQueryChange = onQueryChange,
                            onSearchSubmit = onSearchSubmit,
                            placeholder = "Artists, Songs, Albums, Playlists",
                            onFocusChange = { isSearchFocused = it },
                            modifier = Modifier.weight(1f)
                        )
                        AnimatedVisibility(visible = isSearchFocused || query.isNotEmpty()) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Spacer(modifier = Modifier.width(4.dp))
                                TextButton(
                                    onClick = {
                                        onQueryChange("")
                                        keyboardController?.hide()
                                        focusManager.clearFocus()
                                    }
                                ) {
                                    Text(
                                        text = "Cancel",
                                        style = VyraTheme.typography.body,
                                        color = colors.primary
                                    )
                                }
                            }
                        }
                    }
                }

                if (query.isNotBlank()) {
                    item(key = "search_filters") {
                        FlowRow(
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                            verticalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            SearchFilter.entries.forEach { filter ->
                                val selected = filter == selectedFilter
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(50))
                                        .background(if (selected) colors.primary else colors.surface)
                                        .clickable { onFilterSelected(filter) }
                                        .padding(horizontal = 14.dp, vertical = 7.dp)
                                ) {
                                    Text(
                                        text = filter.label,
                                        style = VyraTheme.typography.caption.copy(fontWeight = FontWeight.SemiBold),
                                        color = if (selected) colors.onPrimary else colors.textSecondary
                                    )
                                }
                            }
                        }
                    }
                }

                if (query.isBlank()) {
                    if (recentSearches.isNotEmpty()) {
                        item(key = "recent_header") {
                            OfflineSectionHeader(
                                title = "Recently Searched",
                                actionLabel = "Clear",
                                onActionClick = onClearRecentSearches
                            )
                        }
                        items(recentSearches, key = { "hist_$it" }) { recent ->
                            Column {
                                Row(
                                    verticalAlignment = Alignment.CenterVertically,
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clickable { onRecentSearchClick(recent) }
                                        .padding(vertical = 10.dp)
                                ) {
                                    Icon(
                                        imageVector = Icons.Rounded.History,
                                        contentDescription = null,
                                        tint = colors.textSecondary,
                                        modifier = Modifier.size(18.dp)
                                    )
                                    Spacer(modifier = Modifier.width(12.dp))
                                    Text(
                                        text = recent,
                                        style = VyraTheme.typography.body,
                                        color = colors.textPrimary,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                        modifier = Modifier.weight(1f)
                                    )
                                    IconButton(
                                        onClick = { onRemoveRecentSearch(recent) },
                                        modifier = Modifier.size(32.dp)
                                    ) {
                                        Icon(
                                            imageVector = Icons.Rounded.Close,
                                            contentDescription = "Remove search",
                                            tint = colors.textSecondary,
                                            modifier = Modifier.size(16.dp)
                                        )
                                    }
                                }
                                HorizontalDivider(
                                    color = colors.divider,
                                    thickness = VyraTheme.spacing.dockDividerThickness,
                                    modifier = Modifier.padding(start = 30.dp)
                                )
                            }
                        }
                    }

                    if (browseGenres.isNotEmpty()) {
                        item(key = "browse_categories") {
                            val genreColors = VyraTheme.colors.categoryPalette
                            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                                OfflineSectionHeader(title = "Browse Categories")
                                val rows = remember(browseGenres) { browseGenres.chunked(2) }
                                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                                    rows.forEach { pair ->
                                        Row(
                                            horizontalArrangement = Arrangement.spacedBy(12.dp),
                                            modifier = Modifier.fillMaxWidth()
                                        ) {
                                            pair.forEach { genre ->
                                                val tileColor = genreColors[kotlin.math.abs(genre.name.hashCode()) % genreColors.size]
                                                val leadSong = genre.songs.firstOrNull()
                                                Box(
                                                    modifier = Modifier
                                                        .weight(1f)
                                                        .height(98.dp)
                                                        .clip(VyraTheme.shapes.card)
                                                        .background(
                                                            Brush.linearGradient(
                                                                colors = listOf(tileColor, tileColor.copy(alpha = 0.78f))
                                                            )
                                                        )
                                                        .clickable { onGenreClick(genre) }
                                                ) {
                                                    if (leadSong != null) {
                                                        VyraArtworkImage(
                                                            imageUrl = leadSong.artworkUrl,
                                                            fallbackRes = leadSong.fallbackArtworkRes ?: R.drawable.cover_midnight,
                                                            contentDescription = null,
                                                            shape = VyraTheme.shapes.listArtwork,
                                                            modifier = Modifier
                                                                .align(Alignment.BottomEnd)
                                                                .offset(x = 8.dp, y = 8.dp)
                                                                .size(50.dp)
                                                                .rotate(18f)
                                                                .shadow(6.dp, VyraTheme.shapes.listArtwork)
                                                        )
                                                    }
                                                    Text(
                                                        text = genre.name,
                                                        style = VyraTheme.typography.songTitle.copy(fontWeight = FontWeight.Bold),
                                                        color = Color.White,
                                                        maxLines = 2,
                                                        overflow = TextOverflow.Ellipsis,
                                                        modifier = Modifier
                                                            .align(Alignment.BottomStart)
                                                            .fillMaxWidth(0.75f)
                                                            .padding(12.dp)
                                                    )
                                                }
                                            }
                                            if (pair.size == 1) {
                                                Box(modifier = Modifier.weight(1f))
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    } else if (recentSearches.isEmpty()) {
                        item(key = "search_hint") {
                            VyraEmptyOrErrorCard(
                                title = "Search Your Music",
                                message = "Find local songs, albums, artists, playlists, and genres instantly offline."
                            )
                        }
                    }
                } else {
                    when (resultsState) {
                        is UiState.Empty -> {
                            item(key = "search_empty") {
                                VyraEmptyOrErrorCard(
                                    title = "No Matches Found",
                                    message = resultsState.message
                                )
                            }
                        }

                        is UiState.Success -> {
                            val bundle = resultsState.data
                            if (selectedFilter == SearchFilter.ALL && bundle.topResult != null) {
                                item(key = "top_result") {
                                    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                                        OfflineSectionHeader(title = "Top Result")
                                        TopResultCard(
                                            topResult = bundle.topResult,
                                            query = query,
                                            onSongClick = { song -> onSongClick(song, bundle.songs.ifEmpty { listOf(song) }) },
                                            onArtistClick = onArtistClick,
                                            onAlbumClick = onAlbumClick,
                                            onPlaylistClick = onPlaylistClick
                                        )
                                    }
                                }
                            }

                            val showSongs = selectedFilter == SearchFilter.ALL || selectedFilter == SearchFilter.SONGS
                            val showAlbums = selectedFilter == SearchFilter.ALL || selectedFilter == SearchFilter.ALBUMS
                            val showArtists = selectedFilter == SearchFilter.ALL || selectedFilter == SearchFilter.ARTISTS
                            val showPlaylists = selectedFilter == SearchFilter.ALL || selectedFilter == SearchFilter.PLAYLISTS
                            val showGenres = selectedFilter == SearchFilter.ALL || selectedFilter == SearchFilter.GENRES

                            if (showSongs && bundle.songs.isNotEmpty()) {
                                item(key = "songs_res_header") {
                                    OfflineSectionHeader(title = "Songs")
                                }
                                items(bundle.songs, key = { "ss_${it.id}" }) { song ->
                                    Column {
                                        Row(
                                            verticalAlignment = Alignment.CenterVertically,
                                            modifier = Modifier
                                                .fillMaxWidth()
                                                .clickable { onSongClick(song, bundle.songs) }
                                                .padding(vertical = 8.dp)
                                        ) {
                                            VyraArtworkImage(
                                                imageUrl = song.artworkUrl,
                                                fallbackRes = song.fallbackArtworkRes ?: R.drawable.cover_midnight,
                                                contentDescription = song.title,
                                                shape = VyraTheme.shapes.listArtwork,
                                                modifier = Modifier.size(VyraTheme.spacing.listArtworkSize)
                                            )
                                            Spacer(modifier = Modifier.width(12.dp))
                                            Column(modifier = Modifier.weight(1f)) {
                                                AppleHighlightedText(
                                                    text = song.title,
                                                    query = query,
                                                    style = VyraTheme.typography.songTitle,
                                                    baseColor = if (playbackState.currentSong?.id == song.id) colors.primary else colors.textPrimary,
                                                    highlightColor = colors.primary
                                                )
                                                AppleHighlightedText(
                                                    text = "${song.artist} • ${song.album}",
                                                    query = query,
                                                    style = VyraTheme.typography.songSubtitle,
                                                    baseColor = colors.textSecondary,
                                                    highlightColor = colors.primary
                                                )
                                            }
                                            IconButton(onClick = { onSongMoreClick(song) }) {
                                                Icon(
                                                    imageVector = Icons.Rounded.ChevronRight,
                                                    contentDescription = "Track options",
                                                    tint = colors.textSecondary
                                                )
                                            }
                                        }
                                        HorizontalDivider(
                                            color = colors.divider,
                                            thickness = 0.5.dp,
                                            modifier = Modifier.padding(start = 60.dp)
                                        )
                                    }
                                }
                            }

                            if (showAlbums && bundle.albums.isNotEmpty()) {
                                item(key = "albums_res") {
                                    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                                        OfflineSectionHeader(title = "Albums")
                                        LazyRow(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                                            items(bundle.albums, key = { "sal_${it.id}" }) { album ->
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

                            if (showArtists && bundle.artists.isNotEmpty()) {
                                item(key = "artists_res") {
                                    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                                        OfflineSectionHeader(title = "Artists")
                                        LazyRow(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                                            items(bundle.artists, key = { "sa_${it.id}" }) { artist ->
                                                ArtistCircleTile(
                                                    name = artist.name,
                                                    artworkUrl = artist.artworkUrl,
                                                    fallbackRes = artist.fallbackArtworkRes ?: R.drawable.cover_happiness,
                                                    onClick = { onArtistClick(artist) }
                                                )
                                            }
                                        }
                                    }
                                }
                            }

                            if (showPlaylists && bundle.playlists.isNotEmpty()) {
                                item(key = "playlists_res") {
                                    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                                        OfflineSectionHeader(title = "Playlists")
                                        LazyRow(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                                            items(bundle.playlists, key = { "spl_${it.id}" }) { playlist ->
                                                SquareArtworkTile(
                                                    title = playlist.title,
                                                    subtitle = "${playlist.songs.size} tracks",
                                                    artworkUrl = playlist.artworkUrl,
                                                    fallbackRes = playlist.fallbackArtworkRes ?: R.drawable.cover_midnight,
                                                    onClick = { onPlaylistClick(playlist) }
                                                )
                                            }
                                        }
                                    }
                                }
                            }

                            if (showGenres && bundle.genres.isNotEmpty()) {
                                item(key = "genres_res") {
                                    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                                        OfflineSectionHeader(title = "Genres")
                                        FlowRow(
                                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                                            verticalArrangement = Arrangement.spacedBy(8.dp)
                                        ) {
                                            bundle.genres.forEach { genre ->
                                                Row(
                                                    verticalAlignment = Alignment.CenterVertically,
                                                    modifier = Modifier
                                                        .clip(VyraTheme.shapes.card)
                                                        .background(colors.surface)
                                                        .clickable { onGenreClick(genre) }
                                                        .padding(horizontal = 12.dp, vertical = 8.dp)
                                                ) {
                                                    Icon(
                                                        imageVector = Icons.Rounded.MusicNote,
                                                        contentDescription = null,
                                                        tint = colors.primary,
                                                        modifier = Modifier.size(16.dp)
                                                    )
                                                    Spacer(modifier = Modifier.width(6.dp))
                                                    Text(
                                                        text = "${genre.name} (${genre.songs.size})",
                                                        style = VyraTheme.typography.caption.copy(fontWeight = FontWeight.Medium),
                                                        color = colors.textPrimary
                                                    )
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        else -> Unit
                    }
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
}

@Composable
private fun TopResultCard(
    topResult: SearchTopResult,
    query: String,
    onSongClick: (Song) -> Unit,
    onArtistClick: (ArtistSummary) -> Unit,
    onAlbumClick: (Album) -> Unit,
    onPlaylistClick: (Playlist) -> Unit
) {
    val colors = VyraTheme.colors
    val title: String
    val subtitle: String
    val artworkUrl: String?
    val isArtist: Boolean
    val onClick: () -> Unit

    when (topResult) {
        is SearchTopResult.SongHit -> {
            title = topResult.song.title
            subtitle = "Song • ${topResult.song.artist}"
            artworkUrl = topResult.song.artworkUrl
            isArtist = false
            onClick = { onSongClick(topResult.song) }
        }
        is SearchTopResult.ArtistHit -> {
            title = topResult.artist.name
            subtitle = "Artist"
            artworkUrl = topResult.artist.artworkUrl
            isArtist = true
            onClick = { onArtistClick(topResult.artist) }
        }
        is SearchTopResult.AlbumHit -> {
            title = topResult.album.title
            subtitle = "Album • ${topResult.album.artist}"
            artworkUrl = topResult.album.artworkUrl
            isArtist = false
            onClick = { onAlbumClick(topResult.album) }
        }
        is SearchTopResult.PlaylistHit -> {
            title = topResult.playlist.title
            subtitle = "Playlist • ${topResult.playlist.songs.size} tracks"
            artworkUrl = topResult.playlist.artworkUrl
            isArtist = false
            onClick = { onPlaylistClick(topResult.playlist) }
        }
    }

    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier
            .fillMaxWidth()
            .clip(VyraTheme.shapes.card)
            .background(colors.surface)
            .clickable(onClick = onClick)
            .padding(14.dp)
    ) {
        VyraArtworkImage(
            imageUrl = artworkUrl,
            fallbackRes = R.drawable.cover_midnight,
            contentDescription = title,
            shape = if (isArtist) CircleShape else VyraTheme.shapes.listArtwork,
            modifier = Modifier.size(64.dp)
        )
        Spacer(modifier = Modifier.width(14.dp))
        Column(modifier = Modifier.weight(1f)) {
            AppleHighlightedText(
                text = title,
                query = query,
                style = VyraTheme.typography.sectionTitle,
                baseColor = colors.textPrimary,
                highlightColor = colors.primary
            )
            Text(
                text = subtitle,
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
}

@Preview(showBackground = true)
@Composable
private fun SearchScreenPreview() {
    VyraTheme {
        SearchScreen(
            query = "",
            selectedFilter = SearchFilter.ALL,
            recentSearches = listOf("Acoustic", "Midnight"),
            browseGenres = emptyList(),
            resultsState = UiState.Success(OfflineSearchBundle()),
            playbackState = PlaybackUiState(),
            onQueryChange = {},
            onSearchSubmit = {},
            onFilterSelected = {},
            onRecentSearchClick = {},
            onRemoveRecentSearch = {},
            onClearRecentSearches = {},
            onSongClick = { _, _ -> },
            onSongMoreClick = {},
            onArtistClick = {},
            onAlbumClick = {},
            onPlaylistClick = {},
            onGenreClick = {},
            onBackClick = null,
            onMiniPlayerClick = {},
            onMiniPlayerPlayPause = {},
            showInlineMiniPlayer = false
        )
    }
}
