package com.vyra.music.player

import com.vyra.music.core.model.ArtworkStyle
import com.vyra.music.core.model.Song
import org.junit.Assert.assertEquals
import org.junit.Test

class QueueMutatorTest {

    private fun song(id: String) = Song(id = id, title = "Track $id", artist = "Artist $id")

    @Test
    fun `playNext inserts immediately after current song and preserves currentIndex`() {
        val initial = listOf(song("1"), song("2"), song("3"))
        val updated = QueueMutator.playNext(initial, currentIndex = 0, song = song("4"))

        assertEquals(listOf("1", "4", "2", "3"), updated.queue.map { it.id })
        assertEquals(0, updated.currentIndex)
    }

    @Test
    fun `playNext moves earlier queued song after current and shifts currentIndex`() {
        val initial = listOf(song("1"), song("2"), song("3"))
        val updated = QueueMutator.playNext(initial, currentIndex = 1, song = song("1"))

        assertEquals(listOf("2", "1", "3"), updated.queue.map { it.id })
        assertEquals(0, updated.currentIndex)
    }

    @Test
    fun `moveItem reorders queue and tracks active song index accurately`() {
        val initial = listOf(song("1"), song("2"), song("3"), song("4"))
        val updated = QueueMutator.moveItem(initial, currentIndex = 1, fromIndex = 3, toIndex = 0)

        assertEquals(listOf("4", "1", "2", "3"), updated.queue.map { it.id })
        assertEquals(2, updated.currentIndex)
    }

    @Test
    fun `removeAt adjusts currentIndex when removing an earlier item`() {
        val initial = listOf(song("1"), song("2"), song("3"))
        val updated = QueueMutator.removeAt(initial, currentIndex = 2, index = 0)

        assertEquals(listOf("2", "3"), updated.queue.map { it.id })
        assertEquals(1, updated.currentIndex)
    }

    @Test
    fun `clearUpcoming retains only active track`() {
        val initial = listOf(song("1"), song("2"), song("3"))
        val updated = QueueMutator.clearUpcoming(initial, currentIndex = 1)

        assertEquals(listOf("2"), updated.queue.map { it.id })
        assertEquals(0, updated.currentIndex)
    }

    @Test
    fun `artwork style defaults to ROUNDED and contains both modes`() {
        assertEquals(2, ArtworkStyle.entries.size)
        assertEquals(ArtworkStyle.ROUNDED, ArtworkStyle.entries.first())
    }
}
