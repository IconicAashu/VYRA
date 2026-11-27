package com.vyra.music.database

import androidx.room.Database
import androidx.room.RoomDatabase

@Database(
    entities = [
        FavoriteSongEntity::class,
        RecentSongEntity::class,
        PlaylistEntity::class,
        PlaylistSongEntity::class,
        SavedAlbumEntity::class,
        SearchHistoryEntity::class,
        LocalTrackEntity::class,
        PinnedSongEntity::class
    ],
    version = 5,
    exportSchema = false
)
abstract class VyraDatabase : RoomDatabase() {
    abstract fun favoritesDao(): FavoritesDao
    abstract fun recentSongsDao(): RecentSongsDao
    abstract fun playlistDao(): PlaylistDao
    abstract fun savedAlbumDao(): SavedAlbumDao
    abstract fun searchHistoryDao(): SearchHistoryDao
    abstract fun localTracksDao(): LocalTracksDao
    abstract fun pinnedSongsDao(): PinnedSongsDao
}
