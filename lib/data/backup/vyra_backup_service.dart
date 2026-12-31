import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/models/models.dart';
import '../../features/equalizer/equalizer_controller.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/theme/vyra_theme.dart';
import '../db/vyra_database.dart';
import '../settings/vyra_settings_repository.dart';

class BackupValidationException implements Exception {
  const BackupValidationException(this.message);
  final String message;

  @override
  String toString() => message;
}

class ParsedBackupSummary {
  const ParsedBackupSummary({
    required this.schemaVersion,
    required this.appVersion,
    required this.createdAtIso,
    required this.playlistCount,
    required this.favoriteCount,
    required this.historyCount,
    required this.customCoverCount,
    required this.hasSettings,
    required this.hasEqualizer,
    required this.rawRoot,
  });

  final int schemaVersion;
  final String appVersion;
  final String createdAtIso;
  final int playlistCount;
  final int favoriteCount;
  final int historyCount;
  final int customCoverCount;
  final bool hasSettings;
  final bool hasEqualizer;
  final Map<String, Object?> rawRoot;
}

class BackupRestoreReport {
  const BackupRestoreReport({
    required this.playlistsRestored,
    required this.favoritesRestored,
    required this.historyRestored,
    required this.coversRestored,
    required this.skippedMissingTracks,
  });

  final int playlistsRestored;
  final int favoritesRestored;
  final int historyRestored;
  final int coversRestored;
  final int skippedMissingTracks;
}

/// Robust, versioned (`schemaVersion = 2`) VYRA backup export, validation,
/// track re-matching, and atomic restore service with full v1 backward compatibility.
class VyraBackupService {
  VyraBackupService._();

  static const int currentSchemaVersion = 2;
  static const String appTag = 'VYRA';
  static const String currentAppVersion = '5.1.0';

  static String suggestedFileName([DateTime? now]) {
    final dt = now ?? DateTime.now();
    final mm = dt.month.toString().padLeft(2, '0');
    final dd = dt.day.toString().padLeft(2, '0');
    return 'VYRA_Backup_${dt.year}-$mm-$dd.json';
  }

  static String _norm(String? raw) =>
      (raw ?? '').trim().replaceAll('\\', '/').toLowerCase();

  static Map<String, Object?> _trackDescriptor(Song s) => {
        'songId': s.id,
        'filePath': s.filePath,
        'title': s.title,
        'artist': s.artist,
        'album': s.album,
        'durationMs': s.durationMs,
      };

  static String _detectCoverExt(String filePath) {
    final ext = p.extension(filePath).toLowerCase().replaceFirst('.', '');
    if (ext == 'png' || ext == 'webp' || ext == 'gif' || ext == 'jpeg') {
      return ext == 'jpeg' ? 'jpg' : ext;
    }
    return 'jpg';
  }

  /// Builds a complete self-contained `schemaVersion: 2` backup JSON string.
  static Future<String> buildBackupJson({
    required VyraDatabase db,
    required VyraSettingsRepository settingsRepo,
    required List<Song> librarySongs,
    DateTime? now,
  }) async {
    final ts = now ?? DateTime.now();
    final byId = {for (final s in librarySongs) s.id: s};

    // Playlists (with base64 custom covers & multi-key track matching metadata)
    final playlists = await db.getAllPlaylists(librarySongs);
    final playlistsJson = <Map<String, Object?>>[];
    for (var i = 0; i < playlists.length; i++) {
      final pl = playlists[i];
      String? coverBase64;
      String? coverExt;
      final coverPath = pl.customCoverPath;
      if (coverPath != null && coverPath.isNotEmpty) {
        try {
          final file = File(coverPath);
          if (await file.exists()) {
            final bytes = await file.readAsBytes();
            if (bytes.isNotEmpty) {
              coverBase64 = base64Encode(bytes);
              coverExt = _detectCoverExt(coverPath);
            }
          }
        } catch (_) {}
      }
      final trackIds = await db.getPlaylistSongIds(pl.id);
      final tracks = <Map<String, Object?>>[];
      for (final tid in trackIds) {
        final s = byId[tid];
        if (s != null) {
          tracks.add(_trackDescriptor(s));
        }
      }
      playlistsJson.add({
        'playlistId': pl.id,
        'name': pl.title,
        'title': pl.title,
        'subtitle': pl.subtitle,
        'artworkUrl': pl.artworkUri ?? '',
        'createdAtMs': pl.createdAtMs,
        'sortOrder': i,
        'customCoverBase64': coverBase64,
        'customCoverExt': coverExt,
        'tracks': tracks,
      });
    }

    // Favorites
    final favIds = await db.getFavoriteIds();
    final favoritesJson = <Map<String, Object?>>[];
    for (final fid in favIds) {
      final s = byId[fid];
      if (s != null) favoritesJson.add(_trackDescriptor(s));
    }

    // Listening history (`listening_sessions`)
    final sessionsRaw = await db.getAllListeningSessionsForBackup();
    final historyJson = sessionsRaw.map((row) {
      return {
        'playedAtMs': (row['played_at_ms'] as num?)?.toInt() ?? 0,
        'songId': (row['song_id'] as String?) ?? '',
        'filePath': (row['file_path'] as String?) ?? '',
        'title': (row['title'] as String?) ?? '',
        'artist': (row['artist'] as String?) ?? '',
        'album': (row['album'] as String?) ?? '',
        'durationMs': (row['duration_ms'] as num?)?.toInt() ?? 0,
      };
    }).toList(growable: false);

    // Recent plays
    final recentsRaw = await db.getAllRecentPlaysForBackup();
    final recentsJson = recentsRaw.map((row) {
      return {
        'playedAtMs': (row['played_at_ms'] as num?)?.toInt() ?? 0,
        'playCount': (row['play_count'] as num?)?.toInt() ?? 1,
        'songId': (row['song_id'] as String?) ?? '',
        'filePath': (row['file_path'] as String?) ?? '',
        'title': (row['title'] as String?) ?? '',
        'artist': (row['artist'] as String?) ?? '',
        'album': (row['album'] as String?) ?? '',
        'durationMs': (row['duration_ms'] as num?)?.toInt() ?? 0,
      };
    }).toList(growable: false);

    // Daily / Song-daily / Hourly stats
    final dailyStats = await db.getAllDailyStats();
    final songDailyStats = await db.getAllSongDailyStats();
    final hourlyPlays = await db.getAllHourlyPlaysForBackup();

    // Custom song tag overrides
    final overridesRaw = await db.getAllSongTagOverridesForBackup();
    final overridesJson = overridesRaw.map((row) {
      return {
        'songId': (row['song_id'] as String?) ?? '',
        'title': row['title'],
        'artist': row['artist'],
        'album': row['album'],
        'genre': row['genre'],
        'origTitle': (row['orig_title'] as String?) ?? '',
        'origArtist': (row['orig_artist'] as String?) ?? '',
        'origAlbum': (row['orig_album'] as String?) ?? '',
        'durationMs': (row['duration_ms'] as num?)?.toInt() ?? 0,
        'filePath': (row['file_path'] as String?) ?? '',
      };
    }).toList(growable: false);

    final bundle = <String, Object?>{
      'app': appTag,
      'schemaVersion': currentSchemaVersion,
      'appVersion': currentAppVersion,
      'createdAtIso': ts.toIso8601String(),
      'manifest': {
        'app': appTag,
        'backupVersion': BackupManifest.currentBackupVersion,
        'schemaVersion': currentSchemaVersion,
        'exportedAtMs': ts.millisecondsSinceEpoch,
      },
      'playlists': playlistsJson,
      'favorites': favoritesJson,
      'listeningHistory': historyJson,
      'recents': recentsJson,
      'dailyStats': dailyStats.map((d) => d.toBackupJson()).toList(),
      'songDailyStats': songDailyStats.map((s) => s.toBackupJson()).toList(),
      'hourlyPlays': hourlyPlays
          .map(
            (r) => {
              'hour': (r['hour'] as num?)?.toInt() ?? 0,
              'playCount': (r['play_count'] as num?)?.toInt() ?? 0,
              'listenedMs': (r['listened_ms'] as num?)?.toInt() ?? 0,
            },
          )
          .toList(growable: false),
      'pulseMeta': {
        'dailyGoalMinutes': settingsRepo.loadDailyGoalMinutes(),
        'bestStreakDays': settingsRepo.loadBestStreakDays(),
        'hourlySeconds': List<int>.generate(24, (h) {
          for (final r in hourlyPlays) {
            if (((r['hour'] as num?)?.toInt() ?? -1) == h) {
              return (((r['listened_ms'] as num?)?.toInt() ?? 0) ~/ 1000);
            }
          }
          return 0;
        }),
        'summaryTotals': {
          'totalSeconds': dailyStats.fold<int>(
            0,
            (s, d) => s + (d.totalListenedMs ~/ 1000),
          ),
          'totalPlays': dailyStats.fold<int>(
            0,
            (s, d) => s + d.songsPlayedCount,
          ),
          'totalCompleted': songDailyStats.fold<int>(
            0,
            (s, d) => s + d.completedCount,
          ),
          'totalSkips': songDailyStats.fold<int>(
            0,
            (s, d) => s + d.skipCount,
          ),
        },
      },
      'songTagOverrides': overridesJson,
      'settings': settingsRepo.exportPreferencesJson(),
      'equalizer': settingsRepo.loadEqualizer().toJson(),
    };

    return jsonEncode(bundle);
  }

  /// Validates JSON syntax, `app == "VYRA"`, and supported schema versions
  /// (`v1` legacy Kotlin/Flutter OR `schemaVersion == 2`).
  static ParsedBackupSummary parseAndValidate(String rawJson) {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) {
      throw const BackupValidationException('Backup file is empty.');
    }
    final dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
    } on FormatException {
      throw const BackupValidationException(
        'Backup file is corrupted or not valid JSON.',
      );
    }
    if (decoded is! Map) {
      throw const BackupValidationException('Invalid backup JSON format.');
    }
    final root = decoded.map((k, v) => MapEntry(k.toString(), v));
    final manifestRaw = root['manifest'];
    final manifest = manifestRaw is Map
        ? manifestRaw.map((k, v) => MapEntry(k.toString(), v))
        : null;

    final app =
        ((root['app'] as String?) ?? (manifest?['app'] as String?) ?? '').trim();
    if (app != appTag) {
      throw const BackupValidationException(
        'This file is not a valid VYRA backup.',
      );
    }

    final hasV2Schema = root['schemaVersion'] is num;
    final schemaVersion = hasV2Schema
        ? (root['schemaVersion'] as num).toInt()
        : ((manifest?['backupVersion'] as num?)?.toInt() ?? 1);
    if (schemaVersion < 1 || schemaVersion > currentSchemaVersion) {
      throw BackupValidationException(
        'Unsupported backup version ($schemaVersion). Please update VYRA.',
      );
    }

    if (hasV2Schema && schemaVersion == 2) {
      final pls = _listOfMaps(root['playlists']);
      final favs = _listOfMaps(root['favorites']);
      final hist = _listOfMaps(root['listeningHistory']);
      final covers = pls
          .where(
            (p) =>
                p['customCoverBase64'] is String &&
                (p['customCoverBase64'] as String).isNotEmpty,
          )
          .length;
      return ParsedBackupSummary(
        schemaVersion: 2,
        appVersion: (root['appVersion'] as String?) ?? '5.1.0',
        createdAtIso: (root['createdAtIso'] as String?) ?? '',
        playlistCount: pls.length,
        favoriteCount: favs.length,
        historyCount: hist.length,
        customCoverCount: covers,
        hasSettings: root['settings'] is Map,
        hasEqualizer: root['equalizer'] is Map,
        rawRoot: root,
      );
    }

    // Legacy v1 / Kotlin v4.0.1 backup format (`manifest` + `data` + `extras`)
    final dataRaw = root['data'];
    final data = dataRaw is Map
        ? dataRaw.map((k, v) => MapEntry(k.toString(), v))
        : root;
    final exportedMs = (manifest?['exportedAtMs'] as num?)?.toInt() ?? 0;
    final createdIso = exportedMs > 0
        ? DateTime.fromMillisecondsSinceEpoch(exportedMs).toIso8601String()
        : '';
    return ParsedBackupSummary(
      schemaVersion: 1,
      appVersion: '4.x',
      createdAtIso: createdIso,
      playlistCount: _listOfMaps(data['playlists']).length,
      favoriteCount: _listOfMaps(data['favorites']).length,
      historyCount: _listOfMaps(data['recents']).length,
      customCoverCount: 0,
      hasSettings: true,
      hasEqualizer: root['extras'] is Map &&
          (root['extras'] as Map)['audioEffects'] is Map,
      rawRoot: root,
    );
  }

  /// Smart multi-key track matching across reinstalls/rescans:
  /// 1. Exact normalized `filePath`
  /// 2. Exact normalized `title` + `artist` + `durationMs` (`±2000ms`)
  /// 3. Original `songId` if normalized `title` matches
  static Song? matchSong(
    Map<String, Object?> track,
    List<Song> librarySongs, {
    String titleKey = 'title',
    String artistKey = 'artist',
  }) {
    if (librarySongs.isEmpty) return null;
    final targetPath = _norm(track['filePath'] as String?);
    final targetTitle = _norm(track[titleKey] as String?);
    final targetArtist = _norm(track[artistKey] as String?);
    final targetId = (track['songId'] as String? ?? '').trim();
    final rawDurMs = track['durationMs'];
    final targetDurMs = rawDurMs is num
        ? rawDurMs.toInt()
        : (((track['durationSeconds'] as num?)?.toInt() ?? 0) * 1000);

    // 1. Exact normalized filePath
    if (targetPath.isNotEmpty) {
      for (final s in librarySongs) {
        if (_norm(s.filePath) == targetPath) return s;
      }
    }

    // 2. Exact normalized title + artist + durationMs (±2000ms)
    if (targetTitle.isNotEmpty && targetArtist.isNotEmpty) {
      for (final s in librarySongs) {
        if (_norm(s.title) == targetTitle && _norm(s.artist) == targetArtist) {
          if (targetDurMs <= 0 || s.durationMs <= 0) return s;
          if ((s.durationMs - targetDurMs).abs() <= 2000) return s;
        }
      }
    }

    // 3. Original songId if normalized title matches
    if (targetId.isNotEmpty && targetTitle.isNotEmpty) {
      for (final s in librarySongs) {
        if (s.id == targetId && _norm(s.title) == targetTitle) return s;
      }
    }

    return null;
  }

  /// Restores a validated backup into SQLite, custom cover directory, and prefs.
  static Future<BackupRestoreReport> restoreBackup({
    required ParsedBackupSummary summary,
    required VyraDatabase db,
    required VyraSettingsRepository settingsRepo,
    required List<Song> librarySongs,
    Directory? coversDirectory,
    bool replaceExisting = true,
  }) async {
    final root = summary.rawRoot;
    final isV2 = summary.schemaVersion == 2;
    var skipped = 0;
    var coversRestored = 0;

    final restoredPlaylists = <({
      String playlistId,
      String title,
      String subtitle,
      String? artworkUrl,
      String? customCoverPath,
      int createdAtMs,
      List<String> songIds,
    })>[];
    final restoredFavIds = <String>{};
    final restoredSessions = <({String songId, int playedAtMs})>[];
    final restoredRecents = <({String songId, int playedAtMs, int playCount})>[];
    final restoredTagOverrides = <({
      String songId,
      String? title,
      String? artist,
      String? album,
      String? genre,
    })>[];
    final restoredDaily = <ListeningDailyStat>[];
    final restoredSongDaily = <SongDailyListeningStat>[];
    final restoredHourly = <({int hour, int playCount, int listenedMs})>[];

    Directory? resolvedCoversDir = coversDirectory;
    Future<String?> writeCoverFromBase64(
      String playlistId,
      String? b64,
      String? ext,
    ) async {
      if (b64 == null || b64.trim().isEmpty) return null;
      try {
        final bytes = base64Decode(b64.trim());
        if (bytes.isEmpty) return null;
        if (resolvedCoversDir == null) {
          final docs = await getApplicationDocumentsDirectory();
          resolvedCoversDir = Directory(p.join(docs.path, 'playlist_covers'));
        }
        if (!await resolvedCoversDir!.exists()) {
          await resolvedCoversDir!.create(recursive: true);
        }
        final safeId = playlistId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
        final safeExt = (ext ?? 'jpg').replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
        final file = File(
          p.join(
            resolvedCoversDir!.path,
            'playlist_${safeId}_${DateTime.now().millisecondsSinceEpoch}.${safeExt.isEmpty ? "jpg" : safeExt}',
          ),
        );
        await file.writeAsBytes(bytes, flush: true);
        coversRestored++;
        return file.path;
      } catch (_) {
        return null;
      }
    }

    if (isV2) {
      // Playlists
      final pls = _listOfMaps(root['playlists']);
      for (final pl in pls) {
        final pid = (pl['playlistId'] as String?)?.trim().isNotEmpty == true
            ? (pl['playlistId'] as String).trim()
            : 'pl_${DateTime.now().microsecondsSinceEpoch}_${restoredPlaylists.length}';
        final title = ((pl['name'] as String?) ?? (pl['title'] as String?) ?? 'Playlist').trim();
        final subtitle = (pl['subtitle'] as String?) ?? '';
        final art = (pl['artworkUrl'] as String?)?.trim();
        final createdAtMs = (pl['createdAtMs'] as num?)?.toInt() ?? 0;
        final coverPath = await writeCoverFromBase64(
          pid,
          pl['customCoverBase64'] as String?,
          pl['customCoverExt'] as String?,
        );
        final trackIds = <String>[];
        final seen = <String>{};
        for (final track in _listOfMaps(pl['tracks'])) {
          final matched = matchSong(track, librarySongs);
          if (matched != null) {
            if (seen.add(matched.id)) trackIds.add(matched.id);
          } else {
            skipped++;
          }
        }
        restoredPlaylists.add((
          playlistId: pid,
          title: title.isEmpty ? 'Playlist' : title,
          subtitle: subtitle,
          artworkUrl: (art != null && art.isNotEmpty) ? art : null,
          customCoverPath: coverPath,
          createdAtMs: createdAtMs,
          songIds: trackIds,
        ));
      }

      // Favorites
      for (final fav in _listOfMaps(root['favorites'])) {
        final matched = matchSong(fav, librarySongs);
        if (matched != null) {
          restoredFavIds.add(matched.id);
        } else {
          skipped++;
        }
      }

      // Listening history
      for (final hist in _listOfMaps(root['listeningHistory'])) {
        final matched = matchSong(hist, librarySongs);
        if (matched != null) {
          restoredSessions.add((
            songId: matched.id,
            playedAtMs: (hist['playedAtMs'] as num?)?.toInt() ?? 0,
          ));
        } else {
          skipped++;
        }
      }

      // Recent plays
      for (final rp in _listOfMaps(root['recents'])) {
        final matched = matchSong(rp, librarySongs);
        if (matched != null) {
          restoredRecents.add((
            songId: matched.id,
            playedAtMs: (rp['playedAtMs'] as num?)?.toInt() ?? 0,
            playCount: (rp['playCount'] as num?)?.toInt() ?? 1,
          ));
        }
      }

      // Daily & song-daily stats (re-map songId when matched!)
      restoredDaily.addAll(
        _listOfMaps(root['dailyStats']).map(ListeningDailyStat.fromBackupJson),
      );
      for (final sdsMap in _listOfMaps(root['songDailyStats'])) {
        final parsed = SongDailyListeningStat.fromBackupJson(sdsMap);
        final matched = matchSong(
          {
            'songId': parsed.songId,
            'title': parsed.title,
            'artist': parsed.artist,
            'durationMs': 0,
          },
          librarySongs,
        );
        restoredSongDaily.add(
          matched != null ? parsed.copyWith(songId: matched.id) : parsed,
        );
      }

      // Hourly plays
      for (final hp in _listOfMaps(root['hourlyPlays'])) {
        restoredHourly.add((
          hour: (hp['hour'] as num?)?.toInt() ?? 0,
          playCount: (hp['playCount'] as num?)?.toInt() ?? 0,
          listenedMs: (hp['listenedMs'] as num?)?.toInt() ?? 0,
        ));
      }

      // Song tag overrides
      for (final ov in _listOfMaps(root['songTagOverrides'])) {
        final matched = matchSong(
          ov,
          librarySongs,
          titleKey: 'origTitle',
          artistKey: 'origArtist',
        );
        if (matched != null) {
          restoredTagOverrides.add((
            songId: matched.id,
            title: ov['title'] as String?,
            artist: ov['artist'] as String?,
            album: ov['album'] as String?,
            genre: ov['genre'] as String?,
          ));
        }
      }

      // Optional Pulse tracking metadata (backward-compatible with older backups)
      if (root['pulseMeta'] is Map) {
        final pm =
            (root['pulseMeta'] as Map).map((k, v) => MapEntry(k.toString(), v));
        if (pm['dailyGoalMinutes'] is num) {
          await settingsRepo
              .saveDailyGoalMinutes((pm['dailyGoalMinutes'] as num).toInt());
        }
        if (pm['bestStreakDays'] is num) {
          await settingsRepo
              .saveBestStreakDays((pm['bestStreakDays'] as num).toInt());
        }
      }

      // Settings & Equalizer
      if (root['settings'] is Map) {
        await settingsRepo.applyImportedPreferencesJson(
          (root['settings'] as Map).map((k, v) => MapEntry(k.toString(), v)),
        );
      }
      if (root['equalizer'] is Map) {
        final eqMap =
            (root['equalizer'] as Map).map((k, v) => MapEntry(k.toString(), v));
        await settingsRepo.saveEqualizer(EqualizerState.fromJson(eqMap));
      }
    } else {
      // Legacy v1 / Kotlin v4.0.1 format
      final manifest = root['manifest'] is Map
          ? (root['manifest'] as Map).map((k, v) => MapEntry(k.toString(), v))
          : const <String, Object?>{'app': 'VYRA', 'backupVersion': 2, 'exportedAtMs': 0};
      final data = root['data'] is Map
          ? (root['data'] as Map).map((k, v) => MapEntry(k.toString(), v))
          : root;
      final extras = root['extras'] is Map
          ? (root['extras'] as Map).map((k, v) => MapEntry(k.toString(), v))
          : null;

      final payload = BackupPayload.fromV4Json(
        manifestJson: manifest,
        dataJson: data,
        extrasJson: extras,
      );

      final songsByPlaylist = <String, List<String>>{};
      for (final ps in payload.playlistSongs) {
        final matched = matchSong(
          {
            'songId': ps.song.id,
            'filePath': ps.song.filePath,
            'title': ps.song.title,
            'artist': ps.song.artist,
            'durationMs': ps.song.durationMs,
          },
          librarySongs,
        );
        if (matched != null) {
          songsByPlaylist.putIfAbsent(ps.playlistId, () => []).add(matched.id);
        } else {
          skipped++;
        }
      }
      for (final pl in payload.playlists) {
        restoredPlaylists.add((
          playlistId: pl.playlistId,
          title: pl.title.isEmpty ? 'Playlist' : pl.title,
          subtitle: pl.subtitle,
          artworkUrl: pl.artworkUrl,
          customCoverPath: null,
          createdAtMs: pl.createdAtMs,
          songIds: songsByPlaylist[pl.playlistId] ?? const [],
        ));
      }
      for (final fav in payload.favorites) {
        final matched = matchSong(
          {
            'songId': fav.id,
            'filePath': fav.filePath,
            'title': fav.title,
            'artist': fav.artist,
            'durationMs': fav.durationMs,
          },
          librarySongs,
        );
        if (matched != null) {
          restoredFavIds.add(matched.id);
        } else {
          skipped++;
        }
      }
      for (final rec in payload.recents) {
        final matched = matchSong(
          {
            'songId': rec.id,
            'filePath': rec.filePath,
            'title': rec.title,
            'artist': rec.artist,
            'durationMs': rec.durationMs,
          },
          librarySongs,
        );
        if (matched != null) {
          restoredRecents.add((
            songId: matched.id,
            playedAtMs: 0,
            playCount: rec.playCount > 0 ? rec.playCount : 1,
          ));
          restoredSessions.add((songId: matched.id, playedAtMs: 0));
        }
      }
      restoredDaily.addAll(payload.dailyStats);
      restoredSongDaily.addAll(payload.songDailyStats);

      await settingsRepo.applyImportedPreferencesJson({
        'themeMode': payload.themeMode.toLowerCase(),
        'artworkStyle': payload.artworkStyle.toLowerCase(),
        'playbackSpeed': payload.playbackSpeed,
        'autoplayEnabled': payload.autoplay,
        'minTrackDurationSec': payload.minDurationSec,
        'crossfadeSeconds': payload.crossfadeSec,
        'fadeInEnabled': payload.fadeInEnabled,
        'fadeOutEnabled': payload.fadeOutEnabled,
        'volumeNormalizationEnabled': payload.volumeNormalizationEnabled,
        'sleepTimerFadeOutEnabled': payload.sleepTimerFadeOutEnabled,
        'excludedFolders': payload.excludedFolders,
      });
      await settingsRepo.saveEqualizer(payload.audioEffects);
    }

    await db.restoreBackupAtomically(
      playlists: restoredPlaylists,
      favoriteSongIds: restoredFavIds.toList(growable: false),
      listeningSessions: restoredSessions,
      recentPlays: restoredRecents,
      dailyStats: restoredDaily,
      songDailyStats: restoredSongDaily,
      hourlyPlays: restoredHourly,
      tagOverrides: restoredTagOverrides,
      replaceExisting: replaceExisting,
    );

    return BackupRestoreReport(
      playlistsRestored: restoredPlaylists.length,
      favoritesRestored: restoredFavIds.length,
      historyRestored: restoredSessions.length,
      coversRestored: coversRestored,
      skippedMissingTracks: skipped,
    );
  }

  /// Writes backup JSON to `cacheDir` and invokes Android's native `ACTION_CREATE_DOCUMENT`.
  static Future<void> runInteractiveExportFlow(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final toast = ref.read(vyraToastProvider.notifier);
    File? tempFile;
    try {
      final db = ref.read(vyraDatabaseProvider);
      final settingsRepo = ref.read(vyraSettingsRepoProvider);
      final songs = ref.read(libraryProvider).songs;
      final bridge = ref.read(vyraPlatformBridgeProvider);

      final jsonStr = await buildBackupJson(
        db: db,
        settingsRepo: settingsRepo,
        librarySongs: songs,
      );
      final fileName = suggestedFileName();
      final cacheDir = await getTemporaryDirectory();
      tempFile = File(
        p.join(
          cacheDir.path,
          'vyra_export_${DateTime.now().millisecondsSinceEpoch}.json',
        ),
      );
      await tempFile.writeAsString(jsonStr, encoding: utf8, flush: true);

      final result = await bridge.exportBackupWithPicker(
        tempFilePath: tempFile.path,
        suggestedFileName: fileName,
      );
      final status = result['status'] as String? ?? 'cancelled';
      if (status == 'saved') {
        final savedName = (result['fileName'] as String?) ?? fileName;
        toast.show('Saved $savedName');
      } else if (status == 'error') {
        final msg = (result['message'] as String?) ?? 'Backup export failed';
        toast.show(msg);
      }
    } catch (e) {
      toast.show('Backup export failed');
    } finally {
      if (tempFile != null) {
        try {
          if (await tempFile.exists()) await tempFile.delete();
        } catch (_) {}
      }
    }
  }

  /// Invokes Android's native `ACTION_OPEN_DOCUMENT`, validates JSON strictly,
  /// shows the monochrome confirmation dialog, restores atomically, and refreshes
  /// ALL Riverpod providers live.
  static Future<BackupRestoreReport?> runInteractiveImportFlow(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final toast = ref.read(vyraToastProvider.notifier);
    final bridge = ref.read(vyraPlatformBridgeProvider);
    File? pickedTempFile;
    try {
      final pickResult = await bridge.importBackupWithPicker();
      final status = pickResult['status'] as String? ?? 'cancelled';
      if (status == 'cancelled') return null;
      if (status == 'error') {
        final msg = (pickResult['message'] as String?) ?? 'Unable to open file';
        toast.show(msg);
        return null;
      }

      final filePath = pickResult['filePath'] as String?;
      if (filePath == null || filePath.isEmpty) {
        toast.show('Unable to read selected backup file');
        return null;
      }
      pickedTempFile = File(filePath);
      if (!await pickedTempFile.exists()) {
        toast.show('Selected backup file could not be read');
        return null;
      }
      final rawJson = await pickedTempFile.readAsString(encoding: utf8);

      final ParsedBackupSummary summary;
      try {
        summary = parseAndValidate(rawJson);
      } on BackupValidationException catch (err) {
        if (context.mounted) {
          await _showErrorDialog(context, err.message);
        } else {
          toast.show(err.message);
        }
        return null;
      }

      if (!context.mounted) return null;
      final confirmed = await showImportConfirmDialog(
        context,
        summary: summary,
        fileName: (pickResult['fileName'] as String?) ?? 'backup.json',
      );
      if (confirmed != true || !context.mounted) return null;

      final db = ref.read(vyraDatabaseProvider);
      final settingsRepo = ref.read(vyraSettingsRepoProvider);
      final songs = ref.read(libraryProvider).songs;

      final report = await restoreBackup(
        summary: summary,
        db: db,
        settingsRepo: settingsRepo,
        librarySongs: songs,
      );

      // Refresh every live Riverpod provider immediately — zero restart needed!
      ref.invalidate(vyraSettingsProvider);
      ref.invalidate(vyraViewPrefsProvider);
      ref.invalidate(equalizerProvider);
      ref.invalidate(favoriteIdsProvider);
      ref.invalidate(recentSongIdsProvider);
      ref.invalidate(playlistsProvider);
      ref.invalidate(recentSearchesProvider);
      ref.invalidate(recentArtistsProvider);
      ref.read(listeningStatsVersionProvider.notifier).bump();
      // Re-hydrate song tag overrides into library state if songs exist.
      if (songs.isNotEmpty) {
        await ref.read(libraryProvider.notifier).reloadFromCache();
      }

      final skipNote = report.skippedMissingTracks > 0
          ? ' · ${report.skippedMissingTracks} missing skipped'
          : '';
      toast.show(
        'Restored ${report.playlistsRestored} playlists, ${report.favoritesRestored} favorites$skipNote',
      );
      return report;
    } catch (_) {
      toast.show('Backup restore failed');
      return null;
    } finally {
      if (pickedTempFile != null) {
        try {
          if (await pickedTempFile.exists()) await pickedTempFile.delete();
        } catch (_) {}
      }
    }
  }

  static String _formatBackupDate(String iso) {
    if (iso.isEmpty) return 'Unknown date';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final m = months[(dt.month - 1).clamp(0, 11)];
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} $m ${dt.year} · $hh:$mm';
  }

  static Future<bool?> showImportConfirmDialog(
    BuildContext context, {
    required ParsedBackupSummary summary,
    required String fileName,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF18181F) : const Color(0xFFFFFFFF);
    final boxBg = isDark ? const Color(0xFF111116) : const Color(0xFFF3F3F7);
    final titleFg = isDark ? const Color(0xFFF5F5F7) : const Color(0xFF111114);
    final bodyFg = isDark ? const Color(0xFFB0B0BC) : const Color(0xFF4D4D58);
    final mutedFg = isDark ? const Color(0xFF8E8E9B) : const Color(0xFF6B6B76);
    final cancelBg = isDark ? const Color(0xFF282832) : const Color(0xFFF1F1F5);
    final primaryBg = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF111114);
    final primaryFg = isDark ? const Color(0xFF0E0E12) : const Color(0xFFFFFFFF);
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.08);

    Widget statRow(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: bodyFg,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  color: titleFg,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  fontFeatures: VyraTheme.tabularFigures,
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
        );

    return showGeneralDialog<bool>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Restore backup',
      barrierColor: const Color.fromRGBO(0, 0, 0, 0.44),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (dialogCtx, _, _) => Center(
        child: Material(
          type: MaterialType.transparency,
          child: DefaultTextStyle.merge(
            style: const TextStyle(decoration: TextDecoration.none),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 26),
              constraints: const BoxConstraints(maxWidth: 400),
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(28),
                border: isDark ? Border.all(color: borderColor, width: 0.8) : null,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.22),
                    blurRadius: 36,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Restore backup?',
                      style: TextStyle(
                        color: titleFg,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$fileName · ${_formatBackupDate(summary.createdAtIso)}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: mutedFg,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: boxBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderColor, width: 0.7),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          statRow('Playlists', '${summary.playlistCount}'),
                          statRow('Favorites', '${summary.favoriteCount}'),
                          statRow('History records', '${summary.historyCount}'),
                          if (summary.customCoverCount > 0)
                            statRow('Custom covers', '${summary.customCoverCount}'),
                          statRow(
                            'Format',
                            summary.schemaVersion == 2
                                ? 'VYRA v2 (${summary.appVersion})'
                                : 'VYRA v1 (legacy)',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: VyraPressScale(
                            pressedScale: 0.96,
                            onTap: () => Navigator.of(dialogCtx).pop(false),
                            child: Container(
                              height: 48,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: cancelBg,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: borderColor, width: 0.8),
                              ),
                              child: Text(
                                'Cancel',
                                style: TextStyle(
                                  color: titleFg,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: VyraPressScale(
                            pressedScale: 0.96,
                            onTap: () => Navigator.of(dialogCtx).pop(true),
                            child: Container(
                              height: 48,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: primaryBg,
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: Text(
                                'Restore',
                                style: TextStyle(
                                  color: primaryFg,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (_, anim, _, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  static Future<void> _showErrorDialog(BuildContext context, String message) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF18181F) : const Color(0xFFFFFFFF);
    final titleFg = isDark ? const Color(0xFFF5F5F7) : const Color(0xFF111114);
    final bodyFg = isDark ? const Color(0xFFB0B0BC) : const Color(0xFF4D4D58);
    final primaryBg = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF111114);
    final primaryFg = isDark ? const Color(0xFF0E0E12) : const Color(0xFFFFFFFF);

    return showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Backup error',
      barrierColor: const Color.fromRGBO(0, 0, 0, 0.44),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (dialogCtx, _, _) => Center(
        child: Material(
          type: MaterialType.transparency,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 28),
            constraints: const BoxConstraints(maxWidth: 380),
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(28),
              border: isDark
                  ? Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                      width: 0.8,
                    )
                  : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Invalid backup file',
                  style: TextStyle(
                    color: titleFg,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  style: TextStyle(
                    color: bodyFg,
                    fontSize: 13.5,
                    height: 1.45,
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 18),
                VyraPressScale(
                  pressedScale: 0.97,
                  onTap: () => Navigator.of(dialogCtx).pop(),
                  child: Container(
                    width: double.infinity,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: primaryBg,
                      borderRadius: BorderRadius.circular(23),
                    ),
                    child: Text(
                      'OK',
                      style: TextStyle(
                        color: primaryFg,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static List<Map<String, Object?>> _listOfMaps(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
        .toList(growable: false);
  }
}

extension on SongDailyListeningStat {
  SongDailyListeningStat copyWith({String? songId}) => SongDailyListeningStat(
        dateIso: dateIso,
        songId: songId ?? this.songId,
        title: title,
        artist: artist,
        artistId: artistId,
        album: album,
        albumId: albumId,
        artworkUrl: artworkUrl,
        listenedMs: listenedMs,
        playCount: playCount,
        completedCount: completedCount,
        skipCount: skipCount,
        genre: genre,
        firstPlayedAtMs: firstPlayedAtMs,
      );
}
