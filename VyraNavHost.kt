package com.vyra.music.navigation

import androidx.compose.animation.AnimatedContentTransitionScope
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.ExitTransition
import androidx.compose.animation.ExperimentalSharedTransitionApi
import androidx.compose.animation.SharedTransitionLayout
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.navigation.NavBackStackEntry
import androidx.navigation.NavHostController
import androidx.navigation.NavType
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.navArgument
import com.vyra.music.theme.VyraMotion
import com.vyra.music.theme.VyraTheme

private val mainTabOrder = mapOf(
    VyraRoute.ListenNow.route to 0,
    VyraRoute.Songs.route to 1,
    VyraRoute.Playlists.route to 2,
    VyraRoute.Settings.route to 3
)

private fun tabEnterTransition(
    initial: NavBackStackEntry,
    target: NavBackStackEntry,
    reduceMotion: Boolean
): EnterTransition {
    if (reduceMotion) return EnterTransition.None
    val fromIdx = mainTabOrder[initial.destination.route]
    val toIdx = mainTabOrder[target.destination.route]
    if (fromIdx == null || toIdx == null) {
        return fadeIn(animationSpec = tween(VyraMotion.tabFadeDurationMs, easing = VyraMotion.tabEasing))
    }
    val forward = toIdx >= fromIdx
    return slideInHorizontally(
        animationSpec = tween(
            durationMillis = VyraMotion.tabSlideEnterDurationMs,
            easing = VyraMotion.tabEasing
        )
    ) { fullWidth ->
        val distance = (fullWidth * VyraMotion.tabSlideDistanceFraction).toInt()
        if (forward) distance else -distance
    } + fadeIn(
        animationSpec = tween(
            durationMillis = VyraMotion.tabFadeDurationMs,
            easing = VyraMotion.tabEasing
        )
    )
}

private fun tabExitTransition(
    initial: NavBackStackEntry,
    target: NavBackStackEntry,
    reduceMotion: Boolean
): ExitTransition {
    if (reduceMotion) return ExitTransition.None
    val fromIdx = mainTabOrder[initial.destination.route]
    val toIdx = mainTabOrder[target.destination.route]
    if (fromIdx == null || toIdx == null) {
        return fadeOut(animationSpec = tween(180, easing = VyraMotion.tabEasing))
    }
    val forward = toIdx >= fromIdx
    return slideOutHorizontally(
        animationSpec = tween(
            durationMillis = VyraMotion.tabSlideExitDurationMs,
            easing = VyraMotion.tabEasing
        )
    ) { fullWidth ->
        val distance = (fullWidth * VyraMotion.tabExitDistanceFraction).toInt()
        if (forward) -distance else distance
    } + fadeOut(
        animationSpec = tween(
            durationMillis = VyraMotion.tabFadeDurationMs,
            easing = VyraMotion.tabEasing
        )
    )
}

private fun detailEnterTransition(reduceMotion: Boolean): EnterTransition {
    if (reduceMotion) return EnterTransition.None
    return slideInHorizontally(
        animationSpec = tween(VyraMotion.tabSlideEnterDurationMs, easing = VyraMotion.tabEasing)
    ) { it / 3 } + fadeIn(tween(VyraMotion.tabFadeDurationMs, easing = VyraMotion.tabEasing))
}

private fun detailExitTransition(reduceMotion: Boolean): ExitTransition {
    if (reduceMotion) return ExitTransition.None
    return slideOutHorizontally(
        animationSpec = tween(VyraMotion.tabSlideExitDurationMs, easing = VyraMotion.tabEasing)
    ) { -it / 6 } + fadeOut(tween(180, easing = VyraMotion.tabEasing))
}

private fun detailPopEnterTransition(reduceMotion: Boolean): EnterTransition {
    if (reduceMotion) return EnterTransition.None
    return slideInHorizontally(
        animationSpec = tween(VyraMotion.tabSlideEnterDurationMs, easing = VyraMotion.tabEasing)
    ) { -it / 6 } + fadeIn(tween(VyraMotion.tabFadeDurationMs, easing = VyraMotion.tabEasing))
}

private fun detailPopExitTransition(reduceMotion: Boolean): ExitTransition {
    if (reduceMotion) return ExitTransition.None
    return slideOutHorizontally(
        animationSpec = tween(VyraMotion.tabSlideExitDurationMs, easing = VyraMotion.tabEasing)
    ) { it / 3 } + fadeOut(tween(180, easing = VyraMotion.tabEasing))
}

@OptIn(ExperimentalSharedTransitionApi::class)
@Composable
fun VyraNavHost(
    navController: NavHostController,
    startDestination: String,
    listenNowContent: @Composable () -> Unit,
    songsContent: @Composable () -> Unit,
    playlistsContent: @Composable () -> Unit,
    albumsContent: @Composable () -> Unit,
    artistsContent: @Composable () -> Unit,
    browseContent: @Composable () -> Unit,
    searchContent: @Composable () -> Unit,
    nowPlayingContent: @Composable () -> Unit,
    lyricsContent: @Composable () -> Unit,
    artistContent: @Composable (artistId: String, artistName: String) -> Unit,
    albumContent: @Composable (albumId: String, albumTitle: String, artistName: String) -> Unit,
    playlistContent: @Composable (playlistId: String) -> Unit,
    libraryContent: @Composable () -> Unit,
    settingsContent: @Composable () -> Unit,
    settingsPersonalizationContent: @Composable () -> Unit = {},
    settingsPlaybackLyricsContent: @Composable () -> Unit = {},
    settingsAppExperienceContent: @Composable () -> Unit = {},
    settingsAboutContent: @Composable () -> Unit = {},
    settingsAppearanceContent: @Composable () -> Unit = {},
    settingsAccentColorContent: @Composable () -> Unit = {},
    settingsArtworkStyleContent: @Composable () -> Unit = {},
    settingsWelcomeContent: @Composable () -> Unit = {},
    settingsAboutAppContent: @Composable () -> Unit = {},
    settingsAboutDeveloperContent: @Composable () -> Unit = {},
    settingsSupportContent: @Composable () -> Unit = {},
    settingsUpdateContent: @Composable () -> Unit = {},
    settingsPlaybackContent: @Composable () -> Unit = {},
    settingsLibraryContent: @Composable () -> Unit = {},
    modifier: Modifier = Modifier
) {
    val reduceMotion = VyraTheme.reduceMotion
    val bgColor = VyraTheme.colors.background
    SharedTransitionLayout(
        modifier = modifier
            .fillMaxSize()
            .background(bgColor)
    ) {
        CompositionLocalProvider(LocalSharedTransitionScope provides this) {
            NavHost(
                navController = navController,
                startDestination = startDestination,
                modifier = Modifier
                    .fillMaxSize()
                    .background(bgColor),
                enterTransition = { detailEnterTransition(reduceMotion) },
                exitTransition = { detailExitTransition(reduceMotion) },
                popEnterTransition = { detailPopEnterTransition(reduceMotion) },
                popExitTransition = { detailPopExitTransition(reduceMotion) }
            ) {
                composable(
                    route = VyraRoute.ListenNow.route,
                    enterTransition = { tabEnterTransition(initialState, targetState, reduceMotion) },
                    exitTransition = { tabExitTransition(initialState, targetState, reduceMotion) },
                    popEnterTransition = { tabEnterTransition(initialState, targetState, reduceMotion) },
                    popExitTransition = { tabExitTransition(initialState, targetState, reduceMotion) }
                ) {
                    CompositionLocalProvider(LocalAnimatedVisibilityScope provides this) {
                        listenNowContent()
                    }
                }
                composable(
                    route = VyraRoute.Songs.route,
                    enterTransition = { tabEnterTransition(initialState, targetState, reduceMotion) },
                    exitTransition = { tabExitTransition(initialState, targetState, reduceMotion) },
                    popEnterTransition = { tabEnterTransition(initialState, targetState, reduceMotion) },
                    popExitTransition = { tabExitTransition(initialState, targetState, reduceMotion) }
                ) {
                    CompositionLocalProvider(LocalAnimatedVisibilityScope provides this) {
                        songsContent()
                    }
                }
                composable(
                    route = VyraRoute.Playlists.route,
                    enterTransition = { tabEnterTransition(initialState, targetState, reduceMotion) },
                    exitTransition = { tabExitTransition(initialState, targetState, reduceMotion) },
                    popEnterTransition = { tabEnterTransition(initialState, targetState, reduceMotion) },
                    popExitTransition = { tabExitTransition(initialState, targetState, reduceMotion) }
                ) {
                    CompositionLocalProvider(LocalAnimatedVisibilityScope provides this) {
                        playlistsContent()
                    }
                }
                composable(
                    route = VyraRoute.Albums.route,
                    enterTransition = { tabEnterTransition(initialState, targetState, reduceMotion) },
                    exitTransition = { tabExitTransition(initialState, targetState, reduceMotion) },
                    popEnterTransition = { tabEnterTransition(initialState, targetState, reduceMotion) },
                    popExitTransition = { tabExitTransition(initialState, targetState, reduceMotion) }
                ) {
                    CompositionLocalProvider(LocalAnimatedVisibilityScope provides this) {
                        albumsContent()
                    }
                }
                composable(
                    route = VyraRoute.Artists.route,
                    enterTransition = { tabEnterTransition(initialState, targetState, reduceMotion) },
                    exitTransition = { tabExitTransition(initialState, targetState, reduceMotion) },
                    popEnterTransition = { tabEnterTransition(initialState, targetState, reduceMotion) },
                    popExitTransition = { tabExitTransition(initialState, targetState, reduceMotion) }
                ) {
                    CompositionLocalProvider(LocalAnimatedVisibilityScope provides this) {
                        artistsContent()
                    }
                }
                composable(
                    route = VyraRoute.Browse.route,
                    enterTransition = { tabEnterTransition(initialState, targetState, reduceMotion) },
                    exitTransition = { tabExitTransition(initialState, targetState, reduceMotion) },
                    popEnterTransition = { tabEnterTransition(initialState, targetState, reduceMotion) },
                    popExitTransition = { tabExitTransition(initialState, targetState, reduceMotion) }
                ) {
                    CompositionLocalProvider(LocalAnimatedVisibilityScope provides this) {
                        browseContent()
                    }
                }
                composable(
                    route = VyraRoute.Search.route,
                    enterTransition = { tabEnterTransition(initialState, targetState, reduceMotion) },
                    exitTransition = { tabExitTransition(initialState, targetState, reduceMotion) },
                    popEnterTransition = { tabEnterTransition(initialState, targetState, reduceMotion) },
                    popExitTransition = { tabExitTransition(initialState, targetState, reduceMotion) }
                ) {
                    CompositionLocalProvider(LocalAnimatedVisibilityScope provides this) {
                        searchContent()
                    }
                }
        composable(
            route = VyraRoute.NowPlaying.route,
            enterTransition = {
                slideIntoContainer(
                    AnimatedContentTransitionScope.SlideDirection.Up,
                    animationSpec = tween(300)
                ) + fadeIn(tween(220))
            },
            exitTransition = {
                slideOutOfContainer(
                    AnimatedContentTransitionScope.SlideDirection.Down,
                    animationSpec = tween(280)
                ) + fadeOut(tween(180))
            },
            popEnterTransition = { fadeIn(tween(200)) },
            popExitTransition = {
                slideOutOfContainer(
                    AnimatedContentTransitionScope.SlideDirection.Down,
                    animationSpec = tween(280)
                ) + fadeOut(tween(180))
            }
        ) {
            nowPlayingContent()
        }
        composable(
            route = VyraRoute.Lyrics.route,
            enterTransition = {
                slideIntoContainer(
                    AnimatedContentTransitionScope.SlideDirection.Up,
                    animationSpec = tween(300)
                )
            },
            exitTransition = {
                slideOutOfContainer(
                    AnimatedContentTransitionScope.SlideDirection.Down,
                    animationSpec = tween(280)
                )
            }
        ) {
            lyricsContent()
        }
        composable(
            route = VyraRoute.ArtistDetails.route,
            arguments = listOf(
                navArgument("artistId") { type = NavType.StringType },
                navArgument("artistName") { type = NavType.StringType }
            )
        ) { entry ->
            val artistId = entry.arguments?.getString("artistId").orEmpty()
            val artistName = entry.arguments?.getString("artistName").orEmpty()
            CompositionLocalProvider(LocalAnimatedVisibilityScope provides this) {
                artistContent(artistId, artistName)
            }
        }
        composable(
            route = VyraRoute.AlbumDetails.route,
            arguments = listOf(
                navArgument("albumId") { type = NavType.StringType },
                navArgument("albumTitle") { type = NavType.StringType },
                navArgument("artistName") { type = NavType.StringType }
            )
        ) { entry ->
            val albumId = entry.arguments?.getString("albumId").orEmpty()
            val albumTitle = entry.arguments?.getString("albumTitle").orEmpty()
            val artistName = entry.arguments?.getString("artistName").orEmpty()
            CompositionLocalProvider(LocalAnimatedVisibilityScope provides this) {
                albumContent(albumId, albumTitle, artistName)
            }
        }
        composable(
            route = VyraRoute.PlaylistDetails.route,
            arguments = listOf(
                navArgument("playlistId") { type = NavType.StringType }
            )
        ) { entry ->
            val playlistId = entry.arguments?.getString("playlistId").orEmpty()
            CompositionLocalProvider(LocalAnimatedVisibilityScope provides this) {
                playlistContent(playlistId)
            }
        }
        composable(
            route = VyraRoute.Library.route,
            enterTransition = { tabEnterTransition(initialState, targetState, reduceMotion) },
            exitTransition = { tabExitTransition(initialState, targetState, reduceMotion) },
            popEnterTransition = { tabEnterTransition(initialState, targetState, reduceMotion) },
            popExitTransition = { tabExitTransition(initialState, targetState, reduceMotion) }
        ) {
            libraryContent()
        }
        composable(
            route = VyraRoute.Settings.route,
            enterTransition = { tabEnterTransition(initialState, targetState, reduceMotion) },
            exitTransition = { tabExitTransition(initialState, targetState, reduceMotion) },
            popEnterTransition = { tabEnterTransition(initialState, targetState, reduceMotion) },
            popExitTransition = { tabExitTransition(initialState, targetState, reduceMotion) }
        ) {
            CompositionLocalProvider(LocalAnimatedVisibilityScope provides this) {
                settingsContent()
            }
        }
        composable(route = VyraRoute.SettingsPersonalization.route) { settingsPersonalizationContent() }
        composable(route = VyraRoute.SettingsPlaybackLyrics.route) { settingsPlaybackLyricsContent() }
        composable(route = VyraRoute.SettingsAppExperience.route) { settingsAppExperienceContent() }
        composable(route = VyraRoute.SettingsAbout.route) { settingsAboutContent() }
        composable(route = VyraRoute.SettingsAppearance.route) { settingsAppearanceContent() }
        composable(route = VyraRoute.SettingsAccentColor.route) { settingsAccentColorContent() }
        composable(route = VyraRoute.SettingsArtworkStyle.route) { settingsArtworkStyleContent() }
        composable(route = VyraRoute.SettingsWelcome.route) { settingsWelcomeContent() }
        composable(route = VyraRoute.SettingsAboutApp.route) { settingsAboutAppContent() }
        composable(route = VyraRoute.SettingsAboutDeveloper.route) { settingsAboutDeveloperContent() }
        composable(route = VyraRoute.SettingsSupport.route) { settingsSupportContent() }
        composable(route = VyraRoute.SettingsUpdate.route) { settingsUpdateContent() }
        composable(route = VyraRoute.SettingsPlayback.route) { settingsPlaybackContent() }
        composable(route = VyraRoute.SettingsLibrary.route) { settingsLibraryContent() }
            }
        }
    }
}
