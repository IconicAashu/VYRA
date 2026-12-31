import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audio/vyra_audio_handler.dart';
import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../player/player_sheet_host.dart';

/// Compact serialized representation of a Quick/Recent Song tile for the
/// `4×2` `VYRA Player & Shelf` widget.
@immutable
class VyraWidgetQuickTrackPayload {
  const VyraWidgetQuickTrackPayload({
    required this.id,
    required this.title,
    required this.artist,
    this.artworkPath = '',
  });

  final String id;
  final String title;
  final String artist;
  final String artworkPath;

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'artist': artist,
        'artworkPath': artworkPath,
      };
}

/// Pure, unit-testable snapshot payload pushed to Android home-screen widgets
/// over `com.vyra.music/native` (`updateHomeWidget`).
///
/// Guarantees strict per-song artwork isolation:
/// - When [currentSong] is `null`, `trackId`, `title`, `artist`, and `artworkPath`
///   are ALL strictly cleared (`''`).
/// - When [artworkPath] is `null` or empty for a song with no embedded artwork,
///   `artworkPath` serializes as `''` so Android NEVER bleeds the previous cover.
@immutable
class VyraWidgetPayload {
  const VyraWidgetPayload({
    this.trackId = '',
    this.title = '',
    this.artist = '',
    this.isPlaying = false,
    this.positionMs = 0,
    this.durationMs = 0,
    this.artworkPath = '',
    this.isFavorite = false,
    this.streakDays = 0,
    this.updatedAtMs = 0,
    this.quickTracks = const [],
  });

  final String trackId;
  final String title;
  final String artist;
  final bool isPlaying;
  final int positionMs;
  final int durationMs;
  final String artworkPath;
  final bool isFavorite;
  final int streakDays;
  final int updatedAtMs;
  final List<VyraWidgetQuickTrackPayload> quickTracks;

  bool get hasTrack => trackId.isNotEmpty && title.isNotEmpty;

  factory VyraWidgetPayload.fromState({
    required Song? currentSong,
    required bool isPlaying,
    required int positionMs,
    required int durationMs,
    required String? currentArtworkPath,
    required Set<String> favoriteIds,
    required int streakDays,
    required List<Song> quickSongs,
    required Map<String, String> artworkPathBySongKey,
    int? updatedAtMs,
  }) {
    final safeNow = updatedAtMs ?? DateTime.now().millisecondsSinceEpoch;
    final hasSong = currentSong != null &&
        currentSong.id.trim().isNotEmpty &&
        currentSong.title.trim().isNotEmpty;

    final safeArt = hasSong ? (currentArtworkPath?.trim() ?? '') : '';
    final effectiveDuration = hasSong
        ? (durationMs > 0 ? durationMs : currentSong.durationMs.clamp(0, 1 << 30))
        : 0;
    final safePos = hasSong
        ? (effectiveDuration > 0
            ? positionMs.clamp(0, effectiveDuration)
            : positionMs.clamp(0, 1 << 30))
        : 0;

    final seen = <String>{};
    final quick = <VyraWidgetQuickTrackPayload>[];
    for (final s in quickSongs) {
      if (s.id.trim().isEmpty || !seen.add(s.id)) continue;
      final key = songArtworkCacheKey(s);
      quick.add(
        VyraWidgetQuickTrackPayload(
          id: s.id,
          title: s.title,
          artist: s.artist,
          artworkPath: artworkPathBySongKey[key]?.trim() ?? '',
        ),
      );
      if (quick.length >= 4) break;
    }

    return VyraWidgetPayload(
      trackId: hasSong ? currentSong.id.trim() : '',
      title: hasSong ? currentSong.title.trim() : '',
      artist: hasSong ? currentSong.artist.trim() : '',
      isPlaying: hasSong && isPlaying,
      positionMs: safePos,
      durationMs: effectiveDuration,
      artworkPath: safeArt,
      isFavorite: hasSong && favoriteIds.contains(currentSong.id),
      streakDays: streakDays.clamp(0, 9999),
      updatedAtMs: safeNow,
      quickTracks: quick,
    );
  }

  /// Stable cache identity key matching Kotlin's strict per-song cache isolation.
  static String songArtworkCacheKey(Song s) =>
      '${s.id}|${s.filePath}|${s.sizeBytes}|${s.dateModified}';

  Map<String, Object?> toMap() => {
        'trackId': trackId,
        'title': title,
        'artist': artist,
        'isPlaying': isPlaying,
        'positionMs': positionMs,
        'durationMs': durationMs,
        'artworkPath': artworkPath,
        'isFavorite': isFavorite,
        'streakDays': streakDays,
        'updatedAtMs': updatedAtMs,
        'quickTracks': quickTracks.map((t) => t.toMap()).toList(growable: false),
      };
}

/// Invisible lifecycle & Riverpod bridge mounted inside [VyraAppRoot] to keep
/// VYRA's 3 Android home-screen widgets synchronized in real time with minimal
/// battery and zero UI rebuild overhead.
class VyraWidgetSyncController extends ConsumerStatefulWidget {
  const VyraWidgetSyncController({super.key});

  @override
  ConsumerState<VyraWidgetSyncController> createState() =>
      _VyraWidgetSyncControllerState();
}

class _VyraWidgetSyncControllerState
    extends ConsumerState<VyraWidgetSyncController> with WidgetsBindingObserver {
  final Map<String, String> _artworkPathCache = <String, String>{};
  final Set<String> _inFlightArtworkKeys = <String>{};

  StreamSubscription<Map<String, String>>? _commandSub;
  StreamSubscription<Duration>? _positionSub;
  Timer? _debounce;

  int _lastPositionMs = 0;
  int _lastPushedPositionMs = 0;
  int _lastPushTimeMs = 0;
  bool _disposed = false;
  int _pushGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    final bridge = ref.read(vyraPlatformBridgeProvider);
    _commandSub = bridge.widgetCommands.listen(_handleWidgetCommand);

    try {
      final audio = ref.read(vyraAudioHandlerProvider);
      final Stream<Duration> s = audio.positionStream;
      _positionSub = s.listen(_onPositionTick);
    } catch (_) {
      // Test fakes may not stub positionStream.
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _schedulePush(immediate: true);
      final pending = await bridge.consumePendingWidgetCommand();
      if (mounted && pending != null) {
        await _handleWidgetCommand(pending);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.resumed) {
      _schedulePush(immediate: true);
    }
  }

  @override
  void didChangePlatformBrightness() {
    _schedulePush(immediate: true);
  }

  VyraPlaybackSnapshot? _safeSnapshot() {
    try {
      return ref.read(vyraAudioHandlerProvider).snapshot;
    } catch (_) {
      return null;
    }
  }

  void _onPositionTick(Duration pos) {
    final posMs = pos.inMilliseconds.clamp(0, 1 << 30);
    final jump = (posMs - _lastPositionMs).abs();
    _lastPositionMs = posMs;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final snap = _safeSnapshot();
    if (snap == null) return;
    if (!snap.isPlaying) {
      if (jump >= 1500) {
        _schedulePush(immediate: true);
      }
      return;
    }

    // Immediate push on seek jump (>= 2.5s); throttled push every >= 10s otherwise.
    if (jump >= 2500 ||
        (nowMs - _lastPushTimeMs >= 10000 &&
            (posMs - _lastPushedPositionMs).abs() >= 1500)) {
      _schedulePush(immediate: jump >= 2500);
    }
  }

  void _schedulePush({bool immediate = false}) {
    if (_disposed || !mounted) return;
    _debounce?.cancel();
    if (immediate) {
      unawaited(_pushNow());
    } else {
      _debounce = Timer(const Duration(milliseconds: 140), () {
        if (!_disposed && mounted) unawaited(_pushNow());
      });
    }
  }

  List<Song> _selectQuickSongs(Song? currentSong) {
    final recent = ref.read(recentSongsProvider);
    final library = ref.read(libraryProvider).songs;
    final out = <Song>[];
    final seen = <String>{};

    // Prefer genuine recent listening history first, then fill with library tracks.
    for (final s in [...recent, ...library]) {
      if (s.id.trim().isEmpty || !seen.add(s.id)) continue;
      if (currentSong != null && s.id == currentSong.id) continue;
      out.add(s);
      if (out.length >= 4) break;
    }
    if (out.isEmpty && currentSong != null) {
      out.add(currentSong);
    }
    return out;
  }

  Future<String> _resolveArtworkPath(Song song) async {
    final key = VyraWidgetPayload.songArtworkCacheKey(song);
    final cached = _artworkPathCache[key];
    if (cached != null) return cached;

    if (!_inFlightArtworkKeys.add(key)) return '';
    try {
      final path = await ref.read(vyraPlatformBridgeProvider).getArtworkFile(
            songId: song.id,
            albumId: song.albumId,
            albumName: song.album,
            sizePx: 256,
            contentUri: song.contentUri,
            filePath: song.filePath,
            fileSize: song.sizeBytes,
            dateModified: song.dateModified,
            isAlbumEntity: false,
          );
      final normalized = path?.trim() ?? '';
      if (_artworkPathCache.length > 160) {
        _artworkPathCache.clear();
      }
      // Explicitly cache '' when a song has NO embedded cover so it never retries endlessly
      // or borrows a previous track's artwork!
      _artworkPathCache[key] = normalized;
      return normalized;
    } catch (_) {
      return '';
    } finally {
      _inFlightArtworkKeys.remove(key);
    }
  }

  Future<void> _pushNow() async {
    if (_disposed || !mounted) return;
    final gen = ++_pushGeneration;

    final snap = _safeSnapshot();
    if (snap == null) return;
    final currentSong = snap.currentSong;
    final favoriteIds = ref.read(favoriteIdsProvider);
    final pulseAsync = ref.read(pulseSnapshotProvider(PulseRange.week));
    final streakDays = pulseAsync.value?.currentStreakDays ?? 0;
    final quickSongs = _selectQuickSongs(currentSong);

    // Resolve artwork paths strictly per song (no previous-track fallback!).
    String currentArt = '';
    if (currentSong != null) {
      currentArt = await _resolveArtworkPath(currentSong);
    }
    for (final qt in quickSongs) {
      await _resolveArtworkPath(qt);
    }

    if (_disposed || !mounted || gen != _pushGeneration) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final payload = VyraWidgetPayload.fromState(
      currentSong: currentSong,
      isPlaying: snap.isPlaying,
      positionMs: _lastPositionMs,
      durationMs: snap.durationMs,
      currentArtworkPath: currentArt,
      favoriteIds: favoriteIds,
      streakDays: streakDays,
      quickSongs: quickSongs,
      artworkPathBySongKey: _artworkPathCache,
      updatedAtMs: nowMs,
    );

    _lastPushTimeMs = nowMs;
    _lastPushedPositionMs = payload.positionMs;
    await ref.read(vyraPlatformBridgeProvider).updateHomeWidget(payload.toMap());
  }

  Future<void> _handleWidgetCommand(Map<String, String> cmdMap) async {
    if (_disposed || !mounted) return;
    final cmd = cmdMap['command']?.trim() ?? '';
    final trackId = cmdMap['trackId']?.trim() ?? '';
    if (cmd.isEmpty) return;

    final audio = ref.read(vyraAudioHandlerProvider);
    final snap = _safeSnapshot();
    if (snap == null) return;
    final library = ref.read(libraryProvider).songs;

    switch (cmd) {
      case 'play_pause':
        if (snap.currentSong == null) {
          final fallback = _selectQuickSongs(null).firstOrNull;
          if (fallback != null && library.isNotEmpty) {
            final idx = library.indexWhere((s) => s.id == fallback.id);
            await audio.playQueue(library, startIndex: idx >= 0 ? idx : 0);
          }
        } else if (snap.isPlaying) {
          await audio.pause();
        } else {
          await audio.play();
        }
        _schedulePush(immediate: true);

      case 'next':
        if (snap.queue.isNotEmpty) {
          await audio.skipToNext();
        }
        _schedulePush(immediate: true);

      case 'prev':
        if (snap.queue.isNotEmpty) {
          await audio.skipToPrevious();
        }
        _schedulePush(immediate: true);

      case 'toggle_favorite':
        final targetId = trackId.isNotEmpty
            ? trackId
            : (snap.currentSong?.id ?? '');
        if (targetId.isNotEmpty) {
          await ref.read(favoriteIdsProvider.notifier).toggle(targetId);
          _schedulePush(immediate: true);
        }

      case 'play_track':
        if (trackId.isEmpty || library.isEmpty) return;
        final idx = library.indexWhere((s) => s.id == trackId);
        if (idx < 0) {
          // Deleted or invalid trackId — ignore safely with zero crash.
          _schedulePush(immediate: true);
          return;
        }
        await audio.playQueue(library, startIndex: idx, autoPlay: true);
        _schedulePush(immediate: true);

      case 'open_player':
        if (snap.currentSong != null) {
          ref.read(playerExpandedProvider.notifier).expand();
        }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    _commandSub?.cancel();
    _positionSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Watch zero visual pixels; listen cleanly to discrete state updates only.
    ref.listen<AsyncValue<VyraPlaybackSnapshot>>(
      playbackSnapshotProvider,
      (_, _) => _schedulePush(immediate: true),
    );
    ref.listen<int>(
      libraryProvider.select((s) => s.songs.length),
      (_, _) => _schedulePush(),
    );
    ref.listen<Set<String>>(
      favoriteIdsProvider,
      (_, _) => _schedulePush(immediate: true),
    );
    ref.listen<List<String>>(
      recentSongIdsProvider,
      (_, _) => _schedulePush(),
    );
    ref.listen<int>(
      listeningStatsVersionProvider,
      (_, _) => _schedulePush(),
    );
    ref.listen<VyraThemeMode>(
      vyraSettingsProvider.select((s) => s.themeMode),
      (_, _) => _schedulePush(immediate: true),
    );
    return const SizedBox.shrink();
  }
}
