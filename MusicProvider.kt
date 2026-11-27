package com.vyra.music.domain.provider

import com.vyra.music.core.model.LyricsData
import com.vyra.music.core.model.Song

interface LyricsProvider {
    suspend fun getLyrics(song: Song): Result<LyricsData>
}
