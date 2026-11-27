package com.vyra.music.domain.provider

import com.vyra.music.core.model.OnlineLyricsResult

interface OnlineLyricsProvider {
    suspend fun searchLyrics(
        title: String,
        artist: String,
        album: String? = null,
        durationSec: Int? = null
    ): Result<List<OnlineLyricsResult>>
}
