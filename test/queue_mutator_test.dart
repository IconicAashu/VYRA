import 'package:flutter_test/flutter_test.dart';
import 'package:vyra/audio/queue_mutator.dart';
import 'package:vyra/core/models/song.dart';

Song _song(String id) => Song(
      id: id,
      title: 'Track $id',
      artist: 'Artist $id',
      durationMs: 180000,
    );

void main() {
  group('QueueMutator', () {
    test('enqueue appends unique song and ignores duplicates', () {
      final a = _song('1');
      final b = _song('2');
      final state1 = QueueMutator.enqueue(const [], -1, a);
      expect(state1.queue, [a]);
      expect(state1.currentIndex, 0);

      final state2 = QueueMutator.enqueue(state1.queue, state1.currentIndex, b);
      expect(state2.queue, [a, b]);
      expect(state2.currentIndex, 0);

      final state3 = QueueMutator.enqueue(state2.queue, state2.currentIndex, a);
      expect(state3.queue, [a, b]);
      expect(state3.currentIndex, 0);
    });

    test('playNext inserts immediately after active song and keeps active index', () {
      final a = _song('1');
      final b = _song('2');
      final c = _song('3');
      final d = _song('4');

      final result = QueueMutator.playNext([a, b, c], 0, d);
      expect(result.queue.map((s) => s.id).toList(), ['1', '4', '2', '3']);
      expect(result.currentIndex, 0);

      // Moving an earlier track after current adjusts currentIndex
      final moved = QueueMutator.playNext([a, b, c], 2, a);
      expect(moved.queue.map((s) => s.id).toList(), ['2', '3', '1']);
      expect(moved.currentIndex, 1);
      expect(moved.currentSong?.id, '3');
    });

    test('moveItem preserves active song identity', () {
      final queue = [_song('1'), _song('2'), _song('3'), _song('4')];
      final res = QueueMutator.moveItem(queue, 1, 3, 0);
      expect(res.queue.map((s) => s.id).toList(), ['4', '1', '2', '3']);
      expect(res.currentSong?.id, '2');
      expect(res.currentIndex, 2);
    });

    test('removeBySongId handles active track by advancing to next', () {
      final queue = [_song('1'), _song('2'), _song('3')];
      final res = QueueMutator.removeBySongId(queue, 1, '2');
      expect(res.queue.map((s) => s.id).toList(), ['1', '3']);
      expect(res.currentIndex, 1);
      expect(res.currentSong?.id, '3');
    });

    test('removeBySongId handles last active track by clamping to new last', () {
      final queue = [_song('1'), _song('2'), _song('3')];
      final res = QueueMutator.removeBySongId(queue, 2, '3');
      expect(res.queue.map((s) => s.id).toList(), ['1', '2']);
      expect(res.currentIndex, 1);
      expect(res.currentSong?.id, '2');
    });

    test('removeBySongId handles inactive track before active', () {
      final queue = [_song('1'), _song('2'), _song('3')];
      final res = QueueMutator.removeBySongId(queue, 2, '1');
      expect(res.queue.map((s) => s.id).toList(), ['2', '3']);
      expect(res.currentIndex, 1);
      expect(res.currentSong?.id, '3');
    });

    test('removeBySongId handles sole track cleanly', () {
      final queue = [_song('1')];
      final res = QueueMutator.removeBySongId(queue, 0, '1');
      expect(res.queue, isEmpty);
      expect(res.currentIndex, -1);
      expect(res.currentSong, isNull);
    });

    test('removeBySongId ignores missing song id', () {
      final queue = [_song('1'), _song('2')];
      final res = QueueMutator.removeBySongId(queue, 1, '999');
      expect(res.queue, queue);
      expect(res.currentIndex, 1);
    });

    test('clearUpcoming keeps only active track', () {
      final queue = [_song('1'), _song('2'), _song('3')];
      final res = QueueMutator.clearUpcoming(queue, 1);
      expect(res.queue.map((s) => s.id).toList(), ['2']);
      expect(res.currentIndex, 0);
    });
  });
}
