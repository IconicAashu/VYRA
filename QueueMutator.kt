package com.vyra.music.player

import com.vyra.music.core.model.Song

data class QueueState(
    val queue: List<Song>,
    val currentIndex: Int
)

/**
 * Pure, deterministic queue transformation functions so queue edits
 * preserve the currently playing track index and can be thoroughly unit-tested.
 */
object QueueMutator {

    fun enqueue(queue: List<Song>, currentIndex: Int, song: Song): QueueState {
        if (queue.isEmpty()) {
            return QueueState(listOf(song), 0)
        }
        if (queue.any { it.id == song.id }) {
            return QueueState(queue, currentIndex)
        }
        return QueueState(queue + song, currentIndex)
    }

    fun playNext(queue: List<Song>, currentIndex: Int, song: Song): QueueState {
        if (queue.isEmpty() || currentIndex !in queue.indices) {
            return QueueState(listOf(song), 0)
        }
        val activeSong = queue[currentIndex]
        if (activeSong.id == song.id) {
            return QueueState(queue, currentIndex)
        }
        val existingIdx = queue.indexOfFirst { it.id == song.id }
        val mutable = queue.toMutableList()
        var adjustedCurrent = currentIndex
        if (existingIdx >= 0) {
            mutable.removeAt(existingIdx)
            if (existingIdx < adjustedCurrent) {
                adjustedCurrent -= 1
            }
        }
        val insertIndex = (adjustedCurrent + 1).coerceAtMost(mutable.size)
        mutable.add(insertIndex, song)
        return QueueState(mutable, adjustedCurrent)
    }

    fun moveItem(queue: List<Song>, currentIndex: Int, fromIndex: Int, toIndex: Int): QueueState {
        if (fromIndex !in queue.indices || toIndex !in queue.indices || fromIndex == toIndex) {
            return QueueState(queue, currentIndex)
        }
        val activeId = queue.getOrNull(currentIndex)?.id
        val mutable = queue.toMutableList()
        val moved = mutable.removeAt(fromIndex)
        mutable.add(toIndex, moved)
        val newCurrent = if (activeId != null) {
            mutable.indexOfFirst { it.id == activeId }.coerceAtLeast(0)
        } else {
            currentIndex
        }
        return QueueState(mutable, newCurrent)
    }

    fun removeAt(queue: List<Song>, currentIndex: Int, index: Int): QueueState {
        if (index !in queue.indices) {
            return QueueState(queue, currentIndex)
        }
        val mutable = queue.toMutableList()
        mutable.removeAt(index)
        if (mutable.isEmpty()) {
            return QueueState(emptyList(), -1)
        }
        val newCurrent = when {
            index < currentIndex -> currentIndex - 1
            index == currentIndex -> currentIndex.coerceAtMost(mutable.lastIndex)
            else -> currentIndex
        }
        return QueueState(mutable, newCurrent)
    }

    fun clearUpcoming(queue: List<Song>, currentIndex: Int): QueueState {
        val active = queue.getOrNull(currentIndex) ?: return QueueState(emptyList(), -1)
        return QueueState(listOf(active), 0)
    }
}
