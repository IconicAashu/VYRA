package com.vyra.music

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.view.KeyEvent
import com.ryanheise.audioservice.MediaButtonReceiver

/**
 * Handles direct taps on VYRA Home-Screen Widget transport buttons, Favorite
 * toggle, and Quick-Song tiles safely even when the app is backgrounded or
 * freshly woken from a killed state.
 */
class VyraWidgetActionReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        val trackId = intent.getStringExtra(VyraWidgetUpdater.EXTRA_TRACK_ID).orEmpty()

        val command = when (action) {
            VyraWidgetUpdater.ACTION_PLAY_PAUSE -> VyraWidgetUpdater.CMD_PLAY_PAUSE
            VyraWidgetUpdater.ACTION_NEXT -> VyraWidgetUpdater.CMD_NEXT
            VyraWidgetUpdater.ACTION_PREV -> VyraWidgetUpdater.CMD_PREV
            VyraWidgetUpdater.ACTION_TOGGLE_FAVORITE -> VyraWidgetUpdater.CMD_TOGGLE_FAVORITE
            VyraWidgetUpdater.ACTION_PLAY_TRACK -> VyraWidgetUpdater.CMD_PLAY_TRACK
            Intent.ACTION_CONFIGURATION_CHANGED -> {
                val pending = goAsync()
                VyraWidgetUpdater.enqueueUpdateAll(context) { pending.finish() }
                return
            }
            else -> return
        }

        // Fast path: live Dart bridge is attached (foreground OR backgrounded!)
        val bridge = VyraNativeBridge.activeInstance
        if (bridge != null && bridge.dispatchWidgetCommand(command, trackId)) {
            return
        }

        // Cold fallback for media controls: forward standard MEDIA_BUTTON event
        val keyCode = when (action) {
            VyraWidgetUpdater.ACTION_PLAY_PAUSE -> KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE
            VyraWidgetUpdater.ACTION_NEXT -> KeyEvent.KEYCODE_MEDIA_NEXT
            VyraWidgetUpdater.ACTION_PREV -> KeyEvent.KEYCODE_MEDIA_PREVIOUS
            else -> -1
        }
        if (keyCode != -1) {
            val handled = runCatching {
                val down = Intent(Intent.ACTION_MEDIA_BUTTON).apply {
                    setClass(context, MediaButtonReceiver::class.java)
                    putExtra(Intent.EXTRA_KEY_EVENT, KeyEvent(KeyEvent.ACTION_DOWN, keyCode))
                }
                val up = Intent(Intent.ACTION_MEDIA_BUTTON).apply {
                    setClass(context, MediaButtonReceiver::class.java)
                    putExtra(Intent.EXTRA_KEY_EVENT, KeyEvent(KeyEvent.ACTION_UP, keyCode))
                }
                context.sendBroadcast(down)
                context.sendBroadcast(up)
                true
            }.getOrDefault(false)
            if (handled && action != VyraWidgetUpdater.ACTION_PLAY_PAUSE) return
            // If no active media session was alive (killed process), fall through & wake app cleanly!
            if (handled && VyraWidgetStore.load(context).hasTrack) return
        }

        // Cold wake MainActivity with pending command (e.g. Quick Song tile or Favorite)
        runCatching {
            val launch = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(VyraWidgetUpdater.EXTRA_WIDGET_COMMAND, command)
                if (trackId.isNotEmpty()) putExtra(VyraWidgetUpdater.EXTRA_TRACK_ID, trackId)
            }
            context.startActivity(launch)
        }
    }
}
