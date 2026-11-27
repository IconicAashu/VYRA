package com.vyra.music.core.di

import android.content.Context
import androidx.room.Room
import com.vyra.music.data.local.LocalLyricsReader
import com.vyra.music.data.remote.LrclibOnlineLyricsProvider
import com.vyra.music.database.FavoritesDao
import com.vyra.music.database.LocalTracksDao
import com.vyra.music.database.PinnedSongsDao
import com.vyra.music.database.PlaylistDao
import com.vyra.music.database.RecentSongsDao
import com.vyra.music.database.SavedAlbumDao
import com.vyra.music.database.SearchHistoryDao
import com.vyra.music.database.VyraDatabase
import com.vyra.music.domain.provider.LyricsProvider
import com.vyra.music.domain.provider.OnlineLyricsProvider
import dagger.Binds
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.android.qualifiers.ApplicationContext
import dagger.hilt.components.SingletonComponent
import javax.inject.Singleton

@Module
@InstallIn(SingletonComponent::class)
abstract class ProviderModule {
    @Binds
    @Singleton
    abstract fun bindLyricsProvider(impl: LocalLyricsReader): LyricsProvider

    @Binds
    @Singleton
    abstract fun bindOnlineLyricsProvider(impl: LrclibOnlineLyricsProvider): OnlineLyricsProvider
}

@Module
@InstallIn(SingletonComponent::class)
object DatabaseModule {

    @Provides
    @Singleton
    fun provideDatabase(@ApplicationContext context: Context): VyraDatabase =
        Room.databaseBuilder(context, VyraDatabase::class.java, "vyra_music.db")
            .fallbackToDestructiveMigration()
            .build()

    @Provides fun provideFavoritesDao(db: VyraDatabase): FavoritesDao = db.favoritesDao()
    @Provides fun provideRecentSongsDao(db: VyraDatabase): RecentSongsDao = db.recentSongsDao()
    @Provides fun providePlaylistDao(db: VyraDatabase): PlaylistDao = db.playlistDao()
    @Provides fun provideSavedAlbumDao(db: VyraDatabase): SavedAlbumDao = db.savedAlbumDao()
    @Provides fun provideSearchHistoryDao(db: VyraDatabase): SearchHistoryDao = db.searchHistoryDao()
    @Provides fun provideLocalTracksDao(db: VyraDatabase): LocalTracksDao = db.localTracksDao()
    @Provides fun providePinnedSongsDao(db: VyraDatabase): PinnedSongsDao = db.pinnedSongsDao()
}
