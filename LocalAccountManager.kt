package com.vyra.music.data.local

import android.content.Context
import android.net.Uri
import com.vyra.music.core.model.ArtworkStyle
import com.vyra.music.core.model.LibraryRowConfig
import com.vyra.music.core.model.LibraryRowType
import com.vyra.music.core.model.LibrarySortOption
import com.vyra.music.core.model.LocalProfile
import com.vyra.music.database.FavoriteSongEntity
import com.vyra.music.database.FavoritesDao
import com.vyra.music.database.PinnedSongEntity
import com.vyra.music.database.PinnedSongsDao
import com.vyra.music.database.PlaylistDao
import com.vyra.music.database.PlaylistEntity
import com.vyra.music.database.PlaylistSongEntity
import com.vyra.music.database.RecentSongEntity
import com.vyra.music.database.RecentSongsDao
import com.vyra.music.database.SavedAlbumDao
import com.vyra.music.database.SavedAlbumEntity
import com.vyra.music.database.SearchHistoryDao
import com.vyra.music.database.SearchHistoryEntity
import com.vyra.music.database.UserPreferencesManager
import com.vyra.music.theme.ThemeMode
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.UUID
import java.util.zip.ZipEntry
import java.util.zip.ZipInputStream
import java.util.zip.ZipOutputStream
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class LocalAccountManager @Inject constructor(
    @ApplicationContext private val context: Context,
    private val preferencesManager: UserPreferencesManager,
    private val favoritesDao: FavoritesDao,
    private val recentSongsDao: RecentSongsDao,
    private val playlistDao: PlaylistDao,
    private val savedAlbumDao: SavedAlbumDao,
    private val searchHistoryDao: SearchHistoryDao,
    private val pinnedSongsDao: PinnedSongsDao
) {
    private val accountsDir: File
        get() = File(context.filesDir, "accounts").apply { if (!exists()) mkdirs() }

    private val accountsIndexFile: File
        get() = File(accountsDir, "accounts.dat")

    private fun profileDataFile(profileId: String): File =
        File(accountsDir, "data_$profileId.json")

    private fun profileAvatarFile(profileId: String): File =
        File(accountsDir, "avatar_$profileId.jpg")

    private val _profiles = MutableStateFlow<List<LocalProfile>>(emptyList())
    val profiles: StateFlow<List<LocalProfile>> = _profiles.asStateFlow()

    private val _activeProfile = MutableStateFlow<LocalProfile?>(null)
    val activeProfile: StateFlow<LocalProfile?> = _activeProfile.asStateFlow()

    private val _isLocked = MutableStateFlow(false)
    val isLocked: StateFlow<Boolean> = _isLocked.asStateFlow()

    private val _hasCompletedWelcome = MutableStateFlow(false)
    val hasCompletedWelcome: StateFlow<Boolean> = _hasCompletedWelcome.asStateFlow()

    init {
        loadFromDisk()
    }

    private fun loadFromDisk() {
        if (!accountsIndexFile.exists()) {
            _profiles.value = emptyList()
            _activeProfile.value = null
            _hasCompletedWelcome.value = false
            _isLocked.value = false
            return
        }
        val raw = runCatching {
            val stored = accountsIndexFile.readText()
            LocalAccountCrypto.decryptWithKeystore(stored)
        }.getOrNull() ?: return

        runCatching {
            val root = JSONObject(raw)
            val arr = root.optJSONArray("profiles") ?: JSONArray()
            val list = (0 until arr.length()).map { i -> parseProfile(arr.getJSONObject(i)) }
            val activeId = root.optString("activeProfileId").takeIf { it.isNotBlank() }
            val completed = root.optBoolean("hasCompletedWelcome", list.isNotEmpty())
            val active = list.firstOrNull { it.id == activeId }
            _profiles.value = list
            _activeProfile.value = active
            _hasCompletedWelcome.value = completed
            _isLocked.value = active?.hasPin == true
        }
    }

    private fun persistIndex() {
        val root = JSONObject().apply {
            put("activeProfileId", _activeProfile.value?.id.orEmpty())
            put("hasCompletedWelcome", _hasCompletedWelcome.value)
            put("profiles", JSONArray().apply {
                _profiles.value.forEach { put(serializeProfile(it)) }
            })
        }
        val encrypted = LocalAccountCrypto.encryptWithKeystore(root.toString())
        accountsIndexFile.writeText(encrypted)
    }

    suspend fun createProfile(
        name: String,
        emailLabel: String = "",
        photoSourceUri: Uri? = null,
        pin: String? = null,
        biometricEnabled: Boolean = false
    ): LocalProfile = withContext(Dispatchers.IO) {
        _activeProfile.value?.let { current ->
            saveCurrentStateToProfile(current.id)
        }
        val id = UUID.randomUUID().toString()
        val copiedPhotoPath = photoSourceUri?.let { copyUriToAvatarFile(id, it) }
        val pinPair = pin?.takeIf { it.length == 4 || it.length == 6 }?.let {
            LocalAccountCrypto.hashPin(it)
        }
        val profile = LocalProfile(
            id = id,
            name = name.trim().ifBlank { "Listener" },
            emailLabel = emailLabel.trim(),
            photoPath = copiedPhotoPath,
            pinSaltBase64 = pinPair?.first,
            pinHashBase64 = pinPair?.second,
            biometricEnabled = biometricEnabled && pinPair != null,
            isGuest = false
        )
        // Fresh isolated data for the new profile if switching from an existing profile
        if (_activeProfile.value != null) {
            clearLiveProfileData()
        }
        _profiles.value = _profiles.value + profile
        _activeProfile.value = profile
        _hasCompletedWelcome.value = true
        _isLocked.value = false
        saveCurrentStateToProfile(profile.id)
        persistIndex()
        profile
    }

    suspend fun continueAsGuest(): LocalProfile = withContext(Dispatchers.IO) {
        val existingGuest = _profiles.value.firstOrNull { it.isGuest }
        if (existingGuest != null) {
            switchToProfile(existingGuest.id)
            return@withContext existingGuest
        }
        _activeProfile.value?.let { saveCurrentStateToProfile(it.id) }
        val guest = LocalProfile(
            id = "guest",
            name = "Guest",
            isGuest = true
        )
        _profiles.value = _profiles.value + guest
        _activeProfile.value = guest
        _hasCompletedWelcome.value = true
        _isLocked.value = false
        saveCurrentStateToProfile(guest.id)
        persistIndex()
        guest
    }

    suspend fun switchToProfile(profileId: String) = withContext(Dispatchers.IO) {
        val target = _profiles.value.firstOrNull { it.id == profileId } ?: return@withContext
        val current = _activeProfile.value
        if (current != null && current.id != target.id) {
            saveCurrentStateToProfile(current.id)
            restoreProfileState(target.id)
        } else if (current == null) {
            restoreProfileState(target.id)
        }
        _activeProfile.value = target
        _hasCompletedWelcome.value = true
        _isLocked.value = target.hasPin
        persistIndex()
    }

    fun unlockWithPin(pin: String): Boolean {
        val current = _activeProfile.value ?: return false
        val salt = current.pinSaltBase64 ?: return true
        val hash = current.pinHashBase64 ?: return true
        val ok = LocalAccountCrypto.verifyPin(pin, salt, hash)
        if (ok) {
            _isLocked.value = false
        }
        return ok
    }

    fun unlockWithBiometric() {
        _isLocked.value = false
    }

    suspend fun updateProfile(
        profileId: String,
        name: String,
        emailLabel: String,
        newPhotoUri: Uri?
    ) = withContext(Dispatchers.IO) {
        val existing = _profiles.value.firstOrNull { it.id == profileId } ?: return@withContext
        val updatedPhotoPath = if (newPhotoUri != null) {
            copyUriToAvatarFile(profileId, newPhotoUri) ?: existing.photoPath
        } else {
            existing.photoPath
        }
        val updated = existing.copy(
            name = name.trim().ifBlank { existing.name },
            emailLabel = emailLabel.trim(),
            photoPath = updatedPhotoPath
        )
        _profiles.value = _profiles.value.map { if (it.id == profileId) updated else it }
        if (_activeProfile.value?.id == profileId) {
            _activeProfile.value = updated
        }
        persistIndex()
    }

    suspend fun updatePinAndBiometric(
        profileId: String,
        newPin: String?,
        biometricEnabled: Boolean
    ) = withContext(Dispatchers.IO) {
        val existing = _profiles.value.firstOrNull { it.id == profileId } ?: return@withContext
        val pinPair = newPin?.takeIf { it.length == 4 || it.length == 6 }?.let {
            LocalAccountCrypto.hashPin(it)
        }
        val updated = existing.copy(
            pinSaltBase64 = pinPair?.first,
            pinHashBase64 = pinPair?.second,
            biometricEnabled = biometricEnabled && pinPair != null
        )
        _profiles.value = _profiles.value.map { if (it.id == profileId) updated else it }
        if (_activeProfile.value?.id == profileId) {
            _activeProfile.value = updated
        }
        persistIndex()
    }

    suspend fun signOut() = withContext(Dispatchers.IO) {
        _activeProfile.value?.let { saveCurrentStateToProfile(it.id) }
        _isLocked.value = true
    }

    suspend fun deleteProfile(profileId: String) = withContext(Dispatchers.IO) {
        val remaining = _profiles.value.filterNot { it.id == profileId }
        runCatching { profileDataFile(profileId).delete() }
        runCatching { profileAvatarFile(profileId).delete() }
        _profiles.value = remaining
        if (_activeProfile.value?.id == profileId) {
            clearLiveProfileData()
            val next = remaining.firstOrNull()
            _activeProfile.value = next
            if (next != null) {
                restoreProfileState(next.id)
                _isLocked.value = next.hasPin
            } else {
                _hasCompletedWelcome.value = false
                _isLocked.value = false
            }
        }
        persistIndex()
    }

    suspend fun exportProfileBackup(profileId: String, destinationUri: Uri): Result<Unit> = withContext(Dispatchers.IO) {
        runCatching {
            val profile = _profiles.value.firstOrNull { it.id == profileId }
                ?: error("Profile not found")
            if (_activeProfile.value?.id == profileId) {
                saveCurrentStateToProfile(profileId)
            }
            val dataJson = profileDataFile(profileId).takeIf { it.exists() }?.readText() ?: "{}"
            val out = context.contentResolver.openOutputStream(destinationUri)
                ?: error("Unable to open backup destination")
            ZipOutputStream(out).use { zip ->
                zip.putNextEntry(ZipEntry("profile.json"))
                zip.write(serializeProfile(profile.copy(pinSaltBase64 = null, pinHashBase64 = null, biometricEnabled = false)).toString().toByteArray())
                zip.closeEntry()

                zip.putNextEntry(ZipEntry("data.json"))
                zip.write(dataJson.toByteArray())
                zip.closeEntry()

                val avatar = profile.photoPath?.let { File(it) }?.takeIf { it.exists() }
                if (avatar != null) {
                    zip.putNextEntry(ZipEntry("avatar.jpg"))
                    zip.write(avatar.readBytes())
                    zip.closeEntry()
                }
            }
        }
    }

    suspend fun importProfileBackup(sourceUri: Uri): Result<LocalProfile> = withContext(Dispatchers.IO) {
        runCatching {
            var profileJson: String? = null
            var dataJson: String? = null
            var avatarBytes: ByteArray? = null

            val input = context.contentResolver.openInputStream(sourceUri)
                ?: error("Unable to open backup file")
            ZipInputStream(input).use { zip ->
                var entry = zip.nextEntry
                while (entry != null) {
                    when (entry.name) {
                        "profile.json" -> profileJson = zip.readBytes().toString(Charsets.UTF_8)
                        "data.json" -> dataJson = zip.readBytes().toString(Charsets.UTF_8)
                        "avatar.jpg" -> avatarBytes = zip.readBytes()
                    }
                    zip.closeEntry()
                    entry = zip.nextEntry
                }
            }

            val parsed = parseProfile(JSONObject(profileJson ?: error("Missing profile.json in backup")))
            val newId = UUID.randomUUID().toString()
            val avatarPath = avatarBytes?.let { bytes ->
                val dest = profileAvatarFile(newId)
                dest.writeBytes(bytes)
                dest.absolutePath
            }
            val restoredProfile = parsed.copy(
                id = newId,
                photoPath = avatarPath,
                isGuest = false
            )
            profileDataFile(newId).writeText(dataJson ?: "{}")
            _activeProfile.value?.let { saveCurrentStateToProfile(it.id) }
            _profiles.value = _profiles.value + restoredProfile
            restoreProfileState(newId)
            _activeProfile.value = restoredProfile
            _hasCompletedWelcome.value = true
            _isLocked.value = false
            persistIndex()
            restoredProfile
        }
    }

    private suspend fun saveCurrentStateToProfile(profileId: String) {
        val snapshot = preferencesManager.getLastPlaybackSnapshot()
        val root = JSONObject().apply {
            put("themeMode", preferencesManager.themeMode.first().name)
            put("artworkStyle", preferencesManager.artworkStyle.first().name)
            put("librarySort", preferencesManager.librarySort.first().name)
            put("libraryRows", preferencesManager.libraryRowsConfig.first().joinToString(",") { "${it.type.name}:${it.isVisible}" })
            put("playbackSpeed", preferencesManager.playbackSpeed.first().toDouble())
            put("autoplay", preferencesManager.autoplayEnabled.first())
            put("minDurationSec", preferencesManager.minTrackDurationSec.first())
            put("crossfadeSec", preferencesManager.crossfadeSeconds.first())
            put("soundCheck", preferencesManager.soundCheckEnabled.first())
            put("excludedFolders", JSONArray(preferencesManager.excludedFolderPaths.first().toList()))
            put("lastSongId", snapshot.songId.orEmpty())
            put("lastPositionMs", snapshot.positionMs)
            put("lastQueueIds", JSONArray(snapshot.queueIds))

            put("favorites", JSONArray().apply {
                favoritesDao.getAll().forEach { fav ->
                    put(JSONObject().apply {
                        put("songId", fav.songId)
                        put("title", fav.title)
                        put("artist", fav.artist)
                        put("artistId", fav.artistId)
                        put("album", fav.album)
                        put("albumId", fav.albumId)
                        put("durationSeconds", fav.durationSeconds)
                        put("artworkUrl", fav.artworkUrl.orEmpty())
                        put("contentUri", fav.contentUri)
                        put("folderName", fav.folderName)
                        put("genre", fav.genre)
                        put("sizeBytes", fav.sizeBytes)
                        put("addedAtMs", fav.addedAtMs)
                    })
                }
            })

            put("recents", JSONArray().apply {
                recentSongsDao.getAll().forEach { rec ->
                    put(JSONObject().apply {
                        put("songId", rec.songId)
                        put("title", rec.title)
                        put("artist", rec.artist)
                        put("artistId", rec.artistId)
                        put("album", rec.album)
                        put("albumId", rec.albumId)
                        put("durationSeconds", rec.durationSeconds)
                        put("artworkUrl", rec.artworkUrl.orEmpty())
                        put("contentUri", rec.contentUri)
                        put("folderName", rec.folderName)
                        put("genre", rec.genre)
                        put("sizeBytes", rec.sizeBytes)
                        put("playedAtMs", rec.playedAtMs)
                        put("playCount", rec.playCount)
                    })
                }
            })

            put("playlists", JSONArray().apply {
                playlistDao.getAllPlaylists().forEach { pl ->
                    put(JSONObject().apply {
                        put("playlistId", pl.playlistId)
                        put("title", pl.title)
                        put("subtitle", pl.subtitle)
                        put("artworkUrl", pl.artworkUrl.orEmpty())
                        put("createdAtMs", pl.createdAtMs)
                    })
                }
            })

            put("playlistSongs", JSONArray().apply {
                playlistDao.getAllPlaylistSongs().forEach { ps ->
                    put(JSONObject().apply {
                        put("playlistId", ps.playlistId)
                        put("songId", ps.songId)
                        put("title", ps.title)
                        put("artist", ps.artist)
                        put("artistId", ps.artistId)
                        put("album", ps.album)
                        put("albumId", ps.albumId)
                        put("durationSeconds", ps.durationSeconds)
                        put("artworkUrl", ps.artworkUrl.orEmpty())
                        put("contentUri", ps.contentUri)
                        put("folderName", ps.folderName)
                        put("genre", ps.genre)
                        put("sizeBytes", ps.sizeBytes)
                        put("addedAtMs", ps.addedAtMs)
                    })
                }
            })

            put("savedAlbums", JSONArray().apply {
                savedAlbumDao.getAll().forEach { sa ->
                    put(JSONObject().apply {
                        put("albumId", sa.albumId)
                        put("title", sa.title)
                        put("artist", sa.artist)
                        put("artistId", sa.artistId)
                        put("artworkUrl", sa.artworkUrl.orEmpty())
                        put("releaseYear", sa.releaseYear)
                        put("savedAtMs", sa.savedAtMs)
                    })
                }
            })

            put("searchHistory", JSONArray().apply {
                searchHistoryDao.getAll().forEach { sh ->
                    put(JSONObject().apply {
                        put("query", sh.query)
                        put("searchedAtMs", sh.searchedAtMs)
                    })
                }
            })

            put("pinnedSongs", JSONArray().apply {
                pinnedSongsDao.getAll().forEach { ps ->
                    put(JSONObject().apply {
                        put("songId", ps.songId)
                        put("title", ps.title)
                        put("artist", ps.artist)
                        put("artistId", ps.artistId)
                        put("album", ps.album)
                        put("albumId", ps.albumId)
                        put("durationSeconds", ps.durationSeconds)
                        put("artworkUrl", ps.artworkUrl.orEmpty())
                        put("contentUri", ps.contentUri)
                        put("folderName", ps.folderName)
                        put("genre", ps.genre)
                        put("sizeBytes", ps.sizeBytes)
                        put("pinnedAtMs", ps.pinnedAtMs)
                    })
                }
            })
        }
        profileDataFile(profileId).writeText(root.toString())
    }

    private suspend fun clearLiveProfileData() {
        favoritesDao.clearAll()
        recentSongsDao.clearAll()
        playlistDao.clearAllPlaylistSongs()
        playlistDao.clearAllPlaylists()
        savedAlbumDao.clearAll()
        searchHistoryDao.clearAll()
        pinnedSongsDao.clearAll()
        preferencesManager.saveLastPlaybackSnapshot(null, 0L, emptyList())
    }

    private suspend fun restoreProfileState(profileId: String) {
        clearLiveProfileData()
        val file = profileDataFile(profileId)
        if (!file.exists()) return
        val root = runCatching { JSONObject(file.readText()) }.getOrNull() ?: return

        runCatching {
            preferencesManager.setThemeMode(ThemeMode.valueOf(root.optString("themeMode", ThemeMode.DARK.name)))
            preferencesManager.setArtworkStyle(ArtworkStyle.valueOf(root.optString("artworkStyle", ArtworkStyle.ROUNDED.name)))
            preferencesManager.setLibrarySort(LibrarySortOption.valueOf(root.optString("librarySort", LibrarySortOption.TITLE_ASC.name)))
            val rowsRaw = root.optString("libraryRows")
            if (rowsRaw.isNotBlank()) {
                val parsedRows = rowsRaw.split(",").mapNotNull { entry ->
                    val parts = entry.split(":")
                    val t = runCatching { LibraryRowType.valueOf(parts.first()) }.getOrNull() ?: return@mapNotNull null
                    LibraryRowConfig(t, parts.getOrNull(1)?.toBooleanStrictOrNull() ?: true)
                }
                if (parsedRows.isNotEmpty()) preferencesManager.setLibraryRowsConfig(parsedRows)
            }
            preferencesManager.setPlaybackSpeed(root.optDouble("playbackSpeed", 1.0).toFloat())
            preferencesManager.setAutoplayEnabled(root.optBoolean("autoplay", true))
            preferencesManager.setMinTrackDurationSec(root.optInt("minDurationSec", 15))
            preferencesManager.setCrossfadeSeconds(root.optInt("crossfadeSec", 0))
            preferencesManager.setSoundCheckEnabled(root.optBoolean("soundCheck", false))

            val excludedArr = root.optJSONArray("excludedFolders") ?: JSONArray()
            val excludedSet = (0 until excludedArr.length()).map { excludedArr.getString(it) }.toSet()
            preferencesManager.excludedFolderPaths.first().forEach { oldPath ->
                if (oldPath !in excludedSet) preferencesManager.toggleFolderExclusion(oldPath, included = true)
            }
            excludedSet.forEach { path ->
                preferencesManager.toggleFolderExclusion(path, included = false)
            }

            val qArr = root.optJSONArray("lastQueueIds") ?: JSONArray()
            val qList = (0 until qArr.length()).map { qArr.getString(it) }
            preferencesManager.saveLastPlaybackSnapshot(
                songId = root.optString("lastSongId").takeIf { it.isNotBlank() },
                positionMs = root.optLong("lastPositionMs", 0L),
                queueIds = qList
            )
        }

        val favArr = root.optJSONArray("favorites") ?: JSONArray()
        for (i in 0 until favArr.length()) {
            val o = favArr.getJSONObject(i)
            favoritesDao.upsert(
                FavoriteSongEntity(
                    songId = o.getString("songId"),
                    title = o.getString("title"),
                    artist = o.getString("artist"),
                    artistId = o.optString("artistId"),
                    album = o.optString("album"),
                    albumId = o.optString("albumId"),
                    durationSeconds = o.optInt("durationSeconds"),
                    artworkUrl = o.optString("artworkUrl").takeIf { it.isNotBlank() },
                    contentUri = o.optString("contentUri"),
                    folderName = o.optString("folderName"),
                    genre = o.optString("genre"),
                    sizeBytes = o.optLong("sizeBytes"),
                    addedAtMs = o.optLong("addedAtMs")
                )
            )
        }

        val pinnedArr = root.optJSONArray("pinnedSongs") ?: JSONArray()
        for (i in 0 until pinnedArr.length()) {
            val o = pinnedArr.getJSONObject(i)
            pinnedSongsDao.upsert(
                PinnedSongEntity(
                    songId = o.getString("songId"),
                    title = o.getString("title"),
                    artist = o.getString("artist"),
                    artistId = o.optString("artistId"),
                    album = o.optString("album"),
                    albumId = o.optString("albumId"),
                    durationSeconds = o.optInt("durationSeconds"),
                    artworkUrl = o.optString("artworkUrl").takeIf { it.isNotBlank() },
                    contentUri = o.optString("contentUri"),
                    folderName = o.optString("folderName"),
                    genre = o.optString("genre"),
                    sizeBytes = o.optLong("sizeBytes"),
                    pinnedAtMs = o.optLong("pinnedAtMs")
                )
            )
        }

        val recArr = root.optJSONArray("recents") ?: JSONArray()
        for (i in 0 until recArr.length()) {
            val o = recArr.getJSONObject(i)
            recentSongsDao.upsert(
                RecentSongEntity(
                    songId = o.getString("songId"),
                    title = o.getString("title"),
                    artist = o.getString("artist"),
                    artistId = o.optString("artistId"),
                    album = o.optString("album"),
                    albumId = o.optString("albumId"),
                    durationSeconds = o.optInt("durationSeconds"),
                    artworkUrl = o.optString("artworkUrl").takeIf { it.isNotBlank() },
                    contentUri = o.optString("contentUri"),
                    folderName = o.optString("folderName"),
                    genre = o.optString("genre"),
                    sizeBytes = o.optLong("sizeBytes"),
                    playedAtMs = o.optLong("playedAtMs"),
                    playCount = o.optInt("playCount", 1)
                )
            )
        }

        val plArr = root.optJSONArray("playlists") ?: JSONArray()
        for (i in 0 until plArr.length()) {
            val o = plArr.getJSONObject(i)
            playlistDao.insertPlaylist(
                PlaylistEntity(
                    playlistId = o.getString("playlistId"),
                    title = o.getString("title"),
                    subtitle = o.optString("subtitle"),
                    artworkUrl = o.optString("artworkUrl").takeIf { it.isNotBlank() },
                    createdAtMs = o.optLong("createdAtMs")
                )
            )
        }

        val psArr = root.optJSONArray("playlistSongs") ?: JSONArray()
        for (i in 0 until psArr.length()) {
            val o = psArr.getJSONObject(i)
            playlistDao.addSongToPlaylist(
                PlaylistSongEntity(
                    playlistId = o.getString("playlistId"),
                    songId = o.getString("songId"),
                    title = o.getString("title"),
                    artist = o.getString("artist"),
                    artistId = o.optString("artistId"),
                    album = o.optString("album"),
                    albumId = o.optString("albumId"),
                    durationSeconds = o.optInt("durationSeconds"),
                    artworkUrl = o.optString("artworkUrl").takeIf { it.isNotBlank() },
                    contentUri = o.optString("contentUri"),
                    folderName = o.optString("folderName"),
                    genre = o.optString("genre"),
                    sizeBytes = o.optLong("sizeBytes"),
                    addedAtMs = o.optLong("addedAtMs")
                )
            )
        }

        val saArr = root.optJSONArray("savedAlbums") ?: JSONArray()
        for (i in 0 until saArr.length()) {
            val o = saArr.getJSONObject(i)
            savedAlbumDao.upsert(
                SavedAlbumEntity(
                    albumId = o.getString("albumId"),
                    title = o.getString("title"),
                    artist = o.getString("artist"),
                    artistId = o.optString("artistId"),
                    artworkUrl = o.optString("artworkUrl").takeIf { it.isNotBlank() },
                    releaseYear = o.optString("releaseYear"),
                    savedAtMs = o.optLong("savedAtMs")
                )
            )
        }

        val shArr = root.optJSONArray("searchHistory") ?: JSONArray()
        for (i in 0 until shArr.length()) {
            val o = shArr.getJSONObject(i)
            searchHistoryDao.insert(
                SearchHistoryEntity(
                    query = o.getString("query"),
                    searchedAtMs = o.optLong("searchedAtMs")
                )
            )
        }
    }

    private fun copyUriToAvatarFile(profileId: String, sourceUri: Uri): String? {
        return runCatching {
            val dest = profileAvatarFile(profileId)
            context.contentResolver.openInputStream(sourceUri)?.use { input ->
                dest.outputStream().use { output -> input.copyTo(output) }
            } ?: return null
            dest.absolutePath
        }.getOrNull()
    }

    private fun serializeProfile(profile: LocalProfile): JSONObject = JSONObject().apply {
        put("id", profile.id)
        put("name", profile.name)
        put("emailLabel", profile.emailLabel)
        put("photoPath", profile.photoPath.orEmpty())
        put("pinSaltBase64", profile.pinSaltBase64.orEmpty())
        put("pinHashBase64", profile.pinHashBase64.orEmpty())
        put("biometricEnabled", profile.biometricEnabled)
        put("isGuest", profile.isGuest)
        put("createdAtMs", profile.createdAtMs)
    }

    private fun parseProfile(obj: JSONObject): LocalProfile = LocalProfile(
        id = obj.getString("id"),
        name = obj.getString("name"),
        emailLabel = obj.optString("emailLabel"),
        photoPath = obj.optString("photoPath").takeIf { it.isNotBlank() },
        pinSaltBase64 = obj.optString("pinSaltBase64").takeIf { it.isNotBlank() },
        pinHashBase64 = obj.optString("pinHashBase64").takeIf { it.isNotBlank() },
        biometricEnabled = obj.optBoolean("biometricEnabled", false),
        isGuest = obj.optBoolean("isGuest", false),
        createdAtMs = obj.optLong("createdAtMs", System.currentTimeMillis())
    )
}
