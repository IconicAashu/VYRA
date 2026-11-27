package com.vyra.music.ui.screens.settings

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.CloudDownload
import androidx.compose.material.icons.outlined.ColorLens
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material.icons.outlined.FolderOpen
import androidx.compose.material.icons.outlined.GraphicEq
import androidx.compose.material.icons.outlined.Image
import androidx.compose.material.icons.outlined.Info
import androidx.compose.material.icons.outlined.Palette
import androidx.compose.material.icons.outlined.PersonOutline
import androidx.compose.material.icons.outlined.Sync
import androidx.compose.material.icons.outlined.WavingHand
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.vyra.music.core.model.ArtworkStyle
import com.vyra.music.core.model.PlaybackUiState
import com.vyra.music.theme.AccentColorPreset
import com.vyra.music.theme.ThemeMode
import com.vyra.music.theme.VyraTheme
import com.vyra.music.ui.components.MiniPlayerBar
import com.vyra.music.ui.components.VyraTopBar

@Composable
fun SettingsScreen(
    themeMode: ThemeMode,
    accentPreset: AccentColorPreset = AccentColorPreset.VIOLET,
    artworkStyle: ArtworkStyle,
    lyricsSyncEnabled: Boolean = true,
    onlineLyricsSearchEnabled: Boolean = true,
    showWelcomeOnLaunch: Boolean = false,
    playbackState: PlaybackUiState,
    onBackClick: (() -> Unit)?,
    onOpenAppearance: () -> Unit = {},
    onOpenAccentColor: () -> Unit = {},
    onOpenArtworkStyle: () -> Unit = {},
    onLyricsSyncChange: (Boolean) -> Unit = {},
    onOnlineLyricsSearchChange: (Boolean) -> Unit = {},
    onOpenPlaybackLyrics: () -> Unit = {},
    onShowWelcomeChange: (Boolean) -> Unit = {},
    onOpenAppExperience: () -> Unit = {},
    onOpenAboutDeveloper: () -> Unit = {},
    onOpenSupportVyra: () -> Unit = {},
    onOpenAboutApp: () -> Unit = {},
    onOpenCheckUpdates: () -> Unit = {},
    onMiniPlayerClick: () -> Unit = {},
    onMiniPlayerPlayPause: () -> Unit = {},
    modifier: Modifier = Modifier,
    showInlineMiniPlayer: Boolean = true,
    bottomClearance: Dp? = null
) {
    val context = LocalContext.current
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    val navBarBottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    val resolvedBottomPadding = (bottomClearance ?: if (playbackState.currentSong != null) 110.dp else 32.dp) + navBarBottom
    val versionInfo = remember(context) { getInstalledAppVersionInfo(context) }

    val themeLabel = when (themeMode) {
        ThemeMode.SYSTEM -> "System Default"
        ThemeMode.LIGHT -> "Light Mode"
        ThemeMode.DARK -> "Dark Mode"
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
                Spacer(modifier = Modifier.statusBarsPadding().height(spacing.sm))
            }

            LazyColumn(
                contentPadding = PaddingValues(
                    start = spacing.screenHorizontal,
                    end = spacing.screenHorizontal,
                    bottom = resolvedBottomPadding
                ),
                verticalArrangement = Arrangement.spacedBy(spacing.md),
                modifier = Modifier.fillMaxSize()
            ) {
                item(key = "settings_title") {
                    Text(
                        text = "Settings",
                        style = typography.heroTitle,
                        color = colors.textPrimary
                    )
                }

                // ── Personalization ──────────────────────────────────────────
                item(key = "section_personalization") {
                    SettingsSection(heading = "PERSONALIZATION") {
                        SettingsActionRow(
                            icon = Icons.Outlined.Palette,
                            title = "Appearance",
                            subtitle = themeLabel,
                            onClick = onOpenAppearance
                        )
                        SettingsRowDivider()
                        SettingsActionRow(
                            icon = Icons.Outlined.ColorLens,
                            title = "Accent Color",
                            subtitle = accentPreset.label,
                            onClick = onOpenAccentColor,
                            trailingBadge = {
                                val swatchColor = if (colors.isDark) accentPreset.darkAccent else accentPreset.lightAccent
                                Box(
                                    modifier = Modifier
                                        .size(16.dp)
                                        .clip(CircleShape)
                                        .background(swatchColor)
                                )
                            }
                        )
                        SettingsRowDivider()
                        SettingsActionRow(
                            icon = Icons.Outlined.Image,
                            title = "Artwork Style",
                            subtitle = artworkStyle.title,
                            onClick = onOpenArtworkStyle
                        )
                    }
                }

                // ── Playback & Lyrics ────────────────────────────────────────
                item(key = "section_playback_lyrics") {
                    SettingsSection(heading = "PLAYBACK & LYRICS") {
                        SettingsSwitchRow(
                            icon = Icons.Outlined.Sync,
                            title = "Lyrics Synchronization",
                            subtitle = "Auto-scroll & highlight timestamped lyrics",
                            checked = lyricsSyncEnabled,
                            onCheckedChange = onLyricsSyncChange
                        )
                        SettingsRowDivider()
                        SettingsSwitchRow(
                            icon = Icons.Outlined.CloudDownload,
                            title = "Online Lyrics Search",
                            subtitle = "Search LRCLIB when local lyrics are missing",
                            checked = onlineLyricsSearchEnabled,
                            onCheckedChange = onOnlineLyricsSearchChange
                        )
                        SettingsRowDivider()
                        SettingsActionRow(
                            icon = Icons.Outlined.GraphicEq,
                            title = "Audio, Equalizer & Lyrics Cache",
                            subtitle = "EQ, sleep timer, crossfade, autoplay & lyrics cache",
                            onClick = onOpenPlaybackLyrics
                        )
                    }
                }

                // ── App Experience ───────────────────────────────────────────
                item(key = "section_app_experience") {
                    SettingsSection(heading = "APP EXPERIENCE") {
                        SettingsSwitchRow(
                            icon = Icons.Outlined.WavingHand,
                            title = "App Opening Welcome",
                            subtitle = if (showWelcomeOnLaunch) "Shown on next launch" else "Skipped on launch",
                            checked = showWelcomeOnLaunch,
                            onCheckedChange = onShowWelcomeChange
                        )
                        SettingsRowDivider()
                        SettingsActionRow(
                            icon = Icons.Outlined.FolderOpen,
                            title = "Library, Folders & Storage",
                            subtitle = "Rescan music, clip filter, sort order & cache",
                            onClick = onOpenAppExperience
                        )
                    }
                }

                // ── Developer ────────────────────────────────────────────────
                item(key = "section_developer") {
                    SettingsSection(heading = "DEVELOPER") {
                        SettingsActionRow(
                            icon = Icons.Outlined.PersonOutline,
                            title = "About Developer",
                            subtitle = VyraDeveloperInfo.DEVELOPER_NAME,
                            onClick = onOpenAboutDeveloper
                        )
                        SettingsRowDivider()
                        SettingsActionRow(
                            icon = Icons.Outlined.FavoriteBorder,
                            title = "Support VYRA",
                            subtitle = "Support independent development",
                            onClick = onOpenSupportVyra
                        )
                    }
                }

                // ── About (About App & Check for Updates) ────────────────────
                item(key = "section_about") {
                    SettingsSection(heading = "ABOUT") {
                        SettingsActionRow(
                            icon = Icons.Outlined.Info,
                            title = "About App",
                            subtitle = "VYRA v${versionInfo.versionName} (Build ${versionInfo.buildNumber})",
                            onClick = onOpenAboutApp
                        )
                        SettingsRowDivider()
                        SettingsActionRow(
                            icon = Icons.Outlined.CloudDownload,
                            title = "Check for Updates",
                            subtitle = "Verify latest release via GitHub Releases",
                            onClick = onOpenCheckUpdates
                        )
                    }
                }
            }
        }

        if (showInlineMiniPlayer && playbackState.currentSong != null) {
            MiniPlayerBar(
                playbackState = playbackState,
                onBarClick = onMiniPlayerClick,
                onPlayPauseClick = onMiniPlayerPlayPause,
                isFloating = true,
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .padding(bottom = spacing.md + navBarBottom)
            )
        }
    }
}

@Composable
internal fun SettingsSection(
    heading: String? = null,
    content: @Composable ColumnScope.() -> Unit
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val shapes = VyraTheme.shapes
    val typography = VyraTheme.typography

    Column {
        if (!heading.isNullOrBlank()) {
            Text(
                text = heading,
                style = typography.labelUppercase,
                color = colors.textSecondary,
                modifier = Modifier.padding(start = 4.dp, bottom = 6.dp)
            )
        }
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(shapes.card)
                .background(colors.surface)
                .border(0.5.dp, colors.divider, shapes.card),
            content = content
        )
    }
}

@Composable
internal fun SettingsRowDivider() {
    HorizontalDivider(
        color = VyraTheme.colors.divider,
        thickness = 0.5.dp,
        modifier = Modifier.padding(horizontal = VyraTheme.spacing.itemSpacing)
    )
}

@Composable
internal fun SettingsActionRow(
    icon: ImageVector,
    title: String,
    subtitle: String,
    onClick: () -> Unit,
    trailingBadge: (@Composable () -> Unit)? = null
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography

    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
            .padding(horizontal = spacing.itemSpacing, vertical = 12.dp)
    ) {
        Icon(
            imageVector = icon,
            contentDescription = null,
            tint = colors.primary,
            modifier = Modifier.size(20.dp)
        )
        Spacer(modifier = Modifier.width(spacing.md))
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = title,
                style = typography.songTitle,
                color = colors.textPrimary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            Text(
                text = subtitle,
                style = typography.caption,
                color = colors.textSecondary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }
        if (trailingBadge != null) {
            Spacer(modifier = Modifier.width(spacing.sm))
            trailingBadge()
        }
        Spacer(modifier = Modifier.width(spacing.xs))
        Icon(
            imageVector = Icons.Rounded.ChevronRight,
            contentDescription = null,
            tint = colors.textSecondary,
            modifier = Modifier.size(20.dp)
        )
    }
}

@Composable
internal fun SettingsSwitchRow(
    icon: ImageVector,
    title: String,
    subtitle: String,
    checked: Boolean,
    onCheckedChange: (Boolean) -> Unit
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography

    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier
            .fillMaxWidth()
            .clickable { onCheckedChange(!checked) }
            .padding(horizontal = spacing.itemSpacing, vertical = 10.dp)
    ) {
        Icon(
            imageVector = icon,
            contentDescription = null,
            tint = colors.primary,
            modifier = Modifier.size(20.dp)
        )
        Spacer(modifier = Modifier.width(spacing.md))
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = title,
                style = typography.songTitle,
                color = colors.textPrimary
            )
            Text(
                text = subtitle,
                style = typography.caption,
                color = colors.textSecondary
            )
        }
        Spacer(modifier = Modifier.width(spacing.sm))
        Switch(
            checked = checked,
            onCheckedChange = onCheckedChange,
            colors = SwitchDefaults.colors(
                checkedThumbColor = colors.onPrimary,
                checkedTrackColor = colors.primary,
                uncheckedThumbColor = colors.textSecondary,
                uncheckedTrackColor = colors.panel
            )
        )
    }
}

@Composable
internal fun SettingsChipOption(
    label: String,
    selected: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = VyraTheme.colors
    val typography = VyraTheme.typography

    Box(
        contentAlignment = Alignment.Center,
        modifier = modifier
            .height(38.dp)
            .clip(RoundedCornerShape(10.dp))
            .background(if (selected) colors.primaryTint else colors.panel)
            .border(
                width = if (selected) 1.dp else 0.5.dp,
                color = if (selected) colors.primary else colors.divider,
                shape = RoundedCornerShape(10.dp)
            )
            .clickable(onClick = onClick)
    ) {
        Text(
            text = label,
            style = typography.caption.copy(fontWeight = FontWeight.SemiBold),
            color = if (selected) colors.primary else colors.textSecondary,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
    }
}
