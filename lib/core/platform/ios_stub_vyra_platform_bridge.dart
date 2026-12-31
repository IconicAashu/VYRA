import 'package:flutter/services.dart';

import '../models/models.dart';
import 'vyra_platform_bridge.dart';

/// Clean stub for iOS / non-Android platforms so the app architecture stays
/// 100% platform-decoupled and ready for Swift/AVFoundation/MPMediaLibrary hooks.
class StubVyraPlatformBridge implements VyraPlatformBridge {
  const StubVyraPlatformBridge();

  @override
  Future<bool> hasAudioPermission() async => false;

  @override
  Future<List<Song>> scanLocalAudio({
    int minDurationSec = 15,
    bool skipRecordings = true,
    List<String> excludedFolders = const [],
  }) async =>
      const [];

  @override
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
  }) async =>
      null;

  @override
  Future<ArtworkPalette?> extractPalette({
    required String albumId,
    String songId = '',
    String albumName = '',
    String contentUri = '',
    String filePath = '',
    int fileSize = 0,
    int dateModified = 0,
    bool isAlbumEntity = false,
  }) async =>
      null;

  @override
  Future<DeleteSongResult> deleteSong(Song song) async =>
      const DeleteSongResult(
        status: DeleteSongStatus.failed,
        errorMessage: 'Local file deletion is not implemented on this platform.',
      );

  @override
  Future<EmbeddedLyricsResult?> extractEmbeddedLyrics(String filePath) async =>
      null;

  @override
  Future<void> triggerHaptic({
    String type = 'click',
    bool enabled = true,
  }) async {
    if (!enabled) return;
    if (type == 'tick') {
      await HapticFeedback.selectionClick();
    } else {
      await HapticFeedback.lightImpact();
    }
  }

  @override
  Future<bool> setAppIcon(VyraAppIconOption icon) async => false;

  @override
  Future<VyraAppIconOption> getAppIcon() async => VyraAppIconOption.red;

  @override
  Future<int> getDeviceSdkInt() async => 0;

  @override
  Future<double> getSystemMusicVolume() async => 0.7;

  @override
  Future<void> setSystemMusicVolume(double volume) async {}

  @override
  Stream<double> get systemVolumeChanges => const Stream<double>.empty();

  @override
  Future<String?> transliterateToLatin(String text) async => null;

  @override
  Future<bool> openOutputDevicePicker() async => false;

  @override
  Future<bool> openBluetoothSettings() async => false;

  @override
  Future<bool> attachAudioEffects(int sessionId) async => false;

  @override
  Future<void> applyAudioEffects(Map<String, Object?> params) async {}

  @override
  Future<Map<String, Object?>?> get8dSpatialState() async => null;

  @override
  Future<Map<String, Object?>?> extractAudioEnergyEnvelope({
    required String songId,
    required String source,
  }) async =>
      null;

  @override
  Future<String?> pickJsonBackupFile() async => null;

  @override
  Future<Map<String, Object?>> exportBackupWithPicker({
    required String tempFilePath,
    required String suggestedFileName,
  }) async =>
      const {'status': 'cancelled'};

  @override
  Future<Map<String, Object?>> importBackupWithPicker() async =>
      const {'status': 'cancelled'};

  @override
  Future<Map<String, Object?>> saveImageToGallery({
    required List<int> bytes,
    required String fileName,
  }) async =>
      const {
        'status': 'error',
        'message': 'Gallery saving is not supported on this platform.',
      };

  @override
  Future<String> setAsRingtone({
    required Song song,
    required String kind,
  }) async =>
      'failed';

  @override
  Future<String?> pickImageFile({String prefix = 'custom'}) async => null;

  @override
  Future<String?> pickLrcFile() async => null;

  @override
  Future<String?> pickVideoFile() async => null;

  @override
  Future<List<Map<String, Object?>>> getAudioOutputDevices() async => const [
        {
          'id': -1,
          'name': 'This phone',
          'type': 'speaker',
          'isActive': true,
        },
      ];

  @override
  Future<bool> selectAudioOutputDevice(int deviceId) async => false;

  @override
  bool get supportsNativeAudioEngine => false;

  @override
  Stream<Map<String, Object?>> get nativePlaybackStates =>
      const Stream<Map<String, Object?>>.empty();

  @override
  Stream<Map<String, Object?>> get nativePositions =>
      const Stream<Map<String, Object?>>.empty();

  @override
  Future<void> nativePrepare({
    required String songId,
    required String source,
    int initialPositionMs = 0,
    bool autoPlay = true,
    double speed = 1.0,
    double pitch = 1.0,
  }) async {}

  @override
  Future<void> nativePlay() async {}

  @override
  Future<void> nativePause() async {}

  @override
  Future<void> nativeStop() async {}

  @override
  Future<void> nativeSeek(int positionMs) async {}

  @override
  Future<void> nativeSetSpeed(double speed) async {}

  @override
  Future<void> nativeSetPitch(double pitch) async {}

  @override
  Future<void> nativeSetVolume(double volume) async {}

  @override
  Future<String?> getLastCrashLog() async => null;

  @override
  Future<void> clearLastCrashLog() async {}

  @override
  Future<void> appendCrashLog(String text) async {}

  @override
  Future<void> updateHomeWidget(Map<String, Object?> payload) async {}

  @override
  Future<Map<String, String>?> consumePendingWidgetCommand() async => null;

  @override
  Stream<Map<String, String>> get widgetCommands =>
      const Stream<Map<String, String>>.empty();
}
