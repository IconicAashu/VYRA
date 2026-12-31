package com.vyra.music

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.os.Bundle

/**
 * 2x2 Square — `VYRA Now Playing` home-screen widget.
 */
class VyraNowPlayingWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        val pending = goAsync()
        VyraWidgetUpdater.enqueueUpdateProvider(context, javaClass, appWidgetIds) {
            pending.finish()
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        val pending = goAsync()
        VyraWidgetUpdater.enqueueUpdateProvider(context, javaClass, intArrayOf(appWidgetId)) {
            pending.finish()
        }
    }
}
