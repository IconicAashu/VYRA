package com.vyra.music.database

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import androidx.room.Transaction
import kotlinx.coroutines.flow.Flow

@Dao
interface FavoritesDao {
    @Query("SELECT * FROM favorite_songs ORDER BY addedAtMs DESC")
    fun observeFavorites(): Flow<List<FavoriteSongEntity>>

    @Query("SELECT songId FROM favorite_songs")
    fun observeFavoriteIds(): Flow<List<String>>

    @Query("SELECT EXISTS(SELECT 1 FROM favorite_songs WHERE songId = :songId)")
    suspend fun isFavorite(songId: String): Boolean

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsert(entity: FavoriteSongEntity)

    @Query("DELETE FROM favorite_songs WHERE songId = :songId")
    suspend fun deleteById(songId: String)

    @Query("SELECT * FROM favorite_songs")
    suspend fun getAll(): List<FavoriteSongEntity>

    @Query("DELETE FROM favorite_songs")
    suspend fun clearAll()
}

@Dao
interface RecentSongsDao {
    @Query("SELECT * FROM recent_songs ORDER BY playedAtMs DESC LIMIT 30")
    fun observeRecent(): Flow<List<RecentSongEntity>>

    @Query("SELECT * FROM recent_songs ORDER BY playCount DESC, playedAtMs DESC LIMIT 30")
    fun observeMostPlayed(): Flow<List<RecentSongEntity>>

    @Query("SELECT * FROM recent_songs")
    fun observeAllHistory(): Flow<List<RecentSongEntity>>

    @Query("SELECT * FROM recent_songs")
    suspend fun getAll(): List<RecentSongEntity>

    @Query("SELECT * FROM recent_songs WHERE songId = :songId LIMIT 1")
    suspend fun getById(songId: String): RecentSongEntity?

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsert(entity: RecentSongEntity)

    @Query("DELETE FROM recent_songs")
    suspend fun clearAll()
}

@Dao
interface PlaylistDao {
    @Query("SELECT * FROM user_playlists ORDER BY createdAtMs DESC")
    fun observePlaylists(): Flow<List<PlaylistEntity>>

    @Query("SELECT * FROM playlist_songs WHERE playlistId = :playlistId ORDER BY addedAtMs ASC")
    fun observePlaylistSongs(playlistId: String): Flow<List<PlaylistSongEntity>>

    @Query("SELECT * FROM playlist_songs ORDER BY addedAtMs ASC")
    fun observeAllPlaylistSongs(): Flow<List<PlaylistSongEntity>>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertPlaylist(playlist: PlaylistEntity)

    @Query("UPDATE user_playlists SET title = :newTitle WHERE playlistId = :playlistId")
    suspend fun renamePlaylist(playlistId: String, newTitle: String)

    @Query("DELETE FROM user_playlists WHERE playlistId = :playlistId")
    suspend fun deletePlaylist(playlistId: String)

    @Query("DELETE FROM playlist_songs WHERE playlistId = :playlistId")
    suspend fun deletePlaylistSongs(playlistId: String)

    @Transaction
    suspend fun deletePlaylistWithSongs(playlistId: String) {
        deletePlaylistSongs(playlistId)
        deletePlaylist(playlistId)
    }

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun addSongToPlaylist(song: PlaylistSongEntity)

    @Query("DELETE FROM playlist_songs WHERE playlistId = :playlistId AND songId = :songId")
    suspend fun removeSongFromPlaylist(playlistId: String, songId: String)

    @Query("SELECT * FROM user_playlists")
    suspend fun getAllPlaylists(): List<PlaylistEntity>

    @Query("SELECT * FROM playlist_songs")
    suspend fun getAllPlaylistSongs(): List<PlaylistSongEntity>

    @Query("DELETE FROM playlist_songs")
    suspend fun clearAllPlaylistSongs()

    @Query("DELETE FROM user_playlists")
    suspend fun clearAllPlaylists()
}

@Dao
interface SavedAlbumDao {
    @Query("SELECT * FROM saved_albums ORDER BY savedAtMs DESC")
    fun observeSavedAlbums(): Flow<List<SavedAlbumEntity>>

    @Query("SELECT EXISTS(SELECT 1 FROM saved_albums WHERE albumId = :albumId)")
    suspend fun isSaved(albumId: String): Boolean

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsert(album: SavedAlbumEntity)

    @Query("DELETE FROM saved_albums WHERE albumId = :albumId")
    suspend fun deleteById(albumId: String)

    @Query("SELECT * FROM saved_albums")
    suspend fun getAll(): List<SavedAlbumEntity>

    @Query("DELETE FROM saved_albums")
    suspend fun clearAll()
}

@Dao
interface SearchHistoryDao {
    @Query("SELECT `query` FROM search_history ORDER BY searchedAtMs DESC LIMIT 12")
    fun observeRecentQueries(): Flow<List<String>>

    @Query("SELECT * FROM search_history")
    suspend fun getAll(): List<SearchHistoryEntity>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insert(entry: SearchHistoryEntity)

    @Query("DELETE FROM search_history WHERE `query` = :query")
    suspend fun deleteQuery(query: String)

    @Query("DELETE FROM search_history")
    suspend fun clearAll()
}

@Dao
interface LocalTracksDao {
    @Query("SELECT * FROM local_tracks ORDER BY title COLLATE NOCASE ASC")
    fun observeAll(): Flow<List<LocalTrackEntity>>

    @Query("SELECT * FROM local_tracks ORDER BY title COLLATE NOCASE ASC")
    suspend fun getAll(): List<LocalTrackEntity>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertAll(items: List<LocalTrackEntity>)

    @Query("UPDATE local_tracks SET title = :title, artist = :artist, album = :album, albumArtist = :albumArtist, genre = :genre, composer = :composer, year = :year, isTagEdited = 1 WHERE songId = :songId")
    suspend fun updateSongTags(
        songId: String,
        title: String,
        artist: String,
        album: String,
        albumArtist: String,
        genre: String,
        composer: String,
        year: Int
    )

    @Query("DELETE FROM local_tracks WHERE songId = :songId")
    suspend fun deleteById(songId: String)

    @Query("DELETE FROM local_tracks")
    suspend fun clear()

    @Transaction
    suspend fun replaceAll(items: List<LocalTrackEntity>) {
        clear()
        if (items.isNotEmpty()) {
            insertAll(items)
        }
    }
}

@Dao
interface PinnedSongsDao {
    @Query("SELECT * FROM pinned_songs ORDER BY pinnedAtMs DESC")
    fun observePinnedSongs(): Flow<List<PinnedSongEntity>>

    @Query("SELECT songId FROM pinned_songs")
    fun observePinnedIds(): Flow<List<String>>

    @Query("SELECT EXISTS(SELECT 1 FROM pinned_songs WHERE songId = :songId)")
    suspend fun isPinned(songId: String): Boolean

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsert(entity: PinnedSongEntity)

    @Query("DELETE FROM pinned_songs WHERE songId = :songId")
    suspend fun deleteById(songId: String)

    @Query("SELECT * FROM pinned_songs")
    suspend fun getAll(): List<PinnedSongEntity>

    @Query("DELETE FROM pinned_songs")
    suspend fun clearAll()
}
