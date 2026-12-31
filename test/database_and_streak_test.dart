import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vyra/core/models/models.dart';
import 'package:vyra/data/db/vyra_database.dart';

void main() {
  sqfliteFfiInit();

  group('VyraDatabase cascading delete', () {
    late VyraDatabase db;

    const targetSong = Song(
      id: 's1',
      title: 'Delete Me',
      artist: 'Artist A',
      album: 'Album A',
      albumId: 'alb1',
      durationMs: 200000,
    );
    const keepSong = Song(
      id: 's2',
      title: 'Keep Me',
      artist: 'Artist B',
      album: 'Album B',
      albumId: 'alb2',
      durationMs: 210000,
    );

    setUp(() async {
      db = await VyraDatabase.openWithFactory(
        databaseFactoryFfi,
        inMemoryDatabasePath,
      );
      await db.replaceSongsCache([targetSong, keepSong]);
      await db.createPlaylist(playlistId: 'p1', title: 'Favorites Mix');
      await db.addSongToPlaylist(playlistId: 'p1', songId: 's1', position: 0);
      await db.addSongToPlaylist(playlistId: 'p1', songId: 's2', position: 1);
      await db.toggleFavorite('s1', isFavorite: true);
      await db.toggleFavorite('s2', isFavorite: true);
      await db.pinItem(itemType: 'song', itemId: 's1');
      await db.pinItem(itemType: 'song', itemId: 's2');
      await db.recordRecentPlay('s1');
      await db.recordRecentPlay('s2');
      await db.upsertSongDailyListeningDelta(
        dateIso: '2026-12-27',
        song: targetSong,
        listenedMs: 120000,
        playCountDelta: 1,
      );
      await db.upsertSongDailyListeningDelta(
        dateIso: '2026-12-27',
        song: keepSong,
        listenedMs: 150000,
        playCountDelta: 2,
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('finalizeDeletedSong purges target across all tables and preserves others', () async {
      await db.finalizeDeletedSong('s1');

      final songs = await db.getAllSongs();
      expect(songs.map((s) => s.id).toList(), ['s2']);

      expect(await db.getPlaylistSongIds('p1'), ['s2']);
      expect(await db.getFavoriteIds(), {'s2'});
      expect(await db.getPinnedIds('song'), ['s2']);
      expect(await db.getRecentSongIds(), ['s2']);

      final dailySongStats = await db.getAllSongDailyStats();
      expect(dailySongStats.map((s) => s.songId).toList(), ['s2']);
    });

    test('getThisWeekMinutes and getOnRepeat aggregate accurately', () async {
      final today = DateTime(2026, 12, 27); // Sunday
      await db.upsertDailyListeningDelta(
        dateIso: '2026-12-27',
        listenedMs: 12 * 60 * 1000,
        slot: TimeOfDaySlot.evening,
        playedCountDelta: 3,
      );
      expect(await db.getThisWeekMinutes(today: today), 12);

      final repeat = await db.getOnRepeat(limit: 5);
      expect(repeat.first.songId, 's2');
      expect(repeat.first.playCount, 2);
    });

    test('flushListeningSessionDelta populates daily, song-daily & hourly stats atomically', () async {
      const freshSong = Song(
        id: 's_live',
        title: 'Live Track',
        artist: 'Live Artist',
        album: 'Live Album',
        albumId: 'alb_live',
        durationMs: 180000,
      );
      await db.flushListeningSessionDelta(
        dateIso: '2026-12-28',
        hour24: 17,
        song: freshSong,
        listenedMs: 65000,
        playCountDelta: 1,
      );
      final daily = await db.getAllDailyStats();
      expect(daily.any((d) => d.dateIso == '2026-12-28' && d.totalListenedMs == 65000), isTrue);
      final songDaily = await db.getAllSongDailyStats();
      expect(songDaily.any((s) => s.songId == 's_live' && s.playCount == 1 && s.listenedMs == 65000), isTrue);
      final hourly = await db.getHourlyPlays();
      expect(hourly.length, 24);
    });

    test('backfillMissingSessionsFromRecentPlays reconciles songs with play_count > 0', () async {
      const legacySong = Song(
        id: 's_legacy',
        title: 'Attention',
        artist: 'Charlie Puth',
        album: 'Voicenotes',
        albumId: 'alb_leg',
        durationMs: 210000,
      );
      await db.replaceSongsCache([targetSong, keepSong, legacySong]);
      await db.recordRecentPlay('s_legacy', dedupWindow: false);
      await db.recordRecentPlay('s_legacy', dedupWindow: false);

      final backfilled = await db.backfillMissingSessionsFromRecentPlays([
        targetSong,
        keepSong,
        legacySong,
      ]);
      expect(backfilled, 1);

      final songDaily = await db.getAllSongDailyStats();
      final row = songDaily.firstWhere((r) => r.songId == 's_legacy');
      expect(row.playCount, 2);
      expect(row.listenedMs, greaterThan(0));
    });

    test('getListeningHistory returns chronological entries and clearListeningHistory removes them', () async {
      await db.recordRecentPlay('s1');
      final history = await db.getListeningHistory();
      expect(history.length, greaterThanOrEqualTo(3));
      expect(history.first.song.id, 's1');

      await db.clearListeningHistory();
      expect(await db.getListeningHistory(), isEmpty);
      // Play counts in recent_plays stay preserved for stats/Wrapped.
      expect(await db.getRecentSongIds(), isNotEmpty);
    });

    test('updatePlaylistCustomCover and renamePlaylist persist cleanly in SQLite', () async {
      await db.updatePlaylistCustomCover('p1', '/data/user/0/com.vyra.music/files/pl_cover.jpg');
      var playlists = await db.getAllPlaylists([targetSong, keepSong]);
      var p1 = playlists.firstWhere((p) => p.id == 'p1');
      expect(p1.customCoverPath, '/data/user/0/com.vyra.music/files/pl_cover.jpg');
      expect(p1.hasCustomArtwork, isTrue);

      await db.renamePlaylist(playlistId: 'p1', title: 'Midnight Vibes');
      playlists = await db.getAllPlaylists([targetSong, keepSong]);
      p1 = playlists.firstWhere((p) => p.id == 'p1');
      expect(p1.title, 'Midnight Vibes');
      expect(p1.customCoverPath, '/data/user/0/com.vyra.music/files/pl_cover.jpg');

      await db.updatePlaylistCustomCover('p1', null);
      playlists = await db.getAllPlaylists([targetSong, keepSong]);
      p1 = playlists.firstWhere((p) => p.id == 'p1');
      expect(p1.customCoverPath, isNull);
      expect(p1.hasCustomArtwork, isFalse);
    });
  });

  group('ListeningAnalyticsCalculator streak', () {
    const threshold = ListeningAnalyticsCalculator.streakDailyThresholdMs;

    test('counts consecutive qualifying days ending today', () {
      final today = DateTime(2026, 12, 27);
      final stats = [
        const ListeningDailyStat(dateIso: '2026-12-24', totalListenedMs: threshold),
        const ListeningDailyStat(dateIso: '2026-12-25', totalListenedMs: threshold + 1000),
        const ListeningDailyStat(dateIso: '2026-12-26', totalListenedMs: threshold),
        const ListeningDailyStat(dateIso: '2026-12-27', totalListenedMs: threshold),
      ];
      final streak = ListeningAnalyticsCalculator.calculateStreak(stats, today: today);
      expect(streak.currentStreakDays, 4);
      expect(streak.longestStreakDays, 4);
      expect(streak.todayCompleted, isTrue);
    });

    test('preserves streak when yesterday qualified but today is below threshold', () {
      final today = DateTime(2026, 12, 27);
      final stats = [
        const ListeningDailyStat(dateIso: '2026-12-20', totalListenedMs: threshold),
        const ListeningDailyStat(dateIso: '2026-12-21', totalListenedMs: threshold),
        const ListeningDailyStat(dateIso: '2026-12-22', totalListenedMs: threshold),
        const ListeningDailyStat(dateIso: '2026-12-23', totalListenedMs: threshold),
        const ListeningDailyStat(dateIso: '2026-12-25', totalListenedMs: threshold),
        const ListeningDailyStat(dateIso: '2026-12-26', totalListenedMs: threshold),
        const ListeningDailyStat(dateIso: '2026-12-27', totalListenedMs: threshold - 1),
      ];
      final streak = ListeningAnalyticsCalculator.calculateStreak(stats, today: today);
      expect(streak.currentStreakDays, 2);
      expect(streak.longestStreakDays, 4);
      expect(streak.todayCompleted, isFalse);
    });

    test('returns 0 when both today and yesterday fail threshold', () {
      final today = DateTime(2026, 12, 27);
      final stats = [
        const ListeningDailyStat(dateIso: '2026-12-24', totalListenedMs: threshold),
        const ListeningDailyStat(dateIso: '2026-12-25', totalListenedMs: threshold),
      ];
      final streak = ListeningAnalyticsCalculator.calculateStreak(stats, today: today);
      expect(streak.currentStreakDays, 0);
      expect(streak.longestStreakDays, 2);
    });
  });

  group('VyraDatabase play history dedup debounce', () {
    test('ignores duplicate recordRecentPlay calls for same song within 20s', () async {
      final db = await VyraDatabase.openWithFactory(
        databaseFactoryFfi,
        inMemoryDatabasePath,
      );
      addTearDown(db.close);
      await db.replaceSongsCache(const [
        Song(
          id: 'dup1',
          title: 'BAILA LENTO',
          artist: 'sma\$her',
          album: 'BAILA LENTO',
          albumId: 'al_1',
          durationMs: 84000,
          contentUri: 'content://dup1',
        ),
        Song(
          id: 'dup2',
          title: 'Dandelions',
          artist: 'Ruth B.',
          album: 'Safe Haven',
          albumId: 'al_2',
          durationMs: 233000,
          contentUri: 'content://dup2',
        ),
      ]);

      await db.recordRecentPlay('dup1');
      await db.recordRecentPlay('dup1'); // immediate duplicate -> ignored
      await db.recordRecentPlay('dup2'); // different song -> logged
      final entries = await db.getListeningHistory();
      expect(entries.length, 2);
      expect(entries.first.song.id, 'dup2');
      expect(entries.last.song.id, 'dup1');
    });
  });
}
