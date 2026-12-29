import 'package:flutter/foundation.dart';

import 'listening_stats.dart';
import 'song.dart';
import 'vyra_settings.dart';

/// 100% compatible with VYRA Kotlin v4.0.1 backup JSON schema (`backupVersion = 2`).
@immutable
class BackupManifest {
  const BackupManifest({
    this.app = 'VYRA',
    this.backupVersion = currentBackupVersion,
    required this.exportedAtMs,
  });

  static const int currentBackupVersion = 2;

  final String app;
  final int backupVersion;
  final int exportedAtMs;

  Map<String, Object?> toJson() => {
        'app': app,
        'backupVersion': backupVersion,
        'exportedAtMs': exportedAtMs,
      };

  factory BackupManifest.fromJson(Map<String, Object?> json) => BackupManifest(
        app: (json['app'] as String?) ?? 'VYRA',
        backupVersion: (json['backupVersion'] as num?)?.toInt() ?? 1,
        exportedAtMs: (json['exportedAtMs'] as num?)?.toInt() ?? 0,
      );
}

@immutable
class BackupPlaylistEntry {
  const BackupPlaylistEntry({
    required this.playlistId,
    required this.title,
    this.subtitle = '',
    this.artworkUrl,
    this.createdAtMs = 0,
  });

  final String playlistId;
  final String title;
  final String subtitle;
  final String? artworkUrl;
  final int createdAtMs;

  Map<String, Object?> toJson() => {
        'playlistId': playlistId,
        'title': title,
        'subtitle': subtitle,
        'artworkUrl': artworkUrl ?? '',
        'createdAtMs': createdAtMs,
      };

  factory BackupPlaylistEntry.fromJson(Map<String, Object?> json) {
    final art = json['artworkUrl'] as String?;
    return BackupPlaylistEntry(
      playlistId: (json['playlistId'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      subtitle: (json['subtitle'] as String?) ?? '',
      artworkUrl: (art != null && art.isNotEmpty) ? art : null,
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

@immutable
class BackupPlaylistSongEntry {
  const BackupPlaylistSongEntry({
    required this.playlistId,
    required this.song,
    this.addedAtMs = 0,
  });

  final String playlistId;
  final Song song;
  final int addedAtMs;

  Map<String, Object?> toJson() => {
        'playlistId': playlistId,
        ...song.toBackupJson(),
        'addedAtMs': addedAtMs,
      };

  factory BackupPlaylistSongEntry.fromJson(Map<String, Object?> json) =>
      BackupPlaylistSongEntry(
        playlistId: (json['playlistId'] as String?) ?? '',
        song: Song.fromBackupJson(json),
        addedAtMs: (json['addedAtMs'] as num?)?.toInt() ?? 0,
      );
}

@immutable
class BackupSavedAlbumEntry {
  const BackupSavedAlbumEntry({
    required this.albumId,
    required this.title,
    required this.artist,
    this.artistId = '',
    this.artworkUrl,
    this.releaseYear = '',
    this.savedAtMs = 0,
  });

  final String albumId;
  final String title;
  final String artist;
  final String artistId;
  final String? artworkUrl;
  final String releaseYear;
  final int savedAtMs;

  Map<String, Object?> toJson() => {
        'albumId': albumId,
        'title': title,
        'artist': artist,
        'artistId': artistId,
        'artworkUrl': artworkUrl ?? '',
        'releaseYear': releaseYear,
        'savedAtMs': savedAtMs,
      };

  factory BackupSavedAlbumEntry.fromJson(Map<String, Object?> json) {
    final art = json['artworkUrl'] as String?;
    return BackupSavedAlbumEntry(
      albumId: (json['albumId'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      artist: (json['artist'] as String?) ?? '',
      artistId: (json['artistId'] as String?) ?? '',
      artworkUrl: (art != null && art.isNotEmpty) ? art : null,
      releaseYear: (json['releaseYear'] as String?) ?? '',
      savedAtMs: (json['savedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

@immutable
class BackupPayload {
  const BackupPayload({
    required this.manifest,
    this.themeMode = 'DARK',
    this.artworkStyle = 'ROUNDED',
    this.librarySort = 'TITLE_ASC',
    this.libraryRows = '',
    this.playbackSpeed = 1.0,
    this.autoplay = true,
    this.minDurationSec = 15,
    this.crossfadeSec = 0,
    this.soundCheck = false,
    this.excludedFolders = const [],
    this.lastSongId = '',
    this.lastPositionMs = 0,
    this.lastQueueIds = const [],
    this.favorites = const [],
    this.recents = const [],
    this.playlists = const [],
    this.playlistSongs = const [],
    this.savedAlbums = const [],
    this.searchHistory = const [],
    this.pinnedSongs = const [],
    this.fadeInEnabled = false,
    this.fadeOutEnabled = false,
    this.volumeNormalizationEnabled = false,
    this.sleepTimerFadeOutEnabled = true,
    this.audioEffects = const EqualizerState(),
    this.dailyStats = const [],
    this.songDailyStats = const [],
  });

  final BackupManifest manifest;
  final String themeMode;
  final String artworkStyle;
  final String librarySort;
  final String libraryRows;
  final double playbackSpeed;
  final bool autoplay;
  final int minDurationSec;
  final int crossfadeSec;
  final bool soundCheck;
  final List<String> excludedFolders;
  final String lastSongId;
  final int lastPositionMs;
  final List<String> lastQueueIds;
  final List<Song> favorites;
  final List<Song> recents;
  final List<BackupPlaylistEntry> playlists;
  final List<BackupPlaylistSongEntry> playlistSongs;
  final List<BackupSavedAlbumEntry> savedAlbums;
  final List<Map<String, Object?>> searchHistory;
  final List<Song> pinnedSongs;
  final bool fadeInEnabled;
  final bool fadeOutEnabled;
  final bool volumeNormalizationEnabled;
  final bool sleepTimerFadeOutEnabled;
  final EqualizerState audioEffects;
  final List<ListeningDailyStat> dailyStats;
  final List<SongDailyListeningStat> songDailyStats;

  /// Matches Kotlin `data.json` exactly.
  Map<String, Object?> toDataJson() => {
        'themeMode': themeMode,
        'artworkStyle': artworkStyle,
        'librarySort': librarySort,
        'libraryRows': libraryRows,
        'playbackSpeed': playbackSpeed,
        'autoplay': autoplay,
        'minDurationSec': minDurationSec,
        'crossfadeSec': crossfadeSec,
        'soundCheck': soundCheck,
        'excludedFolders': excludedFolders,
        'lastSongId': lastSongId,
        'lastPositionMs': lastPositionMs,
        'lastQueueIds': lastQueueIds,
        'favorites': favorites
            .map((s) => {...s.toBackupJson(), 'addedAtMs': 0})
            .toList(),
        'recents': recents
            .map((s) => {
                  ...s.toBackupJson(),
                  'playedAtMs': 0,
                  'playCount': s.playCount,
                })
            .toList(),
        'playlists': playlists.map((p) => p.toJson()).toList(),
        'playlistSongs': playlistSongs.map((p) => p.toJson()).toList(),
        'savedAlbums': savedAlbums.map((a) => a.toJson()).toList(),
        'searchHistory': searchHistory,
        'pinnedSongs': pinnedSongs
            .map((s) => {...s.toBackupJson(), 'pinnedAtMs': 0})
            .toList(),
      };

  /// Matches Kotlin `vyra_extras.json` exactly.
  Map<String, Object?> toExtrasJson() => {
        'fadeInEnabled': fadeInEnabled,
        'fadeOutEnabled': fadeOutEnabled,
        'volumeNormalizationEnabled': volumeNormalizationEnabled,
        'sleepTimerFadeOutEnabled': sleepTimerFadeOutEnabled,
        'audioEffects': audioEffects.toJson(),
        'dailyStats': dailyStats.map((d) => d.toBackupJson()).toList(),
        'songDailyStats': songDailyStats.map((s) => s.toBackupJson()).toList(),
      };

  factory BackupPayload.fromV4Json({
    required Map<String, Object?> manifestJson,
    required Map<String, Object?> dataJson,
    Map<String, Object?>? extrasJson,
  }) {
    List<Map<String, Object?>> listOfMaps(Object? raw) {
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
          .toList();
    }

    List<String> listOfStrings(Object? raw) {
      if (raw is! List) return const [];
      return raw.whereType<String>().toList();
    }

    final fxRaw = extrasJson?['audioEffects'];
    final fxMap = fxRaw is Map
        ? fxRaw.map((k, v) => MapEntry(k.toString(), v))
        : null;

    return BackupPayload(
      manifest: BackupManifest.fromJson(manifestJson),
      themeMode: (dataJson['themeMode'] as String?) ?? 'DARK',
      artworkStyle: (dataJson['artworkStyle'] as String?) ?? 'ROUNDED',
      librarySort: (dataJson['librarySort'] as String?) ?? 'TITLE_ASC',
      libraryRows: (dataJson['libraryRows'] as String?) ?? '',
      playbackSpeed: (dataJson['playbackSpeed'] as num?)?.toDouble() ?? 1.0,
      autoplay: (dataJson['autoplay'] as bool?) ?? true,
      minDurationSec: (dataJson['minDurationSec'] as num?)?.toInt() ?? 15,
      crossfadeSec: (dataJson['crossfadeSec'] as num?)?.toInt() ?? 0,
      soundCheck: (dataJson['soundCheck'] as bool?) ?? false,
      excludedFolders: listOfStrings(dataJson['excludedFolders']),
      lastSongId: (dataJson['lastSongId'] as String?) ?? '',
      lastPositionMs: (dataJson['lastPositionMs'] as num?)?.toInt() ?? 0,
      lastQueueIds: listOfStrings(dataJson['lastQueueIds']),
      favorites: listOfMaps(dataJson['favorites'])
          .map((j) => Song.fromBackupJson(j, isFavorite: true))
          .toList(),
      recents: listOfMaps(dataJson['recents'])
          .map((j) => Song.fromBackupJson(
                j,
                playCount: (j['playCount'] as num?)?.toInt() ?? 1,
              ))
          .toList(),
      playlists: listOfMaps(dataJson['playlists'])
          .map(BackupPlaylistEntry.fromJson)
          .toList(),
      playlistSongs: listOfMaps(dataJson['playlistSongs'])
          .map(BackupPlaylistSongEntry.fromJson)
          .toList(),
      savedAlbums: listOfMaps(dataJson['savedAlbums'])
          .map(BackupSavedAlbumEntry.fromJson)
          .toList(),
      searchHistory: listOfMaps(dataJson['searchHistory']),
      pinnedSongs: listOfMaps(dataJson['pinnedSongs'])
          .map(Song.fromBackupJson)
          .toList(),
      fadeInEnabled: (extrasJson?['fadeInEnabled'] as bool?) ?? false,
      fadeOutEnabled: (extrasJson?['fadeOutEnabled'] as bool?) ?? false,
      volumeNormalizationEnabled:
          (extrasJson?['volumeNormalizationEnabled'] as bool?) ?? false,
      sleepTimerFadeOutEnabled:
          (extrasJson?['sleepTimerFadeOutEnabled'] as bool?) ?? true,
      audioEffects: fxMap != null
          ? EqualizerState.fromJson(fxMap)
          : const EqualizerState(),
      dailyStats: listOfMaps(extrasJson?['dailyStats'])
          .map(ListeningDailyStat.fromBackupJson)
          .toList(),
      songDailyStats: listOfMaps(extrasJson?['songDailyStats'])
          .map(SongDailyListeningStat.fromBackupJson)
          .toList(),
    );
  }
}
