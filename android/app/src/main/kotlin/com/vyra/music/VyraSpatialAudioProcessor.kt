package com.vyra.music

import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.BaseAudioProcessor
import androidx.media3.common.util.UnstableApi
import java.nio.ByteBuffer
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.ln
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * Lock-free real-time PCM energy meter updated from [VyraSpatialAudioProcessor.queueInput]
 * with zero heap allocations and no RECORD_AUDIO permission required.
 */
object VyraLiveAudioMeter {
    @Volatile var bassEnergy: Float = 0f
    @Volatile var vocalMidEnergy: Float = 0f
    @Volatile var overallRms: Float = 0f
    @Volatile var beatPulse: Float = 0f
    @Volatile var lastUpdateNanos: Long = 0L

    fun reset() {
        bassEnergy = 0f
        vocalMidEnergy = 0f
        overallRms = 0f
        beatPulse = 0f
        lastUpdateNanos = 0L
    }
}

enum class EightDMovementMode(val id: String) {
    ORBIT("orbit"),
    BOUNCE("bounce"),
    FIGURE_8("figure8"),
    DRIFT("drift");

    companion object {
        fun fromId(raw: String?): EightDMovementMode = when (raw?.lowercase()) {
            "bounce" -> BOUNCE
            "figure8", "figure_8", "figure-8" -> FIGURE_8
            "drift" -> DRIFT
            else -> ORBIT
        }
    }
}

/**
 * Real-time Direct Form II Transposed Biquad Filter (audio-thread only, zero allocations).
 */
private class BiquadFilter {
    private var b0 = 1.0
    private var b1 = 0.0
    private var b2 = 0.0
    private var a1 = 0.0
    private var a2 = 0.0
    private var z1L = 0.0
    private var z2L = 0.0
    private var z1R = 0.0
    private var z2R = 0.0
    private var isIdentity = true

    fun resetState() {
        z1L = 0.0; z2L = 0.0
        z1R = 0.0; z2R = 0.0
    }

    fun configurePeaking(freqHz: Double, q: Double, gainDb: Double, sampleRate: Double) {
        if (abs(gainDb) < 0.05 || freqHz <= 10.0 || freqHz >= sampleRate * 0.48) {
            b0 = 1.0; b1 = 0.0; b2 = 0.0; a1 = 0.0; a2 = 0.0
            isIdentity = true
            return
        }
        val a = 10.0.pow(gainDb / 40.0)
        val w0 = 2.0 * PI * freqHz / sampleRate
        val cosW0 = cos(w0)
        val alpha = sin(w0) / (2.0 * q)
        val a0Inv = 1.0 / (1.0 + alpha / a)
        b0 = (1.0 + alpha * a) * a0Inv
        b1 = (-2.0 * cosW0) * a0Inv
        b2 = (1.0 - alpha * a) * a0Inv
        a1 = (-2.0 * cosW0) * a0Inv
        a2 = (1.0 - alpha / a) * a0Inv
        isIdentity = false
    }

    fun configureLowShelf(freqHz: Double, gainDb: Double, sampleRate: Double) {
        if (abs(gainDb) < 0.05 || freqHz <= 10.0 || freqHz >= sampleRate * 0.45) {
            b0 = 1.0; b1 = 0.0; b2 = 0.0; a1 = 0.0; a2 = 0.0
            isIdentity = true
            return
        }
        val a = 10.0.pow(gainDb / 40.0)
        val w0 = 2.0 * PI * freqHz / sampleRate
        val cosW0 = cos(w0)
        val sinW0 = sin(w0)
        val alpha = sinW0 / 2.0 * sqrt(2.0) // S = 1.0
        val twoSqrtAAlpha = 2.0 * sqrt(a) * alpha
        val a0 = (a + 1.0) + (a - 1.0) * cosW0 + twoSqrtAAlpha
        val a0Inv = 1.0 / a0
        b0 = a * ((a + 1.0) - (a - 1.0) * cosW0 + twoSqrtAAlpha) * a0Inv
        b1 = 2.0 * a * ((a - 1.0) - (a + 1.0) * cosW0) * a0Inv
        b2 = a * ((a + 1.0) - (a - 1.0) * cosW0 - twoSqrtAAlpha) * a0Inv
        a1 = -2.0 * ((a - 1.0) + (a + 1.0) * cosW0) * a0Inv
        a2 = ((a + 1.0) + (a - 1.0) * cosW0 - twoSqrtAAlpha) * a0Inv
        isIdentity = false
    }

    fun configureHighShelf(freqHz: Double, gainDb: Double, sampleRate: Double) {
        if (abs(gainDb) < 0.05 || freqHz <= 10.0 || freqHz >= sampleRate * 0.48) {
            b0 = 1.0; b1 = 0.0; b2 = 0.0; a1 = 0.0; a2 = 0.0
            isIdentity = true
            return
        }
        val a = 10.0.pow(gainDb / 40.0)
        val w0 = 2.0 * PI * freqHz / sampleRate
        val cosW0 = cos(w0)
        val sinW0 = sin(w0)
        val alpha = sinW0 / 2.0 * sqrt(2.0)
        val twoSqrtAAlpha = 2.0 * sqrt(a) * alpha
        val a0 = (a + 1.0) - (a - 1.0) * cosW0 + twoSqrtAAlpha
        val a0Inv = 1.0 / a0
        b0 = a * ((a + 1.0) + (a - 1.0) * cosW0 + twoSqrtAAlpha) * a0Inv
        b1 = -2.0 * a * ((a - 1.0) + (a + 1.0) * cosW0) * a0Inv
        b2 = a * ((a + 1.0) + (a - 1.0) * cosW0 - twoSqrtAAlpha) * a0Inv
        a1 = 2.0 * ((a - 1.0) - (a + 1.0) * cosW0) * a0Inv
        a2 = ((a + 1.0) - (a - 1.0) * cosW0 - twoSqrtAAlpha) * a0Inv
        isIdentity = false
    }

    fun processLeft(x: Float): Float {
        if (isIdentity) return x
        val xd = x.toDouble()
        val y = b0 * xd + z1L
        z1L = b1 * xd - a1 * y + z2L
        z2L = b2 * xd - a2 * y
        if (abs(z1L) < 1e-18) z1L = 0.0
        if (abs(z2L) < 1e-18) z2L = 0.0
        return y.toFloat()
    }

    fun processRight(x: Float): Float {
        if (isIdentity) return x
        val xd = x.toDouble()
        val y = b0 * xd + z1R
        z1R = b1 * xd - a1 * y + z2R
        z2R = b2 * xd - a2 * y
        if (abs(z1R) < 1e-18) z1R = 0.0
        if (abs(z2R) < 1e-18) z2R = 0.0
        return y.toFloat()
    }
}

/**
 * Lightweight Freeverb-style damped comb filter (pre-allocated, zero GC).
 */
private class CombFilter(size: Int) {
    private val buf = FloatArray(size.coerceAtLeast(16))
    private var idx = 0
    private var filterStore = 0f

    fun clear() {
        buf.fill(0f)
        idx = 0
        filterStore = 0f
    }

    fun process(input: Float, feedback: Float, damp1: Float, damp2: Float): Float {
        val output = buf[idx]
        filterStore = output * damp2 + filterStore * damp1
        if (abs(filterStore) < 1e-18f) filterStore = 0f
        buf[idx] = input + filterStore * feedback
        idx++
        if (idx >= buf.size) idx = 0
        return output
    }
}

/**
 * Lightweight Schroeder allpass filter (pre-allocated, zero GC).
 */
private class AllpassFilter(size: Int) {
    private val buf = FloatArray(size.coerceAtLeast(8))
    private var idx = 0

    fun clear() {
        buf.fill(0f)
        idx = 0
    }

    fun process(input: Float): Float {
        val bufOut = buf[idx]
        val output = -input + bufOut
        buf[idx] = input + bufOut * 0.5f
        if (abs(buf[idx]) < 1e-18f) buf[idx] = 0f
        idx++
        if (idx >= buf.size) idx = 0
        return output
    }
}

/**
 * Real-time in-app Media3 PCM DSP [AudioProcessor] for VYRA.
 *
 * Works identically on phone speakers, wired headsets, and Samsung/Bluetooth A2DP
 * earbuds (e.g. realme Buds T200 Lite) because ALL processing runs directly on
 * decoded stereo PCM samples BEFORE AudioFlinger!
 *
 * Includes:
 * - 9-band biquad EQ (63..16K Hz, -12..+12 dB)
 * - Bass Boost low-shelf filter
 * - Stereo Enhancer Mid/Side widening
 * - Crossfeed + Head Shadow LPF
 * - Dynamic Compression + Adaptive Normalize + ReplayGain + Volume Boost
 * - Freeverb Stereo Reverb (Amount, Room size, Damping, Stereo width)
 * - 8D Spatial Audio (Orbit, Bounce, Figure-8, Drift, Speed, Depth, ITD, rear LPF)
 * - Mono Audio downmix
 * - Lock-free live PCM energy meter
 */
@OptIn(UnstableApi::class)
class VyraSpatialAudioProcessor : BaseAudioProcessor() {

    @Volatile var masterEnabled: Boolean = true
    @Volatile var eqEnabled: Boolean = false
    @Volatile private var eqGainsDb: FloatArray = FloatArray(9)
    @Volatile private var eqDirty: Boolean = true

    @Volatile var soundEffectsEnabled: Boolean = true
    @Volatile var bassBoostEnabled: Boolean = false
    @Volatile var bassBoostStrength: Float = 0.35f // 0..1
    @Volatile private var bassDirty: Boolean = true

    @Volatile var crossfeedEnabled: Boolean = false
    @Volatile var crossfeedStrength: Float = 0.38f
    @Volatile var crossfeedCutoffHz: Int = 700

    @Volatile var volumeBoostEnabled: Boolean = false
    @Volatile var volumeBoostStrength: Float = 0.35f

    @Volatile var compressionEnabled: Boolean = false
    @Volatile var compressionStrength: Float = 0.35f

    @Volatile var normalizationEnabled: Boolean = false
    @Volatile var replayGainEnabled: Boolean = false
    @Volatile var monoAudioEnabled: Boolean = false

    @Volatile var stereoEnhancerEnabled: Boolean = false
    @Volatile var stereoEnhancerStrength: Float = 0.30f // 0..1

    @Volatile var reverbEnabled: Boolean = false
    @Volatile var reverbAmount: Float = 0.0f
    @Volatile var reverbRoomSize: Float = 0.50f
    @Volatile var reverbDamping: Float = 0.50f
    @Volatile var reverbStereoWidth: Float = 1.0f

    @Volatile var eightDEnabled: Boolean = false
    @Volatile var eightDMode: EightDMovementMode = EightDMovementMode.ORBIT
    @Volatile var eightDSpeedHz: Float = 0.16f
    @Volatile var eightDDepth: Float = 0.80f

    // Lock-free telemetry exposed to Flutter visualizer via get8dSpatialState()
    @Volatile var lastPhase8d: Double = 0.0
    @Volatile var lastX: Float = 1f
    @Volatile var lastY: Float = 0f
    @Volatile var lastPhaseTimestampNs: Long = 0L
    @Volatile var isAudioActive: Boolean = false

    fun get8dSpatialState(): Map<String, Any> {
        val fresh = lastPhaseTimestampNs > 0L &&
            (System.nanoTime() - lastPhaseTimestampNs) < 280_000_000L
        return mapOf(
            "phase" to lastPhase8d,
            "x" to lastX.toDouble(),
            "y" to lastY.toDouble(),
            "isPlaying" to (isAudioActive && fresh && masterEnabled && eightDEnabled)
        )
    }

    // Audio-thread DSP state (zero allocation inside queueInput)
    private val eqFilters = Array(9) { BiquadFilter() }
    private val bassShelf = BiquadFilter()
    private var configuredSampleRate: Int = 44100

    // Freeverb stereo banks (rebuilt only on onConfigure when sample rate changes)
    private var combL = emptyArray<CombFilter>()
    private var combR = emptyArray<CombFilter>()
    private var allpassL = emptyArray<AllpassFilter>()
    private var allpassR = emptyArray<AllpassFilter>()

    private var phase8d: Double = 0.0

    private var smoothedEightDWet: Float = 0f
    private var smoothedDepth: Float = 0.80f
    private var smoothedPan: Float = 0f
    private var smoothedFrontBack: Float = 1f
    private var smoothedCrossfeedMix: Float = 0f
    private var smoothedBoostGain: Float = 1f
    private var smoothedReverbWet: Float = 0f
    private var smoothedStereoWidth: Float = 1f
    private var rearLpLeft: Float = 0f
    private var rearLpRight: Float = 0f
    private var crossfeedLpLeft: Float = 0f
    private var crossfeedLpRight: Float = 0f
    private var runningRms: Float = 0.18f

    private val itdBufferL = FloatArray(ITD_BUFFER_FRAMES)
    private val itdBufferR = FloatArray(ITD_BUFFER_FRAMES)
    private var itdWriteIndex: Int = 0

    // Live meter state
    private var meterLpState: Float = 0f
    private var meterSmoothedBass: Float = 0f
    private var meterSmoothedMid: Float = 0f
    private var meterSmoothedRms: Float = 0f
    private var meterSlowBassAvg: Float = 0f

    fun applyParams(args: Map<*, *>) {
        masterEnabled = (args["masterEnabled"] as? Boolean) ?: true
        eqEnabled = (args["eqEnabled"] as? Boolean) ?: false
        val rawBands = (args["nineBands"] as? List<*>)
            ?.mapNotNull { (it as? Number)?.toFloat() }
        if (rawBands != null && rawBands.isNotEmpty()) {
            val nextGains = FloatArray(9) { i ->
                (rawBands.getOrElse(i) { 0f }.coerceIn(-1f, 1f)) * 12f
            }
            eqGainsDb = nextGains
            eqDirty = true
        }

        soundEffectsEnabled = (args["soundEffectsEnabled"] as? Boolean) ?: true
        val newBassOn = (args["bassBoostEnabled"] as? Boolean) ?: false
        val newBassStr = (((args["bassBoostStrength"] as? Number)?.toFloat() ?: 350f) / 1000f)
            .coerceIn(0f, 1f)
        if (newBassOn != bassBoostEnabled || abs(newBassStr - bassBoostStrength) > 0.002f) {
            bassBoostEnabled = newBassOn
            bassBoostStrength = newBassStr
            bassDirty = true
        }

        crossfeedEnabled = (args["crossfeedEnabled"] as? Boolean) ?: false
        crossfeedCutoffHz = ((args["crossfeedCutoffHz"] as? Number)?.toInt() ?: 700)
            .coerceIn(300, 1500)
        crossfeedStrength = ((args["crossfeedStrength"] as? Number)?.toFloat() ?: 0.38f)
            .coerceIn(0.05f, 1f)

        volumeBoostEnabled = (args["volumeBoostEnabled"] as? Boolean) ?: false
        volumeBoostStrength = ((args["volumeBoostStrength"] as? Number)?.toFloat() ?: 0.35f)
            .coerceIn(0f, 1f)

        compressionEnabled = (args["compressionEnabled"] as? Boolean) ?: false
        compressionStrength = ((args["compressionStrength"] as? Number)?.toFloat() ?: 0.35f)
            .coerceIn(0f, 1f)

        normalizationEnabled = (args["normalizationEnabled"] as? Boolean) ?: false
        replayGainEnabled = (args["replayGainEnabled"] as? Boolean) ?: false
        monoAudioEnabled = (args["monoAudioEnabled"] as? Boolean) ?: false

        stereoEnhancerEnabled = (args["virtualizerEnabled"] as? Boolean) ?: false
        stereoEnhancerStrength = (((args["virtualizerStrength"] as? Number)?.toFloat() ?: 300f) / 1000f)
            .coerceIn(0f, 1f)

        reverbEnabled = (args["reverbEnabled"] as? Boolean) ?: false
        reverbAmount = ((args["reverbAmount"] as? Number)?.toFloat() ?: 0f).coerceIn(0f, 1f)
        reverbRoomSize = ((args["reverbRoomSize"] as? Number)?.toFloat() ?: 0.50f).coerceIn(0f, 1f)
        reverbDamping = ((args["reverbDamping"] as? Number)?.toFloat() ?: 0.50f).coerceIn(0f, 1f)
        reverbStereoWidth = ((args["reverbStereoWidth"] as? Number)?.toFloat() ?: 1.0f).coerceIn(0f, 1f)

        eightDEnabled = (args["eightDEnabled"] as? Boolean) ?: false
        eightDMode = EightDMovementMode.fromId(args["eightDPattern"] as? String)
        eightDSpeedHz = ((args["eightDSpeed"] as? Number)?.toFloat() ?: 0.16f).coerceIn(0.04f, 0.50f)
        eightDDepth = ((args["eightDDepth"] as? Number)?.toFloat() ?: 0.80f).coerceIn(0f, 1f)
    }

    private fun refreshEqFilters() {
        val sr = configuredSampleRate.toDouble()
        val gains = eqGainsDb
        for (i in 0 until 9) {
            val g = if (masterEnabled && eqEnabled) gains[i].toDouble() else 0.0
            when (i) {
                0 -> eqFilters[i].configureLowShelf(EQ_FREQS_HZ[i], g, sr)
                8 -> eqFilters[i].configureHighShelf(EQ_FREQS_HZ[i], g, sr)
                else -> eqFilters[i].configurePeaking(EQ_FREQS_HZ[i], 1.15, g, sr)
            }
        }
        eqDirty = false
    }

    private fun refreshBassShelf() {
        val sr = configuredSampleRate.toDouble()
        val db = if (masterEnabled && soundEffectsEnabled && bassBoostEnabled) {
            bassBoostStrength * 9.5
        } else 0.0
        bassShelf.configureLowShelf(95.0, db, sr)
        bassDirty = false
    }

    private fun buildReverbBanks(sampleRate: Int) {
        val scale = sampleRate.toDouble() / 44100.0
        val spread = 23
        combL = COMB_TUNING_44K.map { CombFilter((it * scale).toInt()) }.toTypedArray()
        combR = COMB_TUNING_44K.map { CombFilter(((it + spread) * scale).toInt()) }.toTypedArray()
        allpassL = ALLPASS_TUNING_44K.map { AllpassFilter((it * scale).toInt()) }.toTypedArray()
        allpassR = ALLPASS_TUNING_44K.map { AllpassFilter(((it + spread) * scale).toInt()) }.toTypedArray()
    }

    override fun onConfigure(inputAudioFormat: AudioProcessor.AudioFormat): AudioProcessor.AudioFormat {
        if (inputAudioFormat.encoding != C.ENCODING_PCM_16BIT ||
            (inputAudioFormat.channelCount != 1 && inputAudioFormat.channelCount != 2)
        ) {
            return AudioProcessor.AudioFormat.NOT_SET
        }
        configuredSampleRate = inputAudioFormat.sampleRate.coerceAtLeast(8_000)
        buildReverbBanks(configuredSampleRate)
        eqFilters.forEach { it.resetState() }
        bassShelf.resetState()
        eqDirty = true
        bassDirty = true
        refreshEqFilters()
        refreshBassShelf()
        itdBufferL.fill(0f)
        itdBufferR.fill(0f)
        itdWriteIndex = 0
        rearLpLeft = 0f; rearLpRight = 0f
        crossfeedLpLeft = 0f; crossfeedLpRight = 0f
        runningRms = 0.18f
        return inputAudioFormat
    }

    override fun queueInput(inputBuffer: ByteBuffer) {
        val remaining = inputBuffer.remaining()
        if (remaining == 0) return

        updateLiveAudioMeter(inputBuffer)

        if (eqDirty) refreshEqFilters()
        if (bassDirty) refreshBassShelf()

        val channels = inputAudioFormat.channelCount
        val sampleRate = configuredSampleRate
        val master = masterEnabled
        val fx = master && soundEffectsEnabled
        val useEq = master && eqEnabled
        val useBass = fx && bassBoostEnabled && bassBoostStrength > 0.005f
        val useCrossfeed = fx && crossfeedEnabled && channels == 2
        val useBoost = fx && volumeBoostEnabled && volumeBoostStrength > 0.005f
        val useComp = fx && compressionEnabled && compressionStrength > 0.005f
        val useNorm = fx && (normalizationEnabled || replayGainEnabled)
        val useMono = fx && monoAudioEnabled
        val useStereo = master && stereoEnhancerEnabled && channels == 2
        val useReverb = master && reverbEnabled && reverbAmount > 0.005f && combL.isNotEmpty()
        val target8D = master && eightDEnabled && channels == 2

        val nothingActive = !useEq && !useBass &&
            !useCrossfeed && smoothedCrossfeedMix <= 0.001f &&
            !useBoost && smoothedBoostGain <= 1.001f &&
            !useComp && !useNorm && !useMono &&
            !useStereo && abs(smoothedStereoWidth - 1f) <= 0.005f &&
            !useReverb && smoothedReverbWet <= 0.001f &&
            !target8D && smoothedEightDWet <= 0.001f

        if (nothingActive) {
            val out = replaceOutputBuffer(remaining)
            out.put(inputBuffer)
            out.flip()
            return
        }

        val out = replaceOutputBuffer(remaining)
        val paramSmooth = (1.0 - exp(-1.0 / (sampleRate * 0.025))).toFloat().coerceIn(0.0005f, 0.05f)
        val spatialSmooth = 0.004f

        val cfCutoff = crossfeedCutoffHz.coerceIn(300, 1500)
        val cfAlpha = ((2.0 * PI * cfCutoff) / (sampleRate + 2.0 * PI * cfCutoff)).toFloat()
        val targetCfMix = if (useCrossfeed) crossfeedStrength * 0.44f else 0f

        val targetBoost = if (useBoost) 1f + volumeBoostStrength * 0.90f else 1f
        val compAmt = compressionStrength

        val targetWidth = if (useStereo) 1f + stereoEnhancerStrength * 1.15f else 1f

        val targetRevWet = if (useReverb) reverbAmount * 0.55f else 0f
        val revFeedback = (0.68f + reverbRoomSize * 0.28f).coerceIn(0.50f, 0.97f)
        val revDamp1 = (0.12f + reverbDamping * 0.65f).coerceIn(0.05f, 0.85f)
        val revDamp2 = 1f - revDamp1
        val revStereoW = reverbStereoWidth
        val revWet1 = (revStereoW * 0.5f + 0.5f)
        val revWet2 = ((1f - revStereoW) * 0.5f)

        val speedHz = eightDSpeedHz.coerceIn(0.04f, 0.50f)
        val lapSeconds = (1.0 / speedHz.toDouble()).coerceIn(2.0, 25.0)
        val phaseStep = 1.0 / (sampleRate.toDouble() * lapSeconds)
        val mode = eightDMode
        val targetDepth = eightDDepth.coerceIn(0f, 1f)
        val target8DWet = if (target8D) 1f else 0f
        val maxItdSamples = ((sampleRate * MAX_ITD_MS) / 1000f).coerceIn(1f, (ITD_BUFFER_FRAMES - 2).toFloat())
        var blockLastX = lastX
        var blockLastY = lastY
        var processed8dBlock = false

        if (channels == 2) {
            while (inputBuffer.remaining() >= 4) {
                var left = inputBuffer.short / 32768f
                var right = inputBuffer.short / 32768f

                // 1. 9-band Biquad EQ
                if (useEq) {
                    for (i in 0 until 9) {
                        left = eqFilters[i].processLeft(left)
                        right = eqFilters[i].processRight(right)
                    }
                }

                // 2. Bass Boost Low-Shelf
                if (useBass) {
                    left = bassShelf.processLeft(left)
                    right = bassShelf.processRight(right)
                }

                // 3. Normalization & Soft Compression
                if (useNorm || useComp) {
                    val rms = updateRms(left, right, sampleRate)
                    var gain = 1f
                    if (useNorm && rms > 0.015f) {
                        gain *= (0.20f / rms).coerceIn(0.62f, 1.90f)
                    }
                    if (useComp && rms > 0.01f) {
                        val effRms = rms * gain
                        val desired = (0.24f / effRms).coerceIn(0.72f, 1.75f)
                        gain *= 1f + (desired - 1f) * compAmt
                    }
                    left *= gain
                    right *= gain
                }

                // 4. Stereo Enhancer (Mid/Side)
                smoothedStereoWidth += paramSmooth * (targetWidth - smoothedStereoWidth)
                if (useStereo || abs(smoothedStereoWidth - 1f) > 0.005f) {
                    val mid = (left + right) * 0.5f
                    val side = (left - right) * 0.5f * smoothedStereoWidth
                    left = mid + side
                    right = mid - side
                }

                // 5. Headphone Crossfeed + Head Shadow
                smoothedCrossfeedMix += paramSmooth * (targetCfMix - smoothedCrossfeedMix)
                if (useCrossfeed || smoothedCrossfeedMix > 0.001f) {
                    crossfeedLpLeft += cfAlpha * (left - crossfeedLpLeft)
                    crossfeedLpRight += cfAlpha * (right - crossfeedLpRight)
                    if (abs(crossfeedLpLeft) < 1e-20f) crossfeedLpLeft = 0f
                    if (abs(crossfeedLpRight) < 1e-20f) crossfeedLpRight = 0f
                    val dry = 1f - smoothedCrossfeedMix * 0.35f
                    left = left * dry + crossfeedLpRight * smoothedCrossfeedMix
                    right = right * dry + crossfeedLpLeft * smoothedCrossfeedMix
                }

                // 6. Freeverb Stereo Reverb
                smoothedReverbWet += paramSmooth * (targetRevWet - smoothedReverbWet)
                if (useReverb || smoothedReverbWet > 0.001f) {
                    val revIn = (left + right) * 0.018f
                    var outL = 0f
                    var outR = 0f
                    for (c in combL.indices) {
                        outL += combL[c].process(revIn, revFeedback, revDamp1, revDamp2)
                        outR += combR[c].process(revIn, revFeedback, revDamp1, revDamp2)
                    }
                    for (a in allpassL.indices) {
                        outL = allpassL[a].process(outL)
                        outR = allpassR[a].process(outR)
                    }
                    val wetL = outL * revWet1 + outR * revWet2
                    val wetR = outR * revWet1 + outL * revWet2
                    val dryG = 1f - smoothedReverbWet * 0.32f
                    left = left * dryG + wetL * smoothedReverbWet * 2.4f
                    right = right * dryG + wetR * smoothedReverbWet * 2.4f
                }

                // 7. 8D Spatial Audio (canonical phase p ∈ [0,1), theta = 2πp locked 1:1 with Dart visualizer!)
                smoothedEightDWet += paramSmooth * (target8DWet - smoothedEightDWet)
                smoothedDepth += paramSmooth * (targetDepth - smoothedDepth)
                if (target8D || smoothedEightDWet > 0.001f) {
                    val theta = phase8d * 2.0 * PI
                    val rawX: Double
                    val rawY: Double
                    when (mode) {
                        EightDMovementMode.ORBIT -> {
                            rawX = cos(theta)
                            rawY = sin(theta)
                        }
                        EightDMovementMode.BOUNCE -> {
                            rawX = cos(theta)
                            rawY = 0.0
                        }
                        EightDMovementMode.FIGURE_8 -> {
                            rawX = sin(theta)
                            rawY = sin(2.0 * theta) * 0.65
                        }
                        EightDMovementMode.DRIFT -> {
                            rawX = 0.72 * sin(theta) + 0.28 * cos(theta * 1.618)
                            rawY = 0.68 * cos(theta * 0.75) + 0.32 * sin(theta * 1.35)
                        }
                    }
                    val tPan = rawX.toFloat().coerceIn(-1f, 1f)
                    val tFB = rawY.toFloat().coerceIn(-1f, 1f)
                    smoothedPan += spatialSmooth * (tPan - smoothedPan)
                    smoothedFrontBack += spatialSmooth * (tFB - smoothedFrontBack)
                    blockLastX = tPan
                    blockLastY = tFB
                    processed8dBlock = true

                    val effDepth = smoothedDepth * smoothedEightDWet
                    val pan = (smoothedPan * effDepth).coerceIn(-1f, 1f)

                    itdBufferL[itdWriteIndex] = left
                    itdBufferR[itdWriteIndex] = right
                    val offL = if (pan > 0f) pan * maxItdSamples else 0f
                    val offR = if (pan < 0f) -pan * maxItdSamples else 0f
                    val delL = readItd(itdBufferL, itdWriteIndex, offL)
                    val delR = readItd(itdBufferR, itdWriteIndex, offR)
                    itdWriteIndex = (itdWriteIndex + 1) and (ITD_BUFFER_FRAMES - 1)

                    val itdMix = 0.50f * smoothedEightDWet
                    val srcL = left * (1f - itdMix) + delL * itdMix
                    val srcR = right * (1f - itdMix) + delR * itdMix

                    // Constant-power stereo panning locked directly to x (pan=-1 -> 100% L, +1 -> 100% R)
                    val angle = (pan + 1f) * (PI.toFloat() * 0.25f)
                    val gainL = cos(angle)
                    val gainR = sin(angle)
                    val blendL = (srcL * 0.65f + srcR * 0.35f) * SQRT_2
                    val blendR = (srcR * 0.65f + srcL * 0.35f) * SQRT_2
                    var spL = blendL * gainL
                    var spR = blendR * gainR

                    // Rear head-shadow LPF when y < 0 (0.86x distance cue vs 1.0x front)
                    val rearAmt = ((-smoothedFrontBack).coerceIn(0f, 1f) * effDepth).coerceIn(0f, 1f)
                    val rearCut = 18_000f - rearAmt * 13_400f
                    val rearAlpha = ((2.0 * PI * rearCut) / (sampleRate + 2.0 * PI * rearCut)).toFloat()
                    rearLpLeft += rearAlpha * (spL - rearLpLeft)
                    rearLpRight += rearAlpha * (spR - rearLpRight)
                    val rearBlend = rearAmt * 0.62f
                    val fbGain = 1.0f - rearAmt * 0.14f
                    spL = (spL * (1f - rearBlend) + rearLpLeft * rearBlend) * fbGain
                    spR = (spR * (1f - rearBlend) + rearLpRight * rearBlend) * fbGain

                    left = left * (1f - smoothedEightDWet) + spL * smoothedEightDWet
                    right = right * (1f - smoothedEightDWet) + spR * smoothedEightDWet

                    phase8d += phaseStep
                    if (phase8d >= 1.0) phase8d -= 1.0
                }

                // 8. Volume Boost Pre-Gain
                smoothedBoostGain += paramSmooth * (targetBoost - smoothedBoostGain)
                if (useBoost || smoothedBoostGain > 1.001f) {
                    left *= smoothedBoostGain
                    right *= smoothedBoostGain
                }

                // 9. Mono Downmix
                if (useMono) {
                    val m = (left + right) * 0.5f
                    left = m
                    right = m
                }

                out.putShort(floatToPcm16(softClamp(left)))
                out.putShort(floatToPcm16(softClamp(right)))
            }
            if (processed8dBlock) {
                lastPhase8d = phase8d
                lastX = blockLastX
                lastY = blockLastY
                lastPhaseTimestampNs = System.nanoTime()
                isAudioActive = target8D
            }
        } else {
            while (inputBuffer.remaining() >= 2) {
                var s = inputBuffer.short / 32768f
                if (useEq) {
                    for (i in 0 until 9) s = eqFilters[i].processLeft(s)
                }
                if (useBass) s = bassShelf.processLeft(s)
                smoothedBoostGain += paramSmooth * (targetBoost - smoothedBoostGain)
                if (useBoost || smoothedBoostGain > 1.001f) s *= smoothedBoostGain
                out.putShort(floatToPcm16(softClamp(s)))
            }
        }

        while (inputBuffer.hasRemaining()) {
            out.put(inputBuffer.get())
        }
        out.flip()
    }

    private fun readItd(buf: FloatArray, writeIdx: Int, delaySamples: Float): Float {
        if (delaySamples <= 0.001f) return buf[writeIdx]
        val d0 = delaySamples.toInt()
        val frac = delaySamples - d0
        val mask = ITD_BUFFER_FRAMES - 1
        val idx0 = (writeIdx - d0) and mask
        val idx1 = (idx0 - 1) and mask
        return buf[idx0] * (1f - frac) + buf[idx1] * frac
    }

    private fun updateRms(left: Float, right: Float, sampleRate: Int): Float {
        val e = (left * left + right * right) * 0.5f
        val inst = if (e.isFinite() && e >= 0f) sqrt(e) else 0f
        val alpha = (1.0 / (sampleRate * 0.028).coerceAtLeast(1.0)).toFloat().coerceIn(0.0001f, 0.02f)
        runningRms = runningRms * (1f - alpha) + inst * alpha
        if (!runningRms.isFinite() || runningRms < 1e-20f) runningRms = 0f
        return runningRms
    }

    private fun softClamp(v: Float): Float {
        if (!v.isFinite()) return 0f
        val a = abs(v)
        if (a <= 0.80f) return v
        val u = (a - 0.80f) / 0.20f
        val sat = 0.80f + 0.20f * (u / (1f + u))
        return if (v > 0f) sat.coerceAtMost(1f) else (-sat).coerceAtLeast(-1f)
    }

    private fun floatToPcm16(v: Float): Short {
        if (!v.isFinite()) return 0
        return (v.coerceIn(-1f, 1f) * 32767f).toInt().toShort()
    }

    private fun updateLiveAudioMeter(inputBuffer: ByteBuffer) {
        val encoding = inputAudioFormat.encoding
        if (encoding != C.ENCODING_PCM_16BIT) return
        val channels = inputAudioFormat.channelCount
        if (channels <= 0) return
        val frameBytes = channels * 2
        val startPos = inputBuffer.position()
        val endPos = inputBuffer.limit()
        val strideBytes = frameBytes * 4
        var sumSq = 0f
        var bassSumSq = 0f
        var midSumSq = 0f
        var count = 0
        var lp = meterLpState
        var p = startPos
        while (p + frameBytes <= endPos) {
            var mono = 0f
            for (ch in 0 until channels) {
                mono += inputBuffer.getShort(p + ch * 2) / 32768f
            }
            mono /= channels
            lp += 0.14f * (mono - lp)
            if (abs(lp) < 1e-20f) lp = 0f
            val high = mono - lp
            sumSq += mono * mono
            bassSumSq += lp * lp
            midSumSq += high * high
            count++
            p += strideBytes
        }
        if (count == 0) return
        meterLpState = lp
        val inv = 1f / count
        val rmsN = (ln(1f + sqrt(sumSq * inv) * 12f) * METER_RMS_INV).coerceIn(0f, 1f)
        val bassN = (ln(1f + sqrt(bassSumSq * inv) * 12f) * METER_BASS_INV).coerceIn(0f, 1f)
        val midN = (ln(1f + sqrt(midSumSq * inv) * 14f) * METER_MID_INV).coerceIn(0f, 1f)
        meterSmoothedBass += (if (bassN > meterSmoothedBass) 0.38f else 0.12f) * (bassN - meterSmoothedBass)
        meterSmoothedMid += (if (midN > meterSmoothedMid) 0.38f else 0.12f) * (midN - meterSmoothedMid)
        meterSmoothedRms += (if (rmsN > meterSmoothedRms) 0.38f else 0.12f) * (rmsN - meterSmoothedRms)
        meterSlowBassAvg += 0.05f * (meterSmoothedBass - meterSlowBassAvg)
        VyraLiveAudioMeter.bassEnergy = meterSmoothedBass.coerceIn(0f, 1f)
        VyraLiveAudioMeter.vocalMidEnergy = meterSmoothedMid.coerceIn(0f, 1f)
        VyraLiveAudioMeter.overallRms = meterSmoothedRms.coerceIn(0f, 1f)
        VyraLiveAudioMeter.beatPulse = (meterSmoothedBass - meterSlowBassAvg).coerceIn(0f, 1f)
        VyraLiveAudioMeter.lastUpdateNanos = System.nanoTime()
    }

    override fun onFlush() {
        eqFilters.forEach { it.resetState() }
        bassShelf.resetState()
        combL.forEach { it.clear() }
        combR.forEach { it.clear() }
        allpassL.forEach { it.clear() }
        allpassR.forEach { it.clear() }
        itdBufferL.fill(0f)
        itdBufferR.fill(0f)
        itdWriteIndex = 0
        rearLpLeft = 0f; rearLpRight = 0f
        crossfeedLpLeft = 0f; crossfeedLpRight = 0f
        runningRms = 0.18f
        meterLpState = 0f; meterSmoothedBass = 0f; meterSmoothedMid = 0f; meterSmoothedRms = 0f
        isAudioActive = false
        VyraLiveAudioMeter.reset()
    }

    override fun onReset() {
        onFlush()
        phase8d = 0.0
        lastPhase8d = 0.0; lastX = 1f; lastY = 0f
        smoothedEightDWet = 0f; smoothedPan = 0f; smoothedFrontBack = 1f
        smoothedCrossfeedMix = 0f; smoothedBoostGain = 1f
        smoothedReverbWet = 0f; smoothedStereoWidth = 1f
    }

    companion object {
        private val EQ_FREQS_HZ = doubleArrayOf(63.0, 125.0, 250.0, 500.0, 1000.0, 2000.0, 4000.0, 8000.0, 16000.0)
        private val COMB_TUNING_44K = intArrayOf(1116, 1188, 1277, 1356)
        private val ALLPASS_TUNING_44K = intArrayOf(556, 441)
        private const val MAX_ITD_MS = 0.55f
        private const val ITD_BUFFER_FRAMES = 128
        private const val SQRT_2 = 1.4142135f
        private val METER_RMS_INV = 1f / ln(1f + 0.40f * 12f)
        private val METER_BASS_INV = 1f / ln(1f + 0.34f * 12f)
        private val METER_MID_INV = 1f / ln(1f + 0.24f * 14f)
    }
}
