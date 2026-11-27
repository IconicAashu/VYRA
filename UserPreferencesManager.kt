package com.vyra.music.database

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.floatPreferencesKey
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.longPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.core.stringSetPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import com.vyra.music.core.model.ArtworkStyle
import com.vyra.music.core.model.LibraryRowConfig
import com.vyra.music.core.model.LibraryRowType
import com.vyra.music.core.model.LibrarySortOption
import com.vyra.music.theme.AccentColorPreset
import com.vyra.music.theme.ThemeMode
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map
import javax.inject.Inject
import javax.inject.Singleton

private val Context.dataStore: DataStore<Preferences> by preferencesDataStore(name = "vyra_prefs")

data class LastPlaybackSnapshot(
    val songId: String?,
    val positionMs: Long,
    val queueIds: List<String>
)

@Singleton
class UserPreferencesManager @Inject constructor(
    @ApplicationContext private val context: Context
) {
    private object Keys {
        val THEME_MODE = stringPreferencesKey("theme_mode")
        val ACCENT_COLOR = stringPreferencesKey("accent_color")
        val ARTWORK_STYLE = stringPreferencesKey("artwork_style")
        val LIBRARY_SORT = stringPreferencesKey("library_sort")
        val LIBRARY_ROWS_CONFIG = stringPreferencesKey("library_rows_config")
        val PLAYBACK_SPEED = floatPreferencesKey("playback_speed")
        val AUTOPLAY = booleanPreferencesKey("autoplay")
        val MIN_TRACK_DURATION_SEC = intPreferencesKey("min_track_duration_sec")
        val CROSSFADE_SECONDS = intPreferencesKey("crossfade_seconds")
        val SOUND_CHECK_ENABLED = booleanPreferencesKey("sound_check_enabled")
        val EXCLUDED_FOLDERS = stringSetPreferencesKey("excluded_folders")
        val WELCOME_COMPLETED = booleanPreferencesKey("welcome_completed")
        val SHOW_WELCOME_ON_LAUNCH = booleanPreferencesKey("show_welcome_on_launch")
        val LYRICS_SYNC_ENABLED = booleanPreferencesKey("lyrics_sync_enabled")
        val ONLINE_LYRICS_SEARCH_ENABLED = booleanPreferencesKey("online_lyrics_search_enabled")
        val LAST_SONG_ID = stringPreferencesKey("last_song_id")
        val LAST_POSITION_MS = longPreferencesKey("last_position_ms")
        val LAST_QUEUE_IDS = stringPreferencesKey("last_queue_ids")
    }

    val themeMode: Flow<ThemeMode> = context.dataStore.data.map { prefs ->
        runCatching { ThemeMode.valueOf(prefs[Keys.THEME_MODE] ?: ThemeMode.DARK.name) }
            .getOrDefault(ThemeMode.DARK)
    }

    val accentColor: Flow<AccentColorPreset> = context.dataStore.data.map { prefs ->
        runCatching { AccentColorPreset.valueOf(prefs[Keys.ACCENT_COLOR] ?: AccentColorPreset.VIOLET.name) }
            .getOrDefault(AccentColorPreset.VIOLET)
    }

    val artworkStyle: Flow<ArtworkStyle> = context.dataStore.data.map { prefs ->
        runCatching { ArtworkStyle.valueOf(prefs[Keys.ARTWORK_STYLE] ?: ArtworkStyle.ROUNDED.name) }
            .getOrDefault(ArtworkStyle.ROUNDED)
    }

    val librarySort: Flow<LibrarySortOption> = context.dataStore.data.map { prefs ->
        runCatching { LibrarySortOption.valueOf(prefs[Keys.LIBRARY_SORT] ?: LibrarySortOption.TITLE_ASC.name) }
            .getOrDefault(LibrarySortOption.TITLE_ASC)
    }

    val libraryRowsConfig: Flow<List<LibraryRowConfig>> = context.dataStore.data.map { prefs ->
        val raw = prefs[Keys.LIBRARY_ROWS_CONFIG]
        if (raw.isNullOrBlank()) {
            LibraryRowType.entries.map { LibraryRowConfig(it, isVisible = true) }
        } else {
            val parsed = raw.split(",").mapNotNull { entry ->
                val parts = entry.split(":")
                val type = runCatching { LibraryRowType.valueOf(parts.first()) }.getOrNull() ?: return@mapNotNull null
                val visible = parts.getOrNull(1)?.toBooleanStrictOrNull() ?: true
                LibraryRowConfig(type, visible)
            }
            val missing = LibraryRowType.entries
                .filter { type -> parsed.none { it.type == type } }
                .map { LibraryRowConfig(it, isVisible = true) }
            (parsed + missing).distinctBy { it.type }
        }
    }

    val playbackSpeed: Flow<Float> = context.dataStore.data.map { prefs ->
        (prefs[Keys.PLAYBACK_SPEED] ?: 1.0f).coerceIn(0.5f, 2.0f)
    }

    val autoplayEnabled: Flow<Boolean> = context.dataStore.data.map { prefs ->
        prefs[Keys.AUTOPLAY] ?: true
    }

    val minTrackDurationSec: Flow<Int> = context.dataStore.data.map { prefs ->
        (prefs[Keys.MIN_TRACK_DURATION_SEC] ?: 15).coerceIn(0, 120)
    }

    val crossfadeSeconds: Flow<Int> = context.dataStore.data.map { prefs ->
        (prefs[Keys.CROSSFADE_SECONDS] ?: 0).coerceIn(0, 12)
    }

    val soundCheckEnabled: Flow<Boolean> = context.dataStore.data.map { prefs ->
        prefs[Keys.SOUND_CHECK_ENABLED] ?: false
    }

    val excludedFolderPaths: Flow<Set<String>> = context.dataStore.data.map { prefs ->
        prefs[Keys.EXCLUDED_FOLDERS] ?: emptySet()
    }

    val welcomeCompleted: Flow<Boolean> = context.dataStore.data.map { prefs ->
        prefs[Keys.WELCOME_COMPLETED] ?: false
    }

    val showWelcomeOnLaunch: Flow<Boolean> = context.dataStore.data.map { prefs ->
        prefs[Keys.SHOW_WELCOME_ON_LAUNCH] ?: false
    }

    val shouldShowWelcomeOnStartup: Flow<Boolean> = context.dataStore.data.map { prefs ->
        val completed = prefs[Keys.WELCOME_COMPLETED] ?: false
        val showNext = prefs[Keys.SHOW_WELCOME_ON_LAUNCH] ?: false
        !completed || showNext
    }

    val lyricsSyncEnabled: Flow<Boolean> = context.dataStore.data.map { prefs ->
        prefs[Keys.LYRICS_SYNC_ENABLED] ?: true
    }

    val onlineLyricsSearchEnabled: Flow<Boolean> = context.dataStore.data.map { prefs ->
        prefs[Keys.ONLINE_LYRICS_SEARCH_ENABLED] ?: true
    }

    suspend fun getLastPlaybackSnapshot(): LastPlaybackSnapshot {
        val prefs = context.dataStore.data.first()
        val queueIds = prefs[Keys.LAST_QUEUE_IDS]
            ?.split(",")
            ?.map { it.trim() }
            ?.filter { it.isNotEmpty() }
            .orEmpty()
        return LastPlaybackSnapshot(
            songId = prefs[Keys.LAST_SONG_ID],
            positionMs = (prefs[Keys.LAST_POSITION_MS] ?: 0L).coerceAtLeast(0L),
            queueIds = queueIds
        )
    }

    suspend fun setThemeMode(mode: ThemeMode) {
        context.dataStore.edit { it[Keys.THEME_MODE] = mode.name }
    }

    suspend fun setAccentColor(preset: AccentColorPreset) {
        context.dataStore.edit { it[Keys.ACCENT_COLOR] = preset.name }
    }

    suspend fun setArtworkStyle(style: ArtworkStyle) {
        context.dataStore.edit { it[Keys.ARTWORK_STYLE] = style.name }
    }

    suspend fun setLibrarySort(sort: LibrarySortOption) {
        context.dataStore.edit { it[Keys.LIBRARY_SORT] = sort.name }
    }

    suspend fun setLibraryRowsConfig(rows: List<LibraryRowConfig>) {
        val serialized = rows.joinToString(",") { "${it.type.name}:${it.isVisible}" }
        context.dataStore.edit { it[Keys.LIBRARY_ROWS_CONFIG] = serialized }
    }

    suspend fun setPlaybackSpeed(speed: Float) {
        context.dataStore.edit { it[Keys.PLAYBACK_SPEED] = speed.coerceIn(0.5f, 2.0f) }
    }

    suspend fun setAutoplayEnabled(enabled: Boolean) {
        context.dataStore.edit { it[Keys.AUTOPLAY] = enabled }
    }

    suspend fun setMinTrackDurationSec(seconds: Int) {
        context.dataStore.edit { it[Keys.MIN_TRACK_DURATION_SEC] = seconds.coerceIn(0, 120) }
    }

    suspend fun setCrossfadeSeconds(seconds: Int) {
        context.dataStore.edit { it[Keys.CROSSFADE_SECONDS] = seconds.coerceIn(0, 12) }
    }

    suspend fun setSoundCheckEnabled(enabled: Boolean) {
        context.dataStore.edit { it[Keys.SOUND_CHECK_ENABLED] = enabled }
    }

    suspend fun setShowWelcomeOnLaunch(enabled: Boolean) {
        context.dataStore.edit { it[Keys.SHOW_WELCOME_ON_LAUNCH] = enabled }
    }

    suspend fun markWelcomeCompleted() {
        context.dataStore.edit { prefs ->
            prefs[Keys.WELCOME_COMPLETED] = true
            prefs[Keys.SHOW_WELCOME_ON_LAUNCH] = false
        }
    }

    suspend fun setLyricsSyncEnabled(enabled: Boolean) {
        context.dataStore.edit { it[Keys.LYRICS_SYNC_ENABLED] = enabled }
    }

    suspend fun setOnlineLyricsSearchEnabled(enabled: Boolean) {
        context.dataStore.edit { it[Keys.ONLINE_LYRICS_SEARCH_ENABLED] = enabled }
    }

    suspend fun toggleFolderExclusion(folderPath: String, included: Boolean) {
        context.dataStore.edit { prefs ->
            val current = prefs[Keys.EXCLUDED_FOLDERS].orEmpty().toMutableSet()
            if (included) {
                current.remove(folderPath)
            } else {
                current.add(folderPath)
            }
            prefs[Keys.EXCLUDED_FOLDERS] = current
        }
    }

    suspend fun saveLastPlaybackSnapshot(songId: String?, positionMs: Long, queueIds: List<String>) {
        context.dataStore.edit { prefs ->
            if (songId.isNullOrBlank()) {
                prefs.remove(Keys.LAST_SONG_ID)
            } else {
                prefs[Keys.LAST_SONG_ID] = songId
            }
            prefs[Keys.LAST_POSITION_MS] = positionMs.coerceAtLeast(0L)
            prefs[Keys.LAST_QUEUE_IDS] = queueIds.take(100).joinToString(",")
        }
    }
}
