package com.vyra.music.ui.components

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.PushPin
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.PushPin
import androidx.compose.material.icons.automirrored.rounded.PlaylistAdd
import androidx.compose.material.icons.automirrored.rounded.PlaylistPlay
import androidx.compose.material.icons.automirrored.rounded.QueueMusic
import androidx.compose.material.icons.rounded.Album
import androidx.compose.material.icons.rounded.Bedtime
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.Speed
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.vyra.music.R
import com.vyra.music.core.model.Playlist
import com.vyra.music.core.model.Song
import com.vyra.music.theme.VyraTheme
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

private enum class SongSheetMode {
    ACTIONS,
    PLAYLIST_PICKER,
    SONG_INFO,
    EDIT_TAGS
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SongOptionsBottomSheet(
    song: Song,
    isFavorite: Boolean,
    isPinned: Boolean = false,
    startInPlaylistPicker: Boolean = false,
    userPlaylists: List<Playlist>,
    onDismiss: () -> Unit,
    onPlayNow: () -> Unit,
    onPlayNext: (() -> Unit)? = null,
    onAddToQueue: () -> Unit,
    onToggleFavorite: () -> Unit,
    onTogglePin: (() -> Unit)? = null,
    onDeleteSong: (() -> Unit)? = null,
    onAddToPlaylist: (Playlist) -> Unit,
    onCreateAndAddToPlaylist: (String) -> Unit,
    onViewArtist: (() -> Unit)?,
    onViewAlbum: (() -> Unit)?,
    onOpenSleepTimer: (() -> Unit)? = null,
    onOpenPlaybackSpeed: (() -> Unit)? = null,
    onUpdateTags: ((title: String, artist: String, album: String, albumArtist: String, genre: String, composer: String, year: Int) -> Unit)? = null
) {
    val context = LocalContext.current
    val colors = VyraTheme.colors
    var sheetMode by remember(startInPlaylistPicker) {
        mutableStateOf(if (startInPlaylistPicker) SongSheetMode.PLAYLIST_PICKER else SongSheetMode.ACTIONS)
    }
    var showDeleteConfirm by remember { mutableStateOf(false) }
    var newPlaylistName by remember { mutableStateOf("") }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        containerColor = colors.surface,
        shape = VyraTheme.shapes.topSheet
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .verticalScroll(rememberScrollState())
                .padding(bottom = 24.dp)
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 24.dp, vertical = 8.dp)
            ) {
                VyraArtworkImage(
                    imageUrl = song.artworkUrl,
                    fallbackRes = song.fallbackArtworkRes ?: R.drawable.cover_midnight,
                    contentDescription = song.title,
                    shape = VyraTheme.shapes.listArtwork,
                    modifier = Modifier.size(52.dp)
                )
                Spacer(modifier = Modifier.width(14.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = song.title,
                        style = VyraTheme.typography.songTitle,
                        color = colors.textPrimary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Text(
                        text = song.artist,
                        style = VyraTheme.typography.songSubtitle,
                        color = colors.textSecondary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
            }

            Spacer(modifier = Modifier.height(10.dp))
            HorizontalDivider(color = colors.divider)
            Spacer(modifier = Modifier.height(6.dp))

            when (sheetMode) {
                SongSheetMode.ACTIONS -> {
                    SheetActionItem(
                        icon = Icons.Rounded.PlayArrow,
                        label = "Play now",
                        onClick = {
                            onPlayNow()
                            onDismiss()
                        }
                    )
                    if (onPlayNext != null) {
                        SheetActionItem(
                            icon = Icons.AutoMirrored.Rounded.PlaylistPlay,
                            label = "Play next",
                            onClick = {
                                onPlayNext()
                                onDismiss()
                            }
                        )
                    }
                    SheetActionItem(
                        icon = Icons.AutoMirrored.Rounded.QueueMusic,
                        label = "Add to queue",
                        onClick = {
                            onAddToQueue()
                            onDismiss()
                        }
                    )
                    SheetActionItem(
                        icon = if (isFavorite) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder,
                        label = if (isFavorite) "Remove from favorites" else "Save to favorites",
                        iconTint = if (isFavorite) colors.primary else colors.textPrimary,
                        onClick = {
                            onToggleFavorite()
                            onDismiss()
                        }
                    )
                    if (onTogglePin != null) {
                        SheetActionItem(
                            icon = if (isPinned) Icons.Rounded.PushPin else Icons.Outlined.PushPin,
                            label = if (isPinned) "Unpin from Home" else "Pin to Home",
                            iconTint = if (isPinned) colors.primary else colors.textPrimary,
                            onClick = {
                                onTogglePin()
                                onDismiss()
                            }
                        )
                    }
                    SheetActionItem(
                        icon = Icons.AutoMirrored.Rounded.PlaylistAdd,
                        label = "Add to playlist",
                        onClick = { sheetMode = SongSheetMode.PLAYLIST_PICKER }
                    )
                    if (onViewArtist != null) {
                        SheetActionItem(
                            icon = Icons.Rounded.Person,
                            label = "Go to artist",
                            onClick = {
                                onDismiss()
                                onViewArtist()
                            }
                        )
                    }
                    if (onViewAlbum != null) {
                        SheetActionItem(
                            icon = Icons.Rounded.Album,
                            label = "Go to album",
                            onClick = {
                                onDismiss()
                                onViewAlbum()
                            }
                        )
                    }
                    SheetActionItem(
                        icon = Icons.Rounded.Info,
                        label = "Song info",
                        onClick = { sheetMode = SongSheetMode.SONG_INFO }
                    )
                    if (onUpdateTags != null) {
                        SheetActionItem(
                            icon = Icons.Rounded.Edit,
                            label = "Edit tags",
                            onClick = { sheetMode = SongSheetMode.EDIT_TAGS }
                        )
                    }
                    SheetActionItem(
                        icon = Icons.Rounded.Share,
                        label = "Share file",
                        onClick = {
                            shareSongIntent(context, song)
                            onDismiss()
                        }
                    )
                    if (onOpenSleepTimer != null) {
                        SheetActionItem(
                            icon = Icons.Rounded.Bedtime,
                            label = "Sleep timer",
                            onClick = {
                                onDismiss()
                                onOpenSleepTimer()
                            }
                        )
                    }
                    if (onOpenPlaybackSpeed != null) {
                        SheetActionItem(
                            icon = Icons.Rounded.Speed,
                            label = "Playback speed",
                            onClick = {
                                onDismiss()
                                onOpenPlaybackSpeed()
                            }
                        )
                    }
                    if (onDeleteSong != null) {
                        SheetActionItem(
                            icon = Icons.Rounded.DeleteOutline,
                            label = "Delete from library",
                            iconTint = colors.error,
                            labelColor = colors.error,
                            onClick = { showDeleteConfirm = true }
                        )
                    }
                }

                SongSheetMode.PLAYLIST_PICKER -> {
                    Column(modifier = Modifier.padding(horizontal = 24.dp, vertical = 8.dp)) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.SpaceBetween,
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Text(
                                text = "Add to Playlist",
                                style = VyraTheme.typography.sectionTitle,
                                color = colors.textPrimary
                            )
                            TextButton(onClick = { sheetMode = SongSheetMode.ACTIONS }) {
                                Text("Back", color = colors.primary)
                            }
                        }
                        Spacer(modifier = Modifier.height(8.dp))
                        userPlaylists.forEach { playlist ->
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(12.dp))
                                    .clickable {
                                        onAddToPlaylist(playlist)
                                        onDismiss()
                                    }
                                    .padding(vertical = 12.dp, horizontal = 8.dp)
                            ) {
                                Icon(
                                    imageVector = Icons.AutoMirrored.Rounded.QueueMusic,
                                    contentDescription = null,
                                    tint = colors.primary
                                )
                                Spacer(modifier = Modifier.width(12.dp))
                                Text(
                                    text = playlist.title,
                                    style = VyraTheme.typography.body,
                                    color = colors.textPrimary,
                                    modifier = Modifier.weight(1f)
                                )
                                Text(
                                    text = "${playlist.songs.size}",
                                    style = VyraTheme.typography.caption,
                                    color = colors.textSecondary
                                )
                            }
                        }
                        Spacer(modifier = Modifier.height(10.dp))
                        VyraTextField(
                            value = newPlaylistName,
                            onValueChange = { newPlaylistName = it },
                            placeholder = "Or create new playlist..."
                        )
                        Spacer(modifier = Modifier.height(12.dp))
                        VyraPrimaryButton(
                            text = "Create & Add",
                            enabled = newPlaylistName.isNotBlank(),
                            onClick = {
                                val trimmed = newPlaylistName.trim()
                                if (trimmed.isNotEmpty()) {
                                    onCreateAndAddToPlaylist(trimmed)
                                    onDismiss()
                                }
                            },
                            modifier = Modifier.fillMaxWidth()
                        )
                    }
                }

                SongSheetMode.SONG_INFO -> {
                    SongInfoSection(
                        song = song,
                        onBack = { sheetMode = SongSheetMode.ACTIONS }
                    )
                }

                SongSheetMode.EDIT_TAGS -> {
                    EditTagsSection(
                        song = song,
                        onCancel = { sheetMode = SongSheetMode.ACTIONS },
                        onSave = { title, artist, album, albumArtist, genre, composer, year ->
                            onUpdateTags?.invoke(title, artist, album, albumArtist, genre, composer, year)
                            onDismiss()
                        }
                    )
                }
            }
        }
    }

    if (showDeleteConfirm && onDeleteSong != null) {
        AlertDialog(
            onDismissRequest = { showDeleteConfirm = false },
            containerColor = colors.surface,
            title = {
                Text(
                    text = "Delete song?",
                    style = VyraTheme.typography.sectionTitle,
                    color = colors.textPrimary
                )
            },
            text = {
                Text(
                    text = "\"${song.title}\" will be removed from your local library.",
                    style = VyraTheme.typography.body,
                    color = colors.textSecondary
                )
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        showDeleteConfirm = false
                        onDeleteSong()
                        onDismiss()
                    }
                ) {
                    Text(
                        text = "Delete",
                        style = VyraTheme.typography.button,
                        color = colors.error
                    )
                }
            },
            dismissButton = {
                TextButton(onClick = { showDeleteConfirm = false }) {
                    Text(
                        text = "Cancel",
                        style = VyraTheme.typography.button,
                        color = colors.textSecondary
                    )
                }
            }
        )
    }
}

@Composable
private fun SongInfoSection(
    song: Song,
    onBack: () -> Unit
) {
    val colors = VyraTheme.colors
    Column(modifier = Modifier.padding(horizontal = 24.dp, vertical = 8.dp)) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
            modifier = Modifier.fillMaxWidth()
        ) {
            Text(
                text = "Song Info",
                style = VyraTheme.typography.sectionTitle,
                color = colors.textPrimary
            )
            TextButton(onClick = onBack) {
                Text("Back", color = colors.primary)
            }
        }
        Spacer(modifier = Modifier.height(8.dp))

        val dateAddedFormatted = remember(song.dateAddedSeconds) {
            if (song.dateAddedSeconds <= 0L) "Unknown"
            else SimpleDateFormat("MMM d, yyyy", Locale.getDefault())
                .format(Date(song.dateAddedSeconds * 1000L))
        }
        val fileSizeFormatted = remember(song.sizeBytes) {
            when {
                song.sizeBytes <= 0L -> "Unknown"
                song.sizeBytes >= 1_048_576L -> String.format(Locale.getDefault(), "%.1f MB", song.sizeBytes / 1_048_576.0)
                else -> "${(song.sizeBytes / 1024L).coerceAtLeast(1L)} KB"
            }
        }

        InfoRow("Title", song.title)
        InfoRow("Artist", song.artist)
        InfoRow("Album", song.album)
        if (song.albumArtist.isNotBlank()) InfoRow("Album Artist", song.albumArtist)
        if (song.genre.isNotBlank()) InfoRow("Genre", song.genre)
        if (song.composer.isNotBlank()) InfoRow("Composer", song.composer)
        if (song.year > 0) InfoRow("Year", song.year.toString())
        if (song.trackNumber > 0) InfoRow("Track", "Disc ${song.discNumber} • #${song.trackNumber}")
        InfoRow("Duration", song.formattedDuration)
        InfoRow("Format", song.mimeType.ifBlank { "Local Audio" })
        if (song.bitrateKbps > 0) InfoRow("Bitrate", "${song.bitrateKbps} kbps")
        if (song.sampleRateHz > 0) InfoRow("Sample Rate", "${song.sampleRateHz} Hz")
        InfoRow("File Size", fileSizeFormatted)
        InfoRow("Date Added", dateAddedFormatted)
        InfoRow("Play Count", song.playCount.toString())
        if (song.filePath.isNotBlank()) {
            InfoRow("Location", song.filePath)
        } else if (song.folderPath.isNotBlank()) {
            InfoRow("Folder", song.folderPath)
        }
    }
}

@Composable
private fun InfoRow(label: String, value: String) {
    val colors = VyraTheme.colors
    Row(
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.Top,
        modifier = Modifier
            .fillMaxWidth()
            .padding(vertical = 7.dp)
    ) {
        Text(
            text = label,
            style = VyraTheme.typography.songSubtitle,
            color = colors.textSecondary,
            modifier = Modifier.width(108.dp)
        )
        Text(
            text = value,
            style = VyraTheme.typography.songSubtitle.copy(fontWeight = FontWeight.Medium),
            color = colors.textPrimary,
            modifier = Modifier.weight(1f)
        )
    }
}

@Composable
private fun EditTagsSection(
    song: Song,
    onCancel: () -> Unit,
    onSave: (title: String, artist: String, album: String, albumArtist: String, genre: String, composer: String, year: Int) -> Unit
) {
    val colors = VyraTheme.colors
    var title by remember(song.id) { mutableStateOf(song.title) }
    var artist by remember(song.id) { mutableStateOf(song.artist) }
    var album by remember(song.id) { mutableStateOf(song.album) }
    var albumArtist by remember(song.id) { mutableStateOf(song.albumArtist) }
    var genre by remember(song.id) { mutableStateOf(song.genre) }
    var composer by remember(song.id) { mutableStateOf(song.composer) }
    var yearText by remember(song.id) { mutableStateOf(if (song.year > 0) song.year.toString() else "") }

    Column(modifier = Modifier.padding(horizontal = 24.dp, vertical = 8.dp)) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
            modifier = Modifier.fillMaxWidth()
        ) {
            Text(
                text = "Edit Tags",
                style = VyraTheme.typography.sectionTitle,
                color = colors.textPrimary
            )
            TextButton(onClick = onCancel) {
                Text("Cancel", color = colors.textSecondary)
            }
        }
        Spacer(modifier = Modifier.height(8.dp))

        TagField("Title", title) { title = it }
        TagField("Artist", artist) { artist = it }
        TagField("Album", album) { album = it }
        TagField("Album Artist", albumArtist) { albumArtist = it }
        TagField("Genre", genre) { genre = it }
        TagField("Composer", composer) { composer = it }
        TagField("Year", yearText) { yearText = it.filter { ch -> ch.isDigit() }.take(4) }

        Spacer(modifier = Modifier.height(14.dp))
        VyraPrimaryButton(
            text = "Save Tags",
            enabled = title.isNotBlank(),
            onClick = {
                onSave(
                    title,
                    artist,
                    album,
                    albumArtist,
                    genre,
                    composer,
                    yearText.toIntOrNull() ?: 0
                )
            },
            modifier = Modifier.fillMaxWidth()
        )
    }
}

@Composable
private fun TagField(
    label: String,
    value: String,
    onValueChange: (String) -> Unit
) {
    val colors = VyraTheme.colors
    Text(
        text = label,
        style = VyraTheme.typography.caption,
        color = colors.textSecondary,
        modifier = Modifier.padding(top = 8.dp, bottom = 4.dp)
    )
    VyraTextField(
        value = value,
        onValueChange = onValueChange,
        placeholder = label
    )
}

private fun shareSongIntent(context: Context, song: Song) {
    val audioUri = song.contentUri.takeIf { it.startsWith("content://") }?.let { Uri.parse(it) }
    val intent = if (audioUri != null) {
        Intent(Intent.ACTION_SEND).apply {
            type = song.mimeType.ifBlank { "audio/*" }
            putExtra(Intent.EXTRA_STREAM, audioUri)
            putExtra(Intent.EXTRA_SUBJECT, "${song.title} — ${song.artist}")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
    } else {
        Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_SUBJECT, "${song.title} — ${song.artist}")
            putExtra(Intent.EXTRA_TEXT, "${song.title} — ${song.artist} (${song.album})")
        }
    }
    runCatching {
        context.startActivity(Intent.createChooser(intent, "Share Audio File"))
    }
}

@Composable
private fun SheetActionItem(
    icon: ImageVector,
    label: String,
    iconTint: Color = VyraTheme.colors.textPrimary,
    labelColor: Color = VyraTheme.colors.textPrimary,
    onClick: () -> Unit
) {
    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
            .padding(horizontal = 24.dp, vertical = 14.dp)
    ) {
        Icon(
            imageVector = icon,
            contentDescription = null,
            tint = iconTint,
            modifier = Modifier.size(22.dp)
        )
        Spacer(modifier = Modifier.width(16.dp))
        Text(
            text = label,
            style = VyraTheme.typography.body,
            color = labelColor
        )
    }
}
