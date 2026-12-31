import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vyra/core/models/models.dart';
import 'package:vyra/data/backup/vyra_backup_service.dart';
import 'package:vyra/data/db/vyra_database.dart';
import 'package:vyra/data/settings/vyra_settings_repository.dart';

void main() {
  sqfliteFfiInit();

  const songFlac = Song(
    id: 's1',
    title: 'Midnight Echo',
    artist: 'Nova',
    album: 'Nocturne',
    albumId: 'a1',
    filePath: '/storage/emulated/0/Music/midnight.flac',
    durationMs: 240000,
    formatLabel: 'FLAC',
  );
  const songMp3 = Song(
    id: 's2',
    title: 'Daybreak',
    artist: 'Helios',
    album: 'Solar',
    albumId: 'a2',
    filePath: '/storage/emulated/0/Music/daybreak.mp3',
    durationMs: 180000,
    formatLabel: 'MP3',
  );
  const songAac = Song(
    id: 's3',
    title: 'Drift',
    artist: 'Nova',
    album: 'Nocturne',
    albumId: 'a1',
    filePath: '/storage/emulated/0/Music/drift.m4a',
    durationMs: 200000,
    formatLabel: 'M4A',
  );

  final songs = const [songFlac, songMp3, songAac];
  final today = DateTime(2026, 12, 30);

  group('PulseAnalyticsCalculator real local tracking', () {
    test('computes rolling ranges, real delta, peak hour, finish rate, sessions, top entities & formats', () {
      final dailyStats = const [
        ListeningDailyStat(
          dateIso: '2026-12-30',
          totalListenedMs: 1200000, // 20m today
          songsPlayedCount: 4,
          nightMs: 1200000,
        ),
        ListeningDailyStat(
          dateIso: '2026-12-29',
          totalListenedMs: 600000, // 10m yesterday
          songsPlayedCount: 2,
          eveningMs: 600000,
        ),
        ListeningDailyStat(
          dateIso: '2026-12-20',
          totalListenedMs: 900000, // 15m (in 30D, outside 7D)
          songsPlayedCount: 3,
          morningMs: 900000,
        ),
      ];
      final songDailyStats = const [
        SongDailyListeningStat(
          dateIso: '2026-12-30',
          songId: 's1',
          title: 'Midnight Echo',
          artist: 'Nova',
          album: 'Nocturne',
          albumId: 'a1',
          listenedMs: 900000,
          playCount: 3,
          completedCount: 3,
          skipCount: 0,
        ),
        SongDailyListeningStat(
          dateIso: '2026-12-30',
          songId: 's2',
          title: 'Daybreak',
          artist: 'Helios',
          album: 'Solar',
          albumId: 'a2',
          listenedMs: 300000,
          playCount: 1,
          completedCount: 0,
          skipCount: 1,
        ),
        SongDailyListeningStat(
          dateIso: '2026-12-20',
          songId: 's3',
          title: 'Drift',
          artist: 'Nova',
          album: 'Nocturne',
          albumId: 'a1',
          listenedMs: 900000,
          playCount: 5,
          completedCount: 4,
          skipCount: 1,
        ),
      ];
      final hourlyMs = List<int>.generate(24, (h) => h == 22 ? 1200000 : 0);
      // Two sessions: 3 plays within 8 min, then 1 play 2 hours later.
      final base = DateTime(2026, 12, 30, 21, 0).millisecondsSinceEpoch;
      final sessions = [
        base,
        base + 4 * 60000,
        base + 8 * 60000,
        base + 120 * 60000,
      ];

      final todaySnap = PulseAnalyticsCalculator.buildSnapshot(
        range: PulseRange.today,
        dailyStats: dailyStats,
        songDailyStats: songDailyStats,
        hourlyListenedMs: hourlyMs,
        sessionTimestampsMs: sessions,
        librarySongs: songs,
        dailyGoalMinutes: 30,
        persistedBestStreakDays: 5,
        today: today,
      );

      expect(todaySnap.rangeListenedMs, 1200000);
      expect(todaySnap.deltaPercent, 100); // 20m vs 10m yesterday
      expect(todaySnap.peakHour, 22);
      expect(todaySnap.peakPhaseLabel, 'Night owl');
      expect(todaySnap.finishRatePercent, 75); // 3 / (3 + 1)
      expect(todaySnap.skipCount, 1);
      expect(todaySnap.currentStreakDays, 2); // 12-29 & 12-30 both >= 10m
      expect(todaySnap.bestStreakDays, 5); // persisted high-water mark kept
      expect(todaySnap.uniqueTracks, 2);
      expect(todaySnap.uniqueArtists, 2);
      expect(todaySnap.libraryCoveragePercent, 67);
      expect(todaySnap.topTrack?.title, 'Midnight Echo');
      expect(todaySnap.topArtist?.title, 'Nova');
      expect(todaySnap.topAlbum?.title, 'Nocturne');
      expect(todaySnap.totalSessions, 2);
      expect(todaySnap.formatBreakdown.map((e) => '${e.label}:${e.count}').toList(), [
        'FLAC:1',
        'MP3:1',
        'AAC:1',
      ]);

      final monthSnap = PulseAnalyticsCalculator.buildSnapshot(
        range: PulseRange.month,
        dailyStats: dailyStats,
        songDailyStats: songDailyStats,
        hourlyListenedMs: hourlyMs,
        sessionTimestampsMs: sessions,
        librarySongs: songs,
        dailyGoalMinutes: 45,
        persistedBestStreakDays: 1,
        today: today,
      );
      expect(monthSnap.rangeListenedMs, 2700000);
      expect(monthSnap.deltaPercent, isNull); // zero prior 30D data -> honest null
      expect(monthSnap.topTrack?.title, 'Drift'); // 5 plays in 30D!
      expect(monthSnap.uniqueTracks, 3);
      expect(monthSnap.libraryCoveragePercent, 100);
      expect(monthSnap.bestStreakDays, 2);
    });

    test('returns honest null/empty metrics when zero plays exist', () {
      final empty = PulseAnalyticsCalculator.buildSnapshot(
        range: PulseRange.week,
        dailyStats: const [],
        songDailyStats: const [],
        hourlyListenedMs: const [],
        sessionTimestampsMs: const [],
        librarySongs: songs,
        dailyGoalMinutes: 30,
        persistedBestStreakDays: 0,
        today: today,
      );
      expect(empty.rangeListenedMs, 0);
      expect(empty.deltaPercent, isNull);
      expect(empty.peakHour, isNull);
      expect(empty.finishRatePercent, isNull);
      expect(empty.topTrack, isNull);
      expect(empty.totalSessions, 0);
    });
  });

  group('Backup & Restore v2 Pulse metadata backward compatibility', () {
    test('restores older v5.1.0 JSON lacking pulseMeta & dailyGoalMinutes cleanly', () async {
      final tempDir = await Directory.systemTemp.createTemp('vyra_pulse_bk_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = VyraSettingsRepository(prefs);
      final db = await VyraDatabase.openWithFactory(
        databaseFactoryFfi,
        '${tempDir.path}/pulse.db',
      );
      await db.replaceSongsCache(songs);

      final legacyV2Json = jsonEncode({
        'app': 'VYRA',
        'schemaVersion': 2,
        'appVersion': '5.0.0',
        'createdAtIso': '2026-12-20T10:00:00.000Z',
        'manifest': {
          'app': 'VYRA',
          'backupVersion': 2,
          'schemaVersion': 2,
          'exportedAtMs': 1766224800000,
        },
        'playlists': const [],
        'favorites': const [],
        'listeningHistory': const [],
        'recents': const [],
        'dailyStats': const [
          {
            'dateIso': '2026-12-20',
            'totalListenedMs': 600000,
            'songsPlayedCount': 2,
            'morningMs': 600000,
            'afternoonMs': 0,
            'eveningMs': 0,
            'nightMs': 0,
          },
        ],
        'songDailyStats': const [],
        'hourlyPlays': const [],
        'settings': {'themeMode': 'light'},
        'equalizer': const {},
      });

      final summary = VyraBackupService.parseAndValidate(legacyV2Json);
      final report = await VyraBackupService.restoreBackup(
        summary: summary,
        db: db,
        settingsRepo: repo,
        librarySongs: songs,
        coversDirectory: Directory('${tempDir.path}/covers'),
      );
      expect(report.skippedMissingTracks, 0);
      expect(repo.loadDailyGoalMinutes(), 30); // safe default
      expect(repo.loadBestStreakDays(), 0); // safe default
      expect((await db.getAllDailyStats()).length, 1);

      // Export fresh backup with pulseMeta & verify it round-trips
      await repo.saveDailyGoalMinutes(60);
      await repo.saveBestStreakDays(9);
      final exported = await VyraBackupService.buildBackupJson(
        db: db,
        settingsRepo: repo,
        librarySongs: songs,
      );
      final decoded = jsonDecode(exported) as Map<String, Object?>;
      final pm = decoded['pulseMeta']! as Map<String, Object?>;
      expect(pm['dailyGoalMinutes'], 60);
      expect(pm['bestStreakDays'], 9);
      expect((pm['hourlySeconds']! as List).length, 24);

      await db.close();
    });
  });
}
