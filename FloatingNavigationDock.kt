package com.vyra.music.ui.components

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.QueueMusic
import androidx.compose.material.icons.automirrored.rounded.QueueMusic
import androidx.compose.material.icons.outlined.Home
import androidx.compose.material.icons.outlined.MusicNote
import androidx.compose.material.icons.outlined.Settings
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.layer.GraphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import com.vyra.music.navigation.VyraRoute
import com.vyra.music.theme.VyraMotion
import com.vyra.music.theme.VyraTheme

enum class VyraDockDestination(
    val route: String,
    val label: String,
    val selectedIcon: ImageVector,
    val unselectedIcon: ImageVector
) {
    HOME(
        route = VyraRoute.ListenNow.route,
        label = "Home",
        selectedIcon = Icons.Rounded.Home,
        unselectedIcon = Icons.Outlined.Home
    ),
    SONGS(
        route = VyraRoute.Songs.route,
        label = "Songs",
        selectedIcon = Icons.Rounded.MusicNote,
        unselectedIcon = Icons.Outlined.MusicNote
    ),
    PLAYLISTS(
        route = VyraRoute.Playlists.route,
        label = "Playlists",
        selectedIcon = Icons.AutoMirrored.Rounded.QueueMusic,
        unselectedIcon = Icons.AutoMirrored.Outlined.QueueMusic
    ),
    SETTINGS(
        route = VyraRoute.Settings.route,
        label = "Settings",
        selectedIcon = Icons.Rounded.Settings,
        unselectedIcon = Icons.Outlined.Settings
    );

    companion object {
        fun fromRoute(route: String?): VyraDockDestination? =
            entries.firstOrNull { it.route == route }
    }
}

/**
 * Matte, solid floating rounded capsule navigation bar.
 * 4 equally spaced icon-only destinations (Home, Songs, Playlists, Settings)
 * with a sliding active accent capsule pill.
 */
@Composable
fun VyraFloatingNavDock(
    currentRoute: String?,
    onDestinationSelected: (VyraDockDestination) -> Unit,
    onActiveTabReselected: (VyraDockDestination) -> Unit = {},
    @Suppress("UNUSED_PARAMETER") contentGraphicsLayer: GraphicsLayer? = null,
    modifier: Modifier = Modifier
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val haptic = LocalHapticFeedback.current
    val reduceMotion = VyraTheme.reduceMotion
    val destinations = VyraDockDestination.entries
    val selectedIndex = destinations.indexOfFirst { it.route == currentRoute }.coerceAtLeast(0)
    val durationMs = if (reduceMotion) 0 else VyraMotion.dockVioraDurationMs

    Box(
        contentAlignment = Alignment.Center,
        modifier = modifier
            .fillMaxWidth()
            .navigationBarsPadding()
            .padding(
                start = spacing.dockHorizontalMargin,
                end = spacing.dockHorizontalMargin,
                bottom = spacing.dockBottomPadding
            )
    ) {
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier
                .fillMaxWidth()
                .widthIn(max = spacing.dockMaxWidth)
                .height(spacing.dockHeight)
                .clip(CircleShape)
                .background(colors.surface)
                .border(
                    width = spacing.dockBorderWidth,
                    color = colors.dockBorder,
                    shape = CircleShape
                )
        ) {
            BoxWithConstraints(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(spacing.dockInnerPadding)
            ) {
                val slotWidth = maxWidth / destinations.size
                val pillOffsetX by animateDpAsState(
                    targetValue = slotWidth * selectedIndex,
                    animationSpec = if (reduceMotion) {
                        snap()
                    } else {
                        spring(
                            dampingRatio = VyraMotion.dockPillDamping,
                            stiffness = VyraMotion.dockPillStiffness
                        )
                    },
                    label = "dockSlidingPillOffset"
                )

                // Sliding active capsule behind the selected icon
                Box(
                    modifier = Modifier
                        .offset { IntOffset(pillOffsetX.roundToPx(), 0) }
                        .width(slotWidth)
                        .fillMaxHeight()
                        .clip(CircleShape)
                        .background(colors.dockActivePillLavender)
                )

                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.fillMaxSize()
                ) {
                    destinations.forEachIndexed { index, destination ->
                        val isSelected = index == selectedIndex
                        val iconTint by animateColorAsState(
                            targetValue = if (isSelected) colors.dockActiveIconLavender else colors.textSecondary,
                            animationSpec = tween(
                                durationMillis = durationMs,
                                easing = VyraMotion.dockVioraEasing
                            ),
                            label = "dockIconTint"
                        )
                        val iconScale by animateFloatAsState(
                            targetValue = if (isSelected && !reduceMotion) VyraMotion.dockIconScaleActive else 1f,
                            animationSpec = tween(
                                durationMillis = durationMs,
                                easing = VyraMotion.dockVioraEasing
                            ),
                            label = "dockIconScale"
                        )
                        val interactionSource = remember { MutableInteractionSource() }

                        Box(
                            contentAlignment = Alignment.Center,
                            modifier = Modifier
                                .weight(1f)
                                .fillMaxHeight()
                                .clip(CircleShape)
                                .semantics {
                                    role = Role.Tab
                                    selected = isSelected
                                    contentDescription = destination.label
                                }
                                .clickable(
                                    interactionSource = interactionSource,
                                    indication = null,
                                    onClick = {
                                        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                        if (isSelected) {
                                            onActiveTabReselected(destination)
                                        } else {
                                            onDestinationSelected(destination)
                                        }
                                    }
                                )
                        ) {
                            Icon(
                                imageVector = destination.selectedIcon,
                                contentDescription = null,
                                tint = iconTint,
                                modifier = Modifier
                                    .size(spacing.dockIconSize)
                                    .scale(iconScale)
                            )
                        }
                    }
                }
            }
        }
    }
}

@Preview(showBackground = true, widthDp = 390)
@Composable
private fun VyraFloatingNavDockPreview() {
    VyraTheme {
        var active by remember { mutableIntStateOf(0) }
        Box(
            modifier = Modifier
                .background(VyraTheme.colors.background)
                .padding(vertical = 24.dp)
        ) {
            VyraFloatingNavDock(
                currentRoute = VyraDockDestination.entries[active].route,
                onDestinationSelected = { active = it.ordinal }
            )
        }
    }
}
