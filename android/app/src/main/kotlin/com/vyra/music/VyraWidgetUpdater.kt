package com.vyra.music

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import java.util.Locale
import java.util.concurrent.Executors
import kotlin.math.abs
import kotlin.math.max

object VyraWidgetUpdater {

    private val executor = Executors.newSingleThreadExecutor { r ->
        Thread(r, "vyra-widget-renderer").apply { isDaemon = true }
    }

    const val ACTION_PLAY_PAUSE = "com.vyra.music.widget.ACTION_PLAY_PAUSE"
    const val ACTION_NEXT = "com.vyra.music.widget.ACTION_NEXT"
    const val ACTION_PREV = "com.vyra.music.widget.ACTION_PREV"
    const val ACTION_TOGGLE_FAVORITE = "com.vyra.music.widget.ACTION_TOGGLE_FAVORITE"
    const val ACTION_PLAY_TRACK = "com.vyra.music.widget.ACTION_PLAY_TRACK"

    const val EXTRA_WIDGET_COMMAND = "vyra_widget_command"
    const val EXTRA_TRACK_ID = "vyra_widget_track_id"

    const val CMD_OPEN_PLAYER = "open_player"
    const val CMD_PLAY_PAUSE = "play_pause"
    const val CMD_NEXT = "next"
    const val CMD_PREV = "prev"
    const val CMD_TOGGLE_FAVORITE = "toggle_favorite"
    const val CMD_PLAY_TRACK = "play_track"

    fun enqueueUpdateAll(context: Context, onComplete: (() -> Unit)? = null) {
        val appContext = context.applicationContext
        executor.execute {
            runCatching {
                val state = VyraWidgetStore.load(appContext)
                updateAllSync(appContext, state)
            }
            onComplete?.invoke()
        }
    }

    fun enqueueUpdateProvider(
        context: Context,
        providerClass: Class<*>,
        appWidgetIds: IntArray,
        onComplete: (() -> Unit)? = null
    ) {
        val appContext = context.applicationContext
        executor.execute {
            runCatching {
                val mgr = AppWidgetManager.getInstance(appContext)
                val state = VyraWidgetStore.load(appContext)
                val isDark = VyraWidgetRenderer.isDarkMode(appContext)
                appWidgetIds.forEach { id ->
                    val opts = runCatching { mgr.getAppWidgetOptions(id) }.getOrNull()
                    val views = buildViewsForProvider(appContext, providerClass, id, state, isDark, opts)
                    if (views != null) mgr.updateAppWidget(id, views)
                }
            }
            onComplete?.invoke()
        }
    }

    fun saveAndUpdateAllAsync(context: Context, state: VyraWidgetState) {
        val appContext = context.applicationContext
        VyraWidgetStore.save(appContext, state)
        executor.execute {
            runCatching { updateAllSync(appContext, state) }
        }
    }

    private fun updateAllSync(context: Context, state: VyraWidgetState) {
        val mgr = AppWidgetManager.getInstance(context)
        val isDark = VyraWidgetRenderer.isDarkMode(context)
        val providers = listOf(
            VyraNowPlayingWidgetProvider::class.java,
            VyraMiniBarWidgetProvider::class.java,
            VyraPlayerShelfWidgetProvider::class.java
        )
        for (cls in providers) {
            val ids = mgr.getAppWidgetIds(ComponentName(context, cls))
            for (id in ids) {
                val opts = runCatching { mgr.getAppWidgetOptions(id) }.getOrNull()
                val views = buildViewsForProvider(context, cls, id, state, isDark, opts)
                if (views != null) mgr.updateAppWidget(id, views)
            }
        }
    }

    private fun buildViewsForProvider(
        context: Context,
        providerClass: Class<*>,
        appWidgetId: Int,
        state: VyraWidgetState,
        isDark: Boolean,
        options: Bundle?
    ): RemoteViews? {
        return when (providerClass) {
            VyraNowPlayingWidgetProvider::class.java ->
                buildNowPlayingViews(context, appWidgetId, state, isDark, options)
            VyraMiniBarWidgetProvider::class.java ->
                buildMiniBarViews(context, appWidgetId, state, isDark, options)
            VyraPlayerShelfWidgetProvider::class.java ->
                buildPlayerShelfViews(context, appWidgetId, state, isDark, options)
            else -> null
        }
    }

    // -------------------------------------------------------------------------
    // 1. 2x2 Square — VYRA Now Playing
    // -------------------------------------------------------------------------
    private fun buildNowPlayingViews(
        context: Context,
        appWidgetId: Int,
        state: VyraWidgetState,
        isDark: Boolean,
        options: Bundle?
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_now_playing)
        val minW = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 150) ?: 150
        val minH = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 150) ?: 150
        val bgW = 168
        val bgH = ((bgW * (minH.toFloat() / max(90, minW).toFloat())).toInt()).coerceIn(124, 180)
        val cornerPx = bgW * (24f / max(110f, minW.toFloat()))

        val bg = VyraWidgetRenderer.renderGlassBackdrop(
            context = context,
            trackId = if (state.hasTrack) state.trackId else "",
            artworkPath = if (state.hasTrack) state.artworkPath else "",
            isDark = isDark,
            sizeKey = "np",
            widthPx = bgW,
            heightPx = bgH,
            cornerRadiusPx = cornerPx
        )
        views.setImageViewBitmap(R.id.widget_bg, bg)
        views.setImageViewResource(
            R.id.widget_rim,
            if (isDark) R.drawable.vyra_widget_rim_dark_24 else R.drawable.vyra_widget_rim_light_24
        )

        val art = VyraWidgetRenderer.renderRoundedArtwork(
            context = context,
            songId = if (state.hasTrack) state.trackId else "",
            artworkPath = if (state.hasTrack) state.artworkPath else "",
            isDark = isDark,
            sizePx = 136,
            cornerRadiusPx = 28f
        )
        views.setImageViewBitmap(R.id.widget_art, art)

        val titleColor = ContextCompat.getColor(context, R.color.vyra_widget_title)
        val subtitleColor = ContextCompat.getColor(context, R.color.vyra_widget_subtitle)
        views.setTextColor(R.id.widget_title, titleColor)
        views.setTextColor(R.id.widget_artist, subtitleColor)

        if (state.hasTrack) {
            views.setTextViewText(R.id.widget_title, state.title)
            views.setTextViewText(R.id.widget_artist, state.artist.ifBlank { "VYRA" })
        } else {
            views.setTextViewText(R.id.widget_title, "VYRA")
            views.setTextViewText(R.id.widget_artist, "Ready to play")
        }

        // Subtle top-right VYRA mark & live Apple-red dot when playing
        views.setViewVisibility(R.id.widget_live_dot, if (state.isPlaying) View.VISIBLE else View.GONE)
        views.setViewVisibility(R.id.widget_brand_mark, if (state.isPlaying) View.GONE else View.VISIBLE)
        views.setInt(
            R.id.widget_brand_mark,
            "setColorFilter",
            ContextCompat.getColor(context, R.color.vyra_widget_brand_tint)
        )

        // Play / Pause circular Apple-Red accent button
        views.setImageViewResource(
            R.id.widget_btn_play_pause,
            if (state.isPlaying) R.drawable.vyra_widget_ic_pause else R.drawable.vyra_widget_ic_play
        )
        views.setInt(
            R.id.widget_btn_play_pause,
            "setBackgroundResource",
            if (isDark) R.drawable.vyra_widget_play_circle_dark else R.drawable.vyra_widget_play_circle_light
        )
        views.setContentDescription(
            R.id.widget_btn_play_pause,
            if (state.isPlaying) "Pause" else "Play"
        )

        // Bottom razor-thin progress hairline (hidden cleanly when idle/no duration)
        if (state.hasTrack && state.durationMs > 0L) {
            views.setViewVisibility(R.id.widget_progress, View.VISIBLE)
            views.setProgressBar(R.id.widget_progress, 1000, state.progressPermille(), false)
        } else {
            views.setViewVisibility(R.id.widget_progress, View.GONE)
        }

        val slot = 1000 + (abs(appWidgetId) % 200) * 10
        views.setOnClickPendingIntent(
            R.id.widget_root,
            openAppPendingIntent(context, slot + 1, CMD_OPEN_PLAYER, "")
        )
        views.setOnClickPendingIntent(
            R.id.widget_btn_play_pause,
            actionPendingIntent(context, slot + 2, ACTION_PLAY_PAUSE, "")
        )
        return views
    }

    // -------------------------------------------------------------------------
    // 2. 4x1 Slim Capsule Bar — VYRA Mini Bar
    // -------------------------------------------------------------------------
    private fun buildMiniBarViews(
        context: Context,
        appWidgetId: Int,
        state: VyraWidgetState,
        isDark: Boolean,
        options: Bundle?
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_mini_bar)
        val minW = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 280) ?: 280
        val minH = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 64) ?: 64
        val bgW = 264
        val bgH = ((bgW * (minH.toFloat() / max(180, minW).toFloat())).toInt()).coerceIn(60, 104)
        val cornerPx = bgW * (23f / max(180f, minW.toFloat()))

        val bg = VyraWidgetRenderer.renderGlassBackdrop(
            context = context,
            trackId = if (state.hasTrack) state.trackId else "",
            artworkPath = if (state.hasTrack) state.artworkPath else "",
            isDark = isDark,
            sizeKey = "mb",
            widthPx = bgW,
            heightPx = bgH,
            cornerRadiusPx = cornerPx
        )
        views.setImageViewBitmap(R.id.widget_bg, bg)
        views.setImageViewResource(
            R.id.widget_rim,
            if (isDark) R.drawable.vyra_widget_rim_dark_23 else R.drawable.vyra_widget_rim_light_23
        )

        val art = VyraWidgetRenderer.renderRoundedArtwork(
            context = context,
            songId = if (state.hasTrack) state.trackId else "",
            artworkPath = if (state.hasTrack) state.artworkPath else "",
            isDark = isDark,
            sizePx = 112,
            cornerRadiusPx = 26f
        )
        views.setImageViewBitmap(R.id.widget_art, art)

        views.setTextColor(R.id.widget_title, ContextCompat.getColor(context, R.color.vyra_widget_title))
        views.setTextColor(R.id.widget_artist, ContextCompat.getColor(context, R.color.vyra_widget_subtitle))

        if (state.hasTrack) {
            views.setTextViewText(R.id.widget_title, state.title)
            views.setTextViewText(R.id.widget_artist, state.artist.ifBlank { "VYRA" })
        } else {
            views.setTextViewText(R.id.widget_title, "VYRA")
            views.setTextViewText(R.id.widget_artist, "Ready to play")
        }

        // Show subtle live Apple-red dot right next to text when playing
        views.setViewVisibility(R.id.widget_live_dot, if (state.isPlaying) View.VISIBLE else View.GONE)

        // Delicate progress hairline beneath title/artist (only when track has duration)
        if (state.hasTrack && state.durationMs > 0L) {
            views.setViewVisibility(R.id.widget_progress, View.VISIBLE)
            views.setProgressBar(R.id.widget_progress, 1000, state.progressPermille(), false)
        } else {
            views.setViewVisibility(R.id.widget_progress, View.GONE)
        }

        // Show Previous button gracefully ONLY when resized wide enough
        views.setViewVisibility(R.id.widget_btn_prev, if (minW >= 320) View.VISIBLE else View.GONE)

        // Transport tinting (Play/Pause gets soft Apple-red circle when playing, neutral/red-tinted when paused)
        val iconTint = ContextCompat.getColor(context, R.color.vyra_widget_title)
        views.setInt(R.id.widget_btn_prev, "setColorFilter", iconTint)
        views.setInt(R.id.widget_btn_next, "setColorFilter", iconTint)

        if (state.isPlaying) {
            views.setImageViewResource(R.id.widget_btn_play_pause, R.drawable.vyra_widget_ic_pause)
            views.setInt(
                R.id.widget_btn_play_pause,
                "setBackgroundResource",
                if (isDark) R.drawable.vyra_widget_play_circle_dark else R.drawable.vyra_widget_play_circle_light
            )
            views.setInt(R.id.widget_btn_play_pause, "setColorFilter", 0xFFFFFFFF.toInt())
        } else {
            views.setImageViewResource(R.id.widget_btn_play_pause, R.drawable.vyra_widget_ic_play)
            views.setInt(
                R.id.widget_btn_play_pause,
                "setBackgroundResource",
                if (isDark) R.drawable.vyra_widget_play_soft_dark else R.drawable.vyra_widget_play_soft_light
            )
            views.setInt(
                R.id.widget_btn_play_pause,
                "setColorFilter",
                ContextCompat.getColor(context, R.color.vyra_widget_accent)
            )
        }
        views.setContentDescription(
            R.id.widget_btn_play_pause,
            if (state.isPlaying) "Pause" else "Play"
        )

        val slot = 3000 + (abs(appWidgetId) % 200) * 10
        views.setOnClickPendingIntent(
            R.id.widget_root,
            openAppPendingIntent(context, slot + 1, CMD_OPEN_PLAYER, "")
        )
        views.setOnClickPendingIntent(
            R.id.widget_btn_prev,
            actionPendingIntent(context, slot + 2, ACTION_PREV, "")
        )
        views.setOnClickPendingIntent(
            R.id.widget_btn_play_pause,
            actionPendingIntent(context, slot + 3, ACTION_PLAY_PAUSE, "")
        )
        views.setOnClickPendingIntent(
            R.id.widget_btn_next,
            actionPendingIntent(context, slot + 4, ACTION_NEXT, "")
        )
        return views
    }

    // -------------------------------------------------------------------------
    // 3. 4x2 Flagship Card — VYRA Player & Shelf
    // -------------------------------------------------------------------------
    private fun buildPlayerShelfViews(
        context: Context,
        appWidgetId: Int,
        state: VyraWidgetState,
        isDark: Boolean,
        options: Bundle?
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_player_shelf)
        val minW = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 300) ?: 300
        val minH = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 140) ?: 140
        val bgW = 248
        val bgH = ((bgW * (minH.toFloat() / max(200, minW).toFloat())).toInt()).coerceIn(108, 152)
        val cornerPx = bgW * (24f / max(200f, minW.toFloat()))

        val bg = VyraWidgetRenderer.renderGlassBackdrop(
            context = context,
            trackId = if (state.hasTrack) state.trackId else "",
            artworkPath = if (state.hasTrack) state.artworkPath else "",
            isDark = isDark,
            sizeKey = "ps",
            widthPx = bgW,
            heightPx = bgH,
            cornerRadiusPx = cornerPx
        )
        views.setImageViewBitmap(R.id.widget_bg, bg)
        views.setImageViewResource(
            R.id.widget_rim,
            if (isDark) R.drawable.vyra_widget_rim_dark_24 else R.drawable.vyra_widget_rim_light_24
        )

        val art = VyraWidgetRenderer.renderRoundedArtwork(
            context = context,
            songId = if (state.hasTrack) state.trackId else "",
            artworkPath = if (state.hasTrack) state.artworkPath else "",
            isDark = isDark,
            sizePx = 136,
            cornerRadiusPx = 28f
        )
        views.setImageViewBitmap(R.id.widget_art, art)

        val titleColor = ContextCompat.getColor(context, R.color.vyra_widget_title)
        val subtitleColor = ContextCompat.getColor(context, R.color.vyra_widget_subtitle)
        val accentColor = ContextCompat.getColor(context, R.color.vyra_widget_accent)
        views.setTextColor(R.id.widget_title, titleColor)
        views.setTextColor(R.id.widget_artist, subtitleColor)
        views.setTextColor(R.id.widget_elapsed, subtitleColor)
        views.setTextColor(R.id.widget_remaining, subtitleColor)

        val slot = 5000 + (abs(appWidgetId) % 200) * 10
        val quickIds = listOf(
            R.id.widget_quick_1,
            R.id.widget_quick_2,
            R.id.widget_quick_3,
            R.id.widget_quick_4
        )

        if (state.hasTrack) {
            views.setTextViewText(R.id.widget_title, state.title)
            views.setTextViewText(R.id.widget_artist, state.artist.ifBlank { "VYRA" })

            // Top-right favorite heart toggle (real synced state!)
            views.setViewVisibility(R.id.widget_btn_favorite, View.VISIBLE)
            views.setImageViewResource(
                R.id.widget_btn_favorite,
                if (state.isFavorite) R.drawable.vyra_widget_ic_heart_filled else R.drawable.vyra_widget_ic_heart_outline
            )
            views.setInt(
                R.id.widget_btn_favorite,
                "setColorFilter",
                if (state.isFavorite) accentColor else subtitleColor
            )
            views.setContentDescription(
                R.id.widget_btn_favorite,
                if (state.isFavorite) "Remove from favorites" else "Add to favorites"
            )
            views.setOnClickPendingIntent(
                R.id.widget_btn_favorite,
                actionPendingIntent(context, slot + 5, ACTION_TOGGLE_FAVORITE, state.trackId)
            )

            // Compact real streak badge (only when streakDays > 0)
            if (state.streakDays > 0) {
                views.setViewVisibility(R.id.widget_streak_pill, View.VISIBLE)
                views.setTextViewText(R.id.widget_streak_text, "${state.streakDays}d")
            } else {
                views.setViewVisibility(R.id.widget_streak_pill, View.GONE)
            }

            // Progress hairline + elapsed / -remaining
            if (state.durationMs > 0L) {
                val effPos = state.effectivePositionMs()
                val remaining = (state.durationMs - effPos).coerceAtLeast(0L)
                views.setViewVisibility(R.id.widget_progress_group, View.VISIBLE)
                views.setProgressBar(R.id.widget_progress, 1000, state.progressPermille(), false)
                views.setTextViewText(R.id.widget_elapsed, formatTimeMs(effPos))
                views.setTextViewText(R.id.widget_remaining, "-${formatTimeMs(remaining)}")
            } else {
                views.setViewVisibility(R.id.widget_progress_group, View.GONE)
            }

            // Active playback transport cluster on the left
            views.setViewVisibility(R.id.widget_controls_row, View.VISIBLE)
            views.setInt(R.id.widget_btn_prev, "setColorFilter", titleColor)
            views.setInt(R.id.widget_btn_next, "setColorFilter", titleColor)
            views.setImageViewResource(
                R.id.widget_btn_play_pause,
                if (state.isPlaying) R.drawable.vyra_widget_ic_pause else R.drawable.vyra_widget_ic_play
            )
            views.setInt(
                R.id.widget_btn_play_pause,
                "setBackgroundResource",
                if (isDark) R.drawable.vyra_widget_play_circle_dark else R.drawable.vyra_widget_play_circle_light
            )
            views.setContentDescription(
                R.id.widget_btn_play_pause,
                if (state.isPlaying) "Pause" else "Play"
            )

            // Up to 3 Quick Songs mini artwork tiles on the right
            val displayQuick = state.quickTracks
                .filter { it.id != state.trackId }
                .take(3)
                .ifEmpty { state.quickTracks.take(3) }
            bindQuickTiles(context, views, quickIds, displayQuick, maxCount = 3, isDark = isDark, baseSlot = slot + 6)
        } else {
            // Refined clean idle state (zero fake titles!)
            views.setTextViewText(R.id.widget_title, "VYRA")
            views.setTextViewText(R.id.widget_artist, "Ready to play")
            views.setViewVisibility(R.id.widget_btn_favorite, View.GONE)
            views.setViewVisibility(R.id.widget_progress_group, View.GONE)
            views.setViewVisibility(R.id.widget_controls_row, View.GONE)

            if (state.streakDays > 0) {
                views.setViewVisibility(R.id.widget_streak_pill, View.VISIBLE)
                views.setTextViewText(R.id.widget_streak_text, "${state.streakDays}d")
            } else {
                views.setViewVisibility(R.id.widget_streak_pill, View.GONE)
            }

            // Show up to 4 real Quick Songs covers across bottom row when library is loaded
            bindQuickTiles(context, views, quickIds, state.quickTracks.take(4), maxCount = 4, isDark = isDark, baseSlot = slot + 6)
        }

        views.setOnClickPendingIntent(
            R.id.widget_root,
            openAppPendingIntent(context, slot + 1, CMD_OPEN_PLAYER, "")
        )
        views.setOnClickPendingIntent(
            R.id.widget_btn_prev,
            actionPendingIntent(context, slot + 2, ACTION_PREV, "")
        )
        views.setOnClickPendingIntent(
            R.id.widget_btn_play_pause,
            actionPendingIntent(context, slot + 3, ACTION_PLAY_PAUSE, "")
        )
        views.setOnClickPendingIntent(
            R.id.widget_btn_next,
            actionPendingIntent(context, slot + 4, ACTION_NEXT, "")
        )
        return views
    }

    private fun bindQuickTiles(
        context: Context,
        views: RemoteViews,
        tileIds: List<Int>,
        tracks: List<VyraWidgetQuickTrack>,
        maxCount: Int,
        isDark: Boolean,
        baseSlot: Int
    ) {
        for (i in tileIds.indices) {
            val viewId = tileIds[i]
            val track = if (i < maxCount) tracks.getOrNull(i) else null
            if (track != null) {
                val bmp = VyraWidgetRenderer.renderRoundedArtwork(
                    context = context,
                    songId = track.id,
                    artworkPath = track.artworkPath,
                    isDark = isDark,
                    sizePx = 80,
                    cornerRadiusPx = 18f
                )
                views.setViewVisibility(viewId, View.VISIBLE)
                views.setImageViewBitmap(viewId, bmp)
                views.setContentDescription(viewId, track.title.ifBlank { "Play track" })
                views.setOnClickPendingIntent(
                    viewId,
                    actionPendingIntent(context, baseSlot + i, ACTION_PLAY_TRACK, track.id)
                )
            } else {
                views.setViewVisibility(viewId, View.GONE)
            }
        }
    }

    private fun actionPendingIntent(
        context: Context,
        requestCode: Int,
        action: String,
        trackId: String
    ): PendingIntent {
        val intent = Intent(context, VyraWidgetActionReceiver::class.java).apply {
            this.action = action
            if (trackId.isNotEmpty()) putExtra(EXTRA_TRACK_ID, trackId)
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getBroadcast(context, requestCode, intent, flags)
    }

    private fun openAppPendingIntent(
        context: Context,
        requestCode: Int,
        command: String,
        trackId: String
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_WIDGET_COMMAND, command)
            if (trackId.isNotEmpty()) putExtra(EXTRA_TRACK_ID, trackId)
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getActivity(context, requestCode, intent, flags)
    }

    private fun formatTimeMs(ms: Long): String {
        val totalSec = (ms.coerceAtLeast(0L) / 1000L).toInt()
        val m = totalSec / 60
        val s = totalSec % 60
        return String.format(Locale.US, "%d:%02d", m, s)
    }
}
