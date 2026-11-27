package com.vyra.music.ui.screens.settings

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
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
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.VolumeUp
import androidx.compose.material.icons.automirrored.rounded.OpenInNew
import androidx.compose.material.icons.automirrored.rounded.Send
import androidx.compose.material.icons.automirrored.rounded.Sort
import androidx.compose.material.icons.outlined.AutoAwesome
import androidx.compose.material.icons.outlined.Bedtime
import androidx.compose.material.icons.outlined.BrightnessAuto
import androidx.compose.material.icons.outlined.CloudDownload
import androidx.compose.material.icons.outlined.Code
import androidx.compose.material.icons.outlined.ColorLens
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material.icons.outlined.DarkMode
import androidx.compose.material.icons.outlined.DeleteSweep
import androidx.compose.material.icons.outlined.Email
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material.icons.outlined.FilterList
import androidx.compose.material.icons.outlined.FolderOpen
import androidx.compose.material.icons.outlined.GraphicEq
import androidx.compose.material.icons.outlined.Image
import androidx.compose.material.icons.outlined.Info
import androidx.compose.material.icons.outlined.LightMode
import androidx.compose.material.icons.outlined.Lyrics
import androidx.compose.material.icons.outlined.Palette
import androidx.compose.material.icons.outlined.Payments
import androidx.compose.material.icons.outlined.PersonOutline
import androidx.compose.material.icons.outlined.Refresh
import androidx.compose.material.icons.outlined.Sync
import androidx.compose.material.icons.outlined.WavingHand
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.vyra.music.R
import com.vyra.music.core.model.ArtworkStyle
import com.vyra.music.core.model.FolderSummary
import com.vyra.music.core.model.LibrarySortOption
import com.vyra.music.core.model.PlaybackUiState
import com.vyra.music.core.model.StorageStats
import com.vyra.music.core.model.formatTimeMs
import com.vyra.music.data.local.OfflineLibraryUtils
import com.vyra.music.data.remote.ApkPrepareResult
import com.vyra.music.data.remote.GitHubUpdateManager
import com.vyra.music.data.remote.UpdateCheckResult
import com.vyra.music.theme.AccentColorPreset
import com.vyra.music.theme.ThemeMode
import com.vyra.music.theme.VyraTheme
import com.vyra.music.ui.components.VyraTopBar
import kotlinx.coroutines.launch
import kotlin.math.roundToInt

@Composable
private fun SettingsSubpageScaffold(
    title: String,
    subtitle: String? = null,
    onBackClick: () -> Unit,
    bottomClearance: Dp = 32.dp,
    content: androidx.compose.foundation.lazy.LazyListScope.() -> Unit
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    val navBarBottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.background)
    ) {
        VyraTopBar(onBackClick = onBackClick)
        LazyColumn(
            contentPadding = PaddingValues(
                start = spacing.screenHorizontal,
                end = spacing.screenHorizontal,
                bottom = bottomClearance + navBarBottom
            ),
            verticalArrangement = Arrangement.spacedBy(spacing.itemSpacing),
            modifier = Modifier.fillMaxSize()
        ) {
            item(key = "subpage_header") {
                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(
                        text = title,
                        style = typography.heroTitle,
                        color = colors.textPrimary
                    )
                    if (!subtitle.isNullOrBlank()) {
                        Text(
                            text = subtitle,
                            style = typography.body,
                            color = colors.textSecondary
                        )
                    }
                }
            }
            content()
        }
    }
}

@Composable
fun PersonalizationCategoryScreen(
    themeMode: ThemeMode,
    accentPreset: AccentColorPreset,
    artworkStyle: ArtworkStyle,
    onOpenAppearance: () -> Unit,
    onOpenAccentColor: () -> Unit,
    onOpenArtworkStyle: () -> Unit,
    onBackClick: () -> Unit,
    bottomClearance: Dp = 32.dp
) {
    val colors = VyraTheme.colors
    val themeLabel = when (themeMode) {
        ThemeMode.SYSTEM -> "System Default"
        ThemeMode.LIGHT -> "Light Mode"
        ThemeMode.DARK -> "Dark Mode"
    }

    SettingsSubpageScaffold(
        title = "Personalization",
        subtitle = "Customize the appearance and visual experience.",
        onBackClick = onBackClick,
        bottomClearance = bottomClearance
    ) {
        item(key = "personalization_rows") {
            SettingsSection {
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
    }
}

@Composable
fun PlaybackLyricsCategoryScreen(
    playbackState: PlaybackUiState,
    lyricsSyncEnabled: Boolean,
    onlineLyricsSearchEnabled: Boolean,
    autoplayEnabled: Boolean,
    crossfadeSeconds: Int,
    soundCheckEnabled: Boolean,
    onLyricsSyncChange: (Boolean) -> Unit,
    onOnlineLyricsSearchChange: (Boolean) -> Unit,
    onClearCachedLyrics: () -> Unit,
    onAutoplayChange: (Boolean) -> Unit,
    onCrossfadeChange: (Int) -> Unit,
    onSoundCheckChange: (Boolean) -> Unit,
    onOpenEqualizer: () -> Unit,
    onOpenSleepTimer: () -> Unit,
    onBackClick: () -> Unit,
    bottomClearance: Dp = 32.dp
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    var lyricsClearedBanner by remember { mutableStateOf(false) }

    SettingsSubpageScaffold(
        title = "Playback & Lyrics",
        subtitle = "Customize music playback and lyrics experience.",
        onBackClick = onBackClick,
        bottomClearance = bottomClearance
    ) {
        item(key = "lyrics_settings_group") {
            SettingsSection(heading = "LYRICS") {
                SettingsSwitchRow(
                    icon = Icons.Outlined.Sync,
                    title = "Lyrics Synchronization",
                    subtitle = "Highlight and auto-scroll timestamped LRC lines during playback",
                    checked = lyricsSyncEnabled,
                    onCheckedChange = onLyricsSyncChange
                )
                SettingsRowDivider()
                SettingsSwitchRow(
                    icon = Icons.Outlined.CloudDownload,
                    title = "Online Lyrics Search",
                    subtitle = "Allow searching LRCLIB when local embedded or .lrc lyrics are missing",
                    checked = onlineLyricsSearchEnabled,
                    onCheckedChange = onOnlineLyricsSearchChange
                )
                SettingsRowDivider()
                SettingsActionRow(
                    icon = Icons.Outlined.Lyrics,
                    title = "Clear Cached Lyrics",
                    subtitle = if (lyricsClearedBanner) "Cached lyrics cleared" else "Remove downloaded & imported lyrics cache",
                    onClick = {
                        onClearCachedLyrics()
                        lyricsClearedBanner = true
                    }
                )
            }
        }

        item(key = "playback_settings_group") {
            SettingsSection(heading = "PLAYBACK") {
                SettingsActionRow(
                    icon = Icons.Outlined.GraphicEq,
                    title = "Equalizer & Speed",
                    subtitle = "5-band EQ & ${playbackState.playbackSpeed}x playback speed",
                    onClick = onOpenEqualizer
                )
                SettingsRowDivider()
                SettingsActionRow(
                    icon = Icons.Outlined.Bedtime,
                    title = "Sleep Timer",
                    subtitle = if (playbackState.sleepTimerRemainingMs != null) {
                        "Stops in ${playbackState.sleepTimerRemainingMs.formatTimeMs()}"
                    } else {
                        "Off"
                    },
                    onClick = onOpenSleepTimer
                )
                SettingsRowDivider()
                SettingsSwitchRow(
                    icon = Icons.Outlined.AutoAwesome,
                    title = "Autoplay Similar Tracks",
                    subtitle = "Continue with matching local music when queue ends",
                    checked = autoplayEnabled,
                    onCheckedChange = onAutoplayChange
                )
                SettingsRowDivider()
                SettingsSwitchRow(
                    icon = Icons.AutoMirrored.Outlined.VolumeUp,
                    title = "Sound Check",
                    subtitle = "Normalize loudness across local tracks",
                    checked = soundCheckEnabled,
                    onCheckedChange = onSoundCheckChange
                )
                SettingsRowDivider()
                Column(modifier = Modifier.padding(horizontal = spacing.itemSpacing, vertical = spacing.md)) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween,
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Text(
                            text = "Crossfade",
                            style = typography.songTitle,
                            color = colors.textPrimary
                        )
                        Text(
                            text = if (crossfadeSeconds == 0) "Off" else "${crossfadeSeconds}s",
                            style = typography.songSubtitle.copy(fontWeight = FontWeight.SemiBold),
                            color = colors.primary
                        )
                    }
                    Slider(
                        value = crossfadeSeconds.toFloat(),
                        onValueChange = { onCrossfadeChange(it.roundToInt()) },
                        valueRange = 0f..12f,
                        steps = 11,
                        colors = SliderDefaults.colors(
                            thumbColor = colors.primary,
                            activeTrackColor = colors.primary,
                            inactiveTrackColor = colors.divider
                        )
                    )
                }
            }
        }
    }
}

@Composable
fun AppExperienceCategoryScreen(
    showWelcomeOnLaunch: Boolean,
    librarySort: LibrarySortOption,
    minTrackDurationSec: Int,
    allFolders: List<FolderSummary>,
    excludedFolderPaths: Set<String>,
    isScanning: Boolean,
    storageStats: StorageStats,
    onShowWelcomeChange: (Boolean) -> Unit,
    onLibrarySortChange: (LibrarySortOption) -> Unit,
    onMinDurationChange: (Int) -> Unit,
    onToggleFolderIncluded: (String, Boolean) -> Unit,
    onRescanLibrary: () -> Unit,
    onClearCache: () -> Unit,
    onBackClick: () -> Unit,
    bottomClearance: Dp = 32.dp
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    var cacheClearedBanner by remember { mutableStateOf(false) }

    SettingsSubpageScaffold(
        title = "App Experience",
        subtitle = "Manage how VYRA behaves.",
        onBackClick = onBackClick,
        bottomClearance = bottomClearance
    ) {
        item(key = "app_welcome_group") {
            SettingsSection(heading = "LAUNCH & BEHAVIOR") {
                SettingsSwitchRow(
                    icon = Icons.Outlined.WavingHand,
                    title = "App Opening Welcome",
                    subtitle = if (showWelcomeOnLaunch) {
                        "Show welcome screen on next app launch"
                    } else {
                        "Open directly to Home on launch"
                    },
                    checked = showWelcomeOnLaunch,
                    onCheckedChange = onShowWelcomeChange
                )
            }
        }

        item(key = "app_library_group") {
            SettingsSection(heading = "LIBRARY & SCANNING") {
                SettingsActionRow(
                    icon = Icons.Outlined.Refresh,
                    title = if (isScanning) "Scanning Local Music..." else "Rescan Music Library",
                    subtitle = "${storageStats.totalTracks} tracks • ${storageStats.totalAlbums} albums • ${OfflineLibraryUtils.formatStorageSize(storageStats.totalSizeBytes)}",
                    onClick = onRescanLibrary
                )
                SettingsRowDivider()
                Column(modifier = Modifier.padding(spacing.itemSpacing)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(
                            imageVector = Icons.Outlined.FilterList,
                            contentDescription = null,
                            tint = colors.primary,
                            modifier = Modifier.size(20.dp)
                        )
                        Spacer(modifier = Modifier.width(spacing.sm))
                        Text(
                            text = "Ignore Short Clips",
                            style = typography.songTitle,
                            color = colors.textPrimary
                        )
                    }
                    Spacer(modifier = Modifier.height(spacing.sm))
                    Row(
                        horizontalArrangement = Arrangement.spacedBy(spacing.sm),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        listOf(0 to "Off", 15 to "15s", 30 to "30s", 60 to "60s").forEach { (sec, label) ->
                            SettingsChipOption(
                                label = label,
                                selected = minTrackDurationSec == sec,
                                onClick = { onMinDurationChange(sec) },
                                modifier = Modifier.weight(1f)
                            )
                        }
                    }
                }
                SettingsRowDivider()
                Column(modifier = Modifier.padding(spacing.itemSpacing)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(
                            imageVector = Icons.AutoMirrored.Rounded.Sort,
                            contentDescription = null,
                            tint = colors.primary,
                            modifier = Modifier.size(20.dp)
                        )
                        Spacer(modifier = Modifier.width(spacing.sm))
                        Text(
                            text = "Default Song Sort",
                            style = typography.songTitle,
                            color = colors.textPrimary
                        )
                    }
                    Spacer(modifier = Modifier.height(spacing.sm))
                    LibrarySortOption.entries.forEach { opt ->
                        val selected = opt == librarySort
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.SpaceBetween,
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(10.dp))
                                .clickable { onLibrarySortChange(opt) }
                                .padding(vertical = 8.dp, horizontal = 4.dp)
                        ) {
                            Text(
                                text = opt.label,
                                style = typography.body,
                                color = if (selected) colors.primary else colors.textPrimary
                            )
                            if (selected) {
                                Icon(
                                    imageVector = Icons.Rounded.Check,
                                    contentDescription = "Selected",
                                    tint = colors.primary,
                                    modifier = Modifier.size(18.dp)
                                )
                            }
                        }
                    }
                }
            }
        }

        if (allFolders.isNotEmpty()) {
            item(key = "app_folders_group") {
                SettingsSection(heading = "MUSIC FOLDERS") {
                    allFolders.forEachIndexed { index, folder ->
                        val isIncluded = folder.path !in excludedFolderPaths
                        SettingsSwitchRow(
                            icon = Icons.Outlined.FolderOpen,
                            title = folder.name,
                            subtitle = "${folder.songs.size} songs",
                            checked = isIncluded,
                            onCheckedChange = { included -> onToggleFolderIncluded(folder.path, included) }
                        )
                        if (index < allFolders.lastIndex) {
                            SettingsRowDivider()
                        }
                    }
                }
            }
        }

        item(key = "app_storage_group") {
            SettingsSection(heading = "STORAGE & CACHE") {
                SettingsActionRow(
                    icon = Icons.Outlined.DeleteSweep,
                    title = "Clear Artwork & Temp Cache",
                    subtitle = if (cacheClearedBanner) {
                        "Cache cleared"
                    } else {
                        "Free up temporary image and metadata cache"
                    },
                    onClick = {
                        onClearCache()
                        cacheClearedBanner = true
                    }
                )
            }
        }
    }
}

@Composable
fun AboutCategoryScreen(
    onOpenAboutApp: () -> Unit,
    onOpenAboutDeveloper: () -> Unit,
    onOpenSupportVyra: () -> Unit,
    onBackClick: () -> Unit,
    bottomClearance: Dp = 32.dp
) {
    val context = LocalContext.current
    val versionInfo = remember(context) { getInstalledAppVersionInfo(context) }

    SettingsSubpageScaffold(
        title = "About",
        subtitle = "Learn more about VYRA and its developer.",
        onBackClick = onBackClick,
        bottomClearance = bottomClearance
    ) {
        item(key = "about_rows") {
            SettingsSection {
                SettingsActionRow(
                    icon = Icons.Outlined.Info,
                    title = "About App",
                    subtitle = "VYRA v${versionInfo.versionName} (Build ${versionInfo.buildNumber})",
                    onClick = onOpenAboutApp
                )
                SettingsRowDivider()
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
    }
}

@Composable
fun AppearanceSettingsScreen(
    themeMode: ThemeMode,
    onThemeModeChange: (ThemeMode) -> Unit,
    onBackClick: () -> Unit,
    bottomClearance: Dp = 32.dp
) {
    val items = listOf(
        Triple(ThemeMode.SYSTEM, "System Default", "Automatically match your device theme") to Icons.Outlined.BrightnessAuto,
        Triple(ThemeMode.LIGHT, "Light Mode", "Clean bright surfaces with crisp contrast") to Icons.Outlined.LightMode,
        Triple(ThemeMode.DARK, "Dark Mode", "Deep matte surfaces for low-light listening") to Icons.Outlined.DarkMode
    )

    SettingsSubpageScaffold(
        title = "Appearance",
        subtitle = "Choose how VYRA looks across all screens.",
        onBackClick = onBackClick,
        bottomClearance = bottomClearance
    ) {
        item(key = "appearance_options") {
            SettingsSection(heading = "THEME MODE") {
                items.forEachIndexed { index, (data, icon) ->
                    val (mode, label, desc) = data
                    SettingsSelectionRow(
                        icon = icon,
                        title = label,
                        subtitle = desc,
                        selected = themeMode == mode,
                        onClick = { onThemeModeChange(mode) }
                    )
                    if (index < items.lastIndex) {
                        SettingsRowDivider()
                    }
                }
            }
        }
    }
}

@Composable
fun AccentColorSettingsScreen(
    accentPreset: AccentColorPreset,
    onAccentPresetChange: (AccentColorPreset) -> Unit,
    onBackClick: () -> Unit,
    bottomClearance: Dp = 32.dp
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    val reduceMotion = VyraTheme.reduceMotion

    SettingsSubpageScaffold(
        title = "Accent Color",
        subtitle = "Personalize highlights, active controls, navigation pill and player accents.",
        onBackClick = onBackClick,
        bottomClearance = bottomClearance
    ) {
        item(key = "accent_swatches") {
            SettingsSection(heading = "PRESETS") {
                Column(
                    verticalArrangement = Arrangement.spacedBy(spacing.itemSpacing),
                    modifier = Modifier.padding(spacing.itemSpacing)
                ) {
                    AccentColorPreset.entries.chunked(3).forEach { rowPresets ->
                        Row(
                            horizontalArrangement = Arrangement.SpaceEvenly,
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            rowPresets.forEach { preset ->
                                val isSelected = preset == accentPreset
                                val swatchColor = if (colors.isDark) preset.darkAccent else preset.lightAccent
                                val scale by animateFloatAsState(
                                    targetValue = if (isSelected && !reduceMotion) 1.08f else 1f,
                                    animationSpec = tween(if (reduceMotion) 0 else 180),
                                    label = "accentSwatchScale"
                                )
                                Column(
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                    verticalArrangement = Arrangement.spacedBy(6.dp),
                                    modifier = Modifier
                                        .weight(1f)
                                        .clip(RoundedCornerShape(12.dp))
                                        .clickable { onAccentPresetChange(preset) }
                                        .padding(vertical = 8.dp)
                                ) {
                                    Box(
                                        contentAlignment = Alignment.Center,
                                        modifier = Modifier
                                            .size(44.dp)
                                            .scale(scale)
                                            .clip(CircleShape)
                                            .background(swatchColor)
                                            .then(
                                                if (isSelected) {
                                                    Modifier.border(2.5.dp, colors.textPrimary, CircleShape)
                                                } else {
                                                    Modifier
                                                }
                                            )
                                    ) {
                                        if (isSelected) {
                                            Icon(
                                                imageVector = Icons.Rounded.Check,
                                                contentDescription = "${preset.label} selected",
                                                tint = colors.onPrimary,
                                                modifier = Modifier.size(20.dp)
                                            )
                                        }
                                    }
                                    Text(
                                        text = if (preset == AccentColorPreset.VIOLET) "Violet (Default)" else preset.label,
                                        style = typography.caption.copy(
                                            fontWeight = if (isSelected) FontWeight.SemiBold else FontWeight.Normal
                                        ),
                                        color = if (isSelected) colors.primary else colors.textSecondary
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun ArtworkStyleSettingsScreen(
    artworkStyle: ArtworkStyle,
    onArtworkStyleChange: (ArtworkStyle) -> Unit,
    onBackClick: () -> Unit,
    bottomClearance: Dp = 32.dp
) {
    SettingsSubpageScaffold(
        title = "Artwork Style",
        subtitle = "Choose how album artwork appears in the Immersive Player.",
        onBackClick = onBackClick,
        bottomClearance = bottomClearance
    ) {
        item(key = "artwork_options") {
            SettingsSection(heading = "PLAYER PRESENTATION") {
                SettingsSelectionRow(
                    icon = null,
                    title = "Rounded Artwork",
                    subtitle = "Balanced album cover with 22dp rounded corners and proper aspect ratio.",
                    selected = artworkStyle == ArtworkStyle.ROUNDED,
                    onClick = { onArtworkStyleChange(ArtworkStyle.ROUNDED) }
                )
                SettingsRowDivider()
                SettingsSelectionRow(
                    icon = null,
                    title = "Immersive Artwork",
                    subtitle = "Full-bleed edge-to-edge artwork with blended contrast treatment.",
                    selected = artworkStyle == ArtworkStyle.IMMERSIVE,
                    onClick = { onArtworkStyleChange(ArtworkStyle.IMMERSIVE) }
                )
            }
        }
    }
}

@Composable
fun WelcomeSettingsScreen(
    showWelcomeOnLaunch: Boolean,
    onShowWelcomeChange: (Boolean) -> Unit,
    onBackClick: () -> Unit,
    bottomClearance: Dp = 32.dp
) {
    SettingsSubpageScaffold(
        title = "App Opening Welcome",
        subtitle = "Control whether the welcome screen appears when you open VYRA.",
        onBackClick = onBackClick,
        bottomClearance = bottomClearance
    ) {
        item(key = "welcome_toggle") {
            SettingsSection(heading = "LAUNCH EXPERIENCE") {
                SettingsSwitchRow(
                    icon = Icons.Outlined.WavingHand,
                    title = "Show Welcome on Next Launch",
                    subtitle = if (showWelcomeOnLaunch) {
                        "Welcome screen will appear on the next app launch."
                    } else {
                        "Opens directly to Home on launch."
                    },
                    checked = showWelcomeOnLaunch,
                    onCheckedChange = onShowWelcomeChange
                )
            }
        }
    }
}

@Composable
fun AboutAppSettingsScreen(
    onBackClick: () -> Unit,
    bottomClearance: Dp = 32.dp
) {
    val context = LocalContext.current
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    val versionInfo = remember(context) { getInstalledAppVersionInfo(context) }

    SettingsSubpageScaffold(
        title = "About VYRA",
        onBackClick = onBackClick,
        bottomClearance = bottomClearance
    ) {
        item(key = "about_app_hero") {
            SettingsSection {
                Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(spacing.cardPadding)
                ) {
                    Box(
                        contentAlignment = Alignment.Center,
                        modifier = Modifier
                            .size(72.dp)
                            .clip(RoundedCornerShape(20.dp))
                            .background(colors.primaryTint)
                    ) {
                        Image(
                            painter = painterResource(R.drawable.ic_vyra_logo),
                            contentDescription = "VYRA logo",
                            modifier = Modifier.size(46.dp)
                        )
                    }
                    Spacer(modifier = Modifier.height(spacing.md))
                    Text(
                        text = VyraDeveloperInfo.APP_NAME,
                        style = typography.sectionTitle,
                        color = colors.textPrimary
                    )
                    Spacer(modifier = Modifier.height(4.dp))
                    Text(
                        text = "Version ${versionInfo.versionName} (Build ${versionInfo.buildNumber})",
                        style = typography.caption,
                        color = colors.primary
                    )
                    Spacer(modifier = Modifier.height(spacing.md))
                    Text(
                        text = "VYRA is a thoughtfully designed offline music player built for people who love their music. Enjoy your local music library with a clean interface, smooth playback and a focused listening experience.",
                        style = typography.body,
                        color = colors.textSecondary
                    )
                    Spacer(modifier = Modifier.height(spacing.md))
                    Text(
                        text = "Made with care for music lovers.",
                        style = typography.caption.copy(fontWeight = FontWeight.Medium),
                        color = colors.textPrimary
                    )
                }
            }
        }

        item(key = "about_app_details") {
            SettingsSection(heading = "DETAILS & LINKS") {
                SettingsInfoRow(
                    title = "Developer",
                    value = VyraDeveloperInfo.DEVELOPER_NAME
                )
                SettingsRowDivider()
                SettingsInfoRow(
                    title = "Project Name",
                    value = VyraDeveloperInfo.APP_NAME
                )
                SettingsRowDivider()
                SettingsExternalLinkRow(
                    icon = Icons.AutoMirrored.Rounded.Send,
                    title = "Telegram Community",
                    subtitle = VyraDeveloperInfo.TELEGRAM_URL,
                    onClick = { openExternalUrl(context, VyraDeveloperInfo.TELEGRAM_URL) }
                )
                VyraDeveloperInfo.PROJECT_REPO_URL?.let { repoUrl ->
                    SettingsRowDivider()
                    SettingsExternalLinkRow(
                        icon = Icons.Outlined.Code,
                        title = "Project Repository",
                        subtitle = repoUrl,
                        onClick = { openExternalUrl(context, repoUrl) }
                    )
                }
            }
        }
    }
}

@Composable
fun AboutDeveloperSettingsScreen(
    onBackClick: () -> Unit,
    bottomClearance: Dp = 32.dp
) {
    val context = LocalContext.current
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography

    SettingsSubpageScaffold(
        title = "About Developer",
        onBackClick = onBackClick,
        bottomClearance = bottomClearance
    ) {
        item(key = "developer_intro") {
            SettingsSection {
                Column(modifier = Modifier.padding(spacing.cardPadding)) {
                    Text(
                        text = VyraDeveloperInfo.DEVELOPER_NAME,
                        style = typography.sectionTitle,
                        color = colors.textPrimary
                    )
                    Spacer(modifier = Modifier.height(4.dp))
                    Text(
                        text = "Creator of ${VyraDeveloperInfo.APP_NAME}",
                        style = typography.caption.copy(fontWeight = FontWeight.SemiBold),
                        color = colors.primary
                    )
                    Spacer(modifier = Modifier.height(spacing.md))
                    Text(
                        text = "VYRA is built with care by an independent developer who believes music players should be simple, beautiful and focused on the listening experience.",
                        style = typography.body,
                        color = colors.textSecondary
                    )
                }
            }
        }

        item(key = "developer_links") {
            SettingsSection(heading = "CONNECT") {
                SettingsExternalLinkRow(
                    icon = Icons.Outlined.Code,
                    title = "GitHub Profile",
                    subtitle = VyraDeveloperInfo.GITHUB_PROFILE_URL,
                    onClick = { openExternalUrl(context, VyraDeveloperInfo.GITHUB_PROFILE_URL) }
                )
                VyraDeveloperInfo.PROJECT_REPO_URL?.let { repoUrl ->
                    SettingsRowDivider()
                    SettingsExternalLinkRow(
                        icon = Icons.Outlined.Code,
                        title = "Project Repository",
                        subtitle = repoUrl,
                        onClick = { openExternalUrl(context, repoUrl) }
                    )
                }
                SettingsRowDivider()
                SettingsExternalLinkRow(
                    icon = Icons.Outlined.Email,
                    title = "Email",
                    subtitle = VyraDeveloperInfo.DEVELOPER_EMAIL,
                    onClick = { openDeveloperEmail(context, subject = "VYRA Feedback") }
                )
                SettingsRowDivider()
                SettingsExternalLinkRow(
                    icon = Icons.AutoMirrored.Rounded.Send,
                    title = "Telegram Community",
                    subtitle = VyraDeveloperInfo.TELEGRAM_URL,
                    onClick = { openExternalUrl(context, VyraDeveloperInfo.TELEGRAM_URL) }
                )
            }
        }
    }
}

@Composable
fun SupportVyraSettingsScreen(
    onBackClick: () -> Unit,
    bottomClearance: Dp = 32.dp
) {
    val context = LocalContext.current
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    var copiedBanner by remember { mutableStateOf(false) }

    SettingsSubpageScaffold(
        title = "Support VYRA",
        subtitle = "VYRA is an independently developed music player. Your support helps encourage continued development, improvements and new features.",
        onBackClick = onBackClick,
        bottomClearance = bottomClearance
    ) {
        item(key = "support_developer") {
            SettingsSection(heading = "SUPPORT DEVELOPER") {
                Column(modifier = Modifier.padding(spacing.itemSpacing)) {
                    SettingsInfoRowInline(label = "Payee Name", value = VyraDeveloperInfo.UPI_PAYEE_NAME)
                    Spacer(modifier = Modifier.height(spacing.sm))
                    SettingsInfoRowInline(label = "UPI ID", value = VyraDeveloperInfo.UPI_ID)
                    Spacer(modifier = Modifier.height(spacing.itemSpacing))
                    Row(
                        horizontalArrangement = Arrangement.spacedBy(spacing.sm),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        OutlinedButton(
                            onClick = {
                                if (copyUpiIdToClipboard(context)) {
                                    copiedBanner = true
                                }
                            },
                            shape = RoundedCornerShape(12.dp),
                            modifier = Modifier.weight(1f)
                        ) {
                            Icon(
                                imageVector = Icons.Outlined.ContentCopy,
                                contentDescription = null,
                                modifier = Modifier.size(16.dp)
                            )
                            Spacer(modifier = Modifier.width(6.dp))
                            Text(text = "Copy UPI ID", maxLines = 1)
                        }
                        Button(
                            onClick = { openUpiPaymentApp(context) },
                            shape = RoundedCornerShape(12.dp),
                            colors = ButtonDefaults.buttonColors(
                                containerColor = colors.primary,
                                contentColor = colors.onPrimary
                            ),
                            modifier = Modifier.weight(1f)
                        ) {
                            Icon(
                                imageVector = Icons.Outlined.Payments,
                                contentDescription = null,
                                modifier = Modifier.size(16.dp)
                            )
                            Spacer(modifier = Modifier.width(6.dp))
                            Text(text = "Pay via UPI", maxLines = 1)
                        }
                    }
                    AnimatedVisibility(visible = copiedBanner) {
                        Text(
                            text = "UPI ID copied to clipboard: ${VyraDeveloperInfo.UPI_ID}",
                            style = typography.caption,
                            color = colors.success,
                            modifier = Modifier.padding(top = spacing.sm)
                        )
                    }
                }
            }
        }

        item(key = "support_community") {
            SettingsSection(heading = "COMMUNITY") {
                SettingsExternalLinkRow(
                    icon = Icons.AutoMirrored.Rounded.Send,
                    title = "Telegram Community",
                    subtitle = VyraDeveloperInfo.TELEGRAM_URL,
                    onClick = { openExternalUrl(context, VyraDeveloperInfo.TELEGRAM_URL) }
                )
            }
        }

        item(key = "support_feedback") {
            SettingsSection(heading = "FEEDBACK AND ISSUES") {
                SettingsExternalLinkRow(
                    icon = Icons.Outlined.Code,
                    title = "GitHub Profile",
                    subtitle = VyraDeveloperInfo.GITHUB_PROFILE_URL,
                    onClick = { openExternalUrl(context, VyraDeveloperInfo.GITHUB_PROFILE_URL) }
                )
                VyraDeveloperInfo.PROJECT_REPO_URL?.let { repoUrl ->
                    SettingsRowDivider()
                    SettingsExternalLinkRow(
                        icon = Icons.Outlined.Code,
                        title = "VYRA Repository",
                        subtitle = repoUrl,
                        onClick = { openExternalUrl(context, repoUrl) }
                    )
                }
                SettingsRowDivider()
                SettingsExternalLinkRow(
                    icon = Icons.Outlined.Email,
                    title = "Email",
                    subtitle = "Send feedback to ${VyraDeveloperInfo.DEVELOPER_EMAIL}",
                    onClick = { openDeveloperEmail(context, subject = "VYRA Feedback") }
                )
            }
        }
    }
}

@Composable
fun PlaybackSettingsScreen(
    playbackState: PlaybackUiState,
    autoplayEnabled: Boolean,
    crossfadeSeconds: Int,
    soundCheckEnabled: Boolean,
    onAutoplayChange: (Boolean) -> Unit,
    onCrossfadeChange: (Int) -> Unit,
    onSoundCheckChange: (Boolean) -> Unit,
    onOpenEqualizer: () -> Unit,
    onOpenSleepTimer: () -> Unit,
    onBackClick: () -> Unit,
    bottomClearance: Dp = 32.dp
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography

    SettingsSubpageScaffold(
        title = "Playback & Audio",
        subtitle = "Customize equalizer, transitions and loudness normalization.",
        onBackClick = onBackClick,
        bottomClearance = bottomClearance
    ) {
        item(key = "playback_controls") {
            SettingsSection(heading = "AUDIO") {
                SettingsActionRow(
                    icon = Icons.Outlined.GraphicEq,
                    title = "Equalizer & Speed",
                    subtitle = "5-band EQ & ${playbackState.playbackSpeed}x playback speed",
                    onClick = onOpenEqualizer
                )
                SettingsRowDivider()
                SettingsActionRow(
                    icon = Icons.Outlined.Bedtime,
                    title = "Sleep Timer",
                    subtitle = if (playbackState.sleepTimerRemainingMs != null) {
                        "Stops in ${playbackState.sleepTimerRemainingMs.formatTimeMs()}"
                    } else {
                        "Off"
                    },
                    onClick = onOpenSleepTimer
                )
                SettingsRowDivider()
                SettingsSwitchRow(
                    icon = Icons.Outlined.AutoAwesome,
                    title = "Autoplay Similar Tracks",
                    subtitle = "Continue with matching local music when queue ends",
                    checked = autoplayEnabled,
                    onCheckedChange = onAutoplayChange
                )
                SettingsRowDivider()
                SettingsSwitchRow(
                    icon = Icons.AutoMirrored.Outlined.VolumeUp,
                    title = "Sound Check",
                    subtitle = "Normalize loudness across local tracks",
                    checked = soundCheckEnabled,
                    onCheckedChange = onSoundCheckChange
                )
                SettingsRowDivider()
                Column(modifier = Modifier.padding(horizontal = spacing.itemSpacing, vertical = spacing.md)) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween,
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Text(
                            text = "Crossfade",
                            style = typography.songTitle,
                            color = colors.textPrimary
                        )
                        Text(
                            text = if (crossfadeSeconds == 0) "Off" else "${crossfadeSeconds}s",
                            style = typography.songSubtitle.copy(fontWeight = FontWeight.SemiBold),
                            color = colors.primary
                        )
                    }
                    Slider(
                        value = crossfadeSeconds.toFloat(),
                        onValueChange = { onCrossfadeChange(it.roundToInt()) },
                        valueRange = 0f..12f,
                        steps = 11,
                        colors = SliderDefaults.colors(
                            thumbColor = colors.primary,
                            activeTrackColor = colors.primary,
                            inactiveTrackColor = colors.divider
                        )
                    )
                }
            }
        }
    }
}

@Composable
fun LibraryStorageSettingsScreen(
    librarySort: LibrarySortOption,
    minTrackDurationSec: Int,
    allFolders: List<FolderSummary>,
    excludedFolderPaths: Set<String>,
    isScanning: Boolean,
    storageStats: StorageStats,
    onLibrarySortChange: (LibrarySortOption) -> Unit,
    onMinDurationChange: (Int) -> Unit,
    onToggleFolderIncluded: (String, Boolean) -> Unit,
    onRescanLibrary: () -> Unit,
    onClearCache: () -> Unit,
    onBackClick: () -> Unit,
    bottomClearance: Dp = 32.dp
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    var cacheClearedBanner by remember { mutableStateOf(false) }

    SettingsSubpageScaffold(
        title = "Library & Storage",
        subtitle = "Manage music scanning, folders, sorting and cache.",
        onBackClick = onBackClick,
        bottomClearance = bottomClearance
    ) {
        item(key = "library_scanning") {
            SettingsSection(heading = "LIBRARY & SCANNING") {
                SettingsActionRow(
                    icon = Icons.Outlined.Refresh,
                    title = if (isScanning) "Scanning Local Music..." else "Rescan Music Library",
                    subtitle = "${storageStats.totalTracks} tracks • ${storageStats.totalAlbums} albums • ${OfflineLibraryUtils.formatStorageSize(storageStats.totalSizeBytes)}",
                    onClick = onRescanLibrary
                )
                SettingsRowDivider()
                Column(modifier = Modifier.padding(spacing.itemSpacing)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(
                            imageVector = Icons.Outlined.FilterList,
                            contentDescription = null,
                            tint = colors.primary,
                            modifier = Modifier.size(20.dp)
                        )
                        Spacer(modifier = Modifier.width(spacing.sm))
                        Text(
                            text = "Ignore Short Clips",
                            style = typography.songTitle,
                            color = colors.textPrimary
                        )
                    }
                    Spacer(modifier = Modifier.height(spacing.sm))
                    Row(
                        horizontalArrangement = Arrangement.spacedBy(spacing.sm),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        listOf(0 to "Off", 15 to "15s", 30 to "30s", 60 to "60s").forEach { (sec, label) ->
                            SettingsChipOption(
                                label = label,
                                selected = minTrackDurationSec == sec,
                                onClick = { onMinDurationChange(sec) },
                                modifier = Modifier.weight(1f)
                            )
                        }
                    }
                }
                SettingsRowDivider()
                Column(modifier = Modifier.padding(spacing.itemSpacing)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(
                            imageVector = Icons.AutoMirrored.Rounded.Sort,
                            contentDescription = null,
                            tint = colors.primary,
                            modifier = Modifier.size(20.dp)
                        )
                        Spacer(modifier = Modifier.width(spacing.sm))
                        Text(
                            text = "Default Song Sort",
                            style = typography.songTitle,
                            color = colors.textPrimary
                        )
                    }
                    Spacer(modifier = Modifier.height(spacing.sm))
                    LibrarySortOption.entries.forEach { opt ->
                        val selected = opt == librarySort
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.SpaceBetween,
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(10.dp))
                                .clickable { onLibrarySortChange(opt) }
                                .padding(vertical = 8.dp, horizontal = 4.dp)
                        ) {
                            Text(
                                text = opt.label,
                                style = typography.body,
                                color = if (selected) colors.primary else colors.textPrimary
                            )
                            if (selected) {
                                Icon(
                                    imageVector = Icons.Rounded.Check,
                                    contentDescription = "Selected",
                                    tint = colors.primary,
                                    modifier = Modifier.size(18.dp)
                                )
                            }
                        }
                    }
                }
            }
        }

        if (allFolders.isNotEmpty()) {
            item(key = "library_folders") {
                SettingsSection(heading = "MUSIC FOLDERS") {
                    allFolders.forEachIndexed { index, folder ->
                        val isIncluded = folder.path !in excludedFolderPaths
                        SettingsSwitchRow(
                            icon = Icons.Outlined.FolderOpen,
                            title = folder.name,
                            subtitle = "${folder.songs.size} songs",
                            checked = isIncluded,
                            onCheckedChange = { included -> onToggleFolderIncluded(folder.path, included) }
                        )
                        if (index < allFolders.lastIndex) {
                            SettingsRowDivider()
                        }
                    }
                }
            }
        }

        item(key = "library_storage") {
            SettingsSection(heading = "STORAGE & CACHE") {
                SettingsActionRow(
                    icon = Icons.Outlined.DeleteSweep,
                    title = "Clear Artwork & Temp Cache",
                    subtitle = if (cacheClearedBanner) {
                        "Cache cleared"
                    } else {
                        "Free up temporary image and metadata cache"
                    },
                    onClick = {
                        onClearCache()
                        cacheClearedBanner = true
                    }
                )
            }
        }
    }
}

@Composable
private fun SettingsSelectionRow(
    icon: ImageVector?,
    title: String,
    subtitle: String,
    selected: Boolean,
    onClick: () -> Unit
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
            .padding(horizontal = spacing.itemSpacing, vertical = spacing.md)
    ) {
        if (icon != null) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = if (selected) colors.primary else colors.textSecondary,
                modifier = Modifier.size(20.dp)
            )
            Spacer(modifier = Modifier.width(spacing.md))
        }
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = title,
                style = typography.songTitle,
                color = if (selected) colors.primary else colors.textPrimary
            )
            Spacer(modifier = Modifier.height(2.dp))
            Text(
                text = subtitle,
                style = typography.caption,
                color = colors.textSecondary
            )
        }
        if (selected) {
            Spacer(modifier = Modifier.width(spacing.sm))
            Icon(
                imageVector = Icons.Rounded.Check,
                contentDescription = "Selected",
                tint = colors.primary,
                modifier = Modifier.size(20.dp)
            )
        }
    }
}

@Composable
private fun SettingsInfoRow(
    title: String,
    value: String
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween,
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = spacing.itemSpacing, vertical = spacing.md)
    ) {
        Text(
            text = title,
            style = typography.body,
            color = colors.textSecondary
        )
        Text(
            text = value,
            style = typography.songTitle,
            color = colors.textPrimary
        )
    }
}

@Composable
private fun SettingsInfoRowInline(
    label: String,
    value: String
) {
    val colors = VyraTheme.colors
    val typography = VyraTheme.typography
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween,
        modifier = Modifier.fillMaxWidth()
    ) {
        Text(
            text = label,
            style = typography.caption,
            color = colors.textSecondary
        )
        Text(
            text = value,
            style = typography.songTitle,
            color = colors.textPrimary
        )
    }
}

@Composable
private fun SettingsExternalLinkRow(
    icon: ImageVector,
    title: String,
    subtitle: String,
    onClick: () -> Unit
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
            .padding(horizontal = spacing.itemSpacing, vertical = spacing.md)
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
            Spacer(modifier = Modifier.height(2.dp))
            Text(
                text = subtitle,
                style = typography.caption,
                color = colors.textSecondary
            )
        }
        Icon(
            imageVector = Icons.AutoMirrored.Rounded.OpenInNew,
            contentDescription = null,
            tint = colors.textSecondary,
            modifier = Modifier.size(18.dp)
        )
    }
}

@Composable
fun UpdateSettingsScreen(
    onBackClick: () -> Unit,
    bottomClearance: Dp = 32.dp
) {
    val context = LocalContext.current
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val typography = VyraTheme.typography
    val scope = rememberCoroutineScope()
    val installed = remember(context) { getInstalledAppVersionInfo(context) }

    var isChecking by remember { mutableStateOf(false) }
    var checkResult by remember { mutableStateOf<UpdateCheckResult?>(null) }
    var isDownloading by remember { mutableStateOf(false) }
    var downloadProgress by remember { mutableFloatStateOf(0f) }
    var prepareResult by remember { mutableStateOf<ApkPrepareResult?>(null) }
    var installerMessage by remember { mutableStateOf<String?>(null) }

    fun runCheck() {
        if (isChecking || isDownloading) return
        scope.launch {
            isChecking = true
            prepareResult = null
            installerMessage = null
            checkResult = GitHubUpdateManager.checkForUpdates(context)
            isChecking = false
        }
    }

    LaunchedEffect(Unit) {
        runCheck()
    }

    SettingsSubpageScaffold(
        title = "Check for Updates",
        subtitle = "Installed: VYRA v${installed.versionName} (Build ${installed.buildNumber})",
        onBackClick = onBackClick,
        bottomClearance = bottomClearance
    ) {
        item(key = "update_status_card") {
            SettingsSection(heading = "GITHUB RELEASES") {
                Column(
                    verticalArrangement = Arrangement.spacedBy(spacing.md),
                    modifier = Modifier.padding(spacing.cardPadding)
                ) {
                    if (isChecking) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(spacing.md)
                        ) {
                            CircularProgressIndicator(
                                color = colors.primary,
                                strokeWidth = 2.dp,
                                modifier = Modifier.size(22.dp)
                            )
                            Text(
                                text = "Checking GitHub Releases...",
                                style = typography.body,
                                color = colors.textSecondary
                            )
                        }
                    } else {
                        when (val result = checkResult) {
                            null -> Unit
                            is UpdateCheckResult.NotConfigured -> {
                                Text(
                                    text = "GitHub Repository Not Configured",
                                    style = typography.sectionTitle,
                                    color = colors.textPrimary
                                )
                                Text(
                                    text = "No verified VYRA Git remote is configured in this project yet. Configure VyraUpdateConfig.OWNER and VyraUpdateConfig.REPOSITORY to enable live GitHub Releases checks.",
                                    style = typography.body,
                                    color = colors.textSecondary
                                )
                            }
                            is UpdateCheckResult.UpToDate -> {
                                Text(
                                    text = "Already Up to Date",
                                    style = typography.sectionTitle,
                                    color = colors.success
                                )
                                Text(
                                    text = "You are running the latest release (v${result.installedVersion}, latest tag ${result.latestTag}).",
                                    style = typography.body,
                                    color = colors.textSecondary
                                )
                                OutlinedButton(onClick = ::runCheck, shape = RoundedCornerShape(12.dp)) {
                                    Text("Check Again", color = colors.textPrimary)
                                }
                            }
                            is UpdateCheckResult.NetworkError -> {
                                Text(
                                    text = "Unable to Check for Updates",
                                    style = typography.sectionTitle,
                                    color = colors.error
                                )
                                Text(
                                    text = result.message,
                                    style = typography.body,
                                    color = colors.textSecondary
                                )
                                OutlinedButton(onClick = ::runCheck, shape = RoundedCornerShape(12.dp)) {
                                    Text("Retry", color = colors.textPrimary)
                                }
                            }
                            is UpdateCheckResult.NoCompatibleApk -> {
                                Text(
                                    text = "No Compatible APK Available",
                                    style = typography.sectionTitle,
                                    color = colors.textPrimary
                                )
                                Text(
                                    text = "Release ${result.release.tagName} was found, but it does not contain a compatible Android APK asset.",
                                    style = typography.body,
                                    color = colors.textSecondary
                                )
                                if (result.release.htmlUrl.isNotBlank()) {
                                    OutlinedButton(
                                        onClick = { openExternalUrl(context, result.release.htmlUrl) },
                                        shape = RoundedCornerShape(12.dp)
                                    ) {
                                        Text("Open GitHub Release Page", color = colors.textPrimary)
                                    }
                                }
                            }
                            is UpdateCheckResult.UpdateAvailable -> {
                                Text(
                                    text = "Update Available: ${result.release.tagName}",
                                    style = typography.sectionTitle,
                                    color = colors.primary
                                )
                                Text(
                                    text = "Current: v${result.installedVersion} • Latest: ${result.release.releaseName}",
                                    style = typography.caption,
                                    color = colors.textSecondary
                                )
                                if (result.release.releaseNotes.isNotBlank()) {
                                    Text(
                                        text = result.release.releaseNotes,
                                        style = typography.body,
                                        color = colors.textPrimary
                                    )
                                }
                                if (isDownloading) {
                                    LinearProgressIndicator(
                                        progress = { downloadProgress },
                                        color = colors.primary,
                                        trackColor = colors.panel,
                                        modifier = Modifier.fillMaxWidth()
                                    )
                                    Text(
                                        text = "Downloading & verifying ${(downloadProgress * 100).toInt()}%...",
                                        style = typography.caption,
                                        color = colors.textSecondary
                                    )
                                } else {
                                    Button(
                                        onClick = {
                                            scope.launch {
                                                isDownloading = true
                                                downloadProgress = 0f
                                                prepareResult = null
                                                installerMessage = null
                                                val prepared = GitHubUpdateManager.downloadAndVerifyApk(
                                                    context = context,
                                                    release = result.release,
                                                    apkAsset = result.apkAsset,
                                                    expectedSha256 = result.expectedSha256,
                                                    onProgress = { downloadProgress = it }
                                                )
                                                prepareResult = prepared
                                                isDownloading = false
                                                if (prepared is ApkPrepareResult.VerifiedReady) {
                                                    val launched = GitHubUpdateManager.launchApkInstaller(context, prepared.apkFile)
                                                    if (!launched) {
                                                        installerMessage = "Grant 'Install unknown apps' permission for VYRA, then tap Install again."
                                                    }
                                                }
                                            }
                                        },
                                        shape = RoundedCornerShape(12.dp),
                                        colors = ButtonDefaults.buttonColors(
                                            containerColor = colors.primary,
                                            contentColor = colors.onPrimary
                                        )
                                    ) {
                                        Text("Update Now")
                                    }
                                }
                                when (val prep = prepareResult) {
                                    is ApkPrepareResult.DownloadFailed -> {
                                        Text(text = prep.reason, style = typography.caption, color = colors.error)
                                    }
                                    is ApkPrepareResult.VerificationFailed -> {
                                        Text(text = prep.reason, style = typography.caption, color = colors.error)
                                        if (prep.releasePageUrl.isNotBlank()) {
                                            OutlinedButton(
                                                onClick = { openExternalUrl(context, prep.releasePageUrl) },
                                                shape = RoundedCornerShape(12.dp)
                                            ) {
                                                Text("Open Official Release Page", color = colors.textPrimary)
                                            }
                                        }
                                    }
                                    is ApkPrepareResult.VerifiedReady -> {
                                        installerMessage?.let { msg ->
                                            Text(text = msg, style = typography.caption, color = colors.textSecondary)
                                        }
                                    }
                                    null -> Unit
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
