import 'dart:async';

import 'package:flutter/services.dart';

import '../models/models.dart';
import 'vyra_platform_bridge.dart';

class AndroidVyraPlatformBridge implements VyraPlatformBridge {
  AndroidVyraPlatformBridge({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName) {
    _channel.setMethodCallHandler(_handleNativeCallback);
  }

  static const String channelName = 'com.vyra.music/native';
  final MethodChannel _channel;
  final StreamController<double> _volumeController =
      StreamController<double>.broadcast();
  final StreamController<Map<String, Object?>> _nativeStateController =
      StreamController<Map<String, Object?>>.broadcast();
  final StreamController<Map<String, Object?>> _nativePosController =
      StreamController<Map<String, Object?>>.broadcast();
  final StreamController<Map<String, String>> _widgetCommandController =
      StreamController<Map<String, String>>.broadcast();

  Future<void> _handleNativeCallback(MethodCall call) async {
    switch (call.method) {
      case 'onVolumeChanged':
        final raw = call.arguments;
        if (raw is num) {
          _volumeController.add(raw.toDouble().clamp(0.0, 1.0));
        }
      case 'onNativePlaybackState':
        if (call.arguments is Map) {
          _nativeStateController.add(
            (call.arguments as Map)
                .map((k, v) => MapEntry(k.toString(), v)),
          );
        }
      case 'onNativePosition':
        if (call.arguments is Map) {
          _nativePosController.add(
            (call.arguments as Map)
                .map((k, v) => MapEntry(k.toString(), v)),
          );
        }
      case 'onWidgetCommand':
        if (call.arguments is Map) {
          _widgetCommandController.add(
            (call.arguments as Map).map(
              (k, v) => MapEntry(k.toString(), v?.toString() ?? ''),
            ),
          );
        }
    }
  }

  @override
  Future<bool> hasAudioPermission() async {
    return await _channel.invokeMethod<bool>('hasAudioPermission') ?? false;
  }

  @override
  Future<List<Song>> scanLocalAudio({
    int minDurationSec = 15,
    bool skipRecordings = true,
    List<String> excludedFolders = const [],
  }) async {
    final raw = await _channel.invokeMethod<List<Object?>>(
      'scanLocalAudio',
      {
        'minDurationSec': minDurationSec,
        'skipRecordings': skipRecordings,
        'excludedFolders': excludedFolders,
      },
    );
    if (raw == null || raw.isEmpty) return const [];
    return raw
        .whereType<Map<Object?, Object?>>()
        .map(Song.fromNativeMap)
        .toList(growable: false);
  }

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
  }) async {
    try {
      return await _channel.invokeMethod<String>(
        'getArtworkFile',
        {
          'songId': songId,
          'albumId': albumId,
          'albumName': albumName,
          'sizePx': sizePx,
          'contentUri': contentUri,
          'filePath': filePath,
          'fileSize': fileSize,
          'dateModified': dateModified,
          'isAlbumEntity': isAlbumEntity,
        },
      );
    } on PlatformException {
      return null;
    }
  }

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
  }) async {
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'extractPalette',
        {
          'songId': songId,
          'albumId': albumId,
          'albumName': albumName,
          'contentUri': contentUri,
          'filePath': filePath,
          'fileSize': fileSize,
          'dateModified': dateModified,
          'isAlbumEntity': isAlbumEntity,
        },
      );
      if (raw == null) return null;
      return ArtworkPalette(
        primaryArgb: (raw['primary'] as num?)?.toInt() ?? 0xFF2B1B38,
        secondaryArgb: (raw['secondary'] as num?)?.toInt() ?? 0xFF1A1624,
        tertiaryArgb: (raw['tertiary'] as num?)?.toInt() ?? 0xFF0E0D12,
        useDarkForeground: (raw['useDarkForeground'] as bool?) ?? false,
        topLuminance: (raw['topLuminance'] as num?)?.toDouble(),
      );
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<DeleteSongResult> deleteSong(Song song) async {
    try {
      final status = await _channel.invokeMethod<String>(
        'deleteSong',
        {
          'id': song.id,
          'contentUri': song.contentUri,
          'filePath': song.filePath,
        },
      );
      return switch (status) {
        'deleted' => const DeleteSongResult(status: DeleteSongStatus.deleted),
        'canceled' => const DeleteSongResult(status: DeleteSongStatus.canceled),
        'already_missing' =>
          const DeleteSongResult(status: DeleteSongStatus.alreadyMissing),
        _ => DeleteSongResult(
            status: DeleteSongStatus.failed,
            errorMessage: 'Unexpected delete response: $status',
          ),
      };
    } on PlatformException catch (e) {
      return DeleteSongResult(
        status: DeleteSongStatus.failed,
        errorMessage: e.message ?? e.code,
      );
    }
  }

  @override
  Future<EmbeddedLyricsResult?> extractEmbeddedLyrics(String filePath) async {
    if (filePath.isEmpty) return null;
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'extractEmbeddedLyrics',
        {'filePath': filePath},
      );
      if (raw == null) return null;
      return EmbeddedLyricsResult(
        syncedLrc: raw['syncedLrc'] as String?,
        plainText: raw['plainText'] as String?,
        provider: (raw['provider'] as String?) ?? 'Embedded Tag',
      );
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> triggerHaptic({
    String type = 'click',
    bool enabled = true,
  }) async {
    if (!enabled) return;
    try {
      await _channel.invokeMethod<void>(
        'triggerHaptic',
        {'type': type, 'enabled': enabled},
      );
    } on PlatformException {
      // Ignore unsupported haptic hardware.
    }
  }

  @override
  Future<bool> setAppIcon(VyraAppIconOption icon) async {
    try {
      return await _channel.invokeMethod<bool>(
            'setAppIcon',
            {'icon': icon.id},
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<VyraAppIconOption> getAppIcon() async {
    try {
      final id = await _channel.invokeMethod<String>('getAppIcon');
      return VyraAppIconOption.fromId(id);
    } on PlatformException {
      return VyraAppIconOption.red;
    }
  }

  @override
  Future<int> getDeviceSdkInt() async {
    try {
      return await _channel.invokeMethod<int>('getDeviceSdkInt') ?? 0;
    } on PlatformException {
      return 0;
    }
  }

  @override
  Future<double> getSystemMusicVolume() async {
    try {
      final v = await _channel.invokeMethod<double>('getSystemMusicVolume');
      return (v ?? 0.5).clamp(0.0, 1.0);
    } on PlatformException {
      return 0.5;
    }
  }

  @override
  Future<void> setSystemMusicVolume(double volume) async {
    try {
      await _channel.invokeMethod<double>(
        'setSystemMusicVolume',
        {'volume': volume.clamp(0.0, 1.0)},
      );
    } on PlatformException {
      // Ignore if platform rejects volume change.
    }
  }

  @override
  Stream<double> get systemVolumeChanges => _volumeController.stream;

  @override
  Future<String?> transliterateToLatin(String text) async {
    if (text.isEmpty) return text;
    try {
      return await _channel.invokeMethod<String>(
        'transliterateToLatin',
        {'text': text},
      );
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<bool> openOutputDevicePicker() async {
    try {
      return await _channel.invokeMethod<bool>('openOutputDevicePicker') ??
          false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> openBluetoothSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openBluetoothSettings') ??
          false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> attachAudioEffects(int sessionId) async {
    if (sessionId <= 0) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'attachAudioEffects',
            {'sessionId': sessionId},
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> applyAudioEffects(Map<String, Object?> params) async {
    try {
      await _channel.invokeMethod<bool>('applyAudioEffects', params);
    } on PlatformException {
      // Gracefully ignore unsupported AudioFX hardware.
    }
  }

  @override
  Future<Map<String, Object?>?> get8dSpatialState() async {
    try {
      final raw =
          await _channel.invokeMethod<Map<Object?, Object?>>('get8dSpatialState');
      if (raw == null) return null;
      return raw.map((k, v) => MapEntry(k.toString(), v));
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<Map<String, Object?>?> extractAudioEnergyEnvelope({
    required String songId,
    required String source,
  }) async {
    if (songId.isEmpty || source.isEmpty) return null;
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'extractAudioEnergyEnvelope',
        {'songId': songId, 'source': source},
      );
      if (raw == null) return null;
      return raw.map((k, v) => MapEntry(k.toString(), v));
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<String?> pickJsonBackupFile() async {
    try {
      return await _channel.invokeMethod<String>('pickJsonBackupFile');
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<Map<String, Object?>> exportBackupWithPicker({
    required String tempFilePath,
    required String suggestedFileName,
  }) async {
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'exportBackupWithPicker',
        {
          'tempFilePath': tempFilePath,
          'suggestedFileName': suggestedFileName,
        },
      );
      if (raw == null) return const {'status': 'cancelled'};
      return raw.map((k, v) => MapEntry(k.toString(), v));
    } on PlatformException catch (e) {
      return {'status': 'error', 'message': e.message ?? 'Export failed'};
    }
  }

  @override
  Future<Map<String, Object?>> importBackupWithPicker() async {
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'importBackupWithPicker',
      );
      if (raw == null) return const {'status': 'cancelled'};
      return raw.map((k, v) => MapEntry(k.toString(), v));
    } on PlatformException catch (e) {
      return {'status': 'error', 'message': e.message ?? 'Import failed'};
    }
  }

  @override
  Future<Map<String, Object?>> saveImageToGallery({
    required List<int> bytes,
    required String fileName,
  }) async {
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'saveImageToGallery',
        {
          'bytes': bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
          'fileName': fileName,
        },
      );
      if (raw == null) {
        return const {
          'status': 'error',
          'message': 'No response from gallery saver.',
        };
      }
      return raw.map((k, v) => MapEntry(k.toString(), v));
    } on PlatformException catch (e) {
      return {
        'status': 'error',
        'message': e.message ?? 'Could not save image to gallery.',
      };
    }
  }

  @override
  Future<String> setAsRingtone({
    required Song song,
    required String kind,
  }) async {
    try {
      return await _channel.invokeMethod<String>(
            'setAsRingtone',
            {
              'contentUri': song.contentUri,
              'filePath': song.filePath,
              'kind': kind,
            },
          ) ??
          'failed';
    } on PlatformException {
      return 'failed';
    }
  }

  @override
  Future<String?> pickImageFile({String prefix = 'custom'}) async {
    try {
      return await _channel.invokeMethod<String>(
        'pickImageFile',
        {'prefix': prefix},
      );
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<String?> pickLrcFile() async {
    try {
      return await _channel.invokeMethod<String>('pickLrcFile');
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<String?> pickVideoFile() async {
    try {
      return await _channel.invokeMethod<String>('pickVideoFile');
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<List<Map<String, Object?>>> getAudioOutputDevices() async {
    try {
      final raw =
          await _channel.invokeMethod<List<Object?>>('getAudioOutputDevices');
      if (raw == null || raw.isEmpty) {
        return const [
          {
            'id': -1,
            'name': 'This phone',
            'type': 'speaker',
            'isActive': true,
          },
        ];
      }
      return raw
          .whereType<Map<Object?, Object?>>()
          .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
          .toList(growable: false);
    } on PlatformException {
      return const [
        {
          'id': -1,
          'name': 'This phone',
          'type': 'speaker',
          'isActive': true,
        },
      ];
    }
  }

  @override
  Future<bool> selectAudioOutputDevice(int deviceId) async {
    try {
      return await _channel.invokeMethod<bool>(
            'selectAudioOutputDevice',
            {'deviceId': deviceId},
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  @override
  bool get supportsNativeAudioEngine => true;

  @override
  Stream<Map<String, Object?>> get nativePlaybackStates =>
      _nativeStateController.stream;

  @override
  Stream<Map<String, Object?>> get nativePositions =>
      _nativePosController.stream;

  @override
  Future<void> nativePrepare({
    required String songId,
    required String source,
    int initialPositionMs = 0,
    bool autoPlay = true,
    double speed = 1.0,
    double pitch = 1.0,
  }) async {
    try {
      await _channel.invokeMethod<bool>('nativePrepare', {
        'songId': songId,
        'source': source,
        'initialPositionMs': initialPositionMs,
        'autoPlay': autoPlay,
        'speed': speed,
        'pitch': pitch,
      });
    } on PlatformException {
      // Errors arrive cleanly via onNativePlaybackState.
    }
  }

  @override
  Future<void> nativePlay() async {
    try {
      await _channel.invokeMethod<bool>('nativePlay');
    } on PlatformException {
      // Ignored if native channel is detached during teardown.
    }
  }

  @override
  Future<void> nativePause() async {
    try {
      await _channel.invokeMethod<bool>('nativePause');
    } on PlatformException {
      // Ignored if native channel is detached during teardown.
    }
  }

  @override
  Future<void> nativeStop() async {
    try {
      await _channel.invokeMethod<bool>('nativeStop');
    } on PlatformException {
      // Ignored if native channel is detached during teardown.
    }
  }

  @override
  Future<void> nativeSeek(int positionMs) async {
    try {
      await _channel.invokeMethod<bool>(
        'nativeSeek',
        {'positionMs': positionMs},
      );
    } on PlatformException {
      // Ignored if native channel is detached during teardown.
    }
  }

  @override
  Future<void> nativeSetSpeed(double speed) async {
    try {
      await _channel.invokeMethod<bool>('nativeSetSpeed', {'speed': speed});
    } on PlatformException {
      // Ignored if native channel is detached during teardown.
    }
  }

  @override
  Future<void> nativeSetPitch(double pitch) async {
    try {
      await _channel.invokeMethod<bool>('nativeSetPitch', {'pitch': pitch});
    } on PlatformException {
      // Ignored if native channel is detached during teardown.
    }
  }

  @override
  Future<void> nativeSetVolume(double volume) async {
    try {
      await _channel.invokeMethod<bool>('nativeSetVolume', {'volume': volume});
    } on PlatformException {
      // Ignored if native channel is detached during teardown.
    }
  }

  @override
  Future<String?> getLastCrashLog() async {
    try {
      return await _channel.invokeMethod<String>('getLastCrashLog');
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> clearLastCrashLog() async {
    try {
      await _channel.invokeMethod<bool>('clearLastCrashLog');
    } on PlatformException {
      // Ignored if crash log file is already gone.
    }
  }

  @override
  Future<void> appendCrashLog(String text) async {
    try {
      await _channel.invokeMethod<bool>('appendCrashLog', {'text': text});
    } on PlatformException {
      // Avoid recursive error reporting.
    }
  }

  @override
  Future<void> updateHomeWidget(Map<String, Object?> payload) async {
    try {
      await _channel.invokeMethod<bool>('updateHomeWidget', payload);
    } on PlatformException {
      // Ignore if widget host is unavailable.
    }
  }

  @override
  Future<Map<String, String>?> consumePendingWidgetCommand() async {
    try {
      final raw = await _channel
          .invokeMethod<Map<Object?, Object?>>('consumePendingWidgetCommand');
      if (raw == null) return null;
      return raw.map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''));
    } on PlatformException {
      return null;
    }
  }

  @override
  Stream<Map<String, String>> get widgetCommands =>
      _widgetCommandController.stream;
}
