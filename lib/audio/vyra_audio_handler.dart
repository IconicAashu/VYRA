import 'dart:async';
import 'dart:io';
import 'dart:ui' show Color;

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../core/models/models.dart';
import '../core/platform/vyra_platform_bridge.dart';
import '../data/db/vyra_database.dart';
import '../data/settings/vyra_settings_repository.dart';
import '../features/player/vyra_live_audio_meter.dart';
import 'queue_mutator.dart';

@immutable
class VyraPlaybackSnapshot {
  const VyraPlaybackSnapshot({
    this.currentSong,
    this.queue = const [],
    this.currentIndex = -1,
    this.isPlaying = false,
    this.isBuffering = false,
    this.durationMs = 0,
    this.isShuffleEnabled = false,
    this.repeatMode = VyraRepeatMode.off,
    this.playbackSpeed = 1.0,
    this.playbackPitch = 1.0,
    this.errorMessage,
  });

  final Song? currentSong;
  final List<Song> queue;
  final int currentIndex;
  final bool isPlaying;
  final bool isBuffering;
  final int durationMs;
  final bool isShuffleEnabled;
  final VyraRepeatMode repeatMode;
  final double playbackSpeed;
  final double playbackPitch;
  final String? errorMessage;

  VyraPlaybackSnapshot copyWith({
    Song? currentSong,
    bool clearCurrentSong = false,
    List<Song>? queue,
    int? currentIndex,
    bool? isPlaying,
    bool? isBuffering,
    int? durationMs,
    bool? isShuffleEnabled,
    VyraRepeatMode? repeatMode,
    double? playbackSpeed,
    double? playbackPitch,
    String? errorMessage,
    bool clearError = false,
  }) {
    return VyraPlaybackSnapshot(
      currentSong: clearCurrentSong ? null : (currentSong ?? this.currentSong),
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      isPlaying: isPlaying ?? this.isPlaying,
      isBuffering: isBuffering ?? this.isBuffering,
      durationMs: durationMs ?? this.durationMs,
      isShuffleEnabled: isShuffleEnabled ?? this.isShuffleEnabled,
      repeatMode: repeatMode ?? this.repeatMode,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      playbackPitch: playbackPitch ?? this.playbackPitch,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Android 13–16 `PlaybackStateCompat.CustomAction` IDs flanking `[Prev | Play | Next]`.
const String kVyraNotifActionShuffle = 'com.vyra.music.ACTION_SHUFFLE';
const String kVyraNotifActionRepeat = 'com.vyra.music.ACTION_REPEAT';

/// Initializes VYRA's background [AudioService] with persistent foreground
/// notification (`androidStopForegroundOnPause: false`).
Future<VyraAudioHandler> initVyraAudioHandler({
  required VyraSettingsRepository settingsRepo,
  required VyraDatabase database,
  required VyraPlatformBridge platformBridge,
}) async {
  return AudioService.init(
    builder: () => VyraAudioHandler(
      settingsRepo: settingsRepo,
      database: database,
      platformBridge: platformBridge,
    ),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.vyra.music.channel.audio',
      androidNotificationChannelName: 'VYRA Playback',
      androidNotificationChannelDescription:
          'Music playback controls for VYRA offline player',
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: true,
      androidNotificationIcon: 'drawable/ic_vyra_notif',
      notificationColor: Color(0xFF1C1C1E),
      artDownscaleWidth: 320,
      artDownscaleHeight: 320,
    ),
  );
}

class VyraAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  VyraAudioHandler({
    required this.settingsRepo,
    required this.database,
    required this.platformBridge,
    AudioPlayer? player,
  })  : _useNativeEngine =
            player == null && platformBridge.supportsNativeAudioEngine,
        _player = player ?? (platformBridge.supportsNativeAudioEngine ? null : AudioPlayer()) {
    _bootstrap();
  }

  final VyraSettingsRepository settingsRepo;
  final VyraDatabase database;
  final VyraPlatformBridge platformBridge;
  final bool _useNativeEngine;
  final AudioPlayer? _player;

  final StreamController<VyraPlaybackSnapshot> _snapshotController =
      StreamController<VyraPlaybackSnapshot>.broadcast();
  final StreamController<Duration> _positionController =
      StreamController<Duration>.broadcast();

  VyraPlaybackSnapshot _snapshot = const VyraPlaybackSnapshot();
  VyraPlaybackSnapshot get snapshot => _snapshot;

  /// Discrete playback state (song, queue, playing, mode) — NEVER emits position ticks.
  Stream<VyraPlaybackSnapshot> get snapshotStream => _snapshotController.stream;

  /// Strictly isolated ticking position stream for seekbars/lyrics ONLY.
  Stream<Duration> get positionStream => _positionController.stream;

  final List<StreamSubscription<dynamic>> _subs = [];
  Timer? _sessionDebounce;
  Timer? _sessionFlushTimer;
  Song? _activeSessionSong;
  int _activeSessionLastFlushMs = 0;
  bool _activeSessionCountedPlay = false;
  bool _activeSessionWasPlaying = false;
  bool _activeSessionMarkedComplete = false;
  bool _activeSessionMarkedSkip = false;
  VoidCallback? onStatsUpdated;
  bool _resumeAfterFocusGain = false;
  int _switchGeneration = 0;
  Duration _nativePosition = Duration.zero;

  void _startListeningSessionTracking(Song song) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final switchingSong = _activeSessionSong?.id != song.id;
    if (switchingSong) {
      unawaited(flushActiveListeningSession());
      _activeSessionSong = song;
      _activeSessionCountedPlay = false;
      _activeSessionWasPlaying = false;
      _activeSessionMarkedComplete = false;
      _activeSessionMarkedSkip = false;
    }
    _activeSessionWasPlaying = true;
    _activeSessionLastFlushMs = nowMs;
    if (!_activeSessionCountedPlay) {
      _activeSessionCountedPlay = true;
      final now = DateTime.now();
      final dateIso = ListeningAnalyticsCalculator.toIsoDate(now);
      unawaited(
        database
            .flushListeningSessionDelta(
              dateIso: dateIso,
              hour24: now.hour,
              song: song,
              listenedMs: 0,
              playCountDelta: 1,
            )
            .then((_) => onStatsUpdated?.call())
            .catchError((_) {}),
      );
    }
    _sessionFlushTimer ??= Timer.periodic(
      const Duration(seconds: 5),
      (_) => unawaited(flushActiveListeningSession()),
    );
  }

  /// Checks whether the currently active song qualifies as an early manual skip
  /// (`< 30%` AND `< 30s` after active playback, excluding initial paused loads).
  bool _shouldCountAsEarlySkip(Song? song) {
    if (song == null ||
        !_activeSessionWasPlaying ||
        _activeSessionMarkedComplete ||
        _activeSessionMarkedSkip) {
      return false;
    }
    final posMs = _currentPosition.inMilliseconds;
    final durMs = _snapshot.durationMs > 0
        ? _snapshot.durationMs
        : song.durationMs;
    if (posMs >= 30000) return false;
    if (durMs > 0 && posMs / durMs >= 0.30) return false;
    return true;
  }

  /// Flushes genuine elapsed playback milliseconds, completion (`>= 80%` or
  /// natural end), and early-skip deltas for the active song session.
  Future<void> flushActiveListeningSession({
    bool isCompleted = false,
    bool isEarlySkip = false,
  }) async {
    final song = _activeSessionSong;
    if (song == null) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final rawDelta = _activeSessionLastFlushMs > 0
        ? nowMs - _activeSessionLastFlushMs
        : 0;
    _activeSessionLastFlushMs = nowMs;
    final safeDelta = _snapshot.isPlaying
        ? rawDelta.clamp(0, 15000)
        : 0;

    final durMs = _snapshot.durationMs > 0
        ? _snapshot.durationMs
        : song.durationMs;
    final posMs = _currentPosition.inMilliseconds;
    final reached80Pct =
        _activeSessionWasPlaying && durMs > 0 && posMs / durMs >= 0.80;

    final countComplete =
        (isCompleted || reached80Pct) && !_activeSessionMarkedComplete;
    final countSkip = isEarlySkip &&
        !countComplete &&
        _activeSessionWasPlaying &&
        !_activeSessionMarkedComplete &&
        !_activeSessionMarkedSkip;

    if (countComplete) _activeSessionMarkedComplete = true;
    if (countSkip) _activeSessionMarkedSkip = true;

    if (safeDelta <= 0 && !countComplete && !countSkip) return;
    final now = DateTime.now();
    final dateIso = ListeningAnalyticsCalculator.toIsoDate(now);
    try {
      await database.flushListeningSessionDelta(
        dateIso: dateIso,
        hour24: now.hour,
        song: song,
        listenedMs: safeDelta,
        completedCountDelta: countComplete ? 1 : 0,
        skipCountDelta: countSkip ? 1 : 0,
      );
      onStatsUpdated?.call();
    } catch (_) {}
  }

  void _stopListeningSessionTimer() {
    _sessionFlushTimer?.cancel();
    _sessionFlushTimer = null;
  }

  Duration get _currentPosition =>
      _useNativeEngine ? _nativePosition : (_player?.position ?? Duration.zero);

  void _bootstrap() {
    _initAudioSession();

    if (_useNativeEngine) {
      _subs.add(
        platformBridge.nativePositions.listen(
          (event) {
            final posMs = (event['positionMs'] as num?)?.toInt() ?? 0;
            _nativePosition = Duration(milliseconds: posMs);
            if (!_positionController.isClosed) {
              _positionController.add(_nativePosition);
            }
            final durMs = (event['durationMs'] as num?)?.toInt() ?? 0;
            if (durMs > 0 && durMs != _snapshot.durationMs) {
              _emitSnapshot(_snapshot.copyWith(durationMs: durMs));
              final current = mediaItem.value;
              if (current != null) {
                mediaItem.add(
                  current.copyWith(duration: Duration(milliseconds: durMs)),
                );
              }
            }
            final bass = (event['bass'] as num?)?.toDouble();
            final mid = (event['mid'] as num?)?.toDouble();
            final rms = (event['rms'] as num?)?.toDouble();
            final beat = (event['beat'] as num?)?.toDouble();
            if (bass != null && mid != null && rms != null) {
              VyraLiveAudioMeter.updateFromPcm(
                VyraAudioEnergySnapshot(
                  bassEnergy: bass.clamp(0.0, 1.0),
                  vocalMidEnergy: mid.clamp(0.0, 1.0),
                  overallRms: rms.clamp(0.0, 1.0),
                  beatPulse: (beat ?? 0.0).clamp(0.0, 1.0),
                ),
              );
            }
          },
          onError: (_, _) {},
        ),
      );

      _subs.add(
        platformBridge.nativePlaybackStates.listen(
          (event) {
            final songId = event['songId'] as String?;
            final activeId = _snapshot.currentSong?.id;
            // Ignore stale events from a previously cancelled song.
            if (songId != null &&
                songId.isNotEmpty &&
                activeId != null &&
                songId != activeId) {
              return;
            }
            final stateName = (event['state'] as String?) ?? 'idle';
            final playing = (event['playing'] as bool?) ?? false;
            final isBuffering = stateName == 'buffering';
            final durMs = (event['durationMs'] as num?)?.toInt() ?? 0;
            final err = event['error'] as String?;
            final posMs = (event['positionMs'] as num?)?.toInt() ??
                _nativePosition.inMilliseconds;
            _nativePosition = Duration(milliseconds: posMs);

            final procState = switch (stateName) {
              'buffering' => AudioProcessingState.buffering,
              'ready' => AudioProcessingState.ready,
              'completed' => AudioProcessingState.completed,
              'error' => AudioProcessingState.error,
              _ => AudioProcessingState.idle,
            };

            final nextDuration = durMs > 0 ? durMs : _snapshot.durationMs;
            final wasPlaying = _snapshot.isPlaying;
            if (_snapshot.isPlaying != playing ||
                _snapshot.isBuffering != isBuffering ||
                _snapshot.durationMs != nextDuration ||
                err != null) {
              _emitSnapshot(
                _snapshot.copyWith(
                  isPlaying: playing,
                  isBuffering: isBuffering,
                  durationMs: nextDuration,
                  errorMessage: err,
                  clearError: err == null,
                ),
              );
              _broadcastNativeMediaState(procState, playing);
              final activeSong = _snapshot.currentSong;
              if (playing && !wasPlaying && activeSong != null) {
                _startListeningSessionTracking(activeSong);
              } else if (!playing && wasPlaying) {
                unawaited(flushActiveListeningSession());
                _stopListeningSessionTimer();
              }
            }

            if (stateName == 'completed' && _snapshot.currentSong != null) {
              unawaited(_handleTrackCompleted());
            }
          },
          onError: (_, _) {},
        ),
      );
    } else if (_player != null) {
      final p = _player;
      _subs.add(
        p.positionStream.listen(
          (pos) {
            if (!_positionController.isClosed) {
              _positionController.add(pos);
            }
          },
          onError: (_, _) {},
        ),
      );

      _subs.add(
        p.playerStateStream.listen(
          (state) {
            final isBuffering =
                state.processingState == ProcessingState.loading ||
                    state.processingState == ProcessingState.buffering;
            final isPlaying = state.playing;
            final wasPlaying = _snapshot.isPlaying;

            if (_snapshot.isPlaying != isPlaying ||
                _snapshot.isBuffering != isBuffering) {
              _emitSnapshot(
                _snapshot.copyWith(
                  isPlaying: isPlaying,
                  isBuffering: isBuffering,
                ),
              );
              _broadcastMediaState(state);
              final activeSong = _snapshot.currentSong;
              if (isPlaying && !wasPlaying && activeSong != null) {
                _startListeningSessionTracking(activeSong);
              } else if (!isPlaying && wasPlaying) {
                unawaited(flushActiveListeningSession());
                _stopListeningSessionTimer();
              }
            }

            if (state.processingState == ProcessingState.completed) {
              unawaited(_handleTrackCompleted());
            }
          },
          onError: (_, _) {},
        ),
      );

      _subs.add(
        p.durationStream.listen(
          (dur) {
            final ms = dur?.inMilliseconds ?? 0;
            if (ms > 0 && ms != _snapshot.durationMs) {
              _emitSnapshot(_snapshot.copyWith(durationMs: ms));
              final current = mediaItem.value;
              if (current != null) {
                mediaItem.add(current.copyWith(duration: dur));
              }
            }
          },
          onError: (_, _) {},
        ),
      );

      _subs.add(
        p.androidAudioSessionIdStream.listen(
          (sessionId) {
            if (sessionId == null || sessionId <= 0) return;
            _sessionDebounce?.cancel();
            _sessionDebounce = Timer(const Duration(milliseconds: 120), () {
              unawaited(platformBridge.attachAudioEffects(sessionId));
            });
          },
          onError: (_, _) {},
        ),
      );
    }

    final settings = settingsRepo.loadSettings();
    _snapshot = _snapshot.copyWith(
      playbackSpeed: settings.playbackSpeed,
      playbackPitch: settings.playbackPitch,
    );
  }

  Future<void> _initAudioSession() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());

      _subs.add(
        session.becomingNoisyEventStream.listen(
          (_) {
            if (_snapshot.isPlaying) {
              unawaited(pause());
            }
          },
          onError: (_, _) {},
        ),
      );

      _subs.add(
        session.interruptionEventStream.listen(
          (event) {
            if (event.begin) {
              switch (event.type) {
                case AudioInterruptionType.duck:
                  if (_useNativeEngine) {
                    unawaited(platformBridge.nativeSetVolume(0.35));
                  } else {
                    unawaited(_player?.setVolume(0.35));
                  }
                case AudioInterruptionType.pause:
                case AudioInterruptionType.unknown:
                  _resumeAfterFocusGain = _snapshot.isPlaying;
                  unawaited(pause());
              }
            } else {
              switch (event.type) {
                case AudioInterruptionType.duck:
                  if (_useNativeEngine) {
                    unawaited(platformBridge.nativeSetVolume(1.0));
                  } else {
                    unawaited(_player?.setVolume(1.0));
                  }
                case AudioInterruptionType.pause:
                  if (_resumeAfterFocusGain) {
                    _resumeAfterFocusGain = false;
                    unawaited(play());
                  }
                case AudioInterruptionType.unknown:
                  _resumeAfterFocusGain = false;
              }
            }
          },
          onError: (_, _) {},
        ),
      );
    } catch (_) {
      // Safe fallback in headless/test environments.
    }
  }

  // ---------------------------------------------------------------------------
  // Live Metadata Sync (after Edit Tags / Change Genre)
  // ---------------------------------------------------------------------------

  void updateSongMetadata(Song updated) {
    final nextQueue = _snapshot.queue
        .map((s) => s.id == updated.id ? updated : s)
        .toList(growable: false);
    final isCurrent = _snapshot.currentSong?.id == updated.id;
    _emitSnapshot(
      _snapshot.copyWith(
        queue: nextQueue,
        currentSong: isCurrent ? updated : _snapshot.currentSong,
      ),
    );
    _syncSystemQueue(nextQueue);
    if (isCurrent) {
      final curItem = mediaItem.value;
      mediaItem.add(
        _songToMediaItem(updated, artUri: curItem?.artUri),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Queue Restoration
  // ---------------------------------------------------------------------------

  Future<void> restoreLastQueue(List<Song> librarySongs) async {
    if (librarySongs.isEmpty) return;
    final saved = settingsRepo.loadLastPlaybackSnapshot();
    if (saved.queueIds.isEmpty) return;

    final byId = {for (final s in librarySongs) s.id: s};
    final restored = saved.queueIds
        .map((id) => byId[id])
        .whereType<Song>()
        .toList(growable: false);
    if (restored.isEmpty) return;

    final activeIdx = saved.songId != null
        ? restored.indexWhere((s) => s.id == saved.songId)
        : 0;
    final safeIdx = activeIdx >= 0 ? activeIdx : 0;
    final activeSong = restored[safeIdx];

    _emitSnapshot(
      _snapshot.copyWith(
        queue: restored,
        currentIndex: safeIdx,
        currentSong: activeSong,
        durationMs: activeSong.durationMs,
        clearError: true,
      ),
    );
    _syncSystemQueue(restored);
    await _prepareSong(
      activeSong,
      initialPosition: Duration(milliseconds: saved.positionMs),
      autoPlay: false,
    );
  }

  // ---------------------------------------------------------------------------
  // Playback Controls (strictly serialized via _switchGeneration)
  // ---------------------------------------------------------------------------

  Future<void> playQueue(
    List<Song> songs, {
    int startIndex = 0,
    bool autoPlay = true,
  }) async {
    if (songs.isEmpty) {
      await stopAndClear();
      return;
    }
    final safeIdx = startIndex.clamp(0, songs.length - 1);
    final activeSong = songs[safeIdx];
    final prevSong = _activeSessionSong;
    if (prevSong != null && prevSong.id != activeSong.id) {
      await flushActiveListeningSession(
        isEarlySkip: _shouldCountAsEarlySkip(prevSong),
      );
    }
    final gen = ++_switchGeneration;

    _emitSnapshot(
      _snapshot.copyWith(
        queue: List<Song>.unmodifiable(songs),
        currentIndex: safeIdx,
        currentSong: activeSong,
        durationMs: activeSong.durationMs,
        isPlaying: autoPlay,
        clearError: true,
      ),
    );
    _syncSystemQueue(songs);
    unawaited(_persistQueueSnapshot(activeSong.id, 0, songs));
    await _prepareSong(activeSong, autoPlay: autoPlay, generation: gen);
  }

  Future<void> playAtIndex(int index, {bool autoPlay = true}) async {
    if (index < 0 || index >= _snapshot.queue.length) return;
    final song = _snapshot.queue[index];
    final prevSong = _activeSessionSong;
    if (prevSong != null && prevSong.id != song.id) {
      await flushActiveListeningSession(
        isEarlySkip: _shouldCountAsEarlySkip(prevSong),
      );
    }
    final gen = ++_switchGeneration;
    _emitSnapshot(
      _snapshot.copyWith(
        currentIndex: index,
        currentSong: song,
        durationMs: song.durationMs,
        isPlaying: autoPlay,
        clearError: true,
      ),
    );
    unawaited(_persistQueueSnapshot(song.id, 0, _snapshot.queue));
    await _prepareSong(song, autoPlay: autoPlay, generation: gen);
  }

  Future<void> addToQueue(Song song) async {
    final next = QueueMutator.enqueue(
      _snapshot.queue,
      _snapshot.currentIndex,
      song,
    );
    final wasEmpty = _snapshot.queue.isEmpty;
    _emitSnapshot(
      _snapshot.copyWith(
        queue: next.queue,
        currentIndex: next.currentIndex,
        currentSong: next.currentSong,
      ),
    );
    _syncSystemQueue(next.queue);
    await _persistQueueSnapshot(
      next.currentSong?.id,
      _currentPosition.inMilliseconds,
      next.queue,
    );
    if (wasEmpty && next.currentSong != null) {
      await _prepareSong(next.currentSong!, autoPlay: false);
    }
  }

  Future<void> playNext(Song song) async {
    final next = QueueMutator.playNext(
      _snapshot.queue,
      _snapshot.currentIndex,
      song,
    );
    final wasEmpty = _snapshot.queue.isEmpty;
    _emitSnapshot(
      _snapshot.copyWith(
        queue: next.queue,
        currentIndex: next.currentIndex,
        currentSong: next.currentSong,
      ),
    );
    _syncSystemQueue(next.queue);
    await _persistQueueSnapshot(
      next.currentSong?.id,
      _currentPosition.inMilliseconds,
      next.queue,
    );
    if (wasEmpty && next.currentSong != null) {
      await _prepareSong(next.currentSong!, autoPlay: false);
    }
  }

  Future<void> reorderQueue(int fromIndex, int toIndex) async {
    final next = QueueMutator.moveItem(
      _snapshot.queue,
      _snapshot.currentIndex,
      fromIndex,
      toIndex,
    );
    _emitSnapshot(
      _snapshot.copyWith(
        queue: next.queue,
        currentIndex: next.currentIndex,
        currentSong: next.currentSong,
      ),
    );
    _syncSystemQueue(next.queue);
    await _persistQueueSnapshot(
      next.currentSong?.id,
      _currentPosition.inMilliseconds,
      next.queue,
    );
  }

  Future<void> removeBySongId(String songId) async {
    final prevActiveId = _snapshot.currentSong?.id;
    final wasPlaying = _snapshot.isPlaying;
    final next = QueueMutator.removeBySongId(
      _snapshot.queue,
      _snapshot.currentIndex,
      songId,
    );

    if (next.isEmpty) {
      await stopAndClear();
      return;
    }

    final activeChanged = prevActiveId == songId;
    final gen = activeChanged ? ++_switchGeneration : _switchGeneration;
    _emitSnapshot(
      _snapshot.copyWith(
        queue: next.queue,
        currentIndex: next.currentIndex,
        currentSong: next.currentSong,
        durationMs: activeChanged
            ? (next.currentSong?.durationMs ?? 0)
            : _snapshot.durationMs,
        clearError: true,
      ),
    );
    _syncSystemQueue(next.queue);
    unawaited(
      _persistQueueSnapshot(
        next.currentSong?.id,
        activeChanged ? 0 : _currentPosition.inMilliseconds,
        next.queue,
      ),
    );

    if (activeChanged && next.currentSong != null) {
      await _prepareSong(next.currentSong!, autoPlay: wasPlaying, generation: gen);
    }
  }

  Future<void> toggleShuffle() async {
    _emitSnapshot(
      _snapshot.copyWith(isShuffleEnabled: !_snapshot.isShuffleEnabled),
    );
    _refreshNotificationControls();
  }

  Future<void> setShuffleEnabled(bool enabled) async {
    if (_snapshot.isShuffleEnabled == enabled) return;
    _emitSnapshot(_snapshot.copyWith(isShuffleEnabled: enabled));
    _refreshNotificationControls();
  }

  Future<void> cycleRepeatMode() async {
    final next = switch (_snapshot.repeatMode) {
      VyraRepeatMode.off => VyraRepeatMode.all,
      VyraRepeatMode.all => VyraRepeatMode.one,
      VyraRepeatMode.one => VyraRepeatMode.off,
    };
    _emitSnapshot(_snapshot.copyWith(repeatMode: next));
    _refreshNotificationControls();
  }

  @override
  Future<dynamic> customAction(String name, [Map<String, dynamic>? extras]) async {
    switch (name) {
      case kVyraNotifActionShuffle:
        await toggleShuffle();
      case kVyraNotifActionRepeat:
        await cycleRepeatMode();
    }
    return null;
  }

  Future<void> setPlaybackSpeed(double speed) async {
    final clamped = speed.clamp(0.5, 2.5);
    if (_useNativeEngine) {
      await platformBridge.nativeSetSpeed(clamped);
    } else {
      try {
        await _player?.setSpeed(clamped);
      } catch (_) {}
    }
    _emitSnapshot(_snapshot.copyWith(playbackSpeed: clamped));
  }

  Future<void> setPlaybackPitch(double pitch) async {
    final clamped = pitch.clamp(0.5, 2.0);
    if (_useNativeEngine) {
      await platformBridge.nativeSetPitch(clamped);
    } else {
      try {
        await _player?.setPitch(clamped);
      } catch (_) {}
    }
    _emitSnapshot(_snapshot.copyWith(playbackPitch: clamped));
  }

  @override
  Future<void> play() async {
    if (_snapshot.currentSong == null && _snapshot.queue.isNotEmpty) {
      await playAtIndex(0, autoPlay: true);
      return;
    }
    try {
      if (_useNativeEngine) {
        await platformBridge.nativePlay();
      } else {
        await _player?.play();
      }
      _emitSnapshot(_snapshot.copyWith(isPlaying: true, clearError: true));
      final cur = _snapshot.currentSong;
      if (cur != null) _startListeningSessionTracking(cur);
    } catch (e) {
      _emitSnapshot(_snapshot.copyWith(errorMessage: e.toString()));
    }
  }

  @override
  Future<void> pause() async {
    await flushActiveListeningSession();
    _stopListeningSessionTimer();
    try {
      if (_useNativeEngine) {
        await platformBridge.nativePause();
      } else {
        await _player?.pause();
      }
    } catch (_) {}
    _emitSnapshot(_snapshot.copyWith(isPlaying: false));
    unawaited(
      _persistQueueSnapshot(
        _snapshot.currentSong?.id,
        _currentPosition.inMilliseconds,
        _snapshot.queue,
      ),
    );
  }

  @override
  Future<void> seek(Duration position) async {
    _nativePosition = position;
    try {
      if (_useNativeEngine) {
        await platformBridge.nativeSeek(position.inMilliseconds);
      } else {
        await _player?.seek(position);
      }
    } catch (_) {}
    if (!_positionController.isClosed) {
      _positionController.add(position);
    }
  }

  @override
  Future<void> skipToNext() async {
    if (_snapshot.queue.isEmpty) return;
    final prevSong = _activeSessionSong;
    if (_shouldCountAsEarlySkip(prevSong)) {
      await flushActiveListeningSession(isEarlySkip: true);
    }
    if (_snapshot.isShuffleEnabled && _snapshot.queue.length > 1) {
      final candidates = List<int>.generate(_snapshot.queue.length, (i) => i)
        ..remove(_snapshot.currentIndex);
      candidates.shuffle();
      await playAtIndex(candidates.first, autoPlay: true);
      return;
    }
    final nextIdx = _snapshot.currentIndex + 1;
    if (nextIdx < _snapshot.queue.length) {
      await playAtIndex(nextIdx, autoPlay: true);
    } else if (_snapshot.repeatMode == VyraRepeatMode.all) {
      await playAtIndex(0, autoPlay: true);
    } else {
      await pause();
      await seek(Duration.zero);
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (_snapshot.queue.isEmpty) return;
    if (_currentPosition.inMilliseconds > 3000) {
      await seek(Duration.zero);
      return;
    }
    final prevIdx = _snapshot.currentIndex - 1;
    if (prevIdx >= 0) {
      await playAtIndex(prevIdx, autoPlay: true);
    } else if (_snapshot.repeatMode == VyraRepeatMode.all) {
      await playAtIndex(_snapshot.queue.length - 1, autoPlay: true);
    } else {
      await seek(Duration.zero);
    }
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    await playAtIndex(index, autoPlay: true);
  }

  @override
  Future<void> stop() async {
    await pause();
    await super.stop();
  }

  /// Cleanly flushes active listening stats, stops playback, cancels the
  /// Android media notification, and clears `currentSong` (used by Mini-Player
  /// swipe-down dismiss!).
  Future<void> stopAndDismissSession() async {
    await flushActiveListeningSession();
    _stopListeningSessionTimer();
    _activeSessionSong = null;
    _activeSessionCountedPlay = false;
    await stopAndClear();
    try {
      playbackState.add(
        playbackState.value.copyWith(
          processingState: AudioProcessingState.idle,
          playing: false,
          controls: const [],
        ),
      );
      await super.stop();
    } catch (_) {}
  }

  Future<void> stopAndClear() async {
    ++_switchGeneration;
    _stopListeningSessionTimer();
    try {
      if (_useNativeEngine) {
        await platformBridge.nativeStop();
      } else {
        await _player?.stop();
      }
    } catch (_) {}
    mediaItem.add(null);
    queue.add(const []);
    _nativePosition = Duration.zero;
    if (!_positionController.isClosed) {
      _positionController.add(Duration.zero);
    }
    _emitSnapshot(
      _snapshot.copyWith(
        clearCurrentSong: true,
        queue: const [],
        currentIndex: -1,
        isPlaying: false,
        isBuffering: false,
        durationMs: 0,
        clearError: true,
      ),
    );
    await settingsRepo.saveLastPlaybackSnapshot(const LastPlaybackSnapshot());
  }

  // ---------------------------------------------------------------------------
  // Internal Helpers
  // ---------------------------------------------------------------------------

  Future<void> _handleTrackCompleted() async {
    await flushActiveListeningSession(isCompleted: true);
    _activeSessionCountedPlay = false;
    _activeSessionMarkedComplete = false;
    _activeSessionMarkedSkip = false;
    if (_snapshot.repeatMode == VyraRepeatMode.one) {
      await seek(Duration.zero);
      await play();
      return;
    }
    await skipToNext();
  }

  Future<void> _prepareSong(
    Song song, {
    Duration initialPosition = Duration.zero,
    bool autoPlay = true,
    int? generation,
  }) async {
    final gen = generation ?? ++_switchGeneration;
    _nativePosition = initialPosition;
    if (!_positionController.isClosed) {
      _positionController.add(initialPosition);
    }
    VyraLiveAudioMeter.setEnvelope(null);

    try {
      final hasContentUri = song.contentUri.startsWith('content://');
      final hasValidFile =
          song.filePath.isNotEmpty && File(song.filePath).existsSync();
      if (!hasContentUri && !hasValidFile && !song.playbackSource.startsWith('content://')) {
        if (gen == _switchGeneration) {
          _emitSnapshot(
            _snapshot.copyWith(
              isPlaying: false,
              isBuffering: false,
              errorMessage: 'Audio file not found for "${song.title}"',
            ),
          );
        }
        return;
      }

      if (_useNativeEngine) {
        final safeSource = hasContentUri ? song.contentUri : song.filePath;
        await platformBridge.nativePrepare(
          songId: song.id,
          source: safeSource,
          initialPositionMs: initialPosition.inMilliseconds,
          autoPlay: autoPlay,
          speed: _snapshot.playbackSpeed,
          pitch: _snapshot.playbackPitch,
        );
        if (gen != _switchGeneration) return;
      } else if (_player != null) {
        final p = _player;
        try {
          if (hasContentUri) {
            await p.setAudioSource(
              AudioSource.uri(Uri.parse(song.contentUri)),
              initialPosition: initialPosition,
            );
          } else if (hasValidFile) {
            await p.setAudioSource(
              AudioSource.file(song.filePath),
              initialPosition: initialPosition,
            );
          } else {
            await p.setFilePath(
              song.playbackSource,
              initialPosition: initialPosition,
            );
          }
        } on PlayerInterruptedException {
          return;
        }
        if (gen != _switchGeneration) return;

        if (_snapshot.playbackSpeed != 1.0) {
          await p.setSpeed(_snapshot.playbackSpeed);
        }
        if (_snapshot.playbackPitch != 1.0) {
          await p.setPitch(_snapshot.playbackPitch);
        }
        if (autoPlay && gen == _switchGeneration) {
          await p.play();
        }
      }

      if (gen != _switchGeneration) return;

      // 1. Immediately clear previous artwork on MediaSessionCompat (`artUri: null`).
      try {
        mediaItem.add(_songToMediaItem(song));
      } catch (_) {}

      // 2. Asynchronously attach THIS song's real embedded cover (`artwork_cache_v2/`)
      //    via `file://` URI so `audio_service` safely loads it into `METADATA_KEY_ALBUM_ART`,
      //    `METADATA_KEY_DISPLAY_ICON`, and `largeIcon` (Android 13–16 / One UI dynamic blend!).
      unawaited(_syncNotificationArtworkForSong(song, gen));

      if (autoPlay) {
        unawaited(
          database.recordRecentPlay(song.id).catchError((_) {}),
        );
        unawaited(
          database.recordHourlyPlay(DateTime.now().hour).catchError((_) {}),
        );
        _startListeningSessionTracking(song);
      }

      // Drive pure-Dart multi-harmonic wave energy directly — ZERO native MediaCodec decoding!
      VyraLiveAudioMeter.setPlayingSong(song.id);
    } on PlayerInterruptedException {
      // Expected on rapid sequential track switches.
    } catch (e) {
      if (gen != _switchGeneration) return;
      _emitSnapshot(
        _snapshot.copyWith(
          isPlaying: false,
          isBuffering: false,
          errorMessage: 'Unable to play "${song.title}": $e',
        ),
      );
    }
  }

  MediaItem _songToMediaItem(Song song, {Uri? artUri}) => MediaItem(
        id: song.id,
        title: song.title,
        artist: song.artist,
        album: song.album,
        duration: song.durationMs > 0
            ? Duration(milliseconds: song.durationMs)
            : null,
        artUri: artUri,
      );

  void _syncSystemQueue(List<Song> songs) {
    queue.add(songs.map(_songToMediaItem).toList(growable: false));
  }

  Future<void> _syncNotificationArtworkForSong(Song song, int gen) async {
    try {
      final path = await platformBridge.getArtworkFile(
        songId: song.id,
        albumId: song.albumId,
        albumName: song.album,
        sizePx: 320,
        contentUri: song.contentUri,
        filePath: song.filePath,
        fileSize: song.sizeBytes,
        dateModified: song.dateModified,
        isAlbumEntity: false,
      );
      if (gen != _switchGeneration || _snapshot.currentSong?.id != song.id) {
        return;
      }
      final trimmed = path?.trim() ?? '';
      if (trimmed.isEmpty || !File(trimmed).existsSync()) {
        // Strictly keep artwork cleared when the song has no embedded cover.
        mediaItem.add(_songToMediaItem(song));
        return;
      }
      mediaItem.add(_songToMediaItem(song, artUri: Uri.file(trimmed)));
    } catch (_) {
      // Never crash or leak stale artwork.
    }
  }

  /// Builds the 5-slot notification control list:
  /// `[Shuffle (CustomAction Left), Previous, Play/Pause, Next, Repeat (CustomAction Right)]`.
  static List<MediaControl> buildMediaControls({
    required bool playing,
    required bool shuffleEnabled,
    required VyraRepeatMode repeatMode,
  }) {
    final shuffleIcon = shuffleEnabled
        ? 'drawable/ic_notif_shuffle_on'
        : 'drawable/ic_notif_shuffle';
    final repeatIcon = switch (repeatMode) {
      VyraRepeatMode.off => 'drawable/ic_notif_repeat',
      VyraRepeatMode.all => 'drawable/ic_notif_repeat_all',
      VyraRepeatMode.one => 'drawable/ic_notif_repeat_one',
    };
    final repeatLabel = switch (repeatMode) {
      VyraRepeatMode.off => 'Repeat Off',
      VyraRepeatMode.all => 'Repeat All',
      VyraRepeatMode.one => 'Repeat One',
    };
    return [
      MediaControl.custom(
        androidIcon: shuffleIcon,
        label: shuffleEnabled ? 'Shuffle On' : 'Shuffle Off',
        name: kVyraNotifActionShuffle,
      ),
      MediaControl.skipToPrevious,
      if (playing) MediaControl.pause else MediaControl.play,
      MediaControl.skipToNext,
      MediaControl.custom(
        androidIcon: repeatIcon,
        label: repeatLabel,
        name: kVyraNotifActionRepeat,
      ),
    ];
  }

  AudioServiceRepeatMode get _audioServiceRepeatMode =>
      switch (_snapshot.repeatMode) {
        VyraRepeatMode.off => AudioServiceRepeatMode.none,
        VyraRepeatMode.all => AudioServiceRepeatMode.all,
        VyraRepeatMode.one => AudioServiceRepeatMode.one,
      };

  AudioServiceShuffleMode get _audioServiceShuffleMode =>
      _snapshot.isShuffleEnabled
          ? AudioServiceShuffleMode.all
          : AudioServiceShuffleMode.none;

  void _refreshNotificationControls() {
    if (_snapshot.currentSong == null) return;
    if (_useNativeEngine) {
      _broadcastNativeMediaState(
        playbackState.value.processingState,
        _snapshot.isPlaying,
      );
    } else if (_player != null) {
      _broadcastMediaState(_player.playerState);
    }
  }

  void _broadcastNativeMediaState(AudioProcessingState procState, bool playing) {
    playbackState.add(
      playbackState.value.copyWith(
        controls: buildMediaControls(
          playing: playing,
          shuffleEnabled: _snapshot.isShuffleEnabled,
          repeatMode: _snapshot.repeatMode,
        ),
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
          MediaAction.play,
          MediaAction.pause,
          MediaAction.setShuffleMode,
          MediaAction.setRepeatMode,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: procState,
        playing: playing,
        shuffleMode: _audioServiceShuffleMode,
        repeatMode: _audioServiceRepeatMode,
        updatePosition: _nativePosition,
        speed: _snapshot.playbackSpeed,
        queueIndex: _snapshot.currentIndex >= 0 ? _snapshot.currentIndex : null,
      ),
    );
  }

  void _broadcastMediaState(PlayerState state) {
    final p = _player;
    final processingState = switch (state.processingState) {
      ProcessingState.idle => AudioProcessingState.idle,
      ProcessingState.loading => AudioProcessingState.loading,
      ProcessingState.buffering => AudioProcessingState.buffering,
      ProcessingState.ready => AudioProcessingState.ready,
      ProcessingState.completed => AudioProcessingState.completed,
    };
    playbackState.add(
      playbackState.value.copyWith(
        controls: buildMediaControls(
          playing: state.playing,
          shuffleEnabled: _snapshot.isShuffleEnabled,
          repeatMode: _snapshot.repeatMode,
        ),
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
          MediaAction.play,
          MediaAction.pause,
          MediaAction.setShuffleMode,
          MediaAction.setRepeatMode,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: processingState,
        playing: state.playing,
        shuffleMode: _audioServiceShuffleMode,
        repeatMode: _audioServiceRepeatMode,
        updatePosition: p?.position ?? Duration.zero,
        bufferedPosition: p?.bufferedPosition ?? Duration.zero,
        speed: p?.speed ?? 1.0,
        queueIndex: _snapshot.currentIndex >= 0 ? _snapshot.currentIndex : null,
      ),
    );
  }

  Future<void> _persistQueueSnapshot(
    String? songId,
    int positionMs,
    List<Song> songs,
  ) async {
    await settingsRepo.saveLastPlaybackSnapshot(
      LastPlaybackSnapshot(
        songId: songId,
        positionMs: positionMs,
        queueIds: songs.map((s) => s.id).toList(growable: false),
      ),
    );
  }

  void _emitSnapshot(VyraPlaybackSnapshot next) {
    _snapshot = next;
    if (!_snapshotController.isClosed) {
      _snapshotController.add(next);
    }
  }

  Future<void> disposeHandler() async {
    _sessionDebounce?.cancel();
    _stopListeningSessionTimer();
    await flushActiveListeningSession();
    for (final sub in _subs) {
      await sub.cancel();
    }
    _subs.clear();
    await _snapshotController.close();
    await _positionController.close();
    await _player?.dispose();
  }
}
