import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../audio/vyra_audio_handler.dart';
import '../core/models/models.dart';
import '../core/platform/vyra_platform_bridge_factory.dart';
import '../data/db/vyra_database.dart';
import '../data/settings/vyra_settings_repository.dart';

/// Overridden at app bootstrap in `main.dart`.
final vyraPlatformBridgeProvider = Provider<VyraPlatformBridge>((ref) {
  return createDefaultVyraPlatformBridge();
});

final vyraDatabaseProvider = Provider<VyraDatabase>((ref) {
  throw UnimplementedError('vyraDatabaseProvider must be overridden in main()');
});

final vyraSettingsRepoProvider = Provider<VyraSettingsRepository>((ref) {
  throw UnimplementedError(
    'vyraSettingsRepoProvider must be overridden in main()',
  );
});

final vyraAudioHandlerProvider = Provider<VyraAudioHandler>((ref) {
  throw UnimplementedError(
    'vyraAudioHandlerProvider must be overridden in main()',
  );
});

// -----------------------------------------------------------------------------
// Settings Notifier
// -----------------------------------------------------------------------------

class VyraSettingsNotifier extends Notifier<VyraSettings> {
  @override
  VyraSettings build() {
    return ref.watch(vyraSettingsRepoProvider).loadSettings();
  }

  Future<void> update(VyraSettings next) async {
    final fullScreenChanged = next.fullScreenMode != state.fullScreenMode;
    state = next;
    await ref.read(vyraSettingsRepoProvider).saveSettings(next);
    if (fullScreenChanged) {
      await SystemChrome.setEnabledSystemUIMode(
        next.fullScreenMode
            ? SystemUiMode.immersiveSticky
            : SystemUiMode.edgeToEdge,
      );
    }
  }
}

final vyraSettingsProvider =
    NotifierProvider<VyraSettingsNotifier, VyraSettings>(
  VyraSettingsNotifier.new,
);

// -----------------------------------------------------------------------------
// STRICT Position Stream Isolation
// -----------------------------------------------------------------------------

/// Discrete playback state (current song, isPlaying, queue, mode).
/// NEVER updates on ticking playback position!
final playbackSnapshotProvider = StreamProvider<VyraPlaybackSnapshot>((ref) {
  final handler = ref.watch(vyraAudioHandlerProvider);
  return _emitCurrentThenStream(handler.snapshot, handler.snapshotStream);
});

Stream<VyraPlaybackSnapshot> _emitCurrentThenStream(
  VyraPlaybackSnapshot initial,
  Stream<VyraPlaybackSnapshot> stream,
) async* {
  yield initial;
  yield* stream;
}

/// Strictly isolated position stream for seekbars & synced lyrics ONLY.
/// Subscribing here never forces app-level or song-list widgets to rebuild.
final playbackPositionProvider = StreamProvider<Duration>((ref) {
  final handler = ref.watch(vyraAudioHandlerProvider);
  return handler.positionStream;
});

// -----------------------------------------------------------------------------
// Library Controller (Permission + Fast MediaStore Scan + Real Scoped Delete)
// -----------------------------------------------------------------------------

class LibraryState {
  const LibraryState({
    this.songs = const [],
    this.isScanning = false,
    this.hasPermission = false,
    this.statusMessage = 'Ready to scan local audio',
    this.errorMessage,
  });

  final List<Song> songs;
  final bool isScanning;
  final bool hasPermission;
  final String statusMessage;
  final String? errorMessage;

  LibraryState copyWith({
    List<Song>? songs,
    bool? isScanning,
    bool? hasPermission,
    String? statusMessage,
    String? errorMessage,
    bool clearError = false,
  }) {
    return LibraryState(
      songs: songs ?? this.songs,
      isScanning: isScanning ?? this.isScanning,
      hasPermission: hasPermission ?? this.hasPermission,
      statusMessage: statusMessage ?? this.statusMessage,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class LibraryNotifier extends Notifier<LibraryState> {
  @override
  LibraryState build() {
    unawaited(_initFromCacheAndPermission());
    return const LibraryState();
  }

  Future<void> _initFromCacheAndPermission() async {
    final db = ref.read(vyraDatabaseProvider);
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final cached = await db.getAllSongs();
    final permitted = await bridge.hasAudioPermission();

    state = state.copyWith(
      songs: cached,
      hasPermission: permitted,
      statusMessage: cached.isNotEmpty
          ? 'Loaded ${cached.length} cached songs'
          : (permitted ? 'Ready to scan' : 'Audio permission required'),
    );

    if (cached.isNotEmpty) {
      final repo = ref.read(vyraSettingsRepoProvider);
      if (!repo.hasStatsBackfillV1()) {
        try {
          await db.backfillMissingSessionsFromRecentPlays(cached);
          await repo.markStatsBackfillV1Done();
        } catch (_) {}
      }
      unawaited(ref.read(vyraAudioHandlerProvider).restoreLastQueue(cached));
    }
    if (permitted) {
      await scanLibrary();
    }
  }

  Future<bool> requestPermissionAndScan() async {
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final sdkInt = await bridge.getDeviceSdkInt();

    final permission = sdkInt >= 33 ? Permission.audio : Permission.storage;
    final status = await permission.request();
    final granted = status.isGranted || await bridge.hasAudioPermission();

    state = state.copyWith(
      hasPermission: granted,
      statusMessage: granted
          ? 'Permission granted — scanning...'
          : 'Audio permission denied',
      clearError: true,
    );

    if (granted) {
      await scanLibrary();
    }
    return granted;
  }

  /// Re-hydrates live songs list from SQLite (e.g., after restoring tag overrides).
  Future<void> reloadFromCache() async {
    final db = ref.read(vyraDatabaseProvider);
    final hydrated = await db.getAllSongs();
    state = state.copyWith(
      songs: hydrated,
      statusMessage: hydrated.isNotEmpty
          ? 'Loaded ${hydrated.length} cached songs'
          : state.statusMessage,
    );
  }

  Future<void> scanLibrary() async {
    await scanLibraryIncremental();
  }

  /// Scans local audio and returns the count of newly discovered songs.
  Future<int> scanLibraryIncremental() async {
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final db = ref.read(vyraDatabaseProvider);
    final settings = ref.read(vyraSettingsProvider);
    final prevIds = state.songs.map((s) => s.id).toSet();

    state = state.copyWith(
      isScanning: true,
      statusMessage: 'Scanning device audio...',
      clearError: true,
    );

    try {
      final scanned = await bridge.scanLocalAudio(
        minDurationSec: settings.minTrackDurationSec,
        skipRecordings: settings.skipRecordings,
        excludedFolders: settings.excludedFolders.toList(growable: false),
      );
      await db.replaceSongsCache(scanned);
      final hydrated = await db.getAllSongs();
      final addedCount =
          hydrated.where((s) => !prevIds.contains(s.id)).length;
      state = state.copyWith(
        songs: hydrated,
        isScanning: false,
        hasPermission: true,
        statusMessage: 'Found ${hydrated.length} songs',
        clearError: true,
      );
      return addedCount;
    } catch (e) {
      state = state.copyWith(
        isScanning: false,
        statusMessage: 'Scan failed',
        errorMessage: e.toString(),
      );
      return 0;
    }
  }

  /// Saves user-edited tags into SQLite overrides and updates live UI immediately.
  Future<void> updateSongTags({
    required String songId,
    String? title,
    String? artist,
    String? album,
    String? genre,
  }) async {
    final db = ref.read(vyraDatabaseProvider);
    await db.saveSongTagOverride(
      songId: songId,
      title: title,
      artist: artist,
      album: album,
      genre: genre,
    );
    final updated = state.songs.map((s) {
      if (s.id != songId) return s;
      return s.copyWith(
        title: (title != null && title.trim().isNotEmpty)
            ? title.trim()
            : s.title,
        artist: (artist != null && artist.trim().isNotEmpty)
            ? artist.trim()
            : s.artist,
        album: (album != null && album.trim().isNotEmpty)
            ? album.trim()
            : s.album,
        genre: genre != null ? genre.trim() : s.genre,
      );
    }).toList(growable: false);
    state = state.copyWith(songs: updated);
    final edited = updated.where((s) => s.id == songId).firstOrNull;
    if (edited != null) {
      ref.read(vyraAudioHandlerProvider).updateSongMetadata(edited);
    }
  }

  /// Saves edited album metadata across every track in the given album.
  Future<void> updateAlbumTags({
    required List<String> songIds,
    String? album,
    String? artist,
    String? genre,
    int? year,
  }) async {
    final db = ref.read(vyraDatabaseProvider);
    final idSet = songIds.toSet();
    for (final id in idSet) {
      await db.saveSongTagOverride(
        songId: id,
        album: album,
        artist: artist,
        genre: genre,
      );
    }
    final updated = state.songs.map((s) {
      if (!idSet.contains(s.id)) return s;
      return s.copyWith(
        album: (album != null && album.trim().isNotEmpty)
            ? album.trim()
            : s.album,
        artist: (artist != null && artist.trim().isNotEmpty)
            ? artist.trim()
            : s.artist,
        genre: genre != null ? genre.trim() : s.genre,
        year: (year != null && year > 0) ? year : s.year,
      );
    }).toList(growable: false);
    state = state.copyWith(songs: updated);
    final audio = ref.read(vyraAudioHandlerProvider);
    for (final s in updated) {
      if (idSet.contains(s.id)) {
        audio.updateSongMetadata(s);
      }
    }
  }

  Future<DeleteSongResult> deleteSong(Song song) async {
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final db = ref.read(vyraDatabaseProvider);
    final audio = ref.read(vyraAudioHandlerProvider);

    final result = await bridge.deleteSong(song);
    if (result.shouldCleanLibrary) {
      await audio.removeBySongId(song.id);
      await db.finalizeDeletedSong(song.id);
      final updated = state.songs
          .where((s) => s.id != song.id)
          .toList(growable: false);
      state = state.copyWith(
        songs: updated,
        statusMessage: 'Deleted "${song.title}" (${updated.length} songs)',
      );
    }
    return result;
  }
}

final libraryProvider = NotifierProvider<LibraryNotifier, LibraryState>(
  LibraryNotifier.new,
);

/// Cached native thumbnail path lookup keyed by albumId + sizePx.
final artworkFileProvider = FutureProvider.family<String?, Song>((
  ref,
  song,
) async {
  final bridge = ref.watch(vyraPlatformBridgeProvider);
  return bridge.getArtworkFile(
    songId: song.id,
    albumId: song.albumId,
    albumName: song.album,
    sizePx: 192,
    contentUri: song.contentUri,
    filePath: song.filePath,
    fileSize: song.sizeBytes,
    dateModified: song.dateModified,
    isAlbumEntity: false,
  );
});
