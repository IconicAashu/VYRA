import 'package:flutter/foundation.dart';

import 'library_models.dart';

@immutable
class EqualizerState {
  const EqualizerState({
    this.masterEnabled = true,
    this.eqEnabled = false,
    this.soundEffectsEnabled = true,
    this.presetName = 'Balanced',
    this.customBandsCsv = '',
    this.savedCustomPresets = const {},
    this.bassBoostEnabled = false,
    this.bassBoostStrength = 350,
    this.crossfeedEnabled = false,
    this.crossfeedCutoffHz = 700,
    this.volumeBoostEnabled = false,
    this.volumeBoostStrength = 0.35,
    this.compressionEnabled = false,
    this.compressionStrength = 0.35,
    this.normalizeAudioEnabled = false,
    this.replayGainEnabled = false,
    this.monoAudioEnabled = false,
    this.tempoPitchEnabled = false,
    this.tempoPitchPreset = 'Custom',
    this.tempo = 1.0,
    this.pitchSemitones = 0.0,
    this.virtualizerEnabled = false,
    this.virtualizerStrength = 300,
    this.reverbEnabled = false,
    this.reverbPreset = 0,
    this.reverbAmount = 0.0,
    this.reverbRoomSize = 0.50,
    this.reverbDamping = 0.50,
    this.reverbStereoWidth = 1.0,
    this.eightDEnabled = false,
    this.eightDPattern = 'orbit',
    this.eightDSpeed = 0.16,
    this.eightDDepth = 0.80,
    this.echoEnabled = false,
    this.echoDelayMs = 240,
    this.echoDecay = 0.36,
  });

  final bool masterEnabled;
  final bool eqEnabled;
  final bool soundEffectsEnabled;
  final String presetName;
  final String customBandsCsv;
  final Map<String, List<double>> savedCustomPresets;
  final bool bassBoostEnabled;
  final int bassBoostStrength;
  final bool crossfeedEnabled;
  final int crossfeedCutoffHz;
  final bool volumeBoostEnabled;
  final double volumeBoostStrength;
  final bool compressionEnabled;
  final double compressionStrength;
  final bool normalizeAudioEnabled;
  final bool replayGainEnabled;
  final bool monoAudioEnabled;
  final bool tempoPitchEnabled;
  final String tempoPitchPreset;
  final double tempo;
  final double pitchSemitones;
  final bool virtualizerEnabled;
  final int virtualizerStrength;
  final bool reverbEnabled;
  final int reverbPreset;
  final double reverbAmount;
  final double reverbRoomSize;
  final double reverbDamping;
  final double reverbStereoWidth;
  final bool eightDEnabled;
  final String eightDPattern;
  final double eightDSpeed;
  final double eightDDepth;
  final bool echoEnabled;
  final int echoDelayMs;
  final double echoDecay;

  EqualizerState copyWith({
    bool? masterEnabled,
    bool? eqEnabled,
    bool? soundEffectsEnabled,
    String? presetName,
    String? customBandsCsv,
    Map<String, List<double>>? savedCustomPresets,
    bool? bassBoostEnabled,
    int? bassBoostStrength,
    bool? crossfeedEnabled,
    int? crossfeedCutoffHz,
    bool? volumeBoostEnabled,
    double? volumeBoostStrength,
    bool? compressionEnabled,
    double? compressionStrength,
    bool? normalizeAudioEnabled,
    bool? replayGainEnabled,
    bool? monoAudioEnabled,
    bool? tempoPitchEnabled,
    String? tempoPitchPreset,
    double? tempo,
    double? pitchSemitones,
    bool? virtualizerEnabled,
    int? virtualizerStrength,
    bool? reverbEnabled,
    int? reverbPreset,
    double? reverbAmount,
    double? reverbRoomSize,
    double? reverbDamping,
    double? reverbStereoWidth,
    bool? eightDEnabled,
    String? eightDPattern,
    double? eightDSpeed,
    double? eightDDepth,
    bool? echoEnabled,
    int? echoDelayMs,
    double? echoDecay,
  }) {
    return EqualizerState(
      masterEnabled: masterEnabled ?? this.masterEnabled,
      eqEnabled: eqEnabled ?? this.eqEnabled,
      soundEffectsEnabled: soundEffectsEnabled ?? this.soundEffectsEnabled,
      presetName: presetName ?? this.presetName,
      customBandsCsv: customBandsCsv ?? this.customBandsCsv,
      savedCustomPresets: savedCustomPresets ?? this.savedCustomPresets,
      bassBoostEnabled: bassBoostEnabled ?? this.bassBoostEnabled,
      bassBoostStrength: bassBoostStrength ?? this.bassBoostStrength,
      crossfeedEnabled: crossfeedEnabled ?? this.crossfeedEnabled,
      crossfeedCutoffHz: crossfeedCutoffHz ?? this.crossfeedCutoffHz,
      volumeBoostEnabled: volumeBoostEnabled ?? this.volumeBoostEnabled,
      volumeBoostStrength: volumeBoostStrength ?? this.volumeBoostStrength,
      compressionEnabled: compressionEnabled ?? this.compressionEnabled,
      compressionStrength: compressionStrength ?? this.compressionStrength,
      normalizeAudioEnabled:
          normalizeAudioEnabled ?? this.normalizeAudioEnabled,
      replayGainEnabled: replayGainEnabled ?? this.replayGainEnabled,
      monoAudioEnabled: monoAudioEnabled ?? this.monoAudioEnabled,
      tempoPitchEnabled: tempoPitchEnabled ?? this.tempoPitchEnabled,
      tempoPitchPreset: tempoPitchPreset ?? this.tempoPitchPreset,
      tempo: tempo ?? this.tempo,
      pitchSemitones: pitchSemitones ?? this.pitchSemitones,
      virtualizerEnabled: virtualizerEnabled ?? this.virtualizerEnabled,
      virtualizerStrength: virtualizerStrength ?? this.virtualizerStrength,
      reverbEnabled: reverbEnabled ?? this.reverbEnabled,
      reverbPreset: reverbPreset ?? this.reverbPreset,
      reverbAmount: reverbAmount ?? this.reverbAmount,
      reverbRoomSize: reverbRoomSize ?? this.reverbRoomSize,
      reverbDamping: reverbDamping ?? this.reverbDamping,
      reverbStereoWidth: reverbStereoWidth ?? this.reverbStereoWidth,
      eightDEnabled: eightDEnabled ?? this.eightDEnabled,
      eightDPattern: eightDPattern ?? this.eightDPattern,
      eightDSpeed: eightDSpeed ?? this.eightDSpeed,
      eightDDepth: eightDDepth ?? this.eightDDepth,
      echoEnabled: echoEnabled ?? this.echoEnabled,
      echoDelayMs: echoDelayMs ?? this.echoDelayMs,
      echoDecay: echoDecay ?? this.echoDecay,
    );
  }

  Map<String, Object?> toJson() => {
        'masterEnabled': masterEnabled,
        'eqEnabled': eqEnabled,
        'soundEffectsEnabled': soundEffectsEnabled,
        'presetName': presetName,
        'customBandsCsv': customBandsCsv,
        'savedCustomPresets': savedCustomPresets,
        'bassBoostEnabled': bassBoostEnabled,
        'bassBoostStrength': bassBoostStrength,
        'crossfeedEnabled': crossfeedEnabled,
        'crossfeedCutoffHz': crossfeedCutoffHz,
        'volumeBoostEnabled': volumeBoostEnabled,
        'volumeBoostStrength': volumeBoostStrength,
        'compressionEnabled': compressionEnabled,
        'compressionStrength': compressionStrength,
        'normalizeAudioEnabled': normalizeAudioEnabled,
        'replayGainEnabled': replayGainEnabled,
        'monoAudioEnabled': monoAudioEnabled,
        'tempoPitchEnabled': tempoPitchEnabled,
        'tempoPitchPreset': tempoPitchPreset,
        'tempo': tempo,
        'pitchSemitones': pitchSemitones,
        'virtualizerEnabled': virtualizerEnabled,
        'virtualizerStrength': virtualizerStrength,
        'reverbEnabled': reverbEnabled,
        'reverbPreset': reverbPreset,
        'reverbAmount': reverbAmount,
        'reverbRoomSize': reverbRoomSize,
        'reverbDamping': reverbDamping,
        'reverbStereoWidth': reverbStereoWidth,
        'eightDEnabled': eightDEnabled,
        'eightDPattern': eightDPattern,
        'eightDSpeed': eightDSpeed,
        'eightDDepth': eightDDepth,
        'echoEnabled': echoEnabled,
        'echoDelayMs': echoDelayMs,
        'echoDecay': echoDecay,
      };

  factory EqualizerState.fromJson(Map<String, Object?> json) {
    final parsedPresets = <String, List<double>>{};
    final rawPresets = json['savedCustomPresets'];
    if (rawPresets is Map) {
      rawPresets.forEach((k, v) {
        if (v is List) {
          final nums = v.whereType<num>().map((e) => e.toDouble()).toList();
          if (nums.length == 9) {
            parsedPresets[k.toString()] = nums;
          }
        }
      });
    }
    return EqualizerState(
      masterEnabled: (json['masterEnabled'] as bool?) ?? true,
      eqEnabled: (json['eqEnabled'] as bool?) ?? false,
      soundEffectsEnabled: (json['soundEffectsEnabled'] as bool?) ?? true,
      presetName: (json['presetName'] as String?) ?? 'Balanced',
      customBandsCsv: (json['customBandsCsv'] as String?) ?? '',
      savedCustomPresets: parsedPresets,
      bassBoostEnabled: (json['bassBoostEnabled'] as bool?) ?? false,
      bassBoostStrength: (json['bassBoostStrength'] as num?)?.toInt() ?? 350,
      crossfeedEnabled: (json['crossfeedEnabled'] as bool?) ?? false,
      crossfeedCutoffHz: (json['crossfeedCutoffHz'] as num?)?.toInt() ?? 700,
      volumeBoostEnabled: (json['volumeBoostEnabled'] as bool?) ?? false,
      volumeBoostStrength:
          (json['volumeBoostStrength'] as num?)?.toDouble() ?? 0.35,
      compressionEnabled: (json['compressionEnabled'] as bool?) ?? false,
      compressionStrength:
          (json['compressionStrength'] as num?)?.toDouble() ?? 0.35,
      normalizeAudioEnabled: (json['normalizeAudioEnabled'] as bool?) ?? false,
      replayGainEnabled: (json['replayGainEnabled'] as bool?) ?? false,
      monoAudioEnabled: (json['monoAudioEnabled'] as bool?) ?? false,
      tempoPitchEnabled: (json['tempoPitchEnabled'] as bool?) ?? false,
      tempoPitchPreset: (json['tempoPitchPreset'] as String?) ?? 'Custom',
      tempo: (json['tempo'] as num?)?.toDouble() ?? 1.0,
      pitchSemitones: (json['pitchSemitones'] as num?)?.toDouble() ?? 0.0,
      virtualizerEnabled: (json['virtualizerEnabled'] as bool?) ?? false,
      virtualizerStrength:
          (json['virtualizerStrength'] as num?)?.toInt() ?? 300,
      reverbEnabled: (json['reverbEnabled'] as bool?) ?? false,
      reverbPreset: (json['reverbPreset'] as num?)?.toInt() ?? 0,
      reverbAmount: (json['reverbAmount'] as num?)?.toDouble() ?? 0.0,
      reverbRoomSize: (json['reverbRoomSize'] as num?)?.toDouble() ?? 0.50,
      reverbDamping: (json['reverbDamping'] as num?)?.toDouble() ?? 0.50,
      reverbStereoWidth:
          (json['reverbStereoWidth'] as num?)?.toDouble() ?? 1.0,
      eightDEnabled: (json['eightDEnabled'] as bool?) ?? false,
      eightDPattern: (json['eightDPattern'] as String?) ?? 'orbit',
      eightDSpeed: (json['eightDSpeed'] as num?)?.toDouble() ?? 0.16,
      eightDDepth: (json['eightDDepth'] as num?)?.toDouble() ?? 0.80,
      echoEnabled: (json['echoEnabled'] as bool?) ?? false,
      echoDelayMs: (json['echoDelayMs'] as num?)?.toInt() ?? 240,
      echoDecay: (json['echoDecay'] as num?)?.toDouble() ?? 0.36,
    );
  }
}

/// Clean post-cleanup settings state matching VYRA v4.0.1.
@immutable
class VyraSettings {
  const VyraSettings({
    this.themeMode = VyraThemeMode.dark,
    this.accentPreset = VyraAccentPreset.neutral,
    this.artworkStyle = VyraArtworkStyle.rounded,
    this.playerUiStyle = VyraPlayerUiStyle.classic,
    this.immersiveThemeMode = ImmersiveThemeMode.matchApp,
    this.immersiveWaveProgressEnabled = true,
    this.appIcon = VyraAppIconOption.red,
    this.fontFamilyTag = 'SYSTEM_DEFAULT',
    this.hapticFeedbackEnabled = true,
    this.showSongDurationInLists = false,
    this.librarySort = LibrarySortOption.titleAsc,
    this.minTrackDurationSec = 15,
    this.skipRecordings = true,
    this.excludedFolders = const {},
    this.playbackSpeed = 1.0,
    this.playbackPitch = 1.0,
    this.autoplayEnabled = true,
    this.crossfadeSeconds = 0,
    this.fadeInEnabled = false,
    this.fadeOutEnabled = false,
    this.volumeNormalizationEnabled = false,
    this.sleepTimerFadeOutEnabled = true,
    this.lyricsSyncEnabled = true,
    this.onlineLyricsSearchEnabled = true,
    this.barBackgroundStyle = VyraBarBackgroundStyle.fade,
    this.blurStrength = VyraBlurStrength.medium,
    this.fullScreenMode = false,
    this.dailyGoalMinutes = 30,
    this.bestStreakDays = 0,
  });

  final VyraThemeMode themeMode;
  final VyraAccentPreset accentPreset;
  final VyraArtworkStyle artworkStyle;
  final VyraPlayerUiStyle playerUiStyle;
  final ImmersiveThemeMode immersiveThemeMode;
  final bool immersiveWaveProgressEnabled;
  final VyraAppIconOption appIcon;
  final String fontFamilyTag;
  final bool hapticFeedbackEnabled;
  final bool showSongDurationInLists;
  final LibrarySortOption librarySort;
  final int minTrackDurationSec;
  final bool skipRecordings;
  final Set<String> excludedFolders;
  final double playbackSpeed;
  final double playbackPitch;
  final bool autoplayEnabled;
  final int crossfadeSeconds;
  final bool fadeInEnabled;
  final bool fadeOutEnabled;
  final bool volumeNormalizationEnabled;
  final bool sleepTimerFadeOutEnabled;
  final bool lyricsSyncEnabled;
  final bool onlineLyricsSearchEnabled;
  final VyraBarBackgroundStyle barBackgroundStyle;
  final VyraBlurStrength blurStrength;
  final bool fullScreenMode;
  final int dailyGoalMinutes;
  final int bestStreakDays;

  VyraSettings copyWith({
    VyraThemeMode? themeMode,
    VyraAccentPreset? accentPreset,
    VyraArtworkStyle? artworkStyle,
    VyraPlayerUiStyle? playerUiStyle,
    ImmersiveThemeMode? immersiveThemeMode,
    bool? immersiveWaveProgressEnabled,
    VyraAppIconOption? appIcon,
    String? fontFamilyTag,
    bool? hapticFeedbackEnabled,
    bool? showSongDurationInLists,
    LibrarySortOption? librarySort,
    int? minTrackDurationSec,
    bool? skipRecordings,
    Set<String>? excludedFolders,
    double? playbackSpeed,
    double? playbackPitch,
    bool? autoplayEnabled,
    int? crossfadeSeconds,
    bool? fadeInEnabled,
    bool? fadeOutEnabled,
    bool? volumeNormalizationEnabled,
    bool? sleepTimerFadeOutEnabled,
    bool? lyricsSyncEnabled,
    bool? onlineLyricsSearchEnabled,
    VyraBarBackgroundStyle? barBackgroundStyle,
    VyraBlurStrength? blurStrength,
    bool? fullScreenMode,
    int? dailyGoalMinutes,
    int? bestStreakDays,
  }) {
    return VyraSettings(
      themeMode: themeMode ?? this.themeMode,
      accentPreset: accentPreset ?? this.accentPreset,
      artworkStyle: artworkStyle ?? this.artworkStyle,
      playerUiStyle: playerUiStyle ?? this.playerUiStyle,
      immersiveThemeMode: immersiveThemeMode ?? this.immersiveThemeMode,
      immersiveWaveProgressEnabled:
          immersiveWaveProgressEnabled ?? this.immersiveWaveProgressEnabled,
      appIcon: appIcon ?? this.appIcon,
      fontFamilyTag: fontFamilyTag ?? this.fontFamilyTag,
      hapticFeedbackEnabled:
          hapticFeedbackEnabled ?? this.hapticFeedbackEnabled,
      showSongDurationInLists:
          showSongDurationInLists ?? this.showSongDurationInLists,
      librarySort: librarySort ?? this.librarySort,
      minTrackDurationSec: minTrackDurationSec ?? this.minTrackDurationSec,
      skipRecordings: skipRecordings ?? this.skipRecordings,
      excludedFolders: excludedFolders ?? this.excludedFolders,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      playbackPitch: playbackPitch ?? this.playbackPitch,
      autoplayEnabled: autoplayEnabled ?? this.autoplayEnabled,
      crossfadeSeconds: crossfadeSeconds ?? this.crossfadeSeconds,
      fadeInEnabled: fadeInEnabled ?? this.fadeInEnabled,
      fadeOutEnabled: fadeOutEnabled ?? this.fadeOutEnabled,
      volumeNormalizationEnabled:
          volumeNormalizationEnabled ?? this.volumeNormalizationEnabled,
      sleepTimerFadeOutEnabled:
          sleepTimerFadeOutEnabled ?? this.sleepTimerFadeOutEnabled,
      lyricsSyncEnabled: lyricsSyncEnabled ?? this.lyricsSyncEnabled,
      onlineLyricsSearchEnabled:
          onlineLyricsSearchEnabled ?? this.onlineLyricsSearchEnabled,
      barBackgroundStyle: barBackgroundStyle ?? this.barBackgroundStyle,
      blurStrength: blurStrength ?? this.blurStrength,
      fullScreenMode: fullScreenMode ?? this.fullScreenMode,
      dailyGoalMinutes: dailyGoalMinutes ?? this.dailyGoalMinutes,
      bestStreakDays: bestStreakDays ?? this.bestStreakDays,
    );
  }
}

@immutable
class LastPlaybackSnapshot {
  const LastPlaybackSnapshot({
    this.songId,
    this.positionMs = 0,
    this.queueIds = const [],
  });

  final String? songId;
  final int positionMs;
  final List<String> queueIds;
}
