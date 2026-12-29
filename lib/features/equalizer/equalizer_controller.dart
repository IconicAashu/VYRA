import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/vyra_providers.dart';

enum EightDPattern {
  orbit('Orbit'),
  bounce('Bounce'),
  figure8('Figure-8'),
  drift('Drift');

  const EightDPattern(this.label);
  final String label;

  static EightDPattern fromName(String? raw) {
    for (final p in EightDPattern.values) {
      if (p.name.toLowerCase() == raw?.toLowerCase()) return p;
    }
    return EightDPattern.orbit;
  }
}

@immutable
class VyraEqualizerModel {
  const VyraEqualizerModel({
    this.masterEnabled = true,
    this.eqEnabled = false,
    this.soundEffectsEnabled = true,
    this.selectedPreset = 'Balanced',
    this.nineBands = const [0, 0, 0, 0, 0, 0, 0, 0, 0],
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
    this.stereoEnhancerEnabled = false,
    this.stereoEnhancerStrength = 300,
    this.reverbEnabled = false,
    this.reverbAmount = 0.0,
    this.reverbRoomSize = 0.50,
    this.reverbDamping = 0.50,
    this.reverbStereoWidth = 1.0,
    this.eightDEnabled = false,
    this.eightDPattern = EightDPattern.orbit,
    this.eightDSpeed = 0.16,
    this.eightDDepth = 0.80,
  });

  static const List<String> bandLabels = [
    '63', '125', '250', '500', '1K', '2K', '4K', '8K', '16K',
  ];

  static const Map<String, List<double>> eqPresets = {
    'Balanced': [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
    'Bass boost': [0.75, 0.65, 0.45, 0.15, 0.0, 0.0, 0.0, 0.05, 0.05],
    'Smooth': [0.25, 0.20, 0.10, 0.0, -0.05, -0.10, 0.05, 0.15, 0.10],
    'Dynamic': [0.55, 0.40, 0.15, -0.15, 0.10, 0.30, 0.45, 0.50, 0.45],
    'Treble boost': [0.0, 0.0, 0.0, 0.05, 0.15, 0.35, 0.55, 0.70, 0.75],
    'Custom': [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
  };

  static const Map<String, (double tempo, double pitch)> tempoPitchPresets = {
    'Custom': (1.0, 0.0),
    'Slowed': (0.88, -1.0),
    'Slower': (0.82, -2.0),
    'Vaporwave': (0.80, -3.0),
    'Sped up': (1.15, 0.0),
    'Nightcore': (1.25, 3.0),
  };

  /// Exact semitone -> pitch multiplier formula: `2^(semitones / 12)`.
  static double pitchMultiplierFromSemitones(double semitones) {
    return math.pow(2.0, semitones / 12.0).toDouble().clamp(0.5, 2.0);
  }

  final bool masterEnabled;
  final bool eqEnabled;
  final bool soundEffectsEnabled;
  final String selectedPreset;
  final List<double> nineBands;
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
  final bool stereoEnhancerEnabled;
  final int stereoEnhancerStrength;
  final bool reverbEnabled;
  final double reverbAmount;
  final double reverbRoomSize;
  final double reverbDamping;
  final double reverbStereoWidth;
  final bool eightDEnabled;
  final EightDPattern eightDPattern;
  final double eightDSpeed;
  final double eightDDepth;

  VyraEqualizerModel copyWith({
    bool? masterEnabled,
    bool? eqEnabled,
    bool? soundEffectsEnabled,
    String? selectedPreset,
    List<double>? nineBands,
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
    bool? stereoEnhancerEnabled,
    int? stereoEnhancerStrength,
    bool? reverbEnabled,
    double? reverbAmount,
    double? reverbRoomSize,
    double? reverbDamping,
    double? reverbStereoWidth,
    bool? eightDEnabled,
    EightDPattern? eightDPattern,
    double? eightDSpeed,
    double? eightDDepth,
  }) {
    return VyraEqualizerModel(
      masterEnabled: masterEnabled ?? this.masterEnabled,
      eqEnabled: eqEnabled ?? this.eqEnabled,
      soundEffectsEnabled: soundEffectsEnabled ?? this.soundEffectsEnabled,
      selectedPreset: selectedPreset ?? this.selectedPreset,
      nineBands: nineBands ?? this.nineBands,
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
      stereoEnhancerEnabled:
          stereoEnhancerEnabled ?? this.stereoEnhancerEnabled,
      stereoEnhancerStrength:
          stereoEnhancerStrength ?? this.stereoEnhancerStrength,
      reverbEnabled: reverbEnabled ?? this.reverbEnabled,
      reverbAmount: reverbAmount ?? this.reverbAmount,
      reverbRoomSize: reverbRoomSize ?? this.reverbRoomSize,
      reverbDamping: reverbDamping ?? this.reverbDamping,
      reverbStereoWidth: reverbStereoWidth ?? this.reverbStereoWidth,
      eightDEnabled: eightDEnabled ?? this.eightDEnabled,
      eightDPattern: eightDPattern ?? this.eightDPattern,
      eightDSpeed: eightDSpeed ?? this.eightDSpeed,
      eightDDepth: eightDDepth ?? this.eightDDepth,
    );
  }

  Map<String, Object?> toNativeParams() => {
        'masterEnabled': masterEnabled,
        'eqEnabled': eqEnabled,
        'soundEffectsEnabled': soundEffectsEnabled,
        'nineBands': nineBands,
        'bassBoostEnabled': bassBoostEnabled,
        'bassBoostStrength': bassBoostStrength,
        'crossfeedEnabled': crossfeedEnabled,
        'crossfeedCutoffHz': crossfeedCutoffHz,
        'volumeBoostEnabled': volumeBoostEnabled,
        'volumeBoostStrength': volumeBoostStrength,
        'compressionEnabled': compressionEnabled,
        'compressionStrength': compressionStrength,
        'normalizationEnabled': normalizeAudioEnabled,
        'replayGainEnabled': replayGainEnabled,
        'monoAudioEnabled': monoAudioEnabled,
        'virtualizerEnabled': stereoEnhancerEnabled,
        'virtualizerStrength': stereoEnhancerStrength,
        'reverbEnabled': reverbEnabled,
        'reverbAmount': reverbAmount,
        'reverbRoomSize': reverbRoomSize,
        'reverbDamping': reverbDamping,
        'reverbStereoWidth': reverbStereoWidth,
        'eightDEnabled': eightDEnabled,
        'eightDPattern': eightDPattern.name,
        'eightDSpeed': eightDSpeed,
        'eightDDepth': eightDDepth,
      };

  String toExportJson() => jsonEncode({
        'presetName': selectedPreset,
        'nineBands': nineBands,
        'bassBoostEnabled': bassBoostEnabled,
        'bassBoostStrength': bassBoostStrength,
        'crossfeedEnabled': crossfeedEnabled,
        'crossfeedCutoffHz': crossfeedCutoffHz,
        'stereoEnhancerEnabled': stereoEnhancerEnabled,
        'stereoEnhancerStrength': stereoEnhancerStrength,
        'reverbEnabled': reverbEnabled,
        'reverbAmount': reverbAmount,
        'reverbRoomSize': reverbRoomSize,
        'reverbDamping': reverbDamping,
        'reverbStereoWidth': reverbStereoWidth,
        'eightDEnabled': eightDEnabled,
        'eightDPattern': eightDPattern.name,
        'eightDSpeed': eightDSpeed,
        'eightDDepth': eightDDepth,
        'tempo': tempo,
        'pitchSemitones': pitchSemitones,
      });
}

class EqualizerNotifier extends Notifier<VyraEqualizerModel> {
  @override
  VyraEqualizerModel build() {
    final repo = ref.read(vyraSettingsRepoProvider);
    final saved = repo.loadEqualizer();
    final parsedBands = saved.customBandsCsv.isNotEmpty
        ? saved.customBandsCsv
            .split(',')
            .map((e) => double.tryParse(e.trim()) ?? 0.0)
            .toList()
        : (VyraEqualizerModel.eqPresets[saved.presetName] ??
            saved.savedCustomPresets[saved.presetName] ??
            List<double>.filled(9, 0.0));
    final nine = List<double>.generate(
      9,
      (i) => i < parsedBands.length ? parsedBands[i].clamp(-1.0, 1.0) : 0.0,
    );
    final model = VyraEqualizerModel(
      masterEnabled: saved.masterEnabled,
      eqEnabled: saved.eqEnabled,
      soundEffectsEnabled: saved.soundEffectsEnabled,
      selectedPreset: saved.presetName,
      nineBands: nine,
      savedCustomPresets: saved.savedCustomPresets,
      bassBoostEnabled: saved.bassBoostEnabled,
      bassBoostStrength: saved.bassBoostStrength,
      crossfeedEnabled: saved.crossfeedEnabled,
      crossfeedCutoffHz: saved.crossfeedCutoffHz,
      volumeBoostEnabled: saved.volumeBoostEnabled,
      volumeBoostStrength: saved.volumeBoostStrength,
      compressionEnabled: saved.compressionEnabled,
      compressionStrength: saved.compressionStrength,
      normalizeAudioEnabled: saved.normalizeAudioEnabled,
      replayGainEnabled: saved.replayGainEnabled,
      monoAudioEnabled: saved.monoAudioEnabled,
      tempoPitchEnabled: saved.tempoPitchEnabled,
      tempoPitchPreset: saved.tempoPitchPreset,
      tempo: saved.tempo,
      pitchSemitones: saved.pitchSemitones,
      stereoEnhancerEnabled: saved.virtualizerEnabled,
      stereoEnhancerStrength: saved.virtualizerStrength,
      reverbEnabled: saved.reverbEnabled,
      reverbAmount: saved.reverbAmount,
      reverbRoomSize: saved.reverbRoomSize,
      reverbDamping: saved.reverbDamping,
      reverbStereoWidth: saved.reverbStereoWidth,
      eightDEnabled: saved.eightDEnabled,
      eightDPattern: EightDPattern.fromName(saved.eightDPattern),
      eightDSpeed: saved.eightDSpeed,
      eightDDepth: saved.eightDDepth,
    );
    // Push saved DSP state immediately to native engine on startup.
    unawaited(
      ref.read(vyraPlatformBridgeProvider).applyAudioEffects(model.toNativeParams()),
    );
    return model;
  }

  void _commit(VyraEqualizerModel next, {bool updateTempoPitch = false}) {
    state = next;
    unawaited(
      ref.read(vyraPlatformBridgeProvider).applyAudioEffects(next.toNativeParams()),
    );
    if (updateTempoPitch) {
      final audio = ref.read(vyraAudioHandlerProvider);
      if (next.masterEnabled && next.tempoPitchEnabled) {
        unawaited(audio.setPlaybackSpeed(next.tempo));
        unawaited(
          audio.setPlaybackPitch(
            VyraEqualizerModel.pitchMultiplierFromSemitones(next.pitchSemitones),
          ),
        );
      } else {
        unawaited(audio.setPlaybackSpeed(1.0));
        unawaited(audio.setPlaybackPitch(1.0));
      }
    }
    unawaited(
      ref.read(vyraSettingsRepoProvider).saveEqualizer(
            ref.read(vyraSettingsRepoProvider).loadEqualizer().copyWith(
                  masterEnabled: next.masterEnabled,
                  eqEnabled: next.eqEnabled,
                  soundEffectsEnabled: next.soundEffectsEnabled,
                  presetName: next.selectedPreset,
                  customBandsCsv:
                      next.nineBands.map((v) => v.toStringAsFixed(2)).join(','),
                  savedCustomPresets: next.savedCustomPresets,
                  bassBoostEnabled: next.bassBoostEnabled,
                  bassBoostStrength: next.bassBoostStrength,
                  crossfeedEnabled: next.crossfeedEnabled,
                  crossfeedCutoffHz: next.crossfeedCutoffHz,
                  volumeBoostEnabled: next.volumeBoostEnabled,
                  volumeBoostStrength: next.volumeBoostStrength,
                  compressionEnabled: next.compressionEnabled,
                  compressionStrength: next.compressionStrength,
                  normalizeAudioEnabled: next.normalizeAudioEnabled,
                  replayGainEnabled: next.replayGainEnabled,
                  monoAudioEnabled: next.monoAudioEnabled,
                  tempoPitchEnabled: next.tempoPitchEnabled,
                  tempoPitchPreset: next.tempoPitchPreset,
                  tempo: next.tempo,
                  pitchSemitones: next.pitchSemitones,
                  virtualizerEnabled: next.stereoEnhancerEnabled,
                  virtualizerStrength: next.stereoEnhancerStrength,
                  reverbEnabled: next.reverbEnabled,
                  reverbAmount: next.reverbAmount,
                  reverbRoomSize: next.reverbRoomSize,
                  reverbDamping: next.reverbDamping,
                  reverbStereoWidth: next.reverbStereoWidth,
                  eightDEnabled: next.eightDEnabled,
                  eightDPattern: next.eightDPattern.name,
                  eightDSpeed: next.eightDSpeed,
                  eightDDepth: next.eightDDepth,
                ),
          ),
    );
  }

  void setMasterEnabled(bool enabled) =>
      _commit(state.copyWith(masterEnabled: enabled), updateTempoPitch: true);

  void setEqEnabled(bool enabled) => _commit(state.copyWith(eqEnabled: enabled));

  void selectPreset(String name) {
    final curve = VyraEqualizerModel.eqPresets[name] ??
        state.savedCustomPresets[name];
    if (curve == null) return;
    _commit(
      state.copyWith(
        selectedPreset: name,
        nineBands: List<double>.of(curve),
        eqEnabled: true,
        masterEnabled: true,
      ),
    );
  }

  bool saveCustomPreset(String rawName) {
    final clean = rawName.trim();
    if (clean.isEmpty) return false;
    final nextMap = Map<String, List<double>>.of(state.savedCustomPresets);
    nextMap[clean] = List<double>.of(state.nineBands);
    _commit(
      state.copyWith(
        savedCustomPresets: nextMap,
        selectedPreset: clean,
        eqEnabled: true,
        masterEnabled: true,
      ),
    );
    return true;
  }

  void deleteCustomPreset(String name) {
    if (!state.savedCustomPresets.containsKey(name)) return;
    final nextMap = Map<String, List<double>>.of(state.savedCustomPresets)
      ..remove(name);
    _commit(
      state.copyWith(
        savedCustomPresets: nextMap,
        selectedPreset:
            state.selectedPreset == name ? 'Custom' : state.selectedPreset,
      ),
    );
  }

  void setBandLevel(int index, double value) {
    if (index < 0 || index >= 9) return;
    final nextBands = List<double>.of(state.nineBands);
    nextBands[index] = value.clamp(-1.0, 1.0);
    _commit(
      state.copyWith(
        nineBands: nextBands,
        selectedPreset: 'Custom',
        eqEnabled: true,
        masterEnabled: true,
      ),
    );
  }

  void setSoundEffectsEnabled(bool v) =>
      _commit(state.copyWith(soundEffectsEnabled: v, masterEnabled: v ? true : state.masterEnabled));

  void setBassBoost({bool? enabled, int? strength}) => _commit(
        state.copyWith(
          bassBoostEnabled: enabled,
          bassBoostStrength: strength,
          masterEnabled: (enabled == true) ? true : state.masterEnabled,
        ),
      );

  void setCrossfeed({bool? enabled, int? cutoffHz}) => _commit(
        state.copyWith(
          crossfeedEnabled: enabled,
          crossfeedCutoffHz: cutoffHz,
          masterEnabled: (enabled == true) ? true : state.masterEnabled,
        ),
      );

  void setVolumeBoost({bool? enabled, double? strength}) => _commit(
        state.copyWith(
          volumeBoostEnabled: enabled,
          volumeBoostStrength: strength,
          masterEnabled: (enabled == true) ? true : state.masterEnabled,
        ),
      );

  void setCompression({bool? enabled, double? strength}) => _commit(
        state.copyWith(
          compressionEnabled: enabled,
          compressionStrength: strength,
          masterEnabled: (enabled == true) ? true : state.masterEnabled,
        ),
      );

  void setNormalizeAudio(bool v) => _commit(
        state.copyWith(
          normalizeAudioEnabled: v,
          masterEnabled: v ? true : state.masterEnabled,
        ),
      );

  void setReplayGain(bool v) => _commit(
        state.copyWith(
          replayGainEnabled: v,
          masterEnabled: v ? true : state.masterEnabled,
        ),
      );

  void setMonoAudio(bool v) => _commit(
        state.copyWith(
          monoAudioEnabled: v,
          masterEnabled: v ? true : state.masterEnabled,
        ),
      );

  void setTempoPitchEnabled(bool v) => _commit(
        state.copyWith(
          tempoPitchEnabled: v,
          masterEnabled: v ? true : state.masterEnabled,
        ),
        updateTempoPitch: true,
      );

  void selectTempoPitchPreset(String preset) {
    final pair = VyraEqualizerModel.tempoPitchPresets[preset];
    if (pair == null) return;
    _commit(
      state.copyWith(
        tempoPitchPreset: preset,
        tempo: pair.$1,
        pitchSemitones: pair.$2,
        tempoPitchEnabled: true,
        masterEnabled: true,
      ),
      updateTempoPitch: true,
    );
  }

  void setTempo(double value) => _commit(
        state.copyWith(
          tempo: value.clamp(0.5, 2.0),
          tempoPitchPreset: 'Custom',
          tempoPitchEnabled: true,
          masterEnabled: true,
        ),
        updateTempoPitch: true,
      );

  void setPitchSemitones(double value) => _commit(
        state.copyWith(
          pitchSemitones: value.clamp(-12.0, 12.0),
          tempoPitchPreset: 'Custom',
          tempoPitchEnabled: true,
          masterEnabled: true,
        ),
        updateTempoPitch: true,
      );

  void setStereoEnhancer({bool? enabled, int? strength}) => _commit(
        state.copyWith(
          stereoEnhancerEnabled: enabled,
          stereoEnhancerStrength: strength,
          masterEnabled: (enabled == true) ? true : state.masterEnabled,
        ),
      );

  void setReverb({
    bool? enabled,
    double? amount,
    double? roomSize,
    double? damping,
    double? stereoWidth,
  }) =>
      _commit(
        state.copyWith(
          reverbEnabled: enabled,
          reverbAmount: amount,
          reverbRoomSize: roomSize,
          reverbDamping: damping,
          reverbStereoWidth: stereoWidth,
          masterEnabled: (enabled == true) ? true : state.masterEnabled,
        ),
      );

  void setEightD({
    bool? enabled,
    EightDPattern? pattern,
    double? speed,
    double? depth,
  }) =>
      _commit(
        state.copyWith(
          eightDEnabled: enabled,
          eightDPattern: pattern,
          eightDSpeed: speed,
          eightDDepth: depth,
          masterEnabled: (enabled == true) ? true : state.masterEnabled,
        ),
      );

  bool importPresetJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return false;
      final bands = (decoded['nineBands'] as List?)
              ?.whereType<num>()
              .map((n) => n.toDouble().clamp(-1.0, 1.0))
              .toList() ??
          const [];
      if (bands.length != 9) return false;
      final name = ((decoded['presetName'] as String?) ?? 'Imported').trim();
      final nextMap = Map<String, List<double>>.of(state.savedCustomPresets);
      if (!VyraEqualizerModel.eqPresets.containsKey(name) && name.isNotEmpty) {
        nextMap[name] = bands;
      }
      final nextTempo = (decoded['tempo'] as num?)?.toDouble();
      final nextPitch = (decoded['pitchSemitones'] as num?)?.toDouble();
      final tempoPitchChanged = (nextTempo != null && nextTempo != state.tempo) ||
          (nextPitch != null && nextPitch != state.pitchSemitones);
      _commit(
        state.copyWith(
          selectedPreset: name.isEmpty ? 'Imported' : name,
          nineBands: bands,
          savedCustomPresets: nextMap,
          eqEnabled: true,
          masterEnabled: true,
          bassBoostEnabled: decoded['bassBoostEnabled'] as bool?,
          bassBoostStrength: (decoded['bassBoostStrength'] as num?)?.toInt(),
          stereoEnhancerEnabled: decoded['stereoEnhancerEnabled'] as bool?,
          reverbEnabled: decoded['reverbEnabled'] as bool?,
          reverbAmount: (decoded['reverbAmount'] as num?)?.toDouble(),
          eightDEnabled: decoded['eightDEnabled'] as bool?,
          eightDPattern: decoded['eightDPattern'] is String
              ? EightDPattern.fromName(decoded['eightDPattern'] as String)
              : null,
          tempo: nextTempo,
          pitchSemitones: nextPitch,
        ),
        updateTempoPitch: tempoPitchChanged,
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}

final equalizerProvider =
    NotifierProvider<EqualizerNotifier, VyraEqualizerModel>(
  EqualizerNotifier.new,
);
