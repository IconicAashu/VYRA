package com.vyra.music.ui.components

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.scale
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Paint
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.vyra.music.theme.VyraTheme

@Composable
fun VyraPrimaryButton(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    isLoading: Boolean = false
) {
    val colors = VyraTheme.colors
    val shapes = VyraTheme.shapes
    val spacing = VyraTheme.spacing
    val interactionSource = remember { MutableInteractionSource() }
    val pressed by interactionSource.collectIsPressedAsState()
    val scale by animateFloatAsState(if (pressed) 0.98f else 1f, label = "primaryBtnScale")

    Button(
        onClick = onClick,
        enabled = enabled && !isLoading,
        interactionSource = interactionSource,
        shape = shapes.button,
        contentPadding = PaddingValues(horizontal = 20.dp),
        colors = ButtonDefaults.buttonColors(
            containerColor = colors.primary,
            contentColor = colors.onPrimary,
            disabledContainerColor = colors.primary.copy(alpha = 0.45f),
            disabledContentColor = colors.onPrimary.copy(alpha = 0.7f)
        ),
        modifier = modifier
            .scale(scale)
            .height(spacing.buttonHeight)
            .shadow(
                elevation = if (enabled) 12.dp else 0.dp,
                shape = shapes.button,
                ambientColor = colors.primaryGlow,
                spotColor = colors.primaryGlow
            )
    ) {
        if (isLoading) {
            CircularProgressIndicator(
                modifier = Modifier.size(20.dp),
                color = colors.onPrimary,
                strokeWidth = 2.dp
            )
        } else {
            Text(
                text = text,
                style = VyraTheme.typography.button,
                color = colors.onPrimary
            )
        }
    }
}

@Composable
fun VyraWhiteButton(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true
) {
    val colors = VyraTheme.colors
    val shapes = VyraTheme.shapes
    val spacing = VyraTheme.spacing
    val interactionSource = remember { MutableInteractionSource() }
    val pressed by interactionSource.collectIsPressedAsState()
    val scale by animateFloatAsState(if (pressed) 0.98f else 1f, label = "whiteBtnScale")

    Button(
        onClick = onClick,
        enabled = enabled,
        interactionSource = interactionSource,
        shape = shapes.button,
        contentPadding = PaddingValues(horizontal = 20.dp),
        colors = ButtonDefaults.buttonColors(
            containerColor = colors.surface,
            contentColor = colors.textPrimary,
            disabledContainerColor = colors.surface.copy(alpha = 0.6f),
            disabledContentColor = colors.textDisabled
        ),
        modifier = modifier
            .scale(scale)
            .height(spacing.buttonHeight)
            .shadow(
                elevation = 8.dp,
                shape = shapes.button,
                ambientColor = colors.cardShadow,
                spotColor = colors.cardShadow
            )
    ) {
        Text(
            text = text,
            style = VyraTheme.typography.button,
            color = colors.textPrimary
        )
    }
}

/**
 * Signature circular violet gradient play/pause button with soft radial glow underneath.
 */
@Composable
fun VyraGlowPlayButton(
    isPlaying: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    size: Dp = 68.dp,
    iconSize: Dp = 32.dp,
    isBuffering: Boolean = false,
    glowAlpha: Float = 0.50f,
    contentDescriptionText: String = if (isPlaying) "Pause" else "Play"
) {
    val colors = VyraTheme.colors
    val interactionSource = remember { MutableInteractionSource() }
    val pressed by interactionSource.collectIsPressedAsState()
    val scale by animateFloatAsState(if (pressed) 0.93f else 1f, label = "glowPlayScale")

    val gradient = Brush.linearGradient(
        colors = listOf(colors.softAccent, colors.primary),
        start = Offset(0f, 0f),
        end = Offset(Float.POSITIVE_INFINITY, Float.POSITIVE_INFINITY)
    )

    Box(
        contentAlignment = Alignment.Center,
        modifier = modifier
            .scale(scale)
            .size(size)
            .drawBehind {
                drawIntoCanvas { canvas ->
                    val paint = Paint().apply {
                        asFrameworkPaint().apply {
                            isAntiAlias = true
                            color = android.graphics.Color.TRANSPARENT
                            setShadowLayer(
                                size.toPx() * 0.42f,
                                0f,
                                size.toPx() * 0.16f,
                                colors.primary.copy(alpha = glowAlpha).toArgb()
                            )
                        }
                    }
                    canvas.drawCircle(
                        center = Offset(this.size.width / 2f, this.size.height / 2f),
                        radius = this.size.minDimension / 2f,
                        paint = paint
                    )
                }
            }
            .clip(CircleShape)
            .background(gradient)
            .semantics {
                contentDescription = contentDescriptionText
            }
            .clickable(
                interactionSource = interactionSource,
                indication = null,
                role = Role.Button,
                onClick = onClick
            )
    ) {
        if (isBuffering) {
            CircularProgressIndicator(
                modifier = Modifier.size(iconSize * 0.8f),
                color = colors.onPrimary,
                strokeWidth = 2.5.dp
            )
        } else {
            Icon(
                imageVector = if (isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                contentDescription = null,
                tint = colors.onPrimary,
                modifier = Modifier.size(iconSize)
            )
        }
    }
}
