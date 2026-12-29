import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vyra/core/models/models.dart';

void main() {
  group('BackupPayload v4.0.1 compatibility', () {
    test('deserializes Kotlin v4.0.1 JSON schema and round-trips cleanly', () {
      final manifestRaw = jsonEncode({
        'app': 'VYRA',
        'backupVersion': 2,
        'exportedAtMs': 1798283000000,
      });
      final dataRaw = jsonEncode({
        'themeMode': 'DARK',
        'artworkStyle': 'IMMERSIVE',
        'librarySort': 'TITLE_ASC',
        'libraryRows': 'PLAYLISTS:true,ARTISTS:true',
        'playbackSpeed': 1.25,
        'autoplay': true,
        'minDurationSec': 20,
        'crossfadeSec': 4,
        'soundCheck': true,
        'excludedFolders': ['/storage/emulated/0/Recordings'],
        'lastSongId': '42',
        'lastPositionMs': 65000,
        'lastQueueIds': ['42', '43'],
        'favorites': [
          {
            'songId': '42',
            'title': 'Midnight Echo',
            'artist': 'VYRA Artist',
            'artistId': '10',
            'album': 'Night Drives',
            'albumId': '20',
            'durationSeconds': 245,
            'artworkUrl': 'content://media/external/audio/albumart/20',
            'contentUri': 'content://media/external/audio/media/42',
            'folderName': 'Music',
            'genre': 'Electronic',
            'sizeBytes': 5242880,
            'addedAtMs': 1798000000000,
          }
        ],
        'recents': [
          {
            'songId': '42',
            'title': 'Midnight Echo',
            'artist': 'VYRA Artist',
            'artistId': '10',
            'album': 'Night Drives',
            'albumId': '20',
            'durationSeconds': 245,
            'artworkUrl': '',
            'contentUri': 'content://media/external/audio/media/42',
            'folderName': 'Music',
            'genre': 'Electronic',
            'sizeBytes': 5242880,
            'playedAtMs': 1798100000000,
            'playCount': 7,
          }
        ],
        'playlists': [
          {
            'playlistId': 'pl-1',
            'title': 'Late Night',
            'subtitle': 'Chill tracks',
            'artworkUrl': '',
            'createdAtMs': 1797000000000,
          }
        ],
        'playlistSongs': [
          {
            'playlistId': 'pl-1',
            'songId': '42',
            'title': 'Midnight Echo',
            'artist': 'VYRA Artist',
            'artistId': '10',
            'album': 'Night Drives',
            'albumId': '20',
            'durationSeconds': 245,
            'artworkUrl': '',
            'contentUri': 'content://media/external/audio/media/42',
            'folderName': 'Music',
            'genre': 'Electronic',
            'sizeBytes': 5242880,
            'addedAtMs': 1797100000000,
          }
        ],
        'savedAlbums': [
          {
            'albumId': '20',
            'title': 'Night Drives',
            'artist': 'VYRA Artist',
            'artistId': '10',
            'artworkUrl': '',
            'releaseYear': '2026',
            'savedAtMs': 1797200000000,
          }
        ],
        'searchHistory': [
          {'query': 'midnight', 'searchedAtMs': 1797300000000}
        ],
        'pinnedSongs': [
          {
            'songId': '42',
            'title': 'Midnight Echo',
            'artist': 'VYRA Artist',
            'artistId': '10',
            'album': 'Night Drives',
            'albumId': '20',
            'durationSeconds': 245,
            'artworkUrl': '',
            'contentUri': 'content://media/external/audio/media/42',
            'folderName': 'Music',
            'genre': 'Electronic',
            'sizeBytes': 5242880,
            'pinnedAtMs': 1797400000000,
          }
        ],
      });
      final extrasRaw = jsonEncode({
        'fadeInEnabled': true,
        'fadeOutEnabled': false,
        'volumeNormalizationEnabled': true,
        'sleepTimerFadeOutEnabled': true,
        'audioEffects': {
          'masterEnabled': true,
          'eqEnabled': true,
          'presetName': 'Bass Boost',
          'customBandsCsv': '3,2,0,-1,2',
          'bassBoostEnabled': true,
          'bassBoostStrength': 600,
          'virtualizerEnabled': false,
          'virtualizerStrength': 300,
          'reverbEnabled': false,
          'reverbPreset': 0,
          'eightDEnabled': true,
          'eightDSpeed': 0.25,
          'eightDDepth': 0.85,
          'echoEnabled': false,
          'echoDelayMs': 240,
          'echoDecay': 0.36,
        },
        'dailyStats': [
          {
            'dateIso': '2026-12-27',
            'totalListenedMs': 900000,
            'songsPlayedCount': 4,
            'morningMs': 300000,
            'afternoonMs': 0,
            'eveningMs': 600000,
            'nightMs': 0,
          }
        ],
        'songDailyStats': [
          {
            'dateIso': '2026-12-27',
            'songId': '42',
            'title': 'Midnight Echo',
            'artist': 'VYRA Artist',
            'artistId': '10',
            'album': 'Night Drives',
            'albumId': '20',
            'artworkUrl': '',
            'listenedMs': 245000,
            'playCount': 1,
            'completedCount': 1,
            'skipCount': 0,
            'genre': 'Electronic',
            'firstPlayedAtMs': 1798200000000,
          }
        ],
      });

      final payload = BackupPayload.fromV4Json(
        manifestJson: jsonDecode(manifestRaw) as Map<String, Object?>,
        dataJson: jsonDecode(dataRaw) as Map<String, Object?>,
        extrasJson: jsonDecode(extrasRaw) as Map<String, Object?>,
      );

      expect(payload.manifest.app, 'VYRA');
      expect(payload.manifest.backupVersion, 2);
      expect(payload.lastSongId, '42');
      expect(payload.lastQueueIds, ['42', '43']);
      expect(payload.favorites.single.id, '42');
      expect(payload.favorites.single.isFavorite, isTrue);
      expect(payload.recents.single.playCount, 7);
      expect(payload.playlists.single.title, 'Late Night');
      expect(payload.playlistSongs.single.playlistId, 'pl-1');
      expect(payload.savedAlbums.single.releaseYear, '2026');
      expect(payload.pinnedSongs.single.id, '42');
      expect(payload.audioEffects.presetName, 'Bass Boost');
      expect(payload.audioEffects.eightDEnabled, isTrue);
      expect(payload.dailyStats.single.totalListenedMs, 900000);
      expect(payload.songDailyStats.single.completedCount, 1);

      // Verify round-trip preserves exact v4.0.1 keys
      final reEncodedData = payload.toDataJson();
      final reEncodedExtras = payload.toExtrasJson();
      expect(reEncodedData['lastSongId'], '42');
      expect((reEncodedData['favorites'] as List).length, 1);
      expect(
        (reEncodedExtras['audioEffects'] as Map<String, Object?>)['presetName'],
        'Bass Boost',
      );
      expect((reEncodedExtras['dailyStats'] as List).length, 1);
    });
  });
}
