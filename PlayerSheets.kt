package com.vyra.music.ui.screens.nowplaying

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Bedtime
import androidx.compose.material.icons.rounded.BluetoothAudio
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.DragHandle
import androidx.compose.material.icons.rounded.Equalizer
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.Headphones
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Speaker
import androidx.compose.material.icons.rounded.Speed
import androidx.compose.material.icons.rounded.Usb
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import com.vyra.music.R
import com.vyra.music.core.model.Song
import com.vyra.music.core.model.formatTimeMs
import com.vyra.music.player.AudioOutputDevice
import com.vyra.music.player.AudioOutputHelper
import com.vyra.music.player.EqualizerUiState
import com.vyra.music.theme.VyraTheme
import com.vyra.music.ui.components.VyraArtworkImage
import com.vyra.music.ui.components.VyraPrimaryButton
import com.vyra.music.ui.components.VyraWhiteButton
import kotlin.math.roundToInt

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun QueueBottomSheet(
    queue: List<Song>,
    currentIndex: Int,
    onDismiss: () -> Unit,
    onPlayAt: (Int) -> Unit,
    onMoveItem: (fromIndex: Int, toIndex: Int) -> Unit,
    onRemoveAt: (Int) -> Unit,
    onClearUpcoming: () -> Unit
) {
    val colors = VyraTheme.colors
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val rowHeightPx = with(LocalDensity.current) { 64.dp.toPx() }
    var draggingIndex by remember { mutableIntStateOf(-1) }
    var dragOffsetY by remember { mutableFloatStateOf(0f) }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        containerColor = colors.dockFallbackSurface,
        shape = VyraTheme.shapes.topSheet
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .padding(bottom = 16.dp)
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 24.dp, vertical = 4.dp)
            ) {
                Column {
                    Text(
                        text = "Playing Queue",
                        style = VyraTheme.typography.sectionTitle,
                        color = colors.textPrimary
                    )
                    Text(
                        text = "${queue.size} tracks • Drag handle to reorder",
                        style = VyraTheme.typography.caption,
                        color = colors.textSecondary
                    )
                }
                if (queue.size > 1) {
                    Text(
                        text = "Clear",
                        style = VyraTheme.typography.button,
                        color = colors.primary,
                        modifier = Modifier
                            .clip(RoundedCornerShape(8.dp))
                            .clickable(onClick = onClearUpcoming)
                            .padding(horizontal = 10.dp, vertical = 6.dp)
                    )
                }
            }

            Spacer(modifier = Modifier.height(10.dp))
            HorizontalDivider(color = colors.divider)

            if (queue.isEmpty()) {
                Box(
                    contentAlignment = Alignment.Center,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(32.dp)
                ) {
                    Text(
                        text = "Queue is empty",
                        style = VyraTheme.typography.body,
                        color = colors.textSecondary
                    )
                }
            } else {
                LazyColumn(
                    modifier = Modifier
                        .fillMaxWidth()
                        .heightIn(max = 420.dp)
                ) {
                    itemsIndexed(queue, key = { idx, s -> "${s.id}_$idx" }) { index, song ->
                        val isCurrent = index == currentIndex
                        val isDragging = index == draggingIndex
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier
                                .fillMaxWidth()
                                .zIndex(if (isDragging) 1f else 0f)
                                .graphicsLayer {
                                    translationY = if (isDragging) dragOffsetY else 0f
                                    scaleX = if (isDragging) 1.02f else 1f
                                    scaleY = if (isDragging) 1.02f else 1f
                                }
                                .background(
                                    when {
                                        isDragging -> colors.panel
                                        isCurrent -> colors.primaryTint.copy(alpha = 0.45f)
                                        else -> colors.surface
                                    }
                                )
                                .clickable { onPlayAt(index) }
                                .padding(horizontal = 20.dp, vertical = 10.dp)
                        ) {
                            VyraArtworkImage(
                                imageUrl = song.artworkUrl,
                                fallbackRes = song.fallbackArtworkRes ?: R.drawable.cover_midnight,
                                contentDescription = song.title,
                                shape = RoundedCornerShape(10.dp),
                                modifier = Modifier.size(44.dp)
                            )
                            Spacer(modifier = Modifier.width(12.dp))
                            Column(modifier = Modifier.weight(1f)) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    if (isCurrent) {
                                        Icon(
                                            imageVector = Icons.Rounded.Equalizer,
                                            contentDescription = "Now playing",
                                            tint = colors.primary,
                                            modifier = Modifier.size(15.dp)
                                        )
                                        Spacer(modifier = Modifier.width(4.dp))
                                    }
                                    Text(
                                        text = song.title,
                                        style = VyraTheme.typography.body.copy(
                                            fontWeight = if (isCurrent) FontWeight.SemiBold else FontWeight.Medium
                                        ),
                                        color = if (isCurrent) colors.primary else colors.textPrimary,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                }
                                Text(
                                    text = song.artist,
                                    style = VyraTheme.typography.caption,
                                    color = colors.textSecondary,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }

                            IconButton(
                                onClick = { onRemoveAt(index) },
                                modifier = Modifier.size(34.dp)
                            ) {
                                Icon(
                                    imageVector = Icons.Rounded.Close,
                                    contentDescription = "Remove ${song.title}",
                                    tint = colors.textSecondary,
                                    modifier = Modifier.size(18.dp)
                                )
                            }

                            Icon(
                                imageVector = Icons.Rounded.DragHandle,
                                contentDescription = "Reorder ${song.title}",
                                tint = colors.textSecondary,
                                modifier = Modifier
                                    .size(28.dp)
                                    .padding(2.dp)
                                    .pointerInput(queue.size) {
                                        detectDragGestures(
                                            onDragStart = {
                                                draggingIndex = index
                                                dragOffsetY = 0f
                                            },
                                            onDragEnd = {
                                                draggingIndex = -1
                                                dragOffsetY = 0f
                                            },
                                            onDragCancel = {
                                                draggingIndex = -1
                                                dragOffsetY = 0f
                                            },
                                            onDrag = { change, dragAmount ->
                                                change.consume()
                                                dragOffsetY += dragAmount.y
                                                val currentPos = draggingIndex
                                                if (currentPos >= 0) {
                                                    val steps = (dragOffsetY / rowHeightPx).roundToInt()
                                                    if (steps != 0) {
                                                        val target = (currentPos + steps)
                                                            .coerceIn(0, queue.lastIndex)
                                                        if (target != currentPos) {
                                                            onMoveItem(currentPos, target)
                                                            draggingIndex = target
                                                            dragOffsetY -= (target - currentPos) * rowHeightPx
                                                        }
                                                    }
                                                }
                                            }
                                        )
                                    }
                            )
                        }
                    }
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
fun SleepTimerBottomSheet(
    remainingMs: Long?,
    onStartTimer: (minutes: Int) -> Unit,
    onCancelTimer: () -> Unit,
    onDismiss: () -> Unit
) {
    val colors = VyraTheme.colors
    var customMinutes by remember { mutableFloatStateOf(20f) }
    val presets = listOf(10, 15, 30, 45, 60)

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        containerColor = colors.surface,
        shape = VyraTheme.shapes.topSheet
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .padding(horizontal = 24.dp)
                .padding(bottom = 28.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(
                    imageVector = Icons.Rounded.Bedtime,
                    contentDescription = null,
                    tint = colors.primary,
                    modifier = Modifier.size(22.dp)
                )
                Spacer(modifier = Modifier.width(10.dp))
                Text(
                    text = "Sleep Timer",
                    style = VyraTheme.typography.sectionTitle,
                    color = colors.textPrimary
                )
            }

            if (remainingMs != null) {
                Spacer(modifier = Modifier.height(14.dp))
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween,
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(16.dp))
                        .background(colors.primaryTint)
                        .padding(horizontal = 16.dp, vertical = 12.dp)
                ) {
                    Column {
                        Text(
                            text = "Timer active",
                            style = VyraTheme.typography.caption,
                            color = colors.textSecondary
                        )
                        Text(
                            text = "Pausing in ${remainingMs.formatTimeMs()}",
                            style = VyraTheme.typography.songTitle,
                            color = colors.primary
                        )
                    }
                    VyraWhiteButton(
                        text = "Cancel",
                        onClick = {
                            onCancelTimer()
                            onDismiss()
                        }
                    )
                }
            }

            Spacer(modifier = Modifier.height(18.dp))
            Text(
                text = "Quick presets",
                style = VyraTheme.typography.caption,
                color = colors.textSecondary
            )
            Spacer(modifier = Modifier.height(10.dp))

            FlowRow(
                horizontalArrangement = Arrangement.spacedBy(10.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                presets.forEach { mins ->
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(12.dp))
                            .background(colors.panel)
                            .clickable {
                                onStartTimer(mins)
                                onDismiss()
                            }
                            .padding(horizontal = 16.dp, vertical = 10.dp)
                    ) {
                        Text(
                            text = "$mins min",
                            style = VyraTheme.typography.button,
                            color = colors.textPrimary
                        )
                    }
                }
            }

            Spacer(modifier = Modifier.height(20.dp))
            Row(
                horizontalArrangement = Arrangement.SpaceBetween,
                modifier = Modifier.fillMaxWidth()
            ) {
                Text(
                    text = "Custom duration",
                    style = VyraTheme.typography.body.copy(fontWeight = FontWeight.Medium),
                    color = colors.textPrimary
                )
                Text(
                    text = "${customMinutes.roundToInt()} min",
                    style = VyraTheme.typography.body.copy(fontWeight = FontWeight.SemiBold),
                    color = colors.primary
                )
            }
            Slider(
                value = customMinutes,
                onValueChange = { customMinutes = it },
                valueRange = 5f..120f,
                colors = SliderDefaults.colors(
                    thumbColor = colors.primary,
                    activeTrackColor = colors.primary,
                    inactiveTrackColor = colors.divider
                )
            )
            Spacer(modifier = Modifier.height(8.dp))
            VyraPrimaryButton(
                text = "Start ${customMinutes.roundToInt()}-Minute Timer",
                onClick = {
                    onStartTimer(customMinutes.roundToInt())
                    onDismiss()
                },
                modifier = Modifier.fillMaxWidth()
            )
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PlaybackSpeedBottomSheet(
    currentSpeed: Float,
    onSelectSpeed: (Float) -> Unit,
    onDismiss: () -> Unit
) {
    val colors = VyraTheme.colors
    val speeds = listOf(0.5f, 0.75f, 1.0f, 1.25f, 1.5f, 2.0f)

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        containerColor = colors.surface,
        shape = VyraTheme.shapes.topSheet
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .padding(horizontal = 24.dp)
                .padding(bottom = 24.dp)
        ) {
            Text(
                text = "Playback Speed",
                style = VyraTheme.typography.sectionTitle,
                color = colors.textPrimary
            )
            Spacer(modifier = Modifier.height(12.dp))
            speeds.forEach { speed ->
                val selected = kotlin.math.abs(currentSpeed - speed) < 0.01f
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(14.dp))
                        .background(if (selected) colors.primaryTint else colors.surface)
                        .clickable {
                            onSelectSpeed(speed)
                            onDismiss()
                        }
                        .padding(horizontal = 16.dp, vertical = 14.dp)
                ) {
                    Text(
                        text = if (speed == 1.0f) "1.0x (Normal)" else "${speed}x",
                        style = VyraTheme.typography.body.copy(
                            fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Normal
                        ),
                        color = if (selected) colors.primary else colors.textPrimary,
                        modifier = Modifier.weight(1f)
                    )
                    if (selected) {
                        Icon(
                            imageVector = Icons.Rounded.Check,
                            contentDescription = "Selected",
                            tint = colors.primary,
                            modifier = Modifier.size(20.dp)
                        )
                    }
                }
                Spacer(modifier = Modifier.height(6.dp))
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AudioOutputBottomSheet(
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val colors = VyraTheme.colors
    var devices by remember { mutableStateOf(AudioOutputHelper.getAvailableOutputs(context)) }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        containerColor = colors.surface,
        shape = VyraTheme.shapes.topSheet
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .padding(horizontal = 24.dp)
                .padding(bottom = 24.dp)
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween,
                modifier = Modifier.fillMaxWidth()
            ) {
                Text(
                    text = "Audio Output",
                    style = VyraTheme.typography.sectionTitle,
                    color = colors.textPrimary
                )
                IconButton(onClick = { devices = AudioOutputHelper.getAvailableOutputs(context) }) {
                    Icon(
                        imageVector = Icons.Rounded.Refresh,
                        contentDescription = "Refresh outputs",
                        tint = colors.primary
                    )
                }
            }
            Spacer(modifier = Modifier.height(8.dp))

            if (devices.isEmpty()) {
                Text(
                    text = "No audio output devices reported by Android.",
                    style = VyraTheme.typography.body,
                    color = colors.textSecondary
                )
            } else {
                devices.forEach { device ->
                    OutputDeviceRow(device = device)
                    Spacer(modifier = Modifier.height(8.dp))
                }
            }

            Spacer(modifier = Modifier.height(12.dp))
            VyraPrimaryButton(
                text = "Switch Audio Output",
                onClick = {
                    AudioOutputHelper.openSystemAudioRouting(context)
                    onDismiss()
                },
                modifier = Modifier.fillMaxWidth()
            )
        }
    }
}

@Composable
private fun OutputDeviceRow(device: AudioOutputDevice) {
    val colors = VyraTheme.colors
    val icon = when {
        device.typeLabel.contains("Bluetooth", ignoreCase = true) -> Icons.Rounded.BluetoothAudio
        device.typeLabel.contains("Headphones", ignoreCase = true) -> Icons.Rounded.Headphones
        device.typeLabel.contains("USB", ignoreCase = true) -> Icons.Rounded.Usb
        else -> Icons.Rounded.Speaker
    }
    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(14.dp))
            .background(if (device.isActive) colors.primaryTint else colors.panel)
            .padding(horizontal = 16.dp, vertical = 14.dp)
    ) {
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier
                .size(38.dp)
                .clip(CircleShape)
                .background(if (device.isActive) colors.primary else colors.surface)
        ) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = if (device.isActive) colors.onPrimary else colors.textPrimary,
                modifier = Modifier.size(20.dp)
            )
        }
        Spacer(modifier = Modifier.width(12.dp))
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = device.name,
                style = VyraTheme.typography.body.copy(fontWeight = FontWeight.SemiBold),
                color = if (device.isActive) colors.primary else colors.textPrimary
            )
            Text(
                text = if (device.isActive) "${device.typeLabel} • Active" else device.typeLabel,
                style = VyraTheme.typography.caption,
                color = colors.textSecondary
            )
        }
        if (device.isActive) {
            Icon(
                imageVector = Icons.Rounded.Check,
                contentDescription = "Active output",
                tint = colors.primary,
                modifier = Modifier.size(20.dp)
            )
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
fun EqualizerBottomSheet(
    equalizerState: EqualizerUiState,
    currentSpeed: Float,
    sleepTimerRemainingMs: Long?,
    onToggleEnabled: (Boolean) -> Unit,
    onSelectPreset: (Int) -> Unit,
    onBandLevelChange: (bandIndex: Int, levelMb: Int) -> Unit,
    onOpenSpeed: () -> Unit,
    onOpenSleepTimer: () -> Unit,
    onDismiss: () -> Unit
) {
    val colors = VyraTheme.colors
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        containerColor = colors.dockFallbackSurface,
        shape = VyraTheme.shapes.topSheet
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .padding(horizontal = 24.dp)
                .padding(bottom = 28.dp)
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween,
                modifier = Modifier.fillMaxWidth()
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(
                        imageVector = Icons.Rounded.GraphicEq,
                        contentDescription = null,
                        tint = colors.primary,
                        modifier = Modifier.size(22.dp)
                    )
                    Spacer(modifier = Modifier.width(10.dp))
                    Text(
                        text = "Equalizer & Sound",
                        style = VyraTheme.typography.sectionTitle,
                        color = colors.textPrimary
                    )
                }
                if (equalizerState.isSupported) {
                    Switch(
                        checked = equalizerState.isEnabled,
                        onCheckedChange = onToggleEnabled,
                        colors = SwitchDefaults.colors(
                            checkedThumbColor = colors.onPrimary,
                            checkedTrackColor = colors.primary
                        )
                    )
                }
            }

            Spacer(modifier = Modifier.height(14.dp))

            // Quick Playback Speed & Sleep Timer actions
            Row(
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                modifier = Modifier.fillMaxWidth()
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier
                        .weight(1f)
                        .clip(RoundedCornerShape(14.dp))
                        .background(colors.panel)
                        .clickable {
                            onDismiss()
                            onOpenSpeed()
                        }
                        .padding(horizontal = 14.dp, vertical = 12.dp)
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Speed,
                        contentDescription = null,
                        tint = colors.primary,
                        modifier = Modifier.size(18.dp)
                    )
                    Spacer(modifier = Modifier.width(8.dp))
                    Text(
                        text = "Speed ${currentSpeed}x",
                        style = VyraTheme.typography.caption.copy(fontWeight = FontWeight.SemiBold),
                        color = colors.textPrimary
                    )
                }

                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier
                        .weight(1f)
                        .clip(RoundedCornerShape(14.dp))
                        .background(colors.panel)
                        .clickable {
                            onDismiss()
                            onOpenSleepTimer()
                        }
                        .padding(horizontal = 14.dp, vertical = 12.dp)
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Bedtime,
                        contentDescription = null,
                        tint = colors.primary,
                        modifier = Modifier.size(18.dp)
                    )
                    Spacer(modifier = Modifier.width(8.dp))
                    Text(
                        text = sleepTimerRemainingMs?.formatTimeMs() ?: "Sleep Timer",
                        style = VyraTheme.typography.caption.copy(fontWeight = FontWeight.SemiBold),
                        color = colors.textPrimary
                    )
                }
            }

            Spacer(modifier = Modifier.height(18.dp))

            if (!equalizerState.isSupported) {
                Text(
                    text = "Hardware equalizer attaches automatically once audio playback starts.",
                    style = VyraTheme.typography.body,
                    color = colors.textSecondary
                )
            } else {
                if (equalizerState.presets.isNotEmpty()) {
                    Text(
                        text = "Presets",
                        style = VyraTheme.typography.caption,
                        color = colors.textSecondary
                    )
                    Spacer(modifier = Modifier.height(10.dp))
                    FlowRow(
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        equalizerState.presets.forEachIndexed { index, preset ->
                            val selected = index == equalizerState.selectedPresetIndex
                            Box(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(12.dp))
                                    .background(if (selected) colors.primary else colors.panel)
                                    .clickable { onSelectPreset(index) }
                                    .padding(horizontal = 14.dp, vertical = 8.dp)
                            ) {
                                Text(
                                    text = preset,
                                    style = VyraTheme.typography.caption.copy(fontWeight = FontWeight.SemiBold),
                                    color = if (selected) colors.onPrimary else colors.textPrimary
                                )
                            }
                        }
                    }
                    Spacer(modifier = Modifier.height(18.dp))
                }

                equalizerState.bands.forEach { band ->
                    val min = band.minMb.toFloat()
                    val max = band.maxMb.toFloat().coerceAtLeast(min + 1f)
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Text(
                            text = band.centerFreqLabel,
                            style = VyraTheme.typography.caption,
                            color = colors.textSecondary,
                            modifier = Modifier.width(54.dp)
                        )
                        Slider(
                            value = band.levelMb.toFloat().coerceIn(min, max),
                            onValueChange = { onBandLevelChange(band.index, it.roundToInt()) },
                            valueRange = min..max,
                            colors = SliderDefaults.colors(
                                thumbColor = colors.primary,
                                activeTrackColor = colors.primary,
                                inactiveTrackColor = colors.divider
                            ),
                            modifier = Modifier
                                .weight(1f)
                                .height(32.dp)
                        )
                        Text(
                            text = "${band.levelMb / 100} dB",
                            style = VyraTheme.typography.caption,
                            color = colors.textPrimary,
                            modifier = Modifier.width(48.dp)
                        )
                    }
                }
            }
        }
    }
}

