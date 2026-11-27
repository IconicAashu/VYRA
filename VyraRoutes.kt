package com.vyra.music.navigation

import android.net.Uri

sealed class VyraRoute(val route: String) {
    data object ListenNow : VyraRoute("listen_now")
    data object Songs : VyraRoute("songs")
    data object Playlists : VyraRoute("playlists")
    data object Albums : VyraRoute("albums")
    data object Artists : VyraRoute("artists")
    data object Browse : VyraRoute("browse")
    data object Library : VyraRoute("library")
    data object Search : VyraRoute("search")
    data object NowPlaying : VyraRoute("now_playing")
    data object Lyrics : VyraRoute("lyrics")
    data object Settings : VyraRoute("settings")
    data object SettingsPersonalization : VyraRoute("settings/personalization")
    data object SettingsPlaybackLyrics : VyraRoute("settings/playback_lyrics")
    data object SettingsAppExperience : VyraRoute("settings/app_experience")
    data object SettingsAbout : VyraRoute("settings/about")
    data object SettingsAppearance : VyraRoute("settings/appearance")
    data object SettingsAccentColor : VyraRoute("settings/accent_color")
    data object SettingsArtworkStyle : VyraRoute("settings/artwork_style")
    data object SettingsWelcome : VyraRoute("settings/welcome")
    data object SettingsAboutApp : VyraRoute("settings/about_app")
    data object SettingsAboutDeveloper : VyraRoute("settings/about_developer")
    data object SettingsSupport : VyraRoute("settings/support")
    data object SettingsUpdate : VyraRoute("settings/update")
    data object SettingsPlayback : VyraRoute("settings/playback")
    data object SettingsLibrary : VyraRoute("settings/library")

    data object ArtistDetails : VyraRoute("artist/{artistId}/{artistName}") {
        fun createRoute(artistId: String, artistName: String): String =
            "artist/${Uri.encode(artistId)}/${Uri.encode(artistName)}"
    }

    data object AlbumDetails : VyraRoute("album/{albumId}/{albumTitle}/{artistName}") {
        fun createRoute(albumId: String, albumTitle: String, artistName: String): String =
            "album/${Uri.encode(albumId)}/${Uri.encode(albumTitle)}/${Uri.encode(artistName)}"
    }

    data object PlaylistDetails : VyraRoute("playlist/{playlistId}") {
        fun createRoute(playlistId: String): String =
            "playlist/${Uri.encode(playlistId)}"
    }
}
