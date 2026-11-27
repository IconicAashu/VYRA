package com.vyra.music.player

import android.content.Context
import android.content.Intent
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.media.MediaRouter2
import android.os.Build
import android.provider.Settings

data class AudioOutputDevice(
    val id: Int,
    val name: String,
    val typeLabel: String,
    val isExternalRoute: Boolean,
    val isActive: Boolean
)

object AudioOutputHelper {

    fun getAvailableOutputs(context: Context): List<AudioOutputDevice> {
        val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            ?: return emptyList()
        val devices = audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)

        val mapped = devices.mapNotNull { device ->
            val typeInfo = describeDeviceType(device.type) ?: return@mapNotNull null
            val productName = device.productName?.toString()?.trim().orEmpty()
            val displayName = if (productName.isNotBlank() && !productName.equals(Build.MODEL, ignoreCase = true)) {
                productName
            } else {
                typeInfo.first
            }
            AudioOutputDevice(
                id = device.id,
                name = displayName,
                typeLabel = typeInfo.first,
                isExternalRoute = typeInfo.second,
                isActive = false
            )
        }.distinctBy { "${it.name}_${it.typeLabel}" }

        if (mapped.isEmpty()) return emptyList()

        // Mark highest-priority active media route: Bluetooth/USB/Wired overrides built-in speaker
        val activeIndex = mapped.indexOfFirst { it.isExternalRoute }
            .takeIf { it >= 0 }
            ?: mapped.indexOfFirst { !it.isExternalRoute }.coerceAtLeast(0)

        return mapped.mapIndexed { index, device ->
            device.copy(isActive = index == activeIndex)
        }
    }

    fun openSystemAudioRouting(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val router = runCatching { MediaRouter2.getInstance(context) }.getOrNull()
            if (router != null && runCatching { router.showSystemOutputSwitcher() }.getOrDefault(false)) {
                return true
            }
        }
        val mediaOutputIntent = Intent("com.android.systemui.action.MEDIA_OUTPUT").apply {
            putExtra("package_name", context.packageName)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        if (runCatching { context.startActivity(mediaOutputIntent) }.isSuccess) {
            return true
        }
        val btIntent = Intent(Settings.ACTION_BLUETOOTH_SETTINGS).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return runCatching { context.startActivity(btIntent) }.isSuccess
    }

    private fun describeDeviceType(type: Int): Pair<String, Boolean>? {
        return when (type) {
            AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> "Phone Speaker" to false
            AudioDeviceInfo.TYPE_BUILTIN_EARPIECE -> null
            AudioDeviceInfo.TYPE_WIRED_HEADSET,
            AudioDeviceInfo.TYPE_WIRED_HEADPHONES -> "Wired Headphones" to true
            AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
            AudioDeviceInfo.TYPE_BLUETOOTH_SCO -> "Bluetooth Audio" to true
            AudioDeviceInfo.TYPE_USB_DEVICE,
            AudioDeviceInfo.TYPE_USB_HEADSET,
            AudioDeviceInfo.TYPE_USB_ACCESSORY -> "USB Audio" to true
            AudioDeviceInfo.TYPE_HDMI,
            AudioDeviceInfo.TYPE_HDMI_ARC -> "HDMI Audio" to true
            else -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                    (type == AudioDeviceInfo.TYPE_BLE_HEADSET || type == AudioDeviceInfo.TYPE_BLE_SPEAKER)
                ) {
                    "Bluetooth LE Audio" to true
                } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                    type == AudioDeviceInfo.TYPE_BLE_BROADCAST
                ) {
                    "LE Broadcast" to true
                } else {
                    null
                }
            }
        }
    }
}
