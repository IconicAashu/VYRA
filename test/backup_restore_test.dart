import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vyra/core/models/models.dart';
import 'package:vyra/data/backup/vyra_backup_service.dart';
import 'package:vyra/data/db/vyra_database.dart';
import 'package:vyra/data/settings/vyra_settings_repository.dart';
import 'package:vyra/ui/theme/vyra_theme.dart';

void main() {
  sqfliteFfiInit();

  const origSongA = Song(
    id: '101',
    title: 'Midnight Echo',
    artist: 'Nova',
    album: 'Night Drive',
    albumId: 'a1',
    filePath: '/storage/emulated/0/Music/midnight_echo.flac',
    durationMs: 215000,
    formatLabel: 'FLAC',
  );
  const origSongB = Song(
    id: '102',
    title: 'Golden Hour',
    artist: 'Aashu',
    album: 'Dawn',
    albumId: 'a2',
    filePath: '/storage/emulated/0/Music/golden_hour.mp3',
    durationMs: 184000,
    formatLabel: 'MP3',
  );

  // Simulated reinstall: brand-new MediaStore songIds!
  // Song A matches by filePath; Song B moved folder so matches by title+artist+durationMs (±2000ms).
  const rescanSongA = Song(
    id: '9001',
    title: 'Midnight Echo',
    artist: 'Nova',
    album: 'Night Drive',
    albumId: 'new_a1',
    filePath: '/storage/emulated/0/Music/midnight_echo.flac',
    durationMs: 215000,
    formatLabel: 'FLAC',
  );
  const rescanSongB = Song(
    id: '9002',
    title: 'Golden Hour',
    artist: 'Aashu',
    album: 'Dawn',
    albumId: 'new_a2',
    filePath: '/storage/emulated/0/Downloads/golden_hour_copy.mp3',
    durationMs: 185200, // within ±2000ms tolerance
    formatLabel: 'MP3',
  );

  group('VyraBackupService v2 export, validation & atomic restore', () {
    test('exports schemaVersion 2 with base64 cover, playlists, history, EQ & prefs, and restores after simulated reinstall', () async {
      final tempDir = await Directory.systemTemp.createTemp('vyra_backup_test_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      // Fake cover image bytes (small valid PNG header bytes)
      final coverBytes = <int>[137, 80, 78, 71, 13, 10, 26, 10, 1, 2, 3, 4, 5];
      final origCoverFile = File('${tempDir.path}/orig_cover.png');
      await origCoverFile.writeAsBytes(coverBytes, flush: true);

      // Source DB + prefs
      SharedPreferences.setMockInitialValues({});
      final srcPrefs = await SharedPreferences.getInstance();
      final srcRepo = VyraSettingsRepository(srcPrefs);
      await srcRepo.saveSettings(
        srcRepo.loadSettings().copyWith(
              themeMode: VyraThemeMode.light,
              playerUiStyle: VyraPlayerUiStyle.immersive,
              fullScreenMode: true,
              minTrackDurationSec: 30,
              skipRecordings: false,
              lyricsSyncEnabled: false,
            ),
      );
      await srcRepo.saveHomeSectionOrder(const [
        'quick_access',
        'listening',
        'made_for_you',
        'your_library',
      ]);
      await srcRepo.saveEqualizer(
        const EqualizerState(
          masterEnabled: true,
          eqEnabled: true,
          presetName: 'Bass boost',
          customBandsCsv: '0.5,0.4,0.2,0,0,0,0,0.1,0.2',
          bassBoostEnabled: true,
          bassBoostStrength: 620,
          eightDEnabled: true,
          eightDPattern: 'figure8',
        ),
      );

      final srcDb = await VyraDatabase.openWithFactory(
        databaseFactoryFfi,
        '${tempDir.path}/src.db',
      );
      await srcDb.replaceSongsCache(const [origSongA, origSongB]);
      await srcDb.createPlaylist(
        playlistId: 'pl_night',
        title: 'Night Drive',
        subtitle: 'Late mood',
      );
      await srcDb.updatePlaylistCustomCover('pl_night', origCoverFile.path);
      await srcDb.addSongsToPlaylistBulk(
        playlistId: 'pl_night',
        songIds: const ['101', '102'],
      );
      await srcDb.toggleFavorite('101', isFavorite: true);
      await srcDb.recordRecentPlay('101');
      await srcDb.recordRecentPlay('102');
      await srcDb.flushListeningSessionDelta(
        dateIso: '2026-12-28',
        hour24: 22,
        song: origSongA,
        listenedMs: 240000,
        playCountDelta: 1,
      );

      // Export schemaVersion 2 JSON
      final exportedJson = await VyraBackupService.buildBackupJson(
        db: srcDb,
        settingsRepo: srcRepo,
        librarySongs: const [origSongA, origSongB],
        now: DateTime(2026, 12, 29, 16, 0),
      );
      await srcDb.close();

      final decoded = jsonDecode(exportedJson) as Map<String, Object?>;
      expect(decoded['app'], 'VYRA');
      expect(decoded['schemaVersion'], 2);
      expect(decoded['appVersion'], '5.1.0');

      final summary = VyraBackupService.parseAndValidate(exportedJson);
      expect(summary.schemaVersion, 2);
      expect(summary.playlistCount, 1);
      expect(summary.favoriteCount, 1);
      expect(summary.historyCount, 2);
      expect(summary.customCoverCount, 1);
      expect(summary.hasSettings, isTrue);
      expect(summary.hasEqualizer, isTrue);

      // Restore into a completely FRESH DB + prefs with NEW MediaStore songIds
      SharedPreferences.setMockInitialValues({});
      final dstPrefs = await SharedPreferences.getInstance();
      final dstRepo = VyraSettingsRepository(dstPrefs);
      final dstDb = await VyraDatabase.openWithFactory(
        databaseFactoryFfi,
        '${tempDir.path}/dst.db',
      );
      await dstDb.replaceSongsCache(const [rescanSongA, rescanSongB]);

      final restoreCoverDir = Directory('${tempDir.path}/restored_covers');
      final report = await VyraBackupService.restoreBackup(
        summary: summary,
        db: dstDb,
        settingsRepo: dstRepo,
        librarySongs: const [rescanSongA, rescanSongB],
        coversDirectory: restoreCoverDir,
      );

      expect(report.playlistsRestored, 1);
      expect(report.favoritesRestored, 1);
      expect(report.historyRestored, 2);
      expect(report.coversRestored, 1);
      expect(report.skippedMissingTracks, 0);

      // Verify playlist tracks rematched to 9001 & 9002 + cover bytes restored!
      final pls = await dstDb.getAllPlaylists(const [rescanSongA, rescanSongB]);
      expect(pls.length, 1);
      expect(pls.first.title, 'Night Drive');
      expect(pls.first.songs.map((s) => s.id).toList(), ['9001', '9002']);
      expect(pls.first.customCoverPath, isNotNull);
      final restoredCover = File(pls.first.customCoverPath!);
      expect(await restoredCover.exists(), isTrue);
      expect(await restoredCover.readAsBytes(), coverBytes);

      // Verify favorites, history, hourly plays & daily stats
      expect(await dstDb.getFavoriteIds(), {'9001'});
      final hist = await dstDb.getListeningHistory();
      expect(hist.length, 2);
      expect(hist.map((e) => e.song.id).toSet(), {'9001', '9002'});
      final hourly = await dstDb.getHourlyPlays();
      expect(hourly[22], 0); // listenedMs recorded in flushListeningSessionDelta
      final daily = await dstDb.getAllDailyStats();
      expect(daily.length, 1);
      expect(daily.first.totalListenedMs, 240000);

      // Verify settings & EQ restored
      final restoredSettings = dstRepo.loadSettings();
      expect(restoredSettings.themeMode, VyraThemeMode.light);
      expect(restoredSettings.playerUiStyle, VyraPlayerUiStyle.immersive);
      expect(restoredSettings.fullScreenMode, isTrue);
      expect(restoredSettings.minTrackDurationSec, 30);
      expect(restoredSettings.skipRecordings, isFalse);
      expect(restoredSettings.lyricsSyncEnabled, isFalse);
      expect(dstRepo.loadHomeSectionOrder().first, 'quick_access');

      final restoredEq = dstRepo.loadEqualizer();
      expect(restoredEq.eqEnabled, isTrue);
      expect(restoredEq.presetName, 'Bass boost');
      expect(restoredEq.bassBoostEnabled, isTrue);
      expect(restoredEq.bassBoostStrength, 620);
      expect(restoredEq.eightDEnabled, isTrue);
      expect(restoredEq.eightDPattern, 'figure8');

      await dstDb.close();
    });

    test('rejects corrupted, non-VYRA, and unsupported schema JSON safely', () {
      expect(
        () => VyraBackupService.parseAndValidate('not json {{{'),
        throwsA(isA<BackupValidationException>()),
      );
      expect(
        () => VyraBackupService.parseAndValidate(''),
        throwsA(isA<BackupValidationException>()),
      );
      expect(
        () => VyraBackupService.parseAndValidate(
          jsonEncode({'app': 'OTHER_APP', 'schemaVersion': 2}),
        ),
        throwsA(isA<BackupValidationException>()),
      );
      expect(
        () => VyraBackupService.parseAndValidate(
          jsonEncode({'app': 'VYRA', 'schemaVersion': 99}),
        ),
        throwsA(isA<BackupValidationException>()),
      );
    });

    test('imports backward-compatible legacy v1 Kotlin/Flutter backup cleanly', () async {
      final tempDir = await Directory.systemTemp.createTemp('vyra_v1_test_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final legacyJson = jsonEncode({
        'manifest': {
          'app': 'VYRA',
          'backupVersion': 2,
          'exportedAtMs': 1798283000000,
        },
        'data': {
          'themeMode': 'LIGHT',
          'playbackSpeed': 1.15,
          'minDurationSec': 25,
          'favorites': [
            {
              'songId': 'old_1',
              'title': 'Midnight Echo',
              'artist': 'Nova',
              'durationSeconds': 215,
            }
          ],
          'playlists': [
            {'playlistId': 'legacy_pl', 'title': 'Favorites Mix', 'subtitle': ''}
          ],
          'playlistSongs': [
            {
              'playlistId': 'legacy_pl',
              'songId': 'old_1',
              'title': 'Midnight Echo',
              'artist': 'Nova',
              'durationSeconds': 215,
            }
          ],
        },
        'extras': {
          'audioEffects': {
            'masterEnabled': true,
            'eqEnabled': true,
            'presetName': 'Smooth',
          }
        },
      });

      final summary = VyraBackupService.parseAndValidate(legacyJson);
      expect(summary.schemaVersion, 1);
      expect(summary.playlistCount, 1);
      expect(summary.favoriteCount, 1);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = VyraSettingsRepository(prefs);
      final db = await VyraDatabase.openWithFactory(
        databaseFactoryFfi,
        '${tempDir.path}/legacy.db',
      );
      await db.replaceSongsCache(const [rescanSongA]);

      final report = await VyraBackupService.restoreBackup(
        summary: summary,
        db: db,
        settingsRepo: repo,
        librarySongs: const [rescanSongA],
      );
      expect(report.playlistsRestored, 1);
      expect(report.favoritesRestored, 1);
      expect(await db.getFavoriteIds(), {'9001'});
      expect(repo.loadSettings().themeMode, VyraThemeMode.light);
      expect(repo.loadSettings().minTrackDurationSec, 25);
      expect(repo.loadEqualizer().presetName, 'Smooth');
      await db.close();
    });

    testWidgets('showImportConfirmDialog renders cleanly in Light & Dark with zero overflow', (tester) async {
      final summary = ParsedBackupSummary(
        schemaVersion: 2,
        appVersion: '5.1.0',
        createdAtIso: '2026-12-29T16:10:00.000',
        playlistCount: 4,
        favoriteCount: 28,
        historyCount: 142,
        customCoverCount: 2,
        hasSettings: true,
        hasEqualizer: true,
        rawRoot: const {},
      );

      for (final brightness in [Brightness.light, Brightness.dark]) {
        await tester.binding.setSurfaceSize(const Size(360, 740));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        bool? result;

        await tester.pumpWidget(
          MaterialApp(
            theme: VyraTheme.buildTheme(brightness: brightness),
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      result = await VyraBackupService.showImportConfirmDialog(
                        ctx,
                        summary: summary,
                        fileName: 'VYRA_Backup_2026-12-29.json',
                      );
                    },
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.text('Restore backup?'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(find.text('Restore'), findsOneWidget);
        expect(find.text('142'), findsOneWidget);
        await tester.tap(find.text('Restore'));
        await tester.pumpAndSettle();
        expect(result, isTrue);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
