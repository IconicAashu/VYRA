package com.vyra.music.ui.components

import android.os.Build
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.BlurredEdgeTreatment
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.layer.GraphicsLayer
import androidx.compose.ui.graphics.layer.drawLayer
import com.vyra.music.theme.VyraTheme

/**
 * Narrow frosted-glass blur strip rendered behind the floating navigation dock.
 * On Android 12+ (API 31+), it blurs the live scrolling content captured in
 * [contentGraphicsLayer] clipped strictly to the bottom dock strip and feathered
 * softly at the top edge. On older Android versions, it uses a smooth translucent scrim.
 */
@Composable
fun FrostedBottomBackdrop(
    contentGraphicsLayer: GraphicsLayer,
    modifier: Modifier = Modifier
) {
    val colors = VyraTheme.colors
    val spacing = VyraTheme.spacing
    val navBarBottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    val stripHeight = spacing.frostedStripHeight + navBarBottom

    Box(
        modifier = modifier
            .fillMaxWidth()
            .height(stripHeight)
            .graphicsLayer {
                compositingStrategy = CompositingStrategy.Offscreen
            }
            .drawWithContent {
                drawContent()
                // Soft vertical mask so the frosted strip blends smoothly at its top edge
                drawRect(
                    brush = Brush.verticalGradient(
                        0.0f to Color.Transparent,
                        0.32f to Color.Black,
                        1.0f to Color.Black
                    ),
                    blendMode = BlendMode.DstIn
                )
            }
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .clipToBounds()
                    .blur(
                        radius = spacing.frostedBlurRadius,
                        edgeTreatment = BlurredEdgeTreatment.Rectangle
                    )
                    .drawWithContent {
                        val layerWidth = contentGraphicsLayer.size.width
                        val layerHeight = contentGraphicsLayer.size.height
                        if (layerWidth > 0 && layerHeight > 0) {
                            val topOffset = -(layerHeight.toFloat() - size.height)
                            translate(top = topOffset) {
                                drawLayer(contentGraphicsLayer)
                            }
                        }
                    }
            )
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(
                        Brush.verticalGradient(
                            colors = listOf(
                                colors.frostedTintTop,
                                colors.frostedTintBottom
                            )
                        )
                    )
            )
        } else {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(colors.surface.copy(alpha = 0.94f))
            )
        }
    }
}
