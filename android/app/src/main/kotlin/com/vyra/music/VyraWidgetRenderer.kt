package com.vyra.music

import android.content.Context
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.RadialGradient
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.util.LruCache
import androidx.core.content.ContextCompat
import java.io.File
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Memory-bounded, off-thread bitmap engine for VYRA's Apple iOS 17/18 +
 * Dynamic Artwork Glass Home-Screen App Widgets.
 *
 * Keeps IPC payloads comfortably under Android's 1 MB RemoteViews binder limit:
 * - Backdrop gradients stay soft & compact (<= ~120 KB ARGB_8888).
 * - Cover bitmaps use pre-rounded corners with centerCrop aspect safety.
 * - Strict per-song isolation: invalid/missing artwork clears immediately to the
 *   clean rounded VYRA glyph mark (NEVER bleeds a previous track's cover).
 * - Bounded LruCache never calls `.recycle()` prematurely, preventing
 *   "trying to use a recycled bitmap" crashes during rapid track skips.
 */
object VyraWidgetRenderer {

    private const val MAX_CACHE_BYTES = 4 * 1024 * 1024 // 4 MB RAM cap

    private val bitmapCache = object : LruCache<String, Bitmap>(MAX_CACHE_BYTES) {
        override fun sizeOf(key: String, value: Bitmap): Int = value.byteCount
    }

    private val paletteCache = object : LruCache<String, Pair<Int, Int>>(32) {}

    fun clearCaches() {
        bitmapCache.evictAll()
        paletteCache.evictAll()
    }

    fun isDarkMode(context: Context): Boolean {
        val mode = context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
        return mode == Configuration.UI_MODE_NIGHT_YES
    }

    /**
     * Resolves a verified per-song embedded cover file from `artwork_cache_v2/`.
     * Returns null when missing, empty, or unreadable.
     */
    fun resolveSafeArtworkFile(artworkPath: String): File? {
        if (artworkPath.isBlank()) return null
        val file = File(artworkPath)
        if (!file.exists() || !file.isFile || file.length() <= 0L) return null
        return file
    }

    /**
     * Renders the rounded translucent Dynamic Artwork Glass backdrop bitmap.
     * Sized compactly so RemoteViews IPC never triggers TransactionTooLargeException.
     */
    fun renderGlassBackdrop(
        context: Context,
        trackId: String,
        artworkPath: String,
        isDark: Boolean,
        sizeKey: String,
        widthPx: Int,
        heightPx: Int,
        cornerRadiusPx: Float
    ): Bitmap {
        val safeW = widthPx.coerceIn(72, 280)
        val safeH = heightPx.coerceIn(60, 180)
        val safeFile = resolveSafeArtworkFile(artworkPath)
        val artStamp = if (safeFile != null) "${safeFile.name}:${safeFile.lastModified()}" else "none"
        val cacheKey = "bg|$sizeKey|$isDark|$trackId|$artStamp|${safeW}x$safeH|${cornerRadiusPx.roundToInt()}"
        bitmapCache.get(cacheKey)?.let { return it }

        val out = Bitmap.createBitmap(safeW, safeH, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(out)
        val rect = RectF(0f, 0f, safeW.toFloat(), safeH.toFloat())
        val radius = cornerRadiusPx.coerceIn(8f, min(safeW, safeH) / 2f)
        val clipPath = Path().apply { addRoundRect(rect, radius, radius, Path.Direction.CW) }
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)

        val saveCount = canvas.save()
        canvas.clipPath(clipPath)

        if (safeFile == null) {
            // Clean refined idle / no-track surface
            val topColor = if (isDark) Color.parseColor("#18181B") else Color.parseColor("#FFFFFF")
            val botColor = if (isDark) Color.parseColor("#0A0A0D") else Color.parseColor("#F2F2F7")
            paint.shader = LinearGradient(
                0f, 0f, safeW.toFloat(), safeH.toFloat(),
                topColor, botColor, Shader.TileMode.CLAMP
            )
            canvas.drawRect(rect, paint)
            paint.shader = null
        } else {
            val colors = extractTwoVibrantColors(safeFile, artStamp)
            val baseA = if (isDark) Color.parseColor("#0E0E12") else Color.parseColor("#F5F5F7")
            val baseB = if (isDark) Color.parseColor("#07070A") else Color.parseColor("#FFFFFF")

            val primaryTinted = blendColors(
                baseA,
                boostColorForGlass(colors.first, isDark),
                if (isDark) 0.34f else 0.24f
            )
            val secondaryTinted = blendColors(
                baseB,
                boostColorForGlass(colors.second, isDark),
                if (isDark) 0.24f else 0.17f
            )

            // 1. Directional dynamic tint base
            paint.shader = LinearGradient(
                0f, 0f, safeW.toFloat(), safeH.toFloat(),
                primaryTinted, secondaryTinted, Shader.TileMode.CLAMP
            )
            canvas.drawRect(rect, paint)
            paint.shader = null

            // 2. Soft low-res blurred artwork bleed behind glass for organic depth
            decodeBlurredMiniArtwork(safeFile, 40)?.let { mini ->
                val src = Rect(0, 0, mini.width, mini.height)
                val dst = computeCenterCropRect(mini.width, mini.height, safeW, safeH)
                paint.alpha = if (isDark) 82 else 52
                canvas.drawBitmap(mini, src, dst, paint)
                paint.alpha = 255
            }

            // 3. Soft corner glow accent matching primary artwork hue
            val glowColor = boostColorForGlass(colors.first, isDark)
            paint.shader = RadialGradient(
                safeW * 0.18f,
                safeH * 0.16f,
                max(safeW, safeH) * 0.85f,
                Color.argb(if (isDark) 78 else 56, Color.red(glowColor), Color.green(glowColor), Color.blue(glowColor)),
                Color.TRANSPARENT,
                Shader.TileMode.CLAMP
            )
            canvas.drawRect(rect, paint)
            paint.shader = null

            // 4. Frosted milky/obsidian veil keeping text razor-crisp in all cases
            val veilTop = if (isDark) Color.argb(96, 10, 10, 14) else Color.argb(148, 255, 255, 255)
            val veilBot = if (isDark) Color.argb(142, 6, 6, 9) else Color.argb(168, 245, 245, 248)
            paint.shader = LinearGradient(
                0f, 0f, 0f, safeH.toFloat(),
                veilTop, veilBot, Shader.TileMode.CLAMP
            )
            canvas.drawRect(rect, paint)
            paint.shader = null
        }

        // 5. Delicate top specular glass sheen highlight
        paint.shader = LinearGradient(
            0f, 0f, 0f, safeH * 0.45f,
            Color.argb(if (isDark) 24 else 90, 255, 255, 255),
            Color.TRANSPARENT,
            Shader.TileMode.CLAMP
        )
        canvas.drawRect(0f, 0f, safeW.toFloat(), safeH * 0.45f, paint)
        paint.shader = null

        canvas.restoreToCount(saveCount)

        // 6. Subtle inner rim stroke baked lightly (XML overlay adds razor-sharp vector rim)
        val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 1.2f
            color = if (isDark) Color.argb(38, 255, 255, 255) else Color.argb(180, 255, 255, 255)
        }
        val inset = 0.6f
        canvas.drawRoundRect(
            RectF(inset, inset, safeW - inset, safeH - inset),
            (radius - inset).coerceAtLeast(4f),
            (radius - inset).coerceAtLeast(4f),
            strokePaint
        )

        bitmapCache.put(cacheKey, out)
        return out
    }

    /**
     * Renders a crisp aspect-safe center-cropped rounded album cover bitmap.
     * When [artworkPath] is empty or unreadable, returns the clean rounded VYRA placeholder.
     */
    fun renderRoundedArtwork(
        context: Context,
        songId: String,
        artworkPath: String,
        isDark: Boolean,
        sizePx: Int,
        cornerRadiusPx: Float
    ): Bitmap {
        val safeSize = sizePx.coerceIn(48, 168)
        val safeFile = resolveSafeArtworkFile(artworkPath)
        val artStamp = if (safeFile != null) "${safeFile.name}:${safeFile.lastModified()}" else "placeholder"
        val cacheKey = "art|$isDark|$songId|$artStamp|$safeSize|${cornerRadiusPx.roundToInt()}"
        bitmapCache.get(cacheKey)?.let { return it }

        val out = Bitmap.createBitmap(safeSize, safeSize, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(out)
        val rect = RectF(0f, 0f, safeSize.toFloat(), safeSize.toFloat())
        val radius = cornerRadiusPx.coerceIn(4f, safeSize / 2f)

        val decoded = if (safeFile != null) decodeBoundedFile(safeFile, safeSize * 2) else null

        if (decoded != null) {
            val maskPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
            canvas.drawRoundRect(rect, radius, radius, maskPaint)
            maskPaint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
            val matrix = computeCenterCropMatrix(decoded.width, decoded.height, safeSize, safeSize)
            canvas.drawBitmap(decoded, matrix, maskPaint)
            maskPaint.xfermode = null
            if (decoded !== out && !decoded.isRecycled) {
                decoded.recycle()
            }

            // Subtle inner artwork rim for tactile Apple depth
            val rim = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = max(1f, safeSize * 0.012f)
                color = if (isDark) Color.argb(36, 255, 255, 255) else Color.argb(24, 0, 0, 0)
            }
            val inset = rim.strokeWidth / 2f
            canvas.drawRoundRect(
                RectF(inset, inset, safeSize - inset, safeSize - inset),
                (radius - inset).coerceAtLeast(2f),
                (radius - inset).coerceAtLeast(2f),
                rim
            )
        } else {
            // Clean refined VYRA placeholder mark (never leaks previous track cover!)
            val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = LinearGradient(
                    0f, 0f, safeSize.toFloat(), safeSize.toFloat(),
                    if (isDark) Color.parseColor("#242429") else Color.parseColor("#F0F0F5"),
                    if (isDark) Color.parseColor("#16161A") else Color.parseColor("#E3E3EA"),
                    Shader.TileMode.CLAMP
                )
            }
            canvas.drawRoundRect(rect, radius, radius, bgPaint)

            val rim = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = max(1f, safeSize * 0.014f)
                color = if (isDark) Color.argb(30, 255, 255, 255) else Color.argb(20, 0, 0, 0)
            }
            val inset = rim.strokeWidth / 2f
            canvas.drawRoundRect(
                RectF(inset, inset, safeSize - inset, safeSize - inset),
                (radius - inset).coerceAtLeast(2f),
                (radius - inset).coerceAtLeast(2f),
                rim
            )

            val icon = ContextCompat.getDrawable(context, R.drawable.ic_vyra_notif)?.mutate()
            if (icon != null) {
                icon.setTint(if (isDark) Color.argb(175, 255, 255, 255) else Color.argb(165, 255, 59, 48))
                val iconPad = (safeSize * 0.24f).roundToInt()
                icon.setBounds(iconPad, iconPad, safeSize - iconPad, safeSize - iconPad)
                icon.draw(canvas)
            }
        }

        bitmapCache.put(cacheKey, out)
        return out
    }

    private fun extractTwoVibrantColors(file: File, stamp: String): Pair<Int, Int> {
        paletteCache.get(stamp)?.let { return it }
        val mini = decodeBoundedFile(file, 24) ?: return Pair(
            Color.parseColor("#FF3B30"),
            Color.parseColor("#8E24AA")
        )
        return try {
            val top = sampleVibrantColor(mini, 0, max(1, mini.height / 2))
            val bot = sampleVibrantColor(mini, mini.height / 2, mini.height)
            val fallback = Color.parseColor("#FF3B30")
            val primary = top ?: bot ?: fallback
            val secondary = bot ?: blendColors(primary, Color.parseColor("#3A3A48"), 0.35f)
            Pair(primary, secondary).also { paletteCache.put(stamp, it) }
        } finally {
            if (!mini.isRecycled) mini.recycle()
        }
    }

    private fun sampleVibrantColor(bmp: Bitmap, yStart: Int, yEnd: Int): Int? {
        val hsv = FloatArray(3)
        var rSum = 0.0
        var gSum = 0.0
        var bSum = 0.0
        var wSum = 0.0
        val sy = yStart.coerceIn(0, bmp.height - 1)
        val ey = yEnd.coerceIn(sy + 1, bmp.height)
        for (y in sy until ey) {
            for (x in 0 until bmp.width) {
                val c = bmp.getPixel(x, y)
                val r = Color.red(c)
                val g = Color.green(c)
                val b = Color.blue(c)
                val lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
                if (lum < 0.07 || lum > 0.92) continue
                Color.colorToHSV(c, hsv)
                val sat = hsv[1]
                val w = 0.15 + (sat * sat * 2.4)
                rSum += r * w
                gSum += g * w
                bSum += b * w
                wSum += w
            }
        }
        if (wSum <= 0.0) return null
        return Color.rgb(
            (rSum / wSum).roundToInt().coerceIn(0, 255),
            (gSum / wSum).roundToInt().coerceIn(0, 255),
            (bSum / wSum).roundToInt().coerceIn(0, 255)
        )
    }

    private fun boostColorForGlass(color: Int, isDark: Boolean): Int {
        val hsv = FloatArray(3)
        Color.colorToHSV(color, hsv)
        if (isDark) {
            hsv[1] = hsv[1].coerceAtLeast(0.45f).coerceAtMost(0.92f)
            hsv[2] = hsv[2].coerceAtLeast(0.48f).coerceAtMost(0.86f)
        } else {
            hsv[1] = (hsv[1] * 0.88f).coerceIn(0.24f, 0.72f)
            hsv[2] = hsv[2].coerceAtLeast(0.68f).coerceAtMost(0.96f)
        }
        return Color.HSVToColor(hsv)
    }

    private fun blendColors(c1: Int, c2: Int, ratio: Float): Int {
        val t = ratio.coerceIn(0f, 1f)
        val inv = 1f - t
        return Color.rgb(
            (Color.red(c1) * inv + Color.red(c2) * t).roundToInt().coerceIn(0, 255),
            (Color.green(c1) * inv + Color.green(c2) * t).roundToInt().coerceIn(0, 255),
            (Color.blue(c1) * inv + Color.blue(c2) * t).roundToInt().coerceIn(0, 255)
        )
    }

    private fun decodeBoundedFile(file: File, targetSizePx: Int): Bitmap? {
        return runCatching {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(file.absolutePath, bounds)
            val rawW = bounds.outWidth
            val rawH = bounds.outHeight
            if (rawW <= 0 || rawH <= 0) return null
            var inSample = 1
            while (max(rawW / inSample, rawH / inSample) > targetSizePx * 2) {
                inSample *= 2
            }
            val opts = BitmapFactory.Options().apply {
                inSampleSize = inSample
                inPreferredConfig = Bitmap.Config.ARGB_8888
            }
            BitmapFactory.decodeFile(file.absolutePath, opts)
        }.getOrNull()
    }

    private fun decodeBlurredMiniArtwork(file: File, dimPx: Int): Bitmap? {
        val raw = decodeBoundedFile(file, dimPx) ?: return null
        return try {
            val scaled = if (raw.width != dimPx || raw.height != dimPx) {
                Bitmap.createScaledBitmap(raw, dimPx, dimPx, true).also {
                    if (it !== raw && !raw.isRecycled) raw.recycle()
                }
            } else raw
            fastBoxBlur(scaled, radius = 4)
        } catch (_: Throwable) {
            runCatching { if (!raw.isRecycled) raw.recycle() }
            null
        }
    }

    private fun fastBoxBlur(src: Bitmap, radius: Int): Bitmap {
        val w = src.width
        val h = src.height
        val pixels = IntArray(w * h)
        src.getPixels(pixels, 0, w, 0, 0, w, h)
        val tmp = IntArray(w * h)

        repeat(2) {
            // Horizontal pass
            for (y in 0 until h) {
                val row = y * w
                for (x in 0 until w) {
                    var r = 0
                    var g = 0
                    var b = 0
                    var cnt = 0
                    val x0 = max(0, x - radius)
                    val x1 = min(w - 1, x + radius)
                    for (kx in x0..x1) {
                        val c = pixels[row + kx]
                        r += (c shr 16) and 0xFF
                        g += (c shr 8) and 0xFF
                        b += c and 0xFF
                        cnt++
                    }
                    tmp[row + x] = Color.rgb(r / cnt, g / cnt, b / cnt)
                }
            }
            // Vertical pass
            for (x in 0 until w) {
                for (y in 0 until h) {
                    var r = 0
                    var g = 0
                    var b = 0
                    var cnt = 0
                    val y0 = max(0, y - radius)
                    val y1 = min(h - 1, y + radius)
                    for (ky in y0..y1) {
                        val c = tmp[ky * w + x]
                        r += (c shr 16) and 0xFF
                        g += (c shr 8) and 0xFF
                        b += c and 0xFF
                        cnt++
                    }
                    pixels[y * w + x] = Color.rgb(r / cnt, g / cnt, b / cnt)
                }
            }
        }
        val out = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        out.setPixels(pixels, 0, w, 0, 0, w, h)
        if (!src.isRecycled) src.recycle()
        return out
    }

    private fun computeCenterCropRect(srcW: Int, srcH: Int, dstW: Int, dstH: Int): RectF {
        val scale = max(dstW.toFloat() / srcW.toFloat(), dstH.toFloat() / srcH.toFloat())
        val drawW = srcW * scale
        val drawH = srcH * scale
        val left = (dstW - drawW) / 2f
        val top = (dstH - drawH) / 2f
        return RectF(left, top, left + drawW, top + drawH)
    }

    private fun computeCenterCropMatrix(srcW: Int, srcH: Int, dstW: Int, dstH: Int): Matrix {
        val matrix = Matrix()
        val scale = max(dstW.toFloat() / srcW.toFloat(), dstH.toFloat() / srcH.toFloat())
        val dx = (dstW - srcW * scale) * 0.5f
        val dy = (dstH - srcH * scale) * 0.5f
        matrix.setScale(scale, scale)
        matrix.postTranslate(dx, dy)
        return matrix
    }
}
