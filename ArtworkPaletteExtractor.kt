package com.vyra.music.ui.components

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import androidx.annotation.DrawableRes
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.tween
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.platform.LocalContext
import androidx.core.content.ContextCompat
import coil.imageLoader
import coil.request.ImageRequest
import coil.request.SuccessResult
import com.vyra.music.theme.VyraTheme
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlin.math.abs

/**
 * Extracts a restrained, theme-aware background tone from the active song's
 * album artwork so the player atmosphere adapts subtly without losing contrast.
 */
data class ArtworkMeshColors(
    val primary: Color,
    val secondary: Color,
    val tertiary: Color,
    val useDarkForeground: Boolean
)

@Composable
fun rememberAnimatedMeshGradientColors(
    artworkUrl: String?,
    @DrawableRes fallbackRes: Int?,
    defaultPrimary: Color = Color(0xFF2B1B38),
    defaultSecondary: Color = Color(0xFF1A1624),
    defaultTertiary: Color = Color(0xFF0E0D12)
): ArtworkMeshColors {
    val context = LocalContext.current
    var extractedTriple by remember { mutableStateOf<Triple<Color, Color, Color>?>(null) }

    LaunchedEffect(artworkUrl, fallbackRes) {
        extractedTriple = withContext(Dispatchers.IO) {
            extractMeshSeeds(context, artworkUrl, fallbackRes)
        }
    }

    val targetPrimary = extractedTriple?.first ?: defaultPrimary
    val targetSecondary = extractedTriple?.second ?: defaultSecondary
    val targetTertiary = extractedTriple?.third ?: defaultTertiary

    val animPrimary by animateColorAsState(
        targetValue = targetPrimary,
        animationSpec = tween(durationMillis = 600),
        label = "meshPrimary"
    )
    val animSecondary by animateColorAsState(
        targetValue = targetSecondary,
        animationSpec = tween(durationMillis = 600),
        label = "meshSecondary"
    )
    val animTertiary by animateColorAsState(
        targetValue = targetTertiary,
        animationSpec = tween(durationMillis = 600),
        label = "meshTertiary"
    )

    // Account for 25% black readability overlay when deciding light vs dark foreground text
    val avgLuminance = (animPrimary.luminance() + animSecondary.luminance() + animTertiary.luminance()) / 3f
    val effectiveLuminance = avgLuminance * 0.75f
    return ArtworkMeshColors(
        primary = animPrimary,
        secondary = animSecondary,
        tertiary = animTertiary,
        useDarkForeground = effectiveLuminance > 0.56f
    )
}

@Composable
fun rememberDynamicArtworkBackground(
    artworkUrl: String?,
    @DrawableRes fallbackRes: Int?,
    defaultBackground: Color = VyraTheme.colors.background,
    isDarkTheme: Boolean = VyraTheme.colors.isDark
): Color {
    val context = LocalContext.current
    var extractedSeed by remember { mutableStateOf<Color?>(null) }

    LaunchedEffect(artworkUrl, fallbackRes) {
        extractedSeed = withContext(Dispatchers.IO) {
            extractDominantSeedColor(context, artworkUrl, fallbackRes)
        }
    }

    val targetColor = remember(extractedSeed, defaultBackground, isDarkTheme) {
        val seed = extractedSeed ?: return@remember defaultBackground
        adaptSeedToThemeBackground(seed = seed, baseBackground = defaultBackground, isDarkTheme = isDarkTheme)
    }

    val animatedColor by animateColorAsState(
        targetValue = targetColor,
        animationSpec = tween(durationMillis = 520),
        label = "dynamicArtworkBg"
    )
    return animatedColor
}

internal fun adaptSeedToThemeBackground(
    seed: Color,
    baseBackground: Color,
    isDarkTheme: Boolean
): Color {
    val hsl = rgbToHsl(seed.red, seed.green, seed.blue)
    // Restrain saturation to avoid garish or neon backgrounds
    hsl[1] = hsl[1].coerceIn(0.08f, if (isDarkTheme) 0.42f else 0.34f)
    hsl[2] = if (isDarkTheme) {
        hsl[2].coerceIn(0.14f, 0.26f)
    } else {
        hsl[2].coerceIn(0.76f, 0.88f)
    }
    val tonedColor = hslToColor(hsl[0], hsl[1], hsl[2])
    return lerp(baseBackground, tonedColor, if (isDarkTheme) 0.65f else 0.48f)
}

internal fun rgbToHsl(r: Float, g: Float, b: Float): FloatArray {
    val max = maxOf(r, g, b)
    val min = minOf(r, g, b)
    val d = max - min
    val l = (max + min) / 2f
    val s = if (d == 0f) 0f else d / (1f - abs(2f * l - 1f))
    val h = when {
        d == 0f -> 0f
        max == r -> 60f * (((g - b) / d) % 6f)
        max == g -> 60f * (((b - r) / d) + 2f)
        else -> 60f * (((r - g) / d) + 4f)
    }.let { if (it < 0f) it + 360f else it }
    return floatArrayOf(h, s.coerceIn(0f, 1f), l.coerceIn(0f, 1f))
}

internal fun hslToColor(h: Float, s: Float, l: Float): Color {
    val c = (1f - abs(2f * l - 1f)) * s
    val x = c * (1f - abs((h / 60f) % 2f - 1f))
    val m = l - c / 2f
    val (r1, g1, b1) = when {
        h < 60f -> Triple(c, x, 0f)
        h < 120f -> Triple(x, c, 0f)
        h < 180f -> Triple(0f, c, x)
        h < 240f -> Triple(0f, x, c)
        h < 300f -> Triple(x, 0f, c)
        else -> Triple(c, 0f, x)
    }
    return Color(
        red = (r1 + m).coerceIn(0f, 1f),
        green = (g1 + m).coerceIn(0f, 1f),
        blue = (b1 + m).coerceIn(0f, 1f)
    )
}

private suspend fun extractMeshSeeds(
    context: Context,
    artworkUrl: String?,
    @DrawableRes fallbackRes: Int?
): Triple<Color, Color, Color>? {
    val drawable: Drawable? = if (!artworkUrl.isNullOrBlank()) {
        val request = ImageRequest.Builder(context)
            .data(artworkUrl)
            .size(48)
            .allowHardware(false)
            .build()
        (context.imageLoader.execute(request) as? SuccessResult)?.drawable
    } else {
        fallbackRes?.let { runCatching { ContextCompat.getDrawable(context, it) }.getOrNull() }
    }
    val resolved = drawable ?: fallbackRes?.let {
        runCatching { ContextCompat.getDrawable(context, it) }.getOrNull()
    } ?: return null
    val bitmap = drawableToSmallBitmap(resolved) ?: return null
    val top = sampleRegionColor(bitmap, 0, bitmap.height / 2) ?: return null
    val bottom = sampleRegionColor(bitmap, bitmap.height / 2, bitmap.height) ?: top
    val mid = lerp(top, Color.Black, 0.35f)
    return Triple(top, bottom, mid)
}

private fun sampleRegionColor(bitmap: Bitmap, yStart: Int, yEnd: Int): Color? {
    var rSum = 0L
    var gSum = 0L
    var bSum = 0L
    var weightSum = 0L
    for (y in yStart.coerceAtLeast(0) until yEnd.coerceAtMost(bitmap.height)) {
        for (x in 0 until bitmap.width) {
            val pixel = bitmap.getPixel(x, y)
            if (android.graphics.Color.alpha(pixel) < 128) continue
            val r = android.graphics.Color.red(pixel)
            val g = android.graphics.Color.green(pixel)
            val b = android.graphics.Color.blue(pixel)
            val hsl = rgbToHsl(r / 255f, g / 255f, b / 255f)
            val weight = (1L + (hsl[1] * 8f).toLong())
            rSum += r * weight
            gSum += g * weight
            bSum += b * weight
            weightSum += weight
        }
    }
    if (weightSum == 0L) return null
    return Color(
        red = (rSum / weightSum).toInt().coerceIn(0, 255),
        green = (gSum / weightSum).toInt().coerceIn(0, 255),
        blue = (bSum / weightSum).toInt().coerceIn(0, 255)
    )
}

private suspend fun extractDominantSeedColor(
    context: Context,
    artworkUrl: String?,
    @DrawableRes fallbackRes: Int?
): Color? {
    val drawable: Drawable? = if (!artworkUrl.isNullOrBlank()) {
        val request = ImageRequest.Builder(context)
            .data(artworkUrl)
            .size(48)
            .allowHardware(false)
            .build()
        (context.imageLoader.execute(request) as? SuccessResult)?.drawable
    } else {
        fallbackRes?.let { runCatching { ContextCompat.getDrawable(context, it) }.getOrNull() }
    }

    val fallbackDrawable = drawable ?: fallbackRes?.let {
        runCatching { ContextCompat.getDrawable(context, it) }.getOrNull()
    } ?: return null

    val bitmap = drawableToSmallBitmap(fallbackDrawable) ?: return null
    return sampleRepresentativeColor(bitmap)
}

private fun drawableToSmallBitmap(drawable: Drawable): Bitmap? {
    if (drawable is BitmapDrawable && drawable.bitmap != null) {
        val src = drawable.bitmap
        if (!src.isRecycled) {
            return Bitmap.createScaledBitmap(src, 24, 24, true)
        }
    }
    return runCatching {
        val bmp = Bitmap.createBitmap(24, 24, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        drawable.setBounds(0, 0, canvas.width, canvas.height)
        drawable.draw(canvas)
        bmp
    }.getOrNull()
}

private fun sampleRepresentativeColor(bitmap: Bitmap): Color? {
    var rSum = 0L
    var gSum = 0L
    var bSum = 0L
    var weightSum = 0L

    for (y in 0 until bitmap.height) {
        for (x in 0 until bitmap.width) {
            val pixel = bitmap.getPixel(x, y)
            val alpha = android.graphics.Color.alpha(pixel)
            if (alpha < 128) continue
            val r = android.graphics.Color.red(pixel)
            val g = android.graphics.Color.green(pixel)
            val b = android.graphics.Color.blue(pixel)
            val hsl = rgbToHsl(r / 255f, g / 255f, b / 255f)
            // Prefer mid-tone colorful pixels slightly over pure black/white borders
            val weight = (1L + (hsl[1] * 6f).toLong())
            rSum += r * weight
            gSum += g * weight
            bSum += b * weight
            weightSum += weight
        }
    }
    if (weightSum == 0L) return null
    val r = (rSum / weightSum).toInt().coerceIn(0, 255)
    val g = (gSum / weightSum).toInt().coerceIn(0, 255)
    val b = (bSum / weightSum).toInt().coerceIn(0, 255)
    return Color(r, g, b)
}
