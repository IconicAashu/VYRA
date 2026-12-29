import 'package:flutter/foundation.dart';

import '../core/models/song.dart';

@immutable
class QueueState {
  const QueueState({
    required this.queue,
    required this.currentIndex,
  });

  final List<Song> queue;
  final int currentIndex;

  Song? get currentSong =>
      (currentIndex >= 0 && currentIndex < queue.length)
          ? queue[currentIndex]
          : null;

  bool get isEmpty => queue.isEmpty;
}

/// Pure, deterministic queue mutation helpers — 1:1 port of Kotlin QueueMutator.kt.
class QueueMutator {
  const QueueMutator._();

  static QueueState enqueue(List<Song> queue, int currentIndex, Song song) {
    if (queue.isEmpty) {
      return QueueState(queue: [song], currentIndex: 0);
    }
    if (queue.any((s) => s.id == song.id)) {
      return QueueState(queue: queue, currentIndex: currentIndex);
    }
    return QueueState(queue: [...queue, song], currentIndex: currentIndex);
  }

  static QueueState playNext(List<Song> queue, int currentIndex, Song song) {
    if (queue.isEmpty || currentIndex < 0 || currentIndex >= queue.length) {
      return QueueState(queue: [song], currentIndex: 0);
    }
    final activeSong = queue[currentIndex];
    if (activeSong.id == song.id) {
      return QueueState(queue: queue, currentIndex: currentIndex);
    }
    final existingIdx = queue.indexWhere((s) => s.id == song.id);
    final mutable = List<Song>.of(queue);
    var adjustedCurrent = currentIndex;
    if (existingIdx >= 0) {
      mutable.removeAt(existingIdx);
      if (existingIdx < adjustedCurrent) {
        adjustedCurrent -= 1;
      }
    }
    final insertIndex = (adjustedCurrent + 1).clamp(0, mutable.length);
    mutable.insert(insertIndex, song);
    return QueueState(queue: mutable, currentIndex: adjustedCurrent);
  }

  static QueueState moveItem(
    List<Song> queue,
    int currentIndex,
    int fromIndex,
    int toIndex,
  ) {
    if (fromIndex < 0 ||
        fromIndex >= queue.length ||
        toIndex < 0 ||
        toIndex >= queue.length ||
        fromIndex == toIndex) {
      return QueueState(queue: queue, currentIndex: currentIndex);
    }
    final activeId = (currentIndex >= 0 && currentIndex < queue.length)
        ? queue[currentIndex].id
        : null;
    final mutable = List<Song>.of(queue);
    final moved = mutable.removeAt(fromIndex);
    mutable.insert(toIndex, moved);
    final newCurrent = activeId != null
        ? mutable.indexWhere((s) => s.id == activeId).clamp(0, mutable.length - 1)
        : currentIndex;
    return QueueState(queue: mutable, currentIndex: newCurrent);
  }

  static QueueState removeAt(
    List<Song> queue,
    int currentIndex,
    int index,
  ) {
    if (index < 0 || index >= queue.length) {
      return QueueState(queue: queue, currentIndex: currentIndex);
    }
    final mutable = List<Song>.of(queue)..removeAt(index);
    if (mutable.isEmpty) {
      return const QueueState(queue: [], currentIndex: -1);
    }
    final int newCurrent;
    if (index < currentIndex) {
      newCurrent = currentIndex - 1;
    } else if (index == currentIndex) {
      newCurrent = currentIndex.clamp(0, mutable.length - 1);
    } else {
      newCurrent = currentIndex;
    }
    return QueueState(queue: mutable, currentIndex: newCurrent);
  }

  static QueueState clearUpcoming(List<Song> queue, int currentIndex) {
    if (currentIndex < 0 || currentIndex >= queue.length) {
      return const QueueState(queue: [], currentIndex: -1);
    }
    return QueueState(queue: [queue[currentIndex]], currentIndex: 0);
  }

  static QueueState removeBySongId(
    List<Song> queue,
    int currentIndex,
    String songId,
  ) {
    if (queue.isEmpty || !queue.any((s) => s.id == songId)) {
      return QueueState(queue: queue, currentIndex: currentIndex);
    }
    final activeId = (currentIndex >= 0 && currentIndex < queue.length)
        ? queue[currentIndex].id
        : null;
    final wasActiveRemoved = activeId == songId;
    final remaining = queue.where((s) => s.id != songId).toList(growable: false);
    if (remaining.isEmpty) {
      return const QueueState(queue: [], currentIndex: -1);
    }
    final int newCurrent;
    if (wasActiveRemoved) {
      final safeLimit = currentIndex.clamp(0, queue.length);
      final removedBeforeCurrent =
          queue.take(safeLimit).where((s) => s.id == songId).length;
      newCurrent = (currentIndex - removedBeforeCurrent).clamp(0, remaining.length - 1);
    } else {
      final keptIndex =
          activeId != null ? remaining.indexWhere((s) => s.id == activeId) : -1;
      newCurrent = keptIndex >= 0
          ? keptIndex
          : currentIndex.clamp(0, remaining.length - 1);
    }
    return QueueState(queue: remaining, currentIndex: newCurrent);
  }
}
