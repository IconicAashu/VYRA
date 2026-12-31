package com.vyra.music

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

data class VyraWidgetQuickTrack(
    val id: String,
    val title: String,
    val artist: String,
    val artworkPath: String
)

data class VyraWidgetState(
    val trackId: String = "",
    val title: String = "",
    val artist: String = "",
    val isPlaying: Boolean = false,
    val positionMs: Long = 0L,
    val durationMs: Long = 0L,
    val artworkPath: String = "",
    val isFavorite: Boolean = false,
    val streakDays: Int = 0,
    val updatedAtMs: Long = 0L,
    val quickTracks: List<VyraWidgetQuickTrack> = emptyList()
) {
    val hasTrack: Boolean
        get() = trackId.isNotBlank() && title.isNotBlank()

    fun effectivePositionMs(nowMs: Long = System.currentTimeMillis()): Long {
        if (!hasTrack) return 0L
        if (!isPlaying || updatedAtMs <= 0L) {
            return if (durationMs > 0L) positionMs.coerceIn(0L, durationMs) else positionMs.coerceAtLeast(0L)
        }
        val elapsed = (nowMs - updatedAtMs).coerceAtLeast(0L).coerceAtMost(MAX_EXTRAPOLATION_MS)
        val raw = positionMs + elapsed
        return if (durationMs > 0L) raw.coerceIn(0L, durationMs) else raw.coerceAtLeast(0L)
    }

    fun progressPermille(nowMs: Long = System.currentTimeMillis()): Int {
        if (!hasTrack || durationMs <= 0L) return 0
        val pos = effectivePositionMs(nowMs)
        return ((pos.toDouble() / durationMs.toDouble()) * 1000.0)
            .toInt()
            .coerceIn(0, 1000)
    }

    fun toJsonString(): String {
        val obj = JSONObject().apply {
            put("trackId", trackId)
            put("title", title)
            put("artist", artist)
            put("isPlaying", isPlaying)
            put("positionMs", positionMs.coerceAtLeast(0L))
            put("durationMs", durationMs.coerceAtLeast(0L))
            put("artworkPath", artworkPath)
            put("isFavorite", isFavorite)
            put("streakDays", streakDays.coerceAtLeast(0))
            put("updatedAtMs", updatedAtMs.coerceAtLeast(0L))
            val arr = JSONArray()
            quickTracks.take(4).forEach { qt ->
                arr.put(
                    JSONObject().apply {
                        put("id", qt.id)
                        put("title", qt.title)
                        put("artist", qt.artist)
                        put("artworkPath", qt.artworkPath)
                    }
                )
            }
            put("quickTracks", arr)
        }
        return obj.toString()
    }

    companion object {
        private const val MAX_EXTRAPOLATION_MS = 12 * 60 * 1000L

        fun fromMap(raw: Map<*, *>): VyraWidgetState {
            val quickRaw = raw["quickTracks"] as? List<*> ?: emptyList<Any>()
            val quickList = buildList {
                for (item in quickRaw) {
                    val m = item as? Map<*, *> ?: continue
                    val id = (m["id"] as? String)?.trim().orEmpty()
                    if (id.isEmpty()) continue
                    add(
                        VyraWidgetQuickTrack(
                            id = id,
                            title = (m["title"] as? String)?.trim().orEmpty(),
                            artist = (m["artist"] as? String)?.trim().orEmpty(),
                            artworkPath = (m["artworkPath"] as? String)?.trim().orEmpty()
                        )
                    )
                    if (size >= 4) break
                }
            }
            val trackId = (raw["trackId"] as? String)?.trim().orEmpty()
            val title = (raw["title"] as? String)?.trim().orEmpty()
            val hasTrack = trackId.isNotEmpty() && title.isNotEmpty()
            return VyraWidgetState(
                trackId = if (hasTrack) trackId else "",
                title = if (hasTrack) title else "",
                artist = if (hasTrack) (raw["artist"] as? String)?.trim().orEmpty() else "",
                isPlaying = hasTrack && (raw["isPlaying"] as? Boolean ?: false),
                positionMs = if (hasTrack) ((raw["positionMs"] as? Number)?.toLong() ?: 0L).coerceAtLeast(0L) else 0L,
                durationMs = if (hasTrack) ((raw["durationMs"] as? Number)?.toLong() ?: 0L).coerceAtLeast(0L) else 0L,
                artworkPath = if (hasTrack) (raw["artworkPath"] as? String)?.trim().orEmpty() else "",
                isFavorite = hasTrack && (raw["isFavorite"] as? Boolean ?: false),
                streakDays = ((raw["streakDays"] as? Number)?.toInt() ?: 0).coerceAtLeast(0),
                updatedAtMs = ((raw["updatedAtMs"] as? Number)?.toLong() ?: System.currentTimeMillis()).coerceAtLeast(0L),
                quickTracks = quickList
            )
        }

        fun fromJsonString(json: String?): VyraWidgetState {
            if (json.isNullOrBlank()) return VyraWidgetState()
            return runCatching {
                val obj = JSONObject(json)
                val arr = obj.optJSONArray("quickTracks") ?: JSONArray()
                val quickList = buildList {
                    for (i in 0 until minOf(arr.length(), 4)) {
                        val o = arr.optJSONObject(i) ?: continue
                        val id = o.optString("id", "").trim()
                        if (id.isEmpty()) continue
                        add(
                            VyraWidgetQuickTrack(
                                id = id,
                                title = o.optString("title", "").trim(),
                                artist = o.optString("artist", "").trim(),
                                artworkPath = o.optString("artworkPath", "").trim()
                            )
                        )
                    }
                }
                val trackId = obj.optString("trackId", "").trim()
                val title = obj.optString("title", "").trim()
                val hasTrack = trackId.isNotEmpty() && title.isNotEmpty()
                VyraWidgetState(
                    trackId = if (hasTrack) trackId else "",
                    title = if (hasTrack) title else "",
                    artist = if (hasTrack) obj.optString("artist", "").trim() else "",
                    isPlaying = hasTrack && obj.optBoolean("isPlaying", false),
                    positionMs = if (hasTrack) obj.optLong("positionMs", 0L).coerceAtLeast(0L) else 0L,
                    durationMs = if (hasTrack) obj.optLong("durationMs", 0L).coerceAtLeast(0L) else 0L,
                    artworkPath = if (hasTrack) obj.optString("artworkPath", "").trim() else "",
                    isFavorite = hasTrack && obj.optBoolean("isFavorite", false),
                    streakDays = obj.optInt("streakDays", 0).coerceAtLeast(0),
                    updatedAtMs = obj.optLong("updatedAtMs", 0L).coerceAtLeast(0L),
                    quickTracks = quickList
                )
            }.getOrDefault(VyraWidgetState())
        }
    }
}

object VyraWidgetStore {
    private const val PREFS_NAME = "vyra_home_widget_prefs"
    private const val KEY_STATE_JSON = "state_json"

    fun save(context: Context, state: VyraWidgetState) {
        val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putString(KEY_STATE_JSON, state.toJsonString()).apply()
    }

    fun load(context: Context): VyraWidgetState {
        val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return VyraWidgetState.fromJsonString(prefs.getString(KEY_STATE_JSON, null))
    }

    fun clear(context: Context) {
        val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().remove(KEY_STATE_JSON).apply()
    }
}
