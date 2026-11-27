package com.vyra.music

import androidx.activity.compose.PredictiveBackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.rememberGraphicsLayer
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.dp
import androidx.compose.ui.util.lerp
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.navigation.compose.rememberNavController
import com.vyra.music.core.model.LibraryRowType
import com.vyra.music.core.model.Playlist
import com.vyra.music.core.model.Song
import com.vyra.music.core.model.UiState
import com.vyra.music.navigation.VyraNavHost
import com.vyra.music.navigation.VyraRoute
import com.vyra.music.theme.VyraMotion
import com.vyra.music.theme.VyraTheme
import com.vyra.music.ui.components.MiniPlayerBar
import com.vyra.music.ui.components.SongOptionsBottomSheet
import com.vyra.music.ui.components.VyraDockDestination
import com.vyra.music.ui.components.VyraFloatingNavDock
import com.vyra.music.ui.screens.album.AlbumDetailsScreen
import com.vyra.music.ui.screens.artist.ArtistDetailsScreen
import com.vyra.music.ui.screens.browse.BrowseScreen
import com.vyra.music.ui.screens.browse.BrowseTabScreen
import com.vyra.music.ui.screens.library.LibraryScreen
import com.vyra.music.ui.screens.lyrics.LyricsScreen
import com.vyra.music.ui.screens.nowplaying.AudioOutputBottomSheet
import com.vyra.music.ui.screens.nowplaying.EqualizerBottomSheet
import com.vyra.music.ui.screens.nowplaying.NowPlayingScreen
import com.vyra.music.ui.screens.nowplaying.PlaybackSpeedBottomSheet
import com.vyra.music.ui.screens.nowplaying.QueueBottomSheet
import com.vyra.music.ui.screens.nowplaying.SleepTimerBottomSheet
import com.vyra.music.ui.screens.playlist.PlaylistDetailsScreen
import com.vyra.music.ui.screens.playlists.PlaylistsScreen
import com.vyra.music.ui.screens.search.SearchScreen
import com.vyra.music.ui.screens.settings.AboutAppSettingsScreen
import com.vyra.music.ui.screens.settings.AboutCategoryScreen
import com.vyra.music.ui.screens.settings.AboutDeveloperSettingsScreen
import com.vyra.music.ui.screens.settings.AccentColorSettingsScreen
import com.vyra.music.ui.screens.settings.AppExperienceCategoryScreen
import com.vyra.music.ui.screens.settings.AppearanceSettingsScreen
import com.vyra.music.ui.screens.settings.ArtworkStyleSettingsScreen
import com.vyra.music.ui.screens.settings.LibraryStorageSettingsScreen
import com.vyra.music.ui.screens.settings.PersonalizationCategoryScreen
import com.vyra.music.ui.screens.settings.PlaybackLyricsCategoryScreen
import com.vyra.music.ui.screens.settings.PlaybackSettingsScreen
import com.vyra.music.ui.screens.settings.SettingsScreen
import com.vyra.music.ui.screens.settings.SupportVyraSettingsScreen
import com.vyra.music.ui.screens.settings.UpdateSettingsScreen
import com.vyra.music.ui.screens.settings.WelcomeSettingsScreen
import com.vyra.music.ui.screens.songs.SongsScreen
import com.vyra.music.ui.screens.welcome.WelcomeScreen
import com.vyra.music.ui.viewmodel.AlbumDetailsViewModel
import com.vyra.music.ui.viewmodel.ArtistDetailsViewModel
import com.vyra.music.ui.viewmodel.BrowseViewModel
import com.vyra.music.ui.viewmodel.LibraryViewModel
import com.vyra.music.ui.viewmodel.LyricsViewModel
import com.vyra.music.ui.viewmodel.MainSessionViewModel
import com.vyra.music.ui.viewmodel.SearchViewModel
import java.io.File
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch

@Composable
fun VyraAppRoot(
    sessionViewModel: MainSessionViewModel = hiltViewModel(),
    sharedLyricsViewModel: LyricsViewModel = hiltViewModel(),
    browseViewModel: BrowseViewModel = hiltViewModel(),
    libraryViewModel: LibraryViewModel = hiltViewModel()
) {
    val themeMode by sessionViewModel.themeMode.collectAsStateWithLifecycle()
    val accentColor by sessionViewModel.accentColor.collectAsStateWithLifecycle()
    val artworkStyle by sessionViewModel.artworkStyle.collectAsStateWithLifecycle()
    val librarySort by sessionViewModel.librarySort.collectAsStateWithLifecycle()
    val minTrackDurationSec by sessionViewModel.minTrackDurationSec.collectAsStateWithLifecycle()
    val autoplayEnabled by sessionViewModel.autoplayEnabled.collectAsStateWithLifecycle()
    val crossfadeSeconds by sessionViewModel.crossfadeSeconds.collectAsStateWithLifecycle()
    val soundCheckEnabled by sessionViewModel.soundCheckEnabled.collectAsStateWithLifecycle()
    val excludedFolderPaths by sessionViewModel.excludedFolderPaths.collectAsStateWithLifecycle()
    val showWelcomeOnLaunch by sessionViewModel.showWelcomeOnLaunch.collectAsStateWithLifecycle()
    val shouldShowWelcomeOnStartup by sessionViewModel.shouldShowWelcomeOnStartup.collectAsStateWithLifecycle()
    val lyricsSyncEnabled by sessionViewModel.lyricsSyncEnabled.collectAsStateWithLifecycle()
    val onlineLyricsSearchEnabled by sessionViewModel.onlineLyricsSearchEnabled.collectAsStateWithLifecycle()
    val allDiscoveredFolders by sessionViewModel.allDiscoveredFolders.collectAsStateWithLifecycle()
    val hasAudioPermission by sessionViewModel.hasAudioPermission.collectAsStateWithLifecycle()
    val isScanning by sessionViewModel.isScanning.collectAsStateWithLifecycle()
    val storageStats by sessionViewModel.storageStats.collectAsStateWithLifecycle()
    val playbackState by sessionViewModel.playbackState.collectAsStateWithLifecycle()

    var initialWelcomeChecked by rememberSaveable { mutableStateOf(false) }
    var showWelcomeOverlay by rememberSaveable { mutableStateOf(false) }
    LaunchedEffect(shouldShowWelcomeOnStartup) {
        if (!initialWelcomeChecked && shouldShowWelcomeOnStartup != null) {
            initialWelcomeChecked = true
            showWelcomeOverlay = shouldShowWelcomeOnStartup == true && playbackState.currentSong == null
            if (showWelcomeOverlay) {
                // Consume one-time "Show Welcome on Next Launch" flag while waiting for Get Started
                sessionViewModel.setShowWelcomeOnLaunch(false)
            }
        }
    }
    val equalizerState by sessionViewModel.equalizerState.collectAsStateWithLifecycle()
    val favoriteIds by sessionViewModel.favoriteIds.collectAsStateWithLifecycle()
    val pinnedSongIds by sessionViewModel.pinnedSongIds.collectAsStateWithLifecycle()
    val userPlaylists by sessionViewModel.userPlaylists.collectAsStateWithLifecycle()
    val activeLyricsState by sharedLyricsViewModel.lyricsState.collectAsStateWithLifecycle()
    val activeOnlineLyricsState by sharedLyricsViewModel.onlineSearchState.collectAsStateWithLifecycle()

    val audioPermissionLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.RequestPermission()
    ) { granted ->
        sessionViewModel.onAudioPermissionResult(granted)
    }

    LaunchedEffect(playbackState.currentSong?.id) {
        playbackState.currentSong?.let { sharedLyricsViewModel.loadForSong(it) }
    }

    var selectedSongForSheet by remember { mutableStateOf<Song?>(null) }
    var selectedSongStartInPlaylistPicker by remember { mutableStateOf(false) }
    var miniArtworkBounds by remember { mutableStateOf<Rect?>(null) }
    var miniPlayerBounds by remember { mutableStateOf<Rect?>(null) }
    var homeScrollTopTrigger by remember { mutableStateOf(0) }
    var songsScrollTopTrigger by remember { mutableStateOf(0) }
    var playlistsScrollTopTrigger by remember { mutableStateOf(0) }
    var albumsScrollTopTrigger by remember { mutableStateOf(0) }
    var artistsScrollTopTrigger by remember { mutableStateOf(0) }
    var browseScrollTopTrigger by remember { mutableStateOf(0) }
    var libraryScrollTopTrigger by remember { mutableStateOf(0) }
    var searchScrollTopTrigger by remember { mutableStateOf(0) }

    val playerExpansion = remember { Animatable(0f) }
    val scope = rememberCoroutineScope()

    var showQueueSheet by remember { mutableStateOf(false) }
    var showEqualizerSheet by remember { mutableStateOf(false) }
    var showSpeedSheet by remember { mutableStateOf(false) }
    var showSleepTimerSheet by remember { mutableStateOf(false) }
    var showAudioOutputSheet by remember { mutableStateOf(false) }

    fun expandPlayer() {
        if (playbackState.currentSong == null) return
        scope.launch {
            playerExpansion.animateTo(
                1f,
                spring(
                    dampingRatio = VyraMotion.playerExpandDamping,
                    stiffness = VyraMotion.playerExpandStiffness
                )
            )
        }
    }

    fun collapsePlayer() {
        scope.launch {
            playerExpansion.animateTo(
                0f,
                spring(
                    dampingRatio = VyraMotion.playerCollapseDamping,
                    stiffness = VyraMotion.playerCollapseStiffness
                )
            )
        }
    }

    VyraTheme(themeMode = themeMode, accentPreset = accentColor) {
        val navController = rememberNavController()
        val backStackEntry by navController.currentBackStackEntryAsState()
        val currentRoute = backStackEntry?.destination?.route
        val isMainDockVisible = VyraDockDestination.fromRoute(currentRoute) != null

        val mainScreenBottomClearance = if (playbackState.currentSong != null) {
            VyraTheme.spacing.dockWithMiniPlayerClearance
        } else {
            VyraTheme.spacing.dockBottomClearance
        }

        fun navigateToMainTab(route: String) {
            if (currentRoute == route) return
            navController.navigate(route) {
                popUpTo(VyraRoute.ListenNow.route) {
                    saveState = true
                }
                launchSingleTop = true
                restoreState = true
            }
        }

        val isPlayerExpanded = playerExpansion.value > 0.05f &&
            currentRoute != VyraRoute.Lyrics.route

        PredictiveBackHandler(
            enabled = isPlayerExpanded &&
                currentRoute != VyraRoute.Lyrics.route &&
                !showQueueSheet &&
                !showEqualizerSheet &&
                !showSpeedSheet &&
                !showSleepTimerSheet &&
                !showAudioOutputSheet &&
                selectedSongForSheet == null
        ) { progressFlow ->
            try {
                progressFlow.collect { backEvent ->
                    val target = (1f - backEvent.progress * 0.55f).coerceIn(0.35f, 1f)
                    playerExpansion.snapTo(target)
                }
                collapsePlayer()
            } catch (_: CancellationException) {
                expandPlayer()
            }
        }

        val contentGraphicsLayer = rememberGraphicsLayer()
        val screenHeightPx = with(LocalDensity.current) {
            LocalConfiguration.current.screenHeightDp.dp.toPx()
        }.coerceAtLeast(1f)

        var isDockScrollVisible by remember { mutableStateOf(true) }
        LaunchedEffect(currentRoute) {
            isDockScrollVisible = true
        }
        val dockNestedScrollConnection = remember(currentRoute) {
            object : NestedScrollConnection {
                override fun onPostScroll(
                    consumed: Offset,
                    available: Offset,
                    source: NestedScrollSource
                ): Offset {
                    if (currentRoute == VyraRoute.Search.route) {
                        isDockScrollVisible = true
                    } else if (consumed.y < -VyraMotion.dockScrollHideThresholdPx) {
                        isDockScrollVisible = false
                    } else if (consumed.y > VyraMotion.dockScrollShowThresholdPx) {
                        isDockScrollVisible = true
                    }
                    return Offset.Zero
                }
            }
        }

        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(VyraTheme.colors.background)
        ) {
            val bgScale = lerp(1.0f, 0.94f, playerExpansion.value)
            val bgCorner = (22.dp * playerExpansion.value).coerceAtLeast(0.dp)
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .scale(bgScale)
                    .clip(RoundedCornerShape(bgCorner))
                    .background(VyraTheme.colors.background)
            ) {
                VyraNavHost(
                    navController = navController,
                    startDestination = VyraRoute.ListenNow.route,
                    listenNowContent = {
                        val allSongs by browseViewModel.allSongs.collectAsStateWithLifecycle()
                        val pinnedSongs by browseViewModel.pinnedSongs.collectAsStateWithLifecycle()
                        val favoriteSongs by browseViewModel.favoriteSongs.collectAsStateWithLifecycle()
                        val recentlyPlayed by browseViewModel.recentlyPlayed.collectAsStateWithLifecycle()
                        val recentlyAdded by browseViewModel.recentlyAdded.collectAsStateWithLifecycle()
                        val mostPlayed by browseViewModel.mostPlayed.collectAsStateWithLifecycle()
                        val albums by browseViewModel.topHistoryAlbums.collectAsStateWithLifecycle()
                        val artists by browseViewModel.topHistoryArtists.collectAsStateWithLifecycle()
                        val playlists by browseViewModel.playlists.collectAsStateWithLifecycle()
                        val smartMixes by browseViewModel.smartMixes.collectAsStateWithLifecycle()
                        BrowseScreen(
                            greeting = browseViewModel.buildGreeting(),
                            hasAudioPermission = hasAudioPermission,
                            isScanning = isScanning,
                            allSongs = allSongs,
                            pinnedSongs = pinnedSongs,
                            favoriteSongs = favoriteSongs,
                            recentlyPlayed = recentlyPlayed,
                            recentlyAdded = recentlyAdded,
                            mostPlayed = mostPlayed,
                            albums = albums,
                            artists = artists,
                            playlists = playlists,
                            playbackState = playbackState,
                            smartMixes = smartMixes,
                            onSmartMixClick = { mix ->
                                mix.songs.firstOrNull()?.let { sessionViewModel.playSong(it, mix.songs) }
                            },
                            onRequestAudioPermission = {
                                audioPermissionLauncher.launch(sessionViewModel.requiredAudioPermission())
                            },
                            onRescanLibrary = browseViewModel::rescanLibrary,
                            onSongClick = sessionViewModel::playSong,
                            onSongMoreClick = { selectedSongForSheet = it },
                            onAlbumClick = { album ->
                                navController.navigate(VyraRoute.AlbumDetails.createRoute(album.id, album.title, album.artist))
                            },
                            onArtistClick = { artist ->
                                navController.navigate(VyraRoute.ArtistDetails.createRoute(artist.id, artist.name))
                            },
                            onPlaylistClick = { playlist ->
                                navController.navigate(VyraRoute.PlaylistDetails.createRoute(playlist.id))
                            },
                            onCreatePlaylist = sessionViewModel::createPlaylist,
                            onPlayAllSongs = {
                                allSongs.firstOrNull()?.let { sessionViewModel.playSong(it, allSongs) }
                            },
                            onShuffleAllSongs = {
                                if (allSongs.isNotEmpty()) {
                                    val shuffled = allSongs.shuffled()
                                    sessionViewModel.playSong(shuffled.first(), shuffled)
                                }
                            },
                            onResumeCurrent = { sessionViewModel.togglePlayPause() },
                            onOpenNowPlaying = ::expandPlayer,
                            onOpenLibraryTab = { navigateToMainTab(VyraRoute.Playlists.route) },
                            onOpenSearch = { navController.navigate(VyraRoute.Search.route) },
                            showInlineMiniPlayer = false,
                            bottomClearance = mainScreenBottomClearance,
                            scrollToTopTrigger = homeScrollTopTrigger
                        )
                    },
                    songsContent = {
                        val allSongs by libraryViewModel.allSongs.collectAsStateWithLifecycle()
                        val sortOption by libraryViewModel.sortOption.collectAsStateWithLifecycle()
                        SongsScreen(
                            allSongs = allSongs,
                            favoriteIds = favoriteIds,
                            pinnedSongIds = pinnedSongIds,
                            sortOption = sortOption,
                            playbackState = playbackState,
                            isScanning = isScanning,
                            onSortChange = libraryViewModel::setSortOption,
                            onOpenSearch = { navController.navigate(VyraRoute.Search.route) },
                            onSongClick = sessionViewModel::playSong,
                            onSongMoreClick = {
                                selectedSongStartInPlaylistPicker = false
                                selectedSongForSheet = it
                            },
                            onSongSwipePlayNext = sessionViewModel::playNext,
                            onSongSwipeAddToPlaylist = {
                                selectedSongStartInPlaylistPicker = true
                                selectedSongForSheet = it
                            },
                            bottomClearance = mainScreenBottomClearance,
                            scrollToTopTrigger = songsScrollTopTrigger
                        )
                    },
                    playlistsContent = {
                        val playlists by libraryViewModel.playlists.collectAsStateWithLifecycle()
                        PlaylistsScreen(
                            playlists = playlists,
                            onPlaylistClick = { playlist ->
                                navController.navigate(VyraRoute.PlaylistDetails.createRoute(playlist.id))
                            },
                            onCreatePlaylist = libraryViewModel::createPlaylist,
                            onRenamePlaylist = libraryViewModel::renamePlaylist,
                            onDuplicatePlaylist = libraryViewModel::duplicatePlaylist,
                            onDeletePlaylist = libraryViewModel::deletePlaylist,
                            bottomClearance = mainScreenBottomClearance,
                            scrollToTopTrigger = playlistsScrollTopTrigger
                        )
                    },
                    albumsContent = {
                        LibraryTabHost(
                            fixedCategory = LibraryRowType.ALBUMS,
                            playbackState = playbackState,
                            mainScreenBottomClearance = mainScreenBottomClearance,
                            scrollToTopTrigger = albumsScrollTopTrigger,
                            navController = navController,
                            sessionViewModel = sessionViewModel,
                            onSongMoreClick = { selectedSongForSheet = it },
                            onExpandPlayer = ::expandPlayer
                        )
                    },
                    artistsContent = {
                        LibraryTabHost(
                            fixedCategory = LibraryRowType.ARTISTS,
                            playbackState = playbackState,
                            mainScreenBottomClearance = mainScreenBottomClearance,
                            scrollToTopTrigger = artistsScrollTopTrigger,
                            navController = navController,
                            sessionViewModel = sessionViewModel,
                            onSongMoreClick = { selectedSongForSheet = it },
                            onExpandPlayer = ::expandPlayer
                        )
                    },
                    browseContent = {
                        val browseViewModel: BrowseViewModel = hiltViewModel()
                        val genres by browseViewModel.genres.collectAsStateWithLifecycle()
                        val folders by browseViewModel.folders.collectAsStateWithLifecycle()
                        val recentlyAdded by browseViewModel.recentlyAdded.collectAsStateWithLifecycle()
                        val allSongs by browseViewModel.allSongs.collectAsStateWithLifecycle()
                        val mostPlayed by browseViewModel.mostPlayed.collectAsStateWithLifecycle()
                        val libraryVm: LibraryViewModel = hiltViewModel()
                        val favoriteSongs by libraryVm.favoriteSongs.collectAsStateWithLifecycle()
                        BrowseTabScreen(
                            genres = genres,
                            folders = folders,
                            recentlyAdded = recentlyAdded,
                            allSongs = allSongs,
                            mostPlayed = mostPlayed,
                            favoriteSongs = favoriteSongs,
                            playbackState = playbackState,
                            isScanning = isScanning,
                            onRescanLibrary = browseViewModel::rescanLibrary,
                            onSongClick = sessionViewModel::playSong,
                            onSongMoreClick = { selectedSongForSheet = it },
                            onAlbumClick = { album ->
                                navController.navigate(VyraRoute.AlbumDetails.createRoute(album.id, album.title, album.artist))
                            },
                            onGenreClick = { genre ->
                                genre.songs.firstOrNull()?.let { sessionViewModel.playSong(it, genre.songs) }
                            },
                            onFolderClick = { folder ->
                                folder.songs.firstOrNull()?.let { sessionViewModel.playSong(it, folder.songs) }
                            },
                            bottomClearance = mainScreenBottomClearance,
                            scrollToTopTrigger = browseScrollTopTrigger
                        )
                    },
                    searchContent = {
                        val searchViewModel: SearchViewModel = hiltViewModel()
                        val query by searchViewModel.query.collectAsStateWithLifecycle()
                        val filter by searchViewModel.selectedFilter.collectAsStateWithLifecycle()
                        val recentSearches by searchViewModel.recentSearches.collectAsStateWithLifecycle()
                        val browseGenres by searchViewModel.browseGenres.collectAsStateWithLifecycle()
                        val resultsState by searchViewModel.resultsState.collectAsStateWithLifecycle()
                        SearchScreen(
                            query = query,
                            selectedFilter = filter,
                            recentSearches = recentSearches,
                            browseGenres = browseGenres,
                            resultsState = resultsState,
                            playbackState = playbackState,
                            onQueryChange = searchViewModel::onQueryChange,
                            onSearchSubmit = searchViewModel::onSearchSubmit,
                            onFilterSelected = searchViewModel::onFilterSelected,
                            onRecentSearchClick = searchViewModel::onRecentQueryClick,
                            onRemoveRecentSearch = searchViewModel::removeRecentSearch,
                            onClearRecentSearches = searchViewModel::clearRecentSearches,
                            onSongClick = sessionViewModel::playSong,
                            onSongMoreClick = { selectedSongForSheet = it },
                            onArtistClick = { artist ->
                                navController.navigate(VyraRoute.ArtistDetails.createRoute(artist.id, artist.name))
                            },
                            onAlbumClick = { album ->
                                navController.navigate(VyraRoute.AlbumDetails.createRoute(album.id, album.title, album.artist))
                            },
                            onPlaylistClick = { playlist ->
                                navController.navigate(VyraRoute.PlaylistDetails.createRoute(playlist.id))
                            },
                            onGenreClick = { genre ->
                                genre.songs.firstOrNull()?.let { sessionViewModel.playSong(it, genre.songs) }
                            },
                            onBackClick = null,
                            onMiniPlayerClick = ::expandPlayer,
                            onMiniPlayerPlayPause = { sessionViewModel.togglePlayPause() },
                            showInlineMiniPlayer = false,
                            bottomClearance = mainScreenBottomClearance,
                            scrollToTopTrigger = searchScrollTopTrigger
                        )
                    },
                    nowPlayingContent = {
                        val activeSong = playbackState.currentSong
                        val isFav = activeSong != null && activeSong.id in favoriteIds
                        NowPlayingScreen(
                            playbackState = playbackState,
                            artworkStyle = artworkStyle,
                            lyricsState = activeLyricsState,
                            isFavorite = isFav,
                            onCollapseClick = { navController.popBackStack() },
                            onToggleFavorite = {
                                activeSong?.let { sessionViewModel.toggleFavorite(it) }
                            },
                            onPlayPauseClick = { sessionViewModel.togglePlayPause() },
                            onPreviousClick = { sessionViewModel.skipToPrevious() },
                            onNextClick = { sessionViewModel.skipToNext() },
                            onSeekTo = { sessionViewModel.seekTo(it) },
                            onToggleShuffle = { sessionViewModel.toggleShuffle() },
                            onCycleRepeat = { sessionViewModel.cycleRepeatMode() },
                            onOpenLyrics = { navController.navigate(VyraRoute.Lyrics.route) },
                            onOpenQueue = { showQueueSheet = true },
                            onOpenEqualizer = { showEqualizerSheet = true },
                            onOpenAudioOutput = { showAudioOutputSheet = true },
                            onOpenMoreOptions = { selectedSongForSheet = it },
                            onArtistClick = { artistId ->
                                navController.navigate(
                                    VyraRoute.ArtistDetails.createRoute(
                                        artistId,
                                        activeSong?.artist.orEmpty()
                                    )
                                )
                            }
                        )
                    },
                    lyricsContent = {
                        val activeSong = playbackState.currentSong
                        val isFav = activeSong != null && activeSong.id in favoriteIds

                        LyricsScreen(
                            playbackState = playbackState,
                            lyricsState = activeLyricsState,
                            isFavorite = isFav,
                            onBackClick = { navController.popBackStack() },
                            onToggleFavorite = { activeSong?.let { sessionViewModel.toggleFavorite(it) } },
                            onPlayPauseClick = { sessionViewModel.togglePlayPause() },
                            onSeekToLine = { sessionViewModel.seekTo(it) },
                            onRetryLyrics = { sharedLyricsViewModel.loadForSong(activeSong, force = true) },
                            onImportLrcUri = { uri -> sharedLyricsViewModel.importLrcFile(activeSong, uri) },
                            onlineSearchState = activeOnlineLyricsState,
                            lyricsSyncEnabled = lyricsSyncEnabled,
                            onlineLyricsSearchEnabled = onlineLyricsSearchEnabled,
                            onSearchOnlineLyrics = { sharedLyricsViewModel.searchOnline(activeSong) },
                            onSelectOnlineLyrics = { result -> sharedLyricsViewModel.applyOnlineResult(activeSong, result) },
                            onDismissOnlineLyrics = { sharedLyricsViewModel.dismissOnlineSearch() }
                        )
                    },
                    artistContent = { artistId, artistName ->
                        val artistViewModel: ArtistDetailsViewModel = hiltViewModel()
                        val artistState by artistViewModel.artistState.collectAsStateWithLifecycle()
                        LaunchedEffect(artistId) {
                            artistViewModel.load(artistId, artistName)
                        }
                        ArtistDetailsScreen(
                            artistState = artistState,
                            playbackState = playbackState,
                            onBackClick = { navController.popBackStack() },
                            onToggleFollow = artistViewModel::toggleFollow,
                            onSongClick = sessionViewModel::playSong,
                            onSongMoreClick = { selectedSongForSheet = it },
                            onAlbumClick = { album ->
                                navController.navigate(VyraRoute.AlbumDetails.createRoute(album.id, album.title, album.artist))
                            },
                            onRelatedArtistClick = { related ->
                                navController.navigate(VyraRoute.ArtistDetails.createRoute(related.id, related.name))
                            },
                            onMiniPlayerClick = ::expandPlayer,
                            onMiniPlayerPlayPause = { sessionViewModel.togglePlayPause() },
                            onRetry = artistViewModel::retry
                        )
                    },
                    albumContent = { albumId, albumTitle, artistName ->
                        val albumViewModel: AlbumDetailsViewModel = hiltViewModel()
                        val albumState by albumViewModel.albumState.collectAsStateWithLifecycle()
                        LaunchedEffect(albumId) {
                            albumViewModel.load(albumId, albumTitle, artistName)
                        }
                        AlbumDetailsScreen(
                            albumState = albumState,
                            playbackState = playbackState,
                            onBackClick = { navController.popBackStack() },
                            onToggleSaveAlbum = albumViewModel::toggleSaveAlbum,
                            onPlayAll = { tracks ->
                                tracks.firstOrNull()?.let { sessionViewModel.playSong(it, tracks) }
                            },
                            onShuffleAll = { tracks ->
                                if (tracks.isNotEmpty()) {
                                    val shuffled = tracks.shuffled()
                                    sessionViewModel.playSong(shuffled.first(), shuffled)
                                }
                            },
                            onSongClick = sessionViewModel::playSong,
                            onSongMoreClick = { selectedSongForSheet = it },
                            onArtistClick = { artistId ->
                                navController.navigate(VyraRoute.ArtistDetails.createRoute(artistId, artistName))
                            },
                            onMiniPlayerClick = ::expandPlayer,
                            onMiniPlayerPlayPause = { sessionViewModel.togglePlayPause() },
                            onRetry = albumViewModel::retry
                        )
                    },
                    playlistContent = { playlistId ->
                        val libraryViewModel: LibraryViewModel = hiltViewModel()
                        val playlistState by produceState<UiState<Playlist>>(initialValue = UiState.Loading, playlistId) {
                            val loaded = libraryViewModel.loadPlaylistById(playlistId)
                            value = if (loaded != null) {
                                UiState.Success(loaded)
                            } else {
                                UiState.Empty("This playlist could not be opened.")
                            }
                        }
                        PlaylistDetailsScreen(
                            playlistState = playlistState,
                            playbackState = playbackState,
                            onBackClick = { navController.popBackStack() },
                            onPlayAll = { tracks ->
                                tracks.firstOrNull()?.let { sessionViewModel.playSong(it, tracks) }
                            },
                            onShuffleAll = { tracks ->
                                if (tracks.isNotEmpty()) {
                                    val shuffled = tracks.shuffled()
                                    sessionViewModel.playSong(shuffled.first(), shuffled)
                                }
                            },
                            onSongClick = sessionViewModel::playSong,
                            onSongMoreClick = { selectedSongForSheet = it },
                            onMiniPlayerClick = ::expandPlayer,
                            onMiniPlayerPlayPause = { sessionViewModel.togglePlayPause() }
                        )
                    },
                    libraryContent = {
                        LibraryTabHost(
                            fixedCategory = null,
                            playbackState = playbackState,
                            mainScreenBottomClearance = mainScreenBottomClearance,
                            scrollToTopTrigger = libraryScrollTopTrigger,
                            navController = navController,
                            sessionViewModel = sessionViewModel,
                            onSongMoreClick = { selectedSongForSheet = it },
                            onExpandPlayer = ::expandPlayer
                        )
                    },
                    settingsContent = {
                        SettingsScreen(
                            themeMode = themeMode,
                            accentPreset = accentColor,
                            artworkStyle = artworkStyle,
                            lyricsSyncEnabled = lyricsSyncEnabled,
                            onlineLyricsSearchEnabled = onlineLyricsSearchEnabled,
                            showWelcomeOnLaunch = showWelcomeOnLaunch == true,
                            playbackState = playbackState,
                            onBackClick = null,
                            onOpenAppearance = { navController.navigate(VyraRoute.SettingsAppearance.route) },
                            onOpenAccentColor = { navController.navigate(VyraRoute.SettingsAccentColor.route) },
                            onOpenArtworkStyle = { navController.navigate(VyraRoute.SettingsArtworkStyle.route) },
                            onLyricsSyncChange = sessionViewModel::setLyricsSyncEnabled,
                            onOnlineLyricsSearchChange = sessionViewModel::setOnlineLyricsSearchEnabled,
                            onOpenPlaybackLyrics = { navController.navigate(VyraRoute.SettingsPlaybackLyrics.route) },
                            onShowWelcomeChange = sessionViewModel::setShowWelcomeOnLaunch,
                            onOpenAppExperience = { navController.navigate(VyraRoute.SettingsAppExperience.route) },
                            onOpenAboutDeveloper = { navController.navigate(VyraRoute.SettingsAboutDeveloper.route) },
                            onOpenSupportVyra = { navController.navigate(VyraRoute.SettingsSupport.route) },
                            onOpenAboutApp = { navController.navigate(VyraRoute.SettingsAboutApp.route) },
                            onOpenCheckUpdates = { navController.navigate(VyraRoute.SettingsUpdate.route) },
                            onMiniPlayerClick = ::expandPlayer,
                            onMiniPlayerPlayPause = { sessionViewModel.togglePlayPause() },
                            showInlineMiniPlayer = false,
                            bottomClearance = mainScreenBottomClearance
                        )
                    },
                    settingsPersonalizationContent = {
                        PersonalizationCategoryScreen(
                            themeMode = themeMode,
                            accentPreset = accentColor,
                            artworkStyle = artworkStyle,
                            onOpenAppearance = { navController.navigate(VyraRoute.SettingsAppearance.route) },
                            onOpenAccentColor = { navController.navigate(VyraRoute.SettingsAccentColor.route) },
                            onOpenArtworkStyle = { navController.navigate(VyraRoute.SettingsArtworkStyle.route) },
                            onBackClick = { navController.popBackStack() }
                        )
                    },
                    settingsPlaybackLyricsContent = {
                        PlaybackLyricsCategoryScreen(
                            playbackState = playbackState,
                            lyricsSyncEnabled = lyricsSyncEnabled,
                            onlineLyricsSearchEnabled = onlineLyricsSearchEnabled,
                            autoplayEnabled = autoplayEnabled,
                            crossfadeSeconds = crossfadeSeconds,
                            soundCheckEnabled = soundCheckEnabled,
                            onLyricsSyncChange = sessionViewModel::setLyricsSyncEnabled,
                            onOnlineLyricsSearchChange = sessionViewModel::setOnlineLyricsSearchEnabled,
                            onClearCachedLyrics = sessionViewModel::clearCachedLyrics,
                            onAutoplayChange = sessionViewModel::setAutoplayEnabled,
                            onCrossfadeChange = sessionViewModel::setCrossfadeSeconds,
                            onSoundCheckChange = sessionViewModel::setSoundCheckEnabled,
                            onOpenEqualizer = { showEqualizerSheet = true },
                            onOpenSleepTimer = { showSleepTimerSheet = true },
                            onBackClick = { navController.popBackStack() }
                        )
                    },
                    settingsAppExperienceContent = {
                        AppExperienceCategoryScreen(
                            showWelcomeOnLaunch = showWelcomeOnLaunch == true,
                            librarySort = librarySort,
                            minTrackDurationSec = minTrackDurationSec,
                            allFolders = allDiscoveredFolders,
                            excludedFolderPaths = excludedFolderPaths,
                            isScanning = isScanning,
                            storageStats = storageStats,
                            onShowWelcomeChange = sessionViewModel::setShowWelcomeOnLaunch,
                            onLibrarySortChange = sessionViewModel::setLibrarySort,
                            onMinDurationChange = sessionViewModel::setMinTrackDurationSec,
                            onToggleFolderIncluded = sessionViewModel::toggleFolderInclusion,
                            onRescanLibrary = sessionViewModel::rescanLibrary,
                            onClearCache = sessionViewModel::clearCache,
                            onBackClick = { navController.popBackStack() }
                        )
                    },
                    settingsAboutContent = {
                        AboutCategoryScreen(
                            onOpenAboutApp = { navController.navigate(VyraRoute.SettingsAboutApp.route) },
                            onOpenAboutDeveloper = { navController.navigate(VyraRoute.SettingsAboutDeveloper.route) },
                            onOpenSupportVyra = { navController.navigate(VyraRoute.SettingsSupport.route) },
                            onBackClick = { navController.popBackStack() }
                        )
                    },
                    settingsAppearanceContent = {
                        AppearanceSettingsScreen(
                            themeMode = themeMode,
                            onThemeModeChange = sessionViewModel::setThemeMode,
                            onBackClick = { navController.popBackStack() }
                        )
                    },
                    settingsAccentColorContent = {
                        AccentColorSettingsScreen(
                            accentPreset = accentColor,
                            onAccentPresetChange = sessionViewModel::setAccentColor,
                            onBackClick = { navController.popBackStack() }
                        )
                    },
                    settingsArtworkStyleContent = {
                        ArtworkStyleSettingsScreen(
                            artworkStyle = artworkStyle,
                            onArtworkStyleChange = sessionViewModel::setArtworkStyle,
                            onBackClick = { navController.popBackStack() }
                        )
                    },
                    settingsWelcomeContent = {
                        WelcomeSettingsScreen(
                            showWelcomeOnLaunch = showWelcomeOnLaunch == true,
                            onShowWelcomeChange = sessionViewModel::setShowWelcomeOnLaunch,
                            onBackClick = { navController.popBackStack() }
                        )
                    },
                    settingsAboutAppContent = {
                        AboutAppSettingsScreen(
                            onBackClick = { navController.popBackStack() }
                        )
                    },
                    settingsAboutDeveloperContent = {
                        AboutDeveloperSettingsScreen(
                            onBackClick = { navController.popBackStack() }
                        )
                    },
                    settingsSupportContent = {
                        SupportVyraSettingsScreen(
                            onBackClick = { navController.popBackStack() }
                        )
                    },
                    settingsUpdateContent = {
                        UpdateSettingsScreen(
                            onBackClick = { navController.popBackStack() }
                        )
                    },
                    settingsPlaybackContent = {
                        PlaybackSettingsScreen(
                            playbackState = playbackState,
                            autoplayEnabled = autoplayEnabled,
                            crossfadeSeconds = crossfadeSeconds,
                            soundCheckEnabled = soundCheckEnabled,
                            onAutoplayChange = sessionViewModel::setAutoplayEnabled,
                            onCrossfadeChange = sessionViewModel::setCrossfadeSeconds,
                            onSoundCheckChange = sessionViewModel::setSoundCheckEnabled,
                            onOpenEqualizer = { showEqualizerSheet = true },
                            onOpenSleepTimer = { showSleepTimerSheet = true },
                            onBackClick = { navController.popBackStack() }
                        )
                    },
                    settingsLibraryContent = {
                        LibraryStorageSettingsScreen(
                            librarySort = librarySort,
                            minTrackDurationSec = minTrackDurationSec,
                            allFolders = allDiscoveredFolders,
                            excludedFolderPaths = excludedFolderPaths,
                            isScanning = isScanning,
                            storageStats = storageStats,
                            onLibrarySortChange = sessionViewModel::setLibrarySort,
                            onMinDurationChange = sessionViewModel::setMinTrackDurationSec,
                            onToggleFolderIncluded = sessionViewModel::toggleFolderInclusion,
                            onRescanLibrary = sessionViewModel::rescanLibrary,
                            onClearCache = sessionViewModel::clearCache,
                            onBackClick = { navController.popBackStack() }
                        )
                    }
                )
            }

            val expansion = playerExpansion.value
            val showDockBar = isMainDockVisible

            if (showDockBar) {
                val miniAlpha = (1f - expansion * 3f).coerceIn(0f, 1f)
                val dockAlpha = (1f - expansion * 2.2f).coerceIn(0f, 1f)
                val navBarBottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
                val bottomBackdropColor = VyraTheme.colors.background

                Box(
                    modifier = Modifier
                        .align(Alignment.BottomCenter)
                        .fillMaxWidth()
                ) {
                    // Non-interactive soft translucent/blurred-look fade behind the dock & system gesture area.
                    Box(
                        modifier = Modifier
                            .align(Alignment.BottomCenter)
                            .fillMaxWidth()
                            .height(navBarBottom + 56.dp)
                            .graphicsLayer { alpha = dockAlpha }
                            .background(
                                Brush.verticalGradient(
                                    colors = listOf(
                                        Color.Transparent,
                                        bottomBackdropColor.copy(alpha = 0.72f),
                                        bottomBackdropColor.copy(alpha = 0.94f)
                                    )
                                )
                            )
                    )

                    Column(
                        horizontalAlignment = Alignment.CenterHorizontally,
                        modifier = Modifier
                            .align(Alignment.BottomCenter)
                            .fillMaxWidth()
                    ) {
                        AnimatedVisibility(
                            visible = playbackState.currentSong != null,
                            enter = fadeIn(tween(VyraMotion.dockVisibilityEnterMs)) + expandVertically(tween(VyraMotion.dockVisibilityEnterMs)),
                            exit = fadeOut(tween(VyraMotion.dockVisibilityExitMs)) + shrinkVertically(tween(VyraMotion.dockVisibilityExitMs))
                        ) {
                            Column(
                                modifier = Modifier.graphicsLayer { alpha = miniAlpha }
                            ) {
                                MiniPlayerBar(
                                    playbackState = playbackState,
                                    onBarClick = ::expandPlayer,
                                    onPlayPauseClick = { sessionViewModel.togglePlayPause() },
                                    isFloating = true,
                                    onArtworkBoundsChanged = { miniArtworkBounds = it },
                                    onBoundsChanged = { miniPlayerBounds = it },
                                    onSwipeUpToExpand = ::expandPlayer,
                                    onNextClick = { sessionViewModel.skipToNext() },
                                    onPreviousClick = { sessionViewModel.skipToPrevious() }
                                )
                                Spacer(modifier = Modifier.height(VyraTheme.spacing.miniPlayerToDockGap))
                            }
                        }
                        Box(modifier = Modifier.graphicsLayer { alpha = dockAlpha }) {
                            VyraFloatingNavDock(
                                currentRoute = currentRoute,
                                onDestinationSelected = { dest -> navigateToMainTab(dest.route) },
                                onActiveTabReselected = { dest ->
                                    when (dest) {
                                        VyraDockDestination.HOME -> homeScrollTopTrigger++
                                        VyraDockDestination.SONGS -> songsScrollTopTrigger++
                                        VyraDockDestination.PLAYLISTS -> playlistsScrollTopTrigger++
                                        VyraDockDestination.SETTINGS -> { /* Primary Settings tab */ }
                                    }
                                },
                                contentGraphicsLayer = contentGraphicsLayer
                            )
                        }
                    }
                }
            }

            if (expansion > 0.001f && playbackState.currentSong != null && currentRoute != VyraRoute.Lyrics.route) {
                val activeSong = playbackState.currentSong
                val isFav = activeSong != null && activeSong.id in favoriteIds
                val overlayShape = RoundedCornerShape((18.dp * (1f - expansion)).coerceAtLeast(0.dp))
                val screenWidthPx = with(LocalDensity.current) {
                    LocalConfiguration.current.screenWidthDp.dp.toPx()
                }.coerceAtLeast(1f)
                val targetBounds = miniPlayerBounds ?: Rect(
                    left = 48f,
                    top = screenHeightPx - 260f,
                    right = screenWidthPx - 48f,
                    bottom = screenHeightPx - 140f
                )
                val miniScale = (targetBounds.width / screenWidthPx).coerceIn(0.45f, 0.95f)
                val currentScale = lerp(miniScale, 1f, expansion)
                val currentTx = lerp(targetBounds.center.x - (screenWidthPx / 2f), 0f, expansion)
                val currentTy = lerp(targetBounds.center.y - (screenHeightPx / 2f), 0f, expansion)

                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(Color.Black.copy(alpha = 0.34f * expansion))
                ) {
                    NowPlayingScreen(
                        playbackState = playbackState,
                        artworkStyle = artworkStyle,
                        lyricsState = activeLyricsState,
                        isFavorite = isFav,
                        onCollapseClick = ::collapsePlayer,
                        onToggleFavorite = {
                            activeSong?.let { sessionViewModel.toggleFavorite(it) }
                        },
                        onPlayPauseClick = { sessionViewModel.togglePlayPause() },
                        onPreviousClick = { sessionViewModel.skipToPrevious() },
                        onNextClick = { sessionViewModel.skipToNext() },
                        onSeekTo = { sessionViewModel.seekTo(it) },
                        onToggleShuffle = { sessionViewModel.toggleShuffle() },
                        onCycleRepeat = { sessionViewModel.cycleRepeatMode() },
                        onOpenLyrics = {
                            // Handled in-place by NowPlayingScreen; keep route fallback if needed
                        },
                        onOpenQueue = { showQueueSheet = true },
                        onOpenEqualizer = { showEqualizerSheet = true },
                        onOpenSleepTimer = { showSleepTimerSheet = true },
                        onOpenAudioOutput = { showAudioOutputSheet = true },
                        onOpenMoreOptions = { selectedSongForSheet = it },
                        onArtistClick = { artistId ->
                            collapsePlayer()
                            navController.navigate(
                                VyraRoute.ArtistDetails.createRoute(
                                    artistId,
                                    activeSong?.artist.orEmpty()
                                )
                            )
                        },
                        expansionFraction = expansion,
                        miniArtworkBounds = miniArtworkBounds,
                        onVerticalDragDelta = { dragDy ->
                            val collapseRange = screenHeightPx * 0.65f
                            val next = (playerExpansion.value - (dragDy / collapseRange)).coerceIn(0f, 1f)
                            scope.launch { playerExpansion.snapTo(next) }
                        },
                        onVerticalDragEnd = { velocityY, totalDragY ->
                            if (velocityY > 900f || playerExpansion.value < 0.76f || totalDragY > screenHeightPx * 0.16f) {
                                collapsePlayer()
                            } else {
                                expandPlayer()
                            }
                        },
                        autoplayEnabled = autoplayEnabled,
                        onToggleAutoplay = { sessionViewModel.setAutoplayEnabled(!autoplayEnabled) },
                        onPlayQueueItemAt = { idx -> sessionViewModel.playQueueItemAt(idx) },
                        onMoveQueueItem = sessionViewModel::moveQueueItem,
                        onRemoveQueueItem = sessionViewModel::removeFromQueue,
                        onRetryLyrics = { sharedLyricsViewModel.loadForSong(activeSong, force = true) },
                        onImportLrcUri = { uri -> sharedLyricsViewModel.importLrcFile(activeSong, uri) },
                        onlineSearchState = activeOnlineLyricsState,
                        lyricsSyncEnabled = lyricsSyncEnabled,
                        onlineLyricsSearchEnabled = onlineLyricsSearchEnabled,
                        onSearchOnlineLyrics = { sharedLyricsViewModel.searchOnline(activeSong) },
                        onSelectOnlineLyrics = { result -> sharedLyricsViewModel.applyOnlineResult(activeSong, result) },
                        onDismissOnlineLyrics = { sharedLyricsViewModel.dismissOnlineSearch() },
                        modifier = Modifier
                            .graphicsLayer {
                                scaleX = currentScale
                                scaleY = currentScale
                                translationX = currentTx
                                translationY = currentTy
                                alpha = (expansion * 2.5f).coerceIn(0f, 1f)
                            }
                            .clip(overlayShape)
                    )
                }
            }
        }

        if (showQueueSheet) {
            QueueBottomSheet(
                queue = playbackState.queue,
                currentIndex = playbackState.currentIndex,
                onDismiss = { showQueueSheet = false },
                onPlayAt = { idx -> sessionViewModel.playQueueItemAt(idx) },
                onMoveItem = sessionViewModel::moveQueueItem,
                onRemoveAt = sessionViewModel::removeFromQueue,
                onClearUpcoming = sessionViewModel::clearUpcomingQueue
            )
        }

        if (showEqualizerSheet) {
            EqualizerBottomSheet(
                equalizerState = equalizerState,
                currentSpeed = playbackState.playbackSpeed,
                sleepTimerRemainingMs = playbackState.sleepTimerRemainingMs,
                onToggleEnabled = sessionViewModel::setEqualizerEnabled,
                onSelectPreset = sessionViewModel::selectEqualizerPreset,
                onBandLevelChange = sessionViewModel::setEqualizerBandLevel,
                onOpenSpeed = { showSpeedSheet = true },
                onOpenSleepTimer = { showSleepTimerSheet = true },
                onDismiss = { showEqualizerSheet = false }
            )
        }

        if (showSpeedSheet) {
            PlaybackSpeedBottomSheet(
                currentSpeed = playbackState.playbackSpeed,
                onSelectSpeed = sessionViewModel::setPlaybackSpeed,
                onDismiss = { showSpeedSheet = false }
            )
        }

        if (showSleepTimerSheet) {
            SleepTimerBottomSheet(
                remainingMs = playbackState.sleepTimerRemainingMs,
                onStartTimer = sessionViewModel::startSleepTimer,
                onCancelTimer = sessionViewModel::cancelSleepTimer,
                onDismiss = { showSleepTimerSheet = false }
            )
        }

        if (showAudioOutputSheet) {
            AudioOutputBottomSheet(
                onDismiss = { showAudioOutputSheet = false }
            )
        }

        selectedSongForSheet?.let { song ->
            SongOptionsBottomSheet(
                song = song,
                isFavorite = song.id in favoriteIds,
                isPinned = song.id in pinnedSongIds,
                startInPlaylistPicker = selectedSongStartInPlaylistPicker,
                userPlaylists = userPlaylists,
                onDismiss = {
                    selectedSongForSheet = null
                    selectedSongStartInPlaylistPicker = false
                },
                onPlayNow = { sessionViewModel.playSong(song, listOf(song)) },
                onPlayNext = { sessionViewModel.playNext(song) },
                onAddToQueue = { sessionViewModel.enqueueSong(song) },
                onToggleFavorite = { sessionViewModel.toggleFavorite(song) },
                onTogglePin = { sessionViewModel.togglePinSong(song) },
                onDeleteSong = { sessionViewModel.deleteSong(song) },
                onAddToPlaylist = { playlist ->
                    sessionViewModel.addSongToPlaylist(playlist.id, song)
                },
                onCreateAndAddToPlaylist = { title ->
                    sessionViewModel.createAndAddToPlaylist(title, song)
                },
                onViewArtist = if (song.artistId.isNotBlank()) {
                    {
                        collapsePlayer()
                        navController.navigate(VyraRoute.ArtistDetails.createRoute(song.artistId, song.artist))
                    }
                } else null,
                onViewAlbum = if (song.albumId.isNotBlank()) {
                    {
                        collapsePlayer()
                        navController.navigate(VyraRoute.AlbumDetails.createRoute(song.albumId, song.album, song.artist))
                    }
                } else null,
                onOpenSleepTimer = { showSleepTimerSheet = true },
                onOpenPlaybackSpeed = { showSpeedSheet = true },
                onUpdateTags = { title, artist, album, albumArtist, genre, composer, year ->
                    sessionViewModel.updateSongTags(
                        songId = song.id,
                        title = title,
                        artist = artist,
                        album = album,
                        albumArtist = albumArtist,
                        genre = genre,
                        composer = composer,
                        year = year
                    )
                }
            )
        }

        AnimatedVisibility(
            visible = showWelcomeOverlay,
            enter = fadeIn(tween(220)),
            exit = fadeOut(tween(260))
        ) {
            WelcomeScreen(
                onGetStarted = {
                    showWelcomeOverlay = false
                    sessionViewModel.completeWelcome()
                }
            )
        }
    }
}

@Composable
private fun LibraryTabHost(
    fixedCategory: LibraryRowType?,
    playbackState: com.vyra.music.core.model.PlaybackUiState,
    mainScreenBottomClearance: androidx.compose.ui.unit.Dp,
    scrollToTopTrigger: Int,
    navController: androidx.navigation.NavHostController,
    sessionViewModel: MainSessionViewModel,
    onSongMoreClick: (Song) -> Unit,
    onSongSwipeAddToPlaylist: ((Song) -> Unit)? = null,
    onExpandPlayer: () -> Unit
) {
    val libraryViewModel: LibraryViewModel = hiltViewModel()
    val allSongs by libraryViewModel.allSongs.collectAsStateWithLifecycle()
    val playlists by libraryViewModel.playlists.collectAsStateWithLifecycle()
    val albums by libraryViewModel.albums.collectAsStateWithLifecycle()
    val artists by libraryViewModel.artists.collectAsStateWithLifecycle()
    val genres by libraryViewModel.genres.collectAsStateWithLifecycle()
    val composers by libraryViewModel.composers.collectAsStateWithLifecycle()
    val favorites by libraryViewModel.favoriteSongs.collectAsStateWithLifecycle()
    val recentlyAdded by libraryViewModel.recentlyAdded.collectAsStateWithLifecycle()
    val rowsConfig by libraryViewModel.libraryRowsConfig.collectAsStateWithLifecycle()
    val sortOption by libraryViewModel.sortOption.collectAsStateWithLifecycle()
    LibraryScreen(
        allSongs = allSongs,
        playlists = playlists,
        albums = albums,
        artists = artists,
        genres = genres,
        composers = composers,
        favoriteSongs = favorites,
        recentlyAdded = recentlyAdded,
        rowsConfig = rowsConfig,
        sortOption = sortOption,
        playbackState = playbackState,
        onBackClick = null,
        onSortChange = libraryViewModel::setSortOption,
        onToggleRowVisibility = libraryViewModel::toggleLibraryRowVisibility,
        onMoveRow = libraryViewModel::moveLibraryRow,
        onCreatePlaylist = libraryViewModel::createPlaylist,
        onRenamePlaylist = libraryViewModel::renamePlaylist,
        onDeletePlaylist = libraryViewModel::deletePlaylist,
        onDuplicatePlaylist = libraryViewModel::duplicatePlaylist,
        onPlaylistClick = { playlist ->
            navController.navigate(VyraRoute.PlaylistDetails.createRoute(playlist.id))
        },
        onAlbumClick = { album ->
            navController.navigate(VyraRoute.AlbumDetails.createRoute(album.id, album.title, album.artist))
        },
        onArtistClick = { artist ->
            navController.navigate(VyraRoute.ArtistDetails.createRoute(artist.id, artist.name))
        },
        onSongClick = sessionViewModel::playSong,
        onSongMoreClick = onSongMoreClick,
        onSongSwipePlayNext = sessionViewModel::playNext,
        onSongSwipeFavorite = sessionViewModel::toggleFavorite,
        onSongSwipeAddToPlaylist = onSongSwipeAddToPlaylist,
        onMiniPlayerClick = onExpandPlayer,
        onMiniPlayerPlayPause = { sessionViewModel.togglePlayPause() },
        showInlineMiniPlayer = false,
        bottomClearance = mainScreenBottomClearance,
        scrollToTopTrigger = scrollToTopTrigger,
        fixedCategory = fixedCategory
    )
}
