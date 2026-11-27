package com.vyra.music.player

import android.media.audiofx.Equalizer
import android.media.audiofx.LoudnessEnhancer
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import javax.inject.Inject
import javax.inject.Singleton

data class EqualizerBandUi(
    val index: Int,
    val centerFreqLabel: String,
    val levelMb: Int,
    val minMb: Int,
    val maxMb: Int
)

data class EqualizerUiState(
    val isSupported: Boolean = false,
    val isEnabled: Boolean = false,
    val presets: List<String> = emptyList(),
    val selectedPresetIndex: Int = -1,
    val bands: List<EqualizerBandUi> = emptyList()
)

@Singleton
class VyraEqualizerManager @Inject constructor() {

    private var equalizer: Equalizer? = null
    private var loudnessEnhancer: LoudnessEnhancer? = null
    private var boundSessionId: Int = 0
    private var soundCheckDesired: Boolean = false

    private val _state = MutableStateFlow(EqualizerUiState())
    val state: StateFlow<EqualizerUiState> = _state.asStateFlow()

    fun attachToSession(audioSessionId: Int) {
        if (audioSessionId <= 0 || audioSessionId == boundSessionId) return
        release()
        boundSessionId = audioSessionId
        runCatching {
            val eq = Equalizer(0, audioSessionId)
            equalizer = eq
            publishState(eq)
        }.onFailure {
            equalizer = null
            _state.value = EqualizerUiState(isSupported = false)
        }
        runCatching {
            val enhancer = LoudnessEnhancer(audioSessionId).apply {
                setTargetGain(350) // Gentle Sound Check loudness normalization (+3.5 dB target)
                enabled = soundCheckDesired
            }
            loudnessEnhancer = enhancer
        }
    }

    fun setSoundCheckEnabled(enabled: Boolean) {
        soundCheckDesired = enabled
        runCatching {
            loudnessEnhancer?.enabled = enabled
        }
    }

    fun setEnabled(enabled: Boolean) {
        val eq = equalizer ?: return
        runCatching {
            eq.enabled = enabled
            publishState(eq)
        }
    }

    fun selectPreset(presetIndex: Int) {
        val eq = equalizer ?: return
        runCatching {
            eq.enabled = true
            eq.usePreset(presetIndex.toShort())
            publishState(eq, explicitPreset = presetIndex)
        }
    }

    fun setBandLevel(bandIndex: Int, levelMb: Int) {
        val eq = equalizer ?: return
        runCatching {
            eq.enabled = true
            val range = eq.bandLevelRange
            val clamped = levelMb.coerceIn(range[0].toInt(), range[1].toInt()).toShort()
            eq.setBandLevel(bandIndex.toShort(), clamped)
            publishState(eq, explicitPreset = -1)
        }
    }

    fun release() {
        runCatching { equalizer?.release() }
        runCatching { loudnessEnhancer?.release() }
        equalizer = null
        loudnessEnhancer = null
        boundSessionId = 0
    }

    private fun publishState(eq: Equalizer, explicitPreset: Int? = null) {
        val range = eq.bandLevelRange
        val minMb = range[0].toInt()
        val maxMb = range[1].toInt()
        val numBands = eq.numberOfBands.toInt()
        val bands = (0 until numBands).map { i ->
            val freqHz = eq.getCenterFreq(i.toShort()) / 1000
            val label = if (freqHz >= 1000) "${freqHz / 1000}kHz" else "${freqHz}Hz"
            EqualizerBandUi(
                index = i,
                centerFreqLabel = label,
                levelMb = eq.getBandLevel(i.toShort()).toInt(),
                minMb = minMb,
                maxMb = maxMb
            )
        }
        val numPresets = eq.numberOfPresets.toInt()
        val presets = (0 until numPresets).map { i -> eq.getPresetName(i.toShort()) }
        val activePreset = explicitPreset ?: runCatching { eq.currentPreset.toInt() }.getOrDefault(-1)

        _state.value = EqualizerUiState(
            isSupported = true,
            isEnabled = eq.enabled,
            presets = presets,
            selectedPresetIndex = activePreset,
            bands = bands
        )
    }
}
