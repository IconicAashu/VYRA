package com.vyra.music.theme

import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Shapes
import androidx.compose.runtime.Immutable
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp

/**
 * Custom wave/curved bottom edge for the Now Playing album artwork,
 * matching the signature asymmetric curve in the reference design.
 */
class CurvedArtworkBottomShape(
    private val curveDepthDp: Dp = 44.dp
) : Shape {
    override fun createOutline(
        size: Size,
        layoutDirection: LayoutDirection,
        density: Density
    ): Outline {
        val curve = with(density) { curveDepthDp.toPx() }.coerceAtMost(size.height * 0.25f)
        val w = size.width
        val h = size.height
        val path = Path().apply {
            moveTo(0f, 0f)
            lineTo(w, 0f)
            lineTo(w, h)
            // Sweeping concave drop on the right edge transitioning into convex rounded left corner
            cubicTo(
                w * 0.98f, h - curve * 0.85f,
                w * 0.84f, h - curve,
                w * 0.68f, h - curve
            )
            lineTo(curve * 1.15f, h - curve)
            cubicTo(
                curve * 0.42f, h - curve,
                0f, h - curve * 1.45f,
                0f, h - curve * 2.1f
            )
            close()
        }
        return Outline.Generic(path)
    }
}

/**
 * Custom curved top & rounded bottom panel shape that nests cleanly
 * underneath [CurvedArtworkBottomShape] on the Now Playing screen.
 */
class NowPlayingControlPanelShape(
    private val curveDepthDp: Dp = 44.dp,
    private val bottomCornerRadiusDp: Dp = 32.dp
) : Shape {
    override fun createOutline(
        size: Size,
        layoutDirection: LayoutDirection,
        density: Density
    ): Outline {
        val curve = with(density) { curveDepthDp.toPx() }.coerceAtMost(size.height * 0.28f)
        val r = with(density) { bottomCornerRadiusDp.toPx() }
        val w = size.width
        val h = size.height
        val path = Path().apply {
            // Top-left rises upward to match artwork's rounded bottom-left
            moveTo(0f, 0f)
            cubicTo(
                0f, curve * 0.65f,
                curve * 0.42f, curve * 1.1f,
                curve * 1.15f, curve * 1.1f
            )
            lineTo(w * 0.68f, curve * 1.1f)
            cubicTo(
                w * 0.84f, curve * 1.1f,
                w * 0.98f, curve * 1.25f,
                w, curve * 2.0f
            )
            lineTo(w, h - r)
            quadraticTo(w, h, w - r, h)
            lineTo(r, h)
            quadraticTo(0f, h, 0f, h - r)
            close()
        }
        return Outline.Generic(path)
    }
}

@Immutable
data class VyraShapeTokens(
    val card: Shape = RoundedCornerShape(16.dp),
    val songCard: Shape = RoundedCornerShape(14.dp),
    val listArtwork: Shape = RoundedCornerShape(10.dp),
    val playlistCard: Shape = RoundedCornerShape(16.dp),
    val panel: Shape = RoundedCornerShape(24.dp),
    val topSheet: Shape = RoundedCornerShape(topStart = 24.dp, topEnd = 24.dp),
    val miniPlayerDock: Shape = RoundedCornerShape(18.dp),
    val miniPlayerArtwork: Shape = RoundedCornerShape(10.dp),
    val dockPill: Shape = RoundedCornerShape(0.dp),
    val dockIndicator: Shape = RoundedCornerShape(12.dp),
    val button: Shape = RoundedCornerShape(12.dp),
    val input: Shape = RoundedCornerShape(12.dp),
    val searchField: Shape = RoundedCornerShape(12.dp),
    val artwork: Shape = RoundedCornerShape(14.dp),
    val playerArtworkRounded: Shape = RoundedCornerShape(22.dp),
    val curvedArtwork: Shape = CurvedArtworkBottomShape(),
    val nowPlayingPanel: Shape = NowPlayingControlPanelShape()
)

val VyraMaterialShapes = Shapes(
    small = RoundedCornerShape(8.dp),
    medium = RoundedCornerShape(12.dp),
    large = RoundedCornerShape(24.dp)
)
