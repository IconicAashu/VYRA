import '../models/models.dart';

/// Abstract platform contract so future iOS implementations plug in seamlessly
/// without modifying any UI, Riverpod, or business-logic code.
abstract interface class VyraPlatformBridge {
  Future<bool> hasAudioPermission();

  Future<List<Song>> scanLocalAudio({
    int minDurationSec = 15,
    bool skipRecordings = true,
    List<String> excludedFolders = const [],
  });

  /// Returns absolute path to a disk-cached, memory-bounded JPEG cover image.
  /// Individual songs (`isAlbumEntity: false`) strictly extract embedded artwork
  /// per song file and NEVER fall back to shared `album_id` / folder art.
  Future<String?> getArtworkFile({
    required String albumId,
    int sizePx = 256,
    String songId = '',
    String albumName = '',
    String contentUri = '',
    String filePath = '',
    int fileSize = 0,
    int dateModified = 0,
    bool isAlbumEntity = false,
  });

  /// Lightweight native artwork color palette extraction (zero jank).
  Future<ArtworkPalette?> extractPalette({
    required String albumId,
    String songId = '',
    String albumName = '',
    String contentUri = '',
    String filePath = '',
    int fileSize = 0,
    int dateModified = 0,
    bool isAlbumEntity = false,
  });

  Future<DeleteSongResult> deleteSong(Song song);

  Future<EmbeddedLyricsResult?> extractEmbeddedLyrics(String filePath);

  Future<void> triggerHaptic({
    String type = 'click',
    bool enabled = true,
  });

  Future<bool> setAppIcon(VyraAppIconOption icon);

  Future<VyraAppIconOption> getAppIcon();

  Future<int> getDeviceSdkInt();

  /// System music volume normalized `0.0..1.0`.
  Future<double> getSystemMusicVolume();

  Future<void> setSystemMusicVolume(double volume);

  /// Emits normalized volume changes from hardware buttons.
  Stream<double> get systemVolumeChanges;

  /// Offline ICU transliteration to Latin script (returns null if unavailable).
  Future<String?> transliterateToLatin(String text);

  /// Opens the OS media output switcher dialog/panel.
  Future<bool> openOutputDevicePicker();

  /// Opens Android Bluetooth settings cleanly as a fallback.
  Future<bool> openBluetoothSettings();

  /// Attaches native Android AudioFX effects to the ExoPlayer audio session ID.
  Future<bool> attachAudioEffects(int sessionId);

  /// Applies equalizer & sound-effect parameters to native AudioFX.
  Future<void> applyAudioEffects(Map<String, Object?> params);

  /// Reads lightweight lock-free 8D spatial audio telemetry from the native DSP thread.
  Future<Map<String, Object?>?> get8dSpatialState();

  /// Decodes lightweight beat-synced PCM energy bins off the main thread.
  Future<Map<String, Object?>?> extractAudioEnergyEnvelope({
    required String songId,
    required String source,
  });

  /// Opens native document picker to select a JSON backup file and returns its UTF-8 text.
  Future<String?> pickJsonBackupFile();

  /// Opens native Save-As picker (`ACTION_CREATE_DOCUMENT`) and streams [tempFilePath]
  /// to the chosen URI. Returns `{status: 'saved'|'cancelled'|'error', fileName?, message?}`.
  Future<Map<String, Object?>> exportBackupWithPicker({
    required String tempFilePath,
    required String suggestedFileName,
  });

  /// Opens native file picker (`ACTION_OPEN_DOCUMENT`) for a backup JSON file,
  /// copies it into cacheDir, and returns `{status: 'picked'|'cancelled'|'error', filePath?, fileName?, message?}`.
  Future<Map<String, Object?>> importBackupWithPicker();

  /// Saves PNG image bytes directly into `Pictures/VYRA` via Android MediaStore
  /// (API 29+ Scoped Storage with `IS_PENDING`, no `WRITE_EXTERNAL_STORAGE` needed).
  /// Returns `{status: 'saved'|'error', path?, message?}`.
  Future<Map<String, Object?>> saveImageToGallery({
    required List<int> bytes,
    required String fileName,
  });

  /// Sets a song as default ringtone / notification / alarm via Android RingtoneManager.
  /// Returns `'ok'`, `'permission_required'`, or `'failed'`.
  Future<String> setAsRingtone({
    required Song song,
    required String kind,
  });

  /// Opens native document picker for an image (`image/*`), copies it into
  /// persistent app internal storage, and returns the local file path (or null).
  Future<String?> pickImageFile({String prefix = 'custom'});

  /// Opens native document picker for an `.lrc` / text lyrics file and returns UTF-8 content.
  Future<String?> pickLrcFile();

  /// Opens native document picker for a looping canvas video (`video/*`) and returns local path.
  Future<String?> pickVideoFile();

  /// Lists connected audio output devices (`bluetooth`, `wired`, and `speaker`).
  Future<List<Map<String, Object?>>> getAudioOutputDevices();

  /// Selects an output device or opens the OS media output switcher.
  Future<bool> selectAudioOutputDevice(int deviceId);

  /// True on Android where our in-app Media3 + PCM DSP engine is active.
  bool get supportsNativeAudioEngine;

  Stream<Map<String, Object?>> get nativePlaybackStates;

  Stream<Map<String, Object?>> get nativePositions;

  Future<void> nativePrepare({
    required String songId,
    required String source,
    int initialPositionMs = 0,
    bool autoPlay = true,
    double speed = 1.0,
    double pitch = 1.0,
  });

  Future<void> nativePlay();
  Future<void> nativePause();
  Future<void> nativeStop();
  Future<void> nativeSeek(int positionMs);
  Future<void> nativeSetSpeed(double speed);
  Future<void> nativeSetPitch(double pitch);
  Future<void> nativeSetVolume(double volume);

  Future<String?> getLastCrashLog();
  Future<void> clearLastCrashLog();
  Future<void> appendCrashLog(String text);

  /// Pushes the latest playback & quick-shelf snapshot to Android home-screen widgets.
  Future<void> updateHomeWidget(Map<String, Object?> payload);

  /// Reads and clears any pending widget action launched while Flutter was cold.
  Future<Map<String, String>?> consumePendingWidgetCommand();

  /// Emits widget transport / favorite / quick-track / open-player commands.
  Stream<Map<String, String>> get widgetCommands;
}
