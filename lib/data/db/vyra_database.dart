import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../core/models/models.dart';
import '../album_bio_service.dart';

class ListeningHistoryEntry {
  const ListeningHistoryEntry({
    required this.id,
    required this.song,
    required this.playedAtMs,
  });

  final int id;
  final Song song;
  final int playedAtMs;
}

class VyraDatabase {
  VyraDatabase._(this._db);

  static const String dbName = 'vyra_flutter.db';
  static const int dbVersion = 8;

  final Database _db;

  /// Opens the app-default SQLite database on device.
  static Future<VyraDatabase> openDefault() async {
    final databasesPath = await getDatabasesPath();
    final fullPath = p.join(databasesPath, dbName);
    final db = await openDatabase(
      fullPath,
      version: dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
    return VyraDatabase._(db);
  }

  /// Opens an arbitrary database via [DatabaseFactory] (ideal for unit tests).
  static Future<VyraDatabase> openWithFactory(
    DatabaseFactory factory,
    String path,
  ) async {
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: dbVersion,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
      ),
    );
    return VyraDatabase._(db);
  }

  static Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _createLyricsCacheTable(db);
    }
    if (oldVersion < 3) {
      await _createHourlyPlaysTable(db);
    }
    if (oldVersion < 4) {
      await _createSongTagOverridesTable(db);
      try {
        await db.execute(
          'ALTER TABLE songs_cache ADD COLUMN date_modified INTEGER NOT NULL DEFAULT 0',
        );
      } catch (_) {
        // Column may already exist on upgraded dev builds.
      }
    }
    if (oldVersion < 5) {
      await _createAlbumMetadataCacheTable(db);
      await _createArtistCustomizationsTable(db);
    }
    if (oldVersion < 6) {
      await _createLyricsTranslationsCacheTable(db);
    }
    if (oldVersion < 7) {
      await _createListeningSessionsTable(db);
      // One-time backfill from existing recent_plays so upgrading users keep their timeline.
      try {
        await db.execute('''
          INSERT INTO listening_sessions (song_id, played_at_ms)
          SELECT song_id, played_at_ms FROM recent_plays
          WHERE played_at_ms > 0
          ORDER BY played_at_ms ASC
        ''');
      } catch (_) {}
    }
    if (oldVersion < 8) {
      await _ensureColumnExists(db, 'playlists', 'custom_cover_path', 'TEXT');
    }
  }

  static Future<void> _ensureColumnExists(
    Database db,
    String table,
    String column,
    String sqlType,
  ) async {
    try {
      final info = await db.rawQuery('PRAGMA table_info($table)');
      final hasColumn = info.any((r) => (r['name'] as String?) == column);
      if (!hasColumn) {
        await db.execute('ALTER TABLE $table ADD COLUMN $column $sqlType');
      }
    } catch (_) {}
  }

  static Future<void> _createListeningSessionsTable(
    DatabaseExecutor db,
  ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS listening_sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        song_id TEXT NOT NULL,
        played_at_ms INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_listening_sessions_at ON listening_sessions(played_at_ms DESC)',
    );
  }

  static Future<void> _createLyricsTranslationsCacheTable(
    DatabaseExecutor db,
  ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS lyrics_translations_cache (
        song_id TEXT NOT NULL,
        target_lang TEXT NOT NULL,
        lines_json TEXT NOT NULL,
        updated_at_ms INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (song_id, target_lang)
      )
    ''');
  }

  static Future<void> _createAlbumMetadataCacheTable(
    DatabaseExecutor db,
  ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS album_metadata_cache (
        album_key TEXT PRIMARY KEY,
        bio TEXT NOT NULL DEFAULT '',
        tags_json TEXT NOT NULL DEFAULT '[]',
        listeners_text TEXT NOT NULL DEFAULT '',
        plays_text TEXT NOT NULL DEFAULT '',
        source TEXT NOT NULL DEFAULT '',
        updated_at_ms INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  static Future<void> _createArtistCustomizationsTable(
    DatabaseExecutor db,
  ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS artist_customizations (
        artist_key TEXT PRIMARY KEY,
        picture_path TEXT,
        logo_path TEXT,
        updated_at_ms INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  static Future<void> _createSongTagOverridesTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS song_tag_overrides (
        song_id TEXT PRIMARY KEY,
        title TEXT,
        artist TEXT,
        album TEXT,
        genre TEXT,
        updated_at_ms INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  static Future<void> _createHourlyPlaysTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS hourly_plays (
        hour INTEGER PRIMARY KEY,
        play_count INTEGER NOT NULL DEFAULT 0,
        listened_ms INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  static Future<void> _createLyricsCacheTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS lyrics_cache (
        song_id TEXT PRIMARY KEY,
        synced_lrc TEXT,
        plain_text TEXT,
        provider TEXT NOT NULL DEFAULT 'Local',
        is_manual INTEGER NOT NULL DEFAULT 0,
        updated_at_ms INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  static Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();

    batch.execute('''
      CREATE TABLE songs_cache (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        artist TEXT NOT NULL,
        artist_id TEXT NOT NULL DEFAULT '',
        album_artist TEXT NOT NULL DEFAULT '',
        album TEXT NOT NULL DEFAULT 'Unknown Album',
        album_id TEXT NOT NULL DEFAULT '',
        genre TEXT NOT NULL DEFAULT '',
        composer TEXT NOT NULL DEFAULT '',
        year INTEGER NOT NULL DEFAULT 0,
        folder_name TEXT NOT NULL DEFAULT '',
        folder_path TEXT NOT NULL DEFAULT '',
        duration_ms INTEGER NOT NULL DEFAULT 0,
        size_bytes INTEGER NOT NULL DEFAULT 0,
        date_added INTEGER NOT NULL DEFAULT 0,
        date_modified INTEGER NOT NULL DEFAULT 0,
        track_number INTEGER NOT NULL DEFAULT 0,
        disc_number INTEGER NOT NULL DEFAULT 1,
        bitrate INTEGER NOT NULL DEFAULT 0,
        sample_rate INTEGER NOT NULL DEFAULT 0,
        mime_type TEXT NOT NULL DEFAULT '',
        format_label TEXT NOT NULL DEFAULT 'AUDIO',
        content_uri TEXT NOT NULL DEFAULT '',
        file_path TEXT NOT NULL DEFAULT '',
        artwork_uri TEXT
      )
    ''');

    batch.execute('''
      CREATE TABLE playlists (
        playlist_id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        subtitle TEXT NOT NULL DEFAULT '',
        artwork_url TEXT,
        custom_cover_path TEXT,
        created_at_ms INTEGER NOT NULL DEFAULT 0
      )
    ''');

    batch.execute('''
      CREATE TABLE playlist_songs (
        playlist_id TEXT NOT NULL,
        song_id TEXT NOT NULL,
        position INTEGER NOT NULL DEFAULT 0,
        added_at_ms INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (playlist_id, song_id),
        FOREIGN KEY (playlist_id) REFERENCES playlists(playlist_id) ON DELETE CASCADE
      )
    ''');

    batch.execute('''
      CREATE TABLE favorites (
        song_id TEXT PRIMARY KEY,
        added_at_ms INTEGER NOT NULL DEFAULT 0
      )
    ''');

    batch.execute('''
      CREATE TABLE pinned_items (
        item_type TEXT NOT NULL,
        item_id TEXT NOT NULL,
        pinned_at_ms INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (item_type, item_id)
      )
    ''');

    batch.execute('''
      CREATE TABLE recent_plays (
        song_id TEXT PRIMARY KEY,
        played_at_ms INTEGER NOT NULL DEFAULT 0,
        play_count INTEGER NOT NULL DEFAULT 1
      )
    ''');

    batch.execute('''
      CREATE TABLE daily_listening_stats (
        date_iso TEXT PRIMARY KEY,
        total_listened_ms INTEGER NOT NULL DEFAULT 0,
        songs_played_count INTEGER NOT NULL DEFAULT 0,
        morning_ms INTEGER NOT NULL DEFAULT 0,
        afternoon_ms INTEGER NOT NULL DEFAULT 0,
        evening_ms INTEGER NOT NULL DEFAULT 0,
        night_ms INTEGER NOT NULL DEFAULT 0
      )
    ''');

    batch.execute('''
      CREATE TABLE song_daily_listening_stats (
        date_iso TEXT NOT NULL,
        song_id TEXT NOT NULL,
        title TEXT NOT NULL DEFAULT '',
        artist TEXT NOT NULL DEFAULT '',
        artist_id TEXT NOT NULL DEFAULT '',
        album TEXT NOT NULL DEFAULT '',
        album_id TEXT NOT NULL DEFAULT '',
        artwork_url TEXT,
        listened_ms INTEGER NOT NULL DEFAULT 0,
        play_count INTEGER NOT NULL DEFAULT 0,
        completed_count INTEGER NOT NULL DEFAULT 0,
        skip_count INTEGER NOT NULL DEFAULT 0,
        genre TEXT NOT NULL DEFAULT '',
        first_played_at_ms INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (date_iso, song_id)
      )
    ''');

    batch.execute(
      'CREATE INDEX idx_songs_cache_album ON songs_cache(album_id)',
    );
    batch.execute(
      'CREATE INDEX idx_songs_cache_artist ON songs_cache(artist)',
    );
    batch.execute(
      'CREATE INDEX idx_recent_plays_at ON recent_plays(played_at_ms DESC)',
    );
    batch.execute(
      'CREATE INDEX idx_song_daily_song ON song_daily_listening_stats(song_id)',
    );
    batch.execute('''
      CREATE TABLE IF NOT EXISTS lyrics_cache (
        song_id TEXT PRIMARY KEY,
        synced_lrc TEXT,
        plain_text TEXT,
        provider TEXT NOT NULL DEFAULT 'Local',
        is_manual INTEGER NOT NULL DEFAULT 0,
        updated_at_ms INTEGER NOT NULL DEFAULT 0
      )
    ''');
    batch.execute('''
      CREATE TABLE IF NOT EXISTS hourly_plays (
        hour INTEGER PRIMARY KEY,
        play_count INTEGER NOT NULL DEFAULT 0,
        listened_ms INTEGER NOT NULL DEFAULT 0
      )
    ''');
    batch.execute('''
      CREATE TABLE IF NOT EXISTS song_tag_overrides (
        song_id TEXT PRIMARY KEY,
        title TEXT,
        artist TEXT,
        album TEXT,
        genre TEXT,
        updated_at_ms INTEGER NOT NULL DEFAULT 0
      )
    ''');
    batch.execute('''
      CREATE TABLE IF NOT EXISTS album_metadata_cache (
        album_key TEXT PRIMARY KEY,
        bio TEXT NOT NULL DEFAULT '',
        tags_json TEXT NOT NULL DEFAULT '[]',
        listeners_text TEXT NOT NULL DEFAULT '',
        plays_text TEXT NOT NULL DEFAULT '',
        source TEXT NOT NULL DEFAULT '',
        updated_at_ms INTEGER NOT NULL DEFAULT 0
      )
    ''');
    batch.execute('''
      CREATE TABLE IF NOT EXISTS artist_customizations (
        artist_key TEXT PRIMARY KEY,
        picture_path TEXT,
        logo_path TEXT,
        updated_at_ms INTEGER NOT NULL DEFAULT 0
      )
    ''');
    batch.execute('''
      CREATE TABLE IF NOT EXISTS lyrics_translations_cache (
        song_id TEXT NOT NULL,
        target_lang TEXT NOT NULL,
        lines_json TEXT NOT NULL,
        updated_at_ms INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (song_id, target_lang)
      )
    ''');
    batch.execute('''
      CREATE TABLE IF NOT EXISTS listening_sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        song_id TEXT NOT NULL,
        played_at_ms INTEGER NOT NULL
      )
    ''');
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_listening_sessions_at ON listening_sessions(played_at_ms DESC)',
    );

    await batch.commit(noResult: true);
  }

  Future<void> close() => _db.close();

  // ---------------------------------------------------------------------------
  // Songs Cache
  // ---------------------------------------------------------------------------

  Future<void> replaceSongsCache(List<Song> songs) async {
    await _db.transaction((txn) async {
      await txn.delete('songs_cache');
      final batch = txn.batch();
      for (final song in songs) {
        batch.insert(
          'songs_cache',
          song.toDbMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<Song>> getAllSongs() async {
    final rows = await _db.rawQuery('''
      SELECT s.*,
        COALESCE(o.title, s.title) AS eff_title,
        COALESCE(o.artist, s.artist) AS eff_artist,
        COALESCE(o.album, s.album) AS eff_album,
        COALESCE(o.genre, s.genre) AS eff_genre,
        CASE WHEN f.song_id IS NOT NULL THEN 1 ELSE 0 END AS is_fav,
        COALESCE(r.play_count, 0) AS play_count
      FROM songs_cache s
      LEFT JOIN song_tag_overrides o ON o.song_id = s.id
      LEFT JOIN favorites f ON f.song_id = s.id
      LEFT JOIN recent_plays r ON r.song_id = s.id
      ORDER BY LOWER(COALESCE(o.title, s.title)) ASC
    ''');
    return rows
        .map(
          (row) => Song.fromDbMap(
            {
              ...row,
              'title': row['eff_title'] ?? row['title'],
              'artist': row['eff_artist'] ?? row['artist'],
              'album': row['eff_album'] ?? row['album'],
              'genre': row['eff_genre'] ?? row['genre'],
            },
            isFavorite: (row['is_fav'] as int? ?? 0) == 1,
            playCount: (row['play_count'] as int? ?? 0),
          ),
        )
        .toList(growable: false);
  }

  /// Persists user tag overrides (surviving local rescans!).
  Future<void> saveSongTagOverride({
    required String songId,
    String? title,
    String? artist,
    String? album,
    String? genre,
  }) async {
    final existingRows = await _db.query(
      'song_tag_overrides',
      where: 'song_id = ?',
      whereArgs: [songId],
      limit: 1,
    );
    final prev = existingRows.isNotEmpty ? existingRows.first : const <String, Object?>{};
    await _db.insert(
      'song_tag_overrides',
      {
        'song_id': songId,
        'title': (title != null && title.trim().isNotEmpty)
            ? title.trim()
            : prev['title'],
        'artist': (artist != null && artist.trim().isNotEmpty)
            ? artist.trim()
            : prev['artist'],
        'album': (album != null && album.trim().isNotEmpty)
            ? album.trim()
            : prev['album'],
        'genre': genre != null ? genre.trim() : prev['genre'],
        'updated_at_ms': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------------------------------------------------------------------
  // Favorites
  // ---------------------------------------------------------------------------

  Future<void> toggleFavorite(String songId, {required bool isFavorite}) async {
    if (isFavorite) {
      await _db.insert(
        'favorites',
        {
          'song_id': songId,
          'added_at_ms': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else {
      await _db.delete(
        'favorites',
        where: 'song_id = ?',
        whereArgs: [songId],
      );
    }
  }

  Future<Set<String>> getFavoriteIds() async {
    final rows = await _db.query('favorites', columns: ['song_id']);
    return rows.map((r) => r['song_id'] as String).toSet();
  }

  // ---------------------------------------------------------------------------
  // Pinned Items
  // ---------------------------------------------------------------------------

  Future<void> pinItem({
    required String itemType,
    required String itemId,
  }) async {
    await _db.insert(
      'pinned_items',
      {
        'item_type': itemType,
        'item_id': itemId,
        'pinned_at_ms': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> unpinItem({
    required String itemType,
    required String itemId,
  }) async {
    await _db.delete(
      'pinned_items',
      where: 'item_type = ? AND item_id = ?',
      whereArgs: [itemType, itemId],
    );
  }

  Future<List<String>> getPinnedIds(String itemType) async {
    final rows = await _db.query(
      'pinned_items',
      columns: ['item_id'],
      where: 'item_type = ?',
      whereArgs: [itemType],
      orderBy: 'pinned_at_ms DESC',
    );
    return rows.map((r) => r['item_id'] as String).toList(growable: false);
  }

  // ---------------------------------------------------------------------------
  // Playlists
  // ---------------------------------------------------------------------------

  Future<void> createPlaylist({
    required String playlistId,
    required String title,
    String subtitle = '',
    String? artworkUrl,
  }) async {
    await _db.insert(
      'playlists',
      {
        'playlist_id': playlistId,
        'title': title,
        'subtitle': subtitle,
        'artwork_url': artworkUrl,
        'created_at_ms': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> addSongToPlaylist({
    required String playlistId,
    required String songId,
    int position = 0,
  }) async {
    await _db.insert(
      'playlist_songs',
      {
        'playlist_id': playlistId,
        'song_id': songId,
        'position': position,
        'added_at_ms': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<String>> getPlaylistSongIds(String playlistId) async {
    final rows = await _db.query(
      'playlist_songs',
      columns: ['song_id'],
      where: 'playlist_id = ?',
      whereArgs: [playlistId],
      orderBy: 'position ASC, added_at_ms ASC',
    );
    return rows.map((r) => r['song_id'] as String).toList(growable: false);
  }

  Future<List<Playlist>> getAllPlaylists(List<Song> librarySongs) async {
    final byId = {for (final s in librarySongs) s.id: s};
    final rows = await _db.query(
      'playlists',
      orderBy: 'created_at_ms DESC',
    );
    final result = <Playlist>[];
    for (final row in rows) {
      final pid = row['playlist_id'] as String;
      final songIds = await getPlaylistSongIds(pid);
      final songs = songIds
          .map((id) => byId[id])
          .whereType<Song>()
          .toList(growable: false);
      final customCover = row['custom_cover_path'] as String?;
      final normalizedCover =
          (customCover != null && customCover.trim().isNotEmpty)
              ? customCover.trim()
              : null;
      result.add(
        Playlist(
          id: pid,
          title: (row['title'] as String?) ?? 'Playlist',
          subtitle: (row['subtitle'] as String?) ?? '',
          artworkUri: row['artwork_url'] as String?,
          customCoverPath: normalizedCover,
          songs: songs,
          isUserCreated: true,
          createdAtMs: (row['created_at_ms'] as int?) ?? 0,
          hasCustomArtwork: normalizedCover != null,
        ),
      );
    }
    return result;
  }

  Future<void> addSongsToPlaylistBulk({
    required String playlistId,
    required List<String> songIds,
  }) async {
    if (songIds.isEmpty) return;
    final existing = await getPlaylistSongIds(playlistId);
    var pos = existing.length;
    await _db.transaction((txn) async {
      final batch = txn.batch();
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final songId in songIds) {
        if (existing.contains(songId)) continue;
        batch.insert(
          'playlist_songs',
          {
            'playlist_id': playlistId,
            'song_id': songId,
            'position': pos++,
            'added_at_ms': now,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> removeSongFromPlaylist({
    required String playlistId,
    required String songId,
  }) async {
    await _db.delete(
      'playlist_songs',
      where: 'playlist_id = ? AND song_id = ?',
      whereArgs: [playlistId, songId],
    );
  }

  Future<void> renamePlaylist({
    required String playlistId,
    required String title,
    String? subtitle,
  }) async {
    final values = <String, Object?>{'title': title};
    if (subtitle != null) values['subtitle'] = subtitle;
    await _db.update(
      'playlists',
      values,
      where: 'playlist_id = ?',
      whereArgs: [playlistId],
    );
  }

  Future<void> updatePlaylistCustomCover(
    String playlistId,
    String? imagePath,
  ) async {
    final cleaned =
        (imagePath != null && imagePath.trim().isNotEmpty) ? imagePath.trim() : null;
    await _db.update(
      'playlists',
      {'custom_cover_path': cleaned},
      where: 'playlist_id = ?',
      whereArgs: [playlistId],
    );
  }

  Future<void> deletePlaylist(String playlistId) async {
    await _db.delete(
      'playlists',
      where: 'playlist_id = ?',
      whereArgs: [playlistId],
    );
  }

  Future<void> addFavoritesBulk(List<String> songIds) async {
    if (songIds.isEmpty) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.transaction((txn) async {
      final batch = txn.batch();
      for (final id in songIds) {
        batch.insert(
          'favorites',
          {'song_id': id, 'added_at_ms': now},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  // ---------------------------------------------------------------------------
  // Recent Plays
  // ---------------------------------------------------------------------------

  static const int _recentPlayDebounceMs = 20000;

  Future<void> recordRecentPlay(
    String songId, {
    bool dedupWindow = true,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.transaction((txn) async {
      // Guard against duplicate playback-start callbacks logging the exact same
      // song twice within 20s (e.g. dual listeners on play + engine transition).
      if (dedupWindow) {
        final latest = await txn.rawQuery(
          '''
          SELECT song_id, played_at_ms
          FROM listening_sessions
          ORDER BY played_at_ms DESC, id DESC
          LIMIT 1
          ''',
        );
        if (latest.isNotEmpty) {
          final lastId = latest.first['song_id'] as String?;
          final lastAt = (latest.first['played_at_ms'] as num?)?.toInt() ?? 0;
          if (lastId == songId && (now - lastAt).abs() < _recentPlayDebounceMs) {
            return;
          }
        }
      }

      await txn.rawInsert(
        '''
        INSERT INTO recent_plays (song_id, played_at_ms, play_count)
        VALUES (?, ?, 1)
        ON CONFLICT(song_id) DO UPDATE SET
          played_at_ms = excluded.played_at_ms,
          play_count = play_count + 1
        ''',
        [songId, now],
      );
      await txn.insert('listening_sessions', {
        'song_id': songId,
        'played_at_ms': now,
      });
      // Keep the chronological timeline lean (latest 500 plays).
      await txn.rawDelete('''
        DELETE FROM listening_sessions
        WHERE id NOT IN (
          SELECT id FROM listening_sessions
          ORDER BY played_at_ms DESC, id DESC
          LIMIT 500
        )
      ''');
    });
  }

  /// Chronological listening history from `listening_sessions` joined with `songs_cache`.
  Future<List<ListeningHistoryEntry>> getListeningHistory({
    int limit = 250,
  }) async {
    final rows = await _db.rawQuery(
      '''
      SELECT
        ls.id AS history_id,
        ls.played_at_ms AS played_at_ms,
        s.*,
        COALESCE(o.title, s.title) AS eff_title,
        COALESCE(o.artist, s.artist) AS eff_artist,
        COALESCE(o.album, s.album) AS eff_album,
        COALESCE(o.genre, s.genre) AS eff_genre,
        CASE WHEN f.song_id IS NOT NULL THEN 1 ELSE 0 END AS is_fav,
        COALESCE(r.play_count, 0) AS play_count
      FROM listening_sessions ls
      INNER JOIN songs_cache s ON s.id = ls.song_id
      LEFT JOIN song_tag_overrides o ON o.song_id = s.id
      LEFT JOIN favorites f ON f.song_id = s.id
      LEFT JOIN recent_plays r ON r.song_id = s.id
      ORDER BY ls.played_at_ms DESC, ls.id DESC
      LIMIT ?
      ''',
      [limit],
    );
    return rows
        .map(
          (row) => ListeningHistoryEntry(
            id: (row['history_id'] as int?) ?? 0,
            playedAtMs: (row['played_at_ms'] as int?) ?? 0,
            song: Song.fromDbMap(
              {
                ...row,
                'title': row['eff_title'] ?? row['title'],
                'artist': row['eff_artist'] ?? row['artist'],
                'album': row['eff_album'] ?? row['album'],
                'genre': row['eff_genre'] ?? row['genre'],
              },
              isFavorite: (row['is_fav'] as int? ?? 0) == 1,
              playCount: (row['play_count'] as int? ?? 0),
            ),
          ),
        )
        .toList(growable: false);
  }

  Future<void> clearListeningHistory() async {
    await _db.delete('listening_sessions');
  }

  Future<List<String>> getRecentSongIds({int limit = 25}) async {
    final rows = await _db.query(
      'recent_plays',
      columns: ['song_id'],
      orderBy: 'played_at_ms DESC',
      limit: limit,
    );
    return rows.map((r) => r['song_id'] as String).toList(growable: false);
  }

  // ---------------------------------------------------------------------------
  // Daily Listening Stats (Streak / This Week / On Repeat / Your Year Replayed)
  // ---------------------------------------------------------------------------

  Future<void> upsertDailyListeningDelta({
    required String dateIso,
    required int listenedMs,
    required TimeOfDaySlot slot,
    int playedCountDelta = 0,
  }) async {
    final m = slot == TimeOfDaySlot.morning ? listenedMs : 0;
    final a = slot == TimeOfDaySlot.afternoon ? listenedMs : 0;
    final e = slot == TimeOfDaySlot.evening ? listenedMs : 0;
    final n = slot == TimeOfDaySlot.night ? listenedMs : 0;

    await _db.rawInsert(
      '''
      INSERT INTO daily_listening_stats
        (date_iso, total_listened_ms, songs_played_count, morning_ms, afternoon_ms, evening_ms, night_ms)
      VALUES (?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(date_iso) DO UPDATE SET
        total_listened_ms = total_listened_ms + excluded.total_listened_ms,
        songs_played_count = songs_played_count + excluded.songs_played_count,
        morning_ms = morning_ms + excluded.morning_ms,
        afternoon_ms = afternoon_ms + excluded.afternoon_ms,
        evening_ms = evening_ms + excluded.evening_ms,
        night_ms = night_ms + excluded.night_ms
      ''',
      [dateIso, listenedMs, playedCountDelta, m, a, e, n],
    );
  }

  Future<void> upsertSongDailyListeningDelta({
    required String dateIso,
    required Song song,
    required int listenedMs,
    int playCountDelta = 0,
    int completedCountDelta = 0,
    int skipCountDelta = 0,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.rawInsert(
      '''
      INSERT INTO song_daily_listening_stats
        (date_iso, song_id, title, artist, artist_id, album, album_id, artwork_url,
         listened_ms, play_count, completed_count, skip_count, genre, first_played_at_ms)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(date_iso, song_id) DO UPDATE SET
        listened_ms = listened_ms + excluded.listened_ms,
        play_count = play_count + excluded.play_count,
        completed_count = completed_count + excluded.completed_count,
        skip_count = skip_count + excluded.skip_count
      ''',
      [
        dateIso,
        song.id,
        song.title,
        song.artist,
        song.artistId,
        song.album,
        song.albumId,
        song.artworkUri,
        listenedMs,
        playCountDelta,
        completedCountDelta,
        skipCountDelta,
        song.genre,
        now,
      ],
    );
  }

  Future<List<ListeningDailyStat>> getAllDailyStats() async {
    final rows = await _db.query(
      'daily_listening_stats',
      orderBy: 'date_iso ASC',
    );
    return rows.map(ListeningDailyStat.fromDbMap).toList(growable: false);
  }

  Future<List<SongDailyListeningStat>> getAllSongDailyStats() async {
    final rows = await _db.query(
      'song_daily_listening_stats',
      orderBy: 'date_iso DESC',
    );
    return rows.map(SongDailyListeningStat.fromDbMap).toList(growable: false);
  }

  /// Atomically records play count & genuine elapsed listening duration across
  /// `daily_listening_stats`, `song_daily_listening_stats`, and `hourly_plays`.
  Future<void> flushListeningSessionDelta({
    required String dateIso,
    required int hour24,
    required Song song,
    required int listenedMs,
    int playCountDelta = 0,
    int completedCountDelta = 0,
    int skipCountDelta = 0,
  }) async {
    final safeMs = listenedMs < 0 ? 0 : listenedMs;
    if (safeMs == 0 &&
        playCountDelta == 0 &&
        completedCountDelta == 0 &&
        skipCountDelta == 0) {
      return;
    }
    final slot = ListeningAnalyticsCalculator.timeOfDaySlotForHour(hour24);
    final m = slot == TimeOfDaySlot.morning ? safeMs : 0;
    final a = slot == TimeOfDaySlot.afternoon ? safeMs : 0;
    final e = slot == TimeOfDaySlot.evening ? safeMs : 0;
    final n = slot == TimeOfDaySlot.night ? safeMs : 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    final safeHour = hour24.clamp(0, 23);

    await _db.transaction((txn) async {
      await txn.rawInsert(
        '''
        INSERT INTO daily_listening_stats
          (date_iso, total_listened_ms, songs_played_count, morning_ms, afternoon_ms, evening_ms, night_ms)
        VALUES (?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(date_iso) DO UPDATE SET
          total_listened_ms = total_listened_ms + excluded.total_listened_ms,
          songs_played_count = songs_played_count + excluded.songs_played_count,
          morning_ms = morning_ms + excluded.morning_ms,
          afternoon_ms = afternoon_ms + excluded.afternoon_ms,
          evening_ms = evening_ms + excluded.evening_ms,
          night_ms = night_ms + excluded.night_ms
        ''',
        [dateIso, safeMs, playCountDelta, m, a, e, n],
      );

      await txn.rawInsert(
        '''
        INSERT INTO song_daily_listening_stats
          (date_iso, song_id, title, artist, artist_id, album, album_id, artwork_url,
           listened_ms, play_count, completed_count, skip_count, genre, first_played_at_ms)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(date_iso, song_id) DO UPDATE SET
          title = excluded.title,
          artist = excluded.artist,
          album = excluded.album,
          album_id = excluded.album_id,
          genre = excluded.genre,
          listened_ms = listened_ms + excluded.listened_ms,
          play_count = play_count + excluded.play_count,
          completed_count = completed_count + excluded.completed_count,
          skip_count = skip_count + excluded.skip_count
        ''',
        [
          dateIso,
          song.id,
          song.title,
          song.artist,
          song.artistId,
          song.album,
          song.albumId,
          song.artworkUri,
          safeMs,
          playCountDelta,
          completedCountDelta,
          skipCountDelta,
          song.genre,
          now,
        ],
      );

      if (safeMs > 0) {
        await txn.rawInsert(
          '''
          INSERT INTO hourly_plays (hour, play_count, listened_ms)
          VALUES (?, 0, ?)
          ON CONFLICT(hour) DO UPDATE SET
            listened_ms = listened_ms + excluded.listened_ms
          ''',
          [safeHour, safeMs],
        );
      }
    });
  }

  /// One-time reconciliation: backfills `daily_listening_stats` and
  /// `song_daily_listening_stats` for any song that already has `recent_plays.play_count > 0`
  /// but `0` rows in `song_daily_listening_stats` (so existing history shows up immediately
  /// in `Your Listening` and `Your Year, Replayed`!).
  Future<int> backfillMissingSessionsFromRecentPlays(List<Song> songs) async {
    if (songs.isEmpty) return 0;
    final byId = {for (final s in songs) s.id: s};
    final recentRows = await _db.query(
      'recent_plays',
      where: 'play_count > 0',
    );
    if (recentRows.isEmpty) return 0;

    final existingSongRows = await _db.rawQuery(
      'SELECT DISTINCT song_id FROM song_daily_listening_stats',
    );
    final existingIds =
        existingSongRows.map((r) => (r['song_id'] as String?) ?? '').toSet();

    var backfilled = 0;
    await _db.transaction((txn) async {
      for (final row in recentRows) {
        final songId = (row['song_id'] as String?) ?? '';
        if (songId.isEmpty || existingIds.contains(songId)) continue;
        final song = byId[songId];
        if (song == null) continue;
        final playCount = (row['play_count'] as int?) ?? 0;
        if (playCount <= 0) continue;
        final playedAtMs = (row['played_at_ms'] as int?) ?? 0;
        final dt = playedAtMs > 0
            ? DateTime.fromMillisecondsSinceEpoch(playedAtMs)
            : DateTime.now();
        final dateIso = ListeningAnalyticsCalculator.toIsoDate(dt);
        final slot = ListeningAnalyticsCalculator.timeOfDaySlotForHour(dt.hour);
        final perPlayMs = song.durationMs > 0
            ? (song.durationMs * 0.75).round().clamp(30000, 300000)
            : 180000;
        final totalMs = perPlayMs * playCount;
        final m = slot == TimeOfDaySlot.morning ? totalMs : 0;
        final a = slot == TimeOfDaySlot.afternoon ? totalMs : 0;
        final e = slot == TimeOfDaySlot.evening ? totalMs : 0;
        final n = slot == TimeOfDaySlot.night ? totalMs : 0;

        await txn.rawInsert(
          '''
          INSERT INTO daily_listening_stats
            (date_iso, total_listened_ms, songs_played_count, morning_ms, afternoon_ms, evening_ms, night_ms)
          VALUES (?, ?, ?, ?, ?, ?, ?)
          ON CONFLICT(date_iso) DO UPDATE SET
            total_listened_ms = total_listened_ms + excluded.total_listened_ms,
            songs_played_count = songs_played_count + excluded.songs_played_count,
            morning_ms = morning_ms + excluded.morning_ms,
            afternoon_ms = afternoon_ms + excluded.afternoon_ms,
            evening_ms = evening_ms + excluded.evening_ms,
            night_ms = night_ms + excluded.night_ms
          ''',
          [dateIso, totalMs, playCount, m, a, e, n],
        );

        await txn.rawInsert(
          '''
          INSERT INTO song_daily_listening_stats
            (date_iso, song_id, title, artist, artist_id, album, album_id, artwork_url,
             listened_ms, play_count, completed_count, skip_count, genre, first_played_at_ms)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?, ?)
          ON CONFLICT(date_iso, song_id) DO NOTHING
          ''',
          [
            dateIso,
            song.id,
            song.title,
            song.artist,
            song.artistId,
            song.album,
            song.albumId,
            song.artworkUri,
            totalMs,
            playCount,
            playCount,
            song.genre,
            dt.millisecondsSinceEpoch,
          ],
        );
        backfilled++;
      }
    });
    return backfilled;
  }

  Future<ListeningStreakInfo> getCurrentStreak({DateTime? today}) async {
    final stats = await getAllDailyStats();
    return ListeningAnalyticsCalculator.calculateStreak(stats, today: today);
  }

  Future<int> getThisWeekMinutes({DateTime? today}) async {
    final now = today ?? DateTime.now();
    final base = DateTime(now.year, now.month, now.day);
    final daysFromSunday = base.weekday % 7;
    final weekStart = base.subtract(Duration(days: daysFromSunday));
    final startIso = ListeningAnalyticsCalculator.toIsoDate(weekStart);
    final endIso = ListeningAnalyticsCalculator.toIsoDate(
      weekStart.add(const Duration(days: 6)),
    );
    final result = await _db.rawQuery(
      '''
      SELECT COALESCE(SUM(total_listened_ms), 0) AS total_ms
      FROM daily_listening_stats
      WHERE date_iso >= ? AND date_iso <= ?
      ''',
      [startIso, endIso],
    );
    final totalMs = (result.first['total_ms'] as int?) ?? 0;
    return totalMs ~/ 60000;
  }

  Future<List<SongDailyListeningStat>> getOnRepeat({int limit = 5}) async {
    final rows = await _db.rawQuery(
      '''
      SELECT date_iso, song_id, title, artist, artist_id, album, album_id, artwork_url,
             SUM(listened_ms) AS listened_ms,
             SUM(play_count) AS play_count,
             SUM(completed_count) AS completed_count,
             SUM(skip_count) AS skip_count,
             genre,
             MIN(first_played_at_ms) AS first_played_at_ms
      FROM song_daily_listening_stats
      GROUP BY song_id
      HAVING SUM(play_count) > 0
      ORDER BY SUM(play_count) DESC, SUM(listened_ms) DESC
      LIMIT ?
      ''',
      [limit],
    );
    return rows.map(SongDailyListeningStat.fromDbMap).toList(growable: false);
  }

  // ---------------------------------------------------------------------------
  // Cascading Song Deletion
  // ---------------------------------------------------------------------------

  /// Removes a deleted song cleanly across ALL library, playlist, favorite,
  /// pinned, recent, and daily-song-stat tables in a single atomic transaction.
  Future<void> finalizeDeletedSong(String songId) async {
    await _db.transaction((txn) async {
      await txn.delete('songs_cache', where: 'id = ?', whereArgs: [songId]);
      await txn.delete(
        'playlist_songs',
        where: 'song_id = ?',
        whereArgs: [songId],
      );
      await txn.delete('favorites', where: 'song_id = ?', whereArgs: [songId]);
      await txn.delete(
        'pinned_items',
        where: 'item_type = ? AND item_id = ?',
        whereArgs: ['song', songId],
      );
      await txn.delete(
        'recent_plays',
        where: 'song_id = ?',
        whereArgs: [songId],
      );
      await txn.delete(
        'listening_sessions',
        where: 'song_id = ?',
        whereArgs: [songId],
      );
      await txn.delete(
        'song_daily_listening_stats',
        where: 'song_id = ?',
        whereArgs: [songId],
      );
      await txn.delete(
        'lyrics_cache',
        where: 'song_id = ?',
        whereArgs: [songId],
      );
    });
  }

  // ---------------------------------------------------------------------------
  // Lyrics Cache
  // ---------------------------------------------------------------------------

  Future<void> saveCachedLyrics({
    required String songId,
    String? syncedLrc,
    String? plainText,
    required String provider,
    bool isManual = false,
  }) async {
    await _db.insert(
      'lyrics_cache',
      {
        'song_id': songId,
        'synced_lrc': syncedLrc,
        'plain_text': plainText,
        'provider': provider,
        'is_manual': isManual ? 1 : 0,
        'updated_at_ms': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<EmbeddedLyricsResult?> getCachedLyrics(String songId) async {
    final rows = await _db.query(
      'lyrics_cache',
      where: 'song_id = ?',
      whereArgs: [songId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return EmbeddedLyricsResult(
      syncedLrc: row['synced_lrc'] as String?,
      plainText: row['plain_text'] as String?,
      provider: (row['provider'] as String?) ?? 'Cached',
    );
  }

  Future<int> getCachedLyricsCount() async {
    final rows = await _db.rawQuery('SELECT COUNT(*) AS cnt FROM lyrics_cache');
    return (rows.first['cnt'] as int?) ?? 0;
  }

  Future<void> clearLyricsCache() async {
    await _db.delete('lyrics_cache');
    await _db.delete('lyrics_translations_cache');
  }

  // ---------------------------------------------------------------------------
  // Hourly Listening Plays (24-Hour "When you listen" Area Chart)
  // ---------------------------------------------------------------------------

  Future<void> recordHourlyPlay(int hour, {int listenedMs = 0}) async {
    final safeHour = hour.clamp(0, 23);
    await _db.rawInsert(
      '''
      INSERT INTO hourly_plays (hour, play_count, listened_ms)
      VALUES (?, 1, ?)
      ON CONFLICT(hour) DO UPDATE SET
        play_count = play_count + 1,
        listened_ms = listened_ms + excluded.listened_ms
      ''',
      [safeHour, listenedMs < 0 ? 0 : listenedMs],
    );
  }

  Future<List<int>> getHourlyPlays() async {
    final counts = List<int>.filled(24, 0);
    final rows = await _db.query('hourly_plays');
    for (final row in rows) {
      final h = (row['hour'] as int?) ?? -1;
      if (h >= 0 && h < 24) {
        counts[h] = (row['play_count'] as int?) ?? 0;
      }
    }
    return counts;
  }

  Future<List<int>> getHourlyListenedMs() async {
    final totals = List<int>.filled(24, 0);
    final rows = await _db.query('hourly_plays');
    for (final row in rows) {
      final h = (row['hour'] as int?) ?? -1;
      if (h >= 0 && h < 24) {
        totals[h] = (row['listened_ms'] as int?) ?? 0;
      }
    }
    return totals;
  }

  Future<List<int>> getListeningSessionTimestamps({int limit = 500}) async {
    final rows = await _db.query(
      'listening_sessions',
      columns: ['played_at_ms'],
      orderBy: 'played_at_ms ASC',
      limit: limit,
    );
    return rows
        .map((r) => (r['played_at_ms'] as int?) ?? 0)
        .where((t) => t > 0)
        .toList(growable: false);
  }

  // ---------------------------------------------------------------------------
  // Album Metadata Bio Cache (Online bio + tags + offline fallback)
  // ---------------------------------------------------------------------------

  Future<AlbumBioMetadata?> getAlbumMetadataCache(String albumKey) async {
    final rows = await _db.query(
      'album_metadata_cache',
      where: 'album_key = ?',
      whereArgs: [albumKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return AlbumBioMetadata.fromDbRow(rows.first);
  }

  Future<void> saveAlbumMetadataCache(AlbumBioMetadata meta) async {
    await _db.insert(
      'album_metadata_cache',
      {
        'album_key': meta.albumKey,
        'bio': meta.bio,
        'tags_json': jsonEncode(meta.tags),
        'listeners_text': meta.listenersText,
        'plays_text': meta.playsText,
        'source': meta.source,
        'updated_at_ms': meta.updatedAtMs,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------------------------------------------------------------------
  // Artist Customizations (Custom Portrait Picture & Transparent Logo PNG)
  // ---------------------------------------------------------------------------

  Future<Map<String, ArtistCustomization>> getAllArtistCustomizations() async {
    final rows = await _db.query('artist_customizations');
    final map = <String, ArtistCustomization>{};
    for (final row in rows) {
      final item = ArtistCustomization.fromDbRow(row);
      if (item.artistKey.isNotEmpty) {
        map[item.artistKey] = item;
      }
    }
    return map;
  }

  Future<void> saveArtistPicturePath(String artistKey, String? path) async {
    final existing = await _db.query(
      'artist_customizations',
      where: 'artist_key = ?',
      whereArgs: [artistKey],
      limit: 1,
    );
    final prevLogo = existing.isNotEmpty ? existing.first['logo_path'] : null;
    await _db.insert(
      'artist_customizations',
      {
        'artist_key': artistKey,
        'picture_path': path,
        'logo_path': prevLogo,
        'updated_at_ms': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> saveArtistLogoPath(String artistKey, String? path) async {
    final existing = await _db.query(
      'artist_customizations',
      where: 'artist_key = ?',
      whereArgs: [artistKey],
      limit: 1,
    );
    final prevPic = existing.isNotEmpty ? existing.first['picture_path'] : null;
    await _db.insert(
      'artist_customizations',
      {
        'artist_key': artistKey,
        'picture_path': prevPic,
        'logo_path': path,
        'updated_at_ms': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------------------------------------------------------------------
  // Lyrics Translations Cache (per song + targetLang)
  // ---------------------------------------------------------------------------

  Future<List<String>?> getCachedLyricsTranslation(
    String songId,
    String targetLang,
  ) async {
    final rows = await _db.query(
      'lyrics_translations_cache',
      where: 'song_id = ? AND target_lang = ?',
      whereArgs: [songId, targetLang],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final raw = rows.first['lines_json'] as String?;
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.map((e) => e.toString()).toList(growable: false);
      }
    } catch (_) {}
    return null;
  }

  Future<void> saveCachedLyricsTranslation({
    required String songId,
    required String targetLang,
    required List<String> lines,
  }) async {
    await _db.insert(
      'lyrics_translations_cache',
      {
        'song_id': songId,
        'target_lang': targetLang,
        'lines_json': jsonEncode(lines),
        'updated_at_ms': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------------------------------------------------------------------
  // Full Backup v2 Export & Atomic Restore Helpers
  // ---------------------------------------------------------------------------

  Future<int> getListeningHistoryCount() async {
    final rows =
        await _db.rawQuery('SELECT COUNT(*) AS cnt FROM listening_sessions');
    return (rows.first['cnt'] as int?) ?? 0;
  }

  Future<List<Map<String, Object?>>> getAllListeningSessionsForBackup() async {
    return _db.rawQuery('''
      SELECT ls.song_id, ls.played_at_ms,
             s.title, s.artist, s.album, s.duration_ms, s.file_path
      FROM listening_sessions ls
      LEFT JOIN songs_cache s ON s.id = ls.song_id
      ORDER BY ls.played_at_ms ASC, ls.id ASC
    ''');
  }

  Future<List<Map<String, Object?>>> getAllRecentPlaysForBackup() async {
    return _db.rawQuery('''
      SELECT r.song_id, r.played_at_ms, r.play_count,
             s.title, s.artist, s.album, s.duration_ms, s.file_path
      FROM recent_plays r
      LEFT JOIN songs_cache s ON s.id = r.song_id
      ORDER BY r.played_at_ms DESC
    ''');
  }

  Future<List<Map<String, Object?>>> getAllHourlyPlaysForBackup() async {
    return _db.query('hourly_plays', orderBy: 'hour ASC');
  }

  Future<List<Map<String, Object?>>> getAllSongTagOverridesForBackup() async {
    return _db.rawQuery('''
      SELECT o.song_id, o.title, o.artist, o.album, o.genre, o.updated_at_ms,
             s.title AS orig_title, s.artist AS orig_artist,
             s.album AS orig_album, s.duration_ms, s.file_path
      FROM song_tag_overrides o
      LEFT JOIN songs_cache s ON s.id = o.song_id
    ''');
  }

  /// Restores playlists, favorites, listening history, daily/hourly stats,
  /// recent plays, and tag overrides inside a single atomic SQLite transaction.
  Future<void> restoreBackupAtomically({
    required List<({
      String playlistId,
      String title,
      String subtitle,
      String? artworkUrl,
      String? customCoverPath,
      int createdAtMs,
      List<String> songIds,
    })> playlists,
    required List<String> favoriteSongIds,
    required List<({String songId, int playedAtMs})> listeningSessions,
    required List<({String songId, int playedAtMs, int playCount})> recentPlays,
    required List<ListeningDailyStat> dailyStats,
    required List<SongDailyListeningStat> songDailyStats,
    required List<({int hour, int playCount, int listenedMs})> hourlyPlays,
    required List<({
      String songId,
      String? title,
      String? artist,
      String? album,
      String? genre,
    })> tagOverrides,
    required bool replaceExisting,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.transaction((txn) async {
      if (replaceExisting) {
        await txn.delete('playlist_songs');
        await txn.delete('playlists');
        await txn.delete('favorites');
        await txn.delete('listening_sessions');
        await txn.delete('recent_plays');
        await txn.delete('daily_listening_stats');
        await txn.delete('song_daily_listening_stats');
        await txn.delete('hourly_plays');
      }

      for (final pl in playlists) {
        await txn.insert(
          'playlists',
          {
            'playlist_id': pl.playlistId,
            'title': pl.title,
            'subtitle': pl.subtitle,
            'artwork_url': pl.artworkUrl,
            'custom_cover_path': pl.customCoverPath,
            'created_at_ms': pl.createdAtMs > 0 ? pl.createdAtMs : now,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await txn.delete(
          'playlist_songs',
          where: 'playlist_id = ?',
          whereArgs: [pl.playlistId],
        );
        for (var i = 0; i < pl.songIds.length; i++) {
          await txn.insert(
            'playlist_songs',
            {
              'playlist_id': pl.playlistId,
              'song_id': pl.songIds[i],
              'position': i,
              'added_at_ms': now + i,
            },
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
      }

      for (final sid in favoriteSongIds) {
        await txn.insert(
          'favorites',
          {'song_id': sid, 'added_at_ms': now},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }

      for (final sess in listeningSessions) {
        await txn.insert('listening_sessions', {
          'song_id': sess.songId,
          'played_at_ms': sess.playedAtMs > 0 ? sess.playedAtMs : now,
        });
      }

      for (final rp in recentPlays) {
        await txn.insert(
          'recent_plays',
          {
            'song_id': rp.songId,
            'played_at_ms': rp.playedAtMs > 0 ? rp.playedAtMs : now,
            'play_count': rp.playCount > 0 ? rp.playCount : 1,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final ds in dailyStats) {
        if (ds.dateIso.isEmpty) continue;
        await txn.insert(
          'daily_listening_stats',
          {
            'date_iso': ds.dateIso,
            'total_listened_ms': ds.totalListenedMs,
            'songs_played_count': ds.songsPlayedCount,
            'morning_ms': ds.morningMs,
            'afternoon_ms': ds.afternoonMs,
            'evening_ms': ds.eveningMs,
            'night_ms': ds.nightMs,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final sds in songDailyStats) {
        if (sds.dateIso.isEmpty || sds.songId.isEmpty) continue;
        await txn.insert(
          'song_daily_listening_stats',
          {
            'date_iso': sds.dateIso,
            'song_id': sds.songId,
            'title': sds.title,
            'artist': sds.artist,
            'artist_id': sds.artistId,
            'album': sds.album,
            'album_id': sds.albumId,
            'artwork_url': sds.artworkUrl,
            'listened_ms': sds.listenedMs,
            'play_count': sds.playCount,
            'completed_count': sds.completedCount,
            'skip_count': sds.skipCount,
            'genre': sds.genre,
            'first_played_at_ms': sds.firstPlayedAtMs,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final hp in hourlyPlays) {
        if (hp.hour < 0 || hp.hour > 23) continue;
        await txn.insert(
          'hourly_plays',
          {
            'hour': hp.hour,
            'play_count': hp.playCount,
            'listened_ms': hp.listenedMs,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final ov in tagOverrides) {
        await txn.insert(
          'song_tag_overrides',
          {
            'song_id': ov.songId,
            'title': ov.title,
            'artist': ov.artist,
            'album': ov.album,
            'genre': ov.genre,
            'updated_at_ms': now,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }
}
