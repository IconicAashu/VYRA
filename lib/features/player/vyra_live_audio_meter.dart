import 'dart:math' as math;

import 'package:flutter/foundation.dart';

@immutable
class VyraAudioEnergySnapshot {
  const VyraAudioEnergySnapshot({
    this.bassEnergy = 0.52,
    this.vocalMidEnergy = 0.46,
    this.overallRms = 0.50,
    this.beatPulse = 0.15,
  });

  final double bassEnergy;
  final double vocalMidEnergy;
  final double overallRms;
  final double beatPulse;

  static const idle = VyraAudioEnergySnapshot(
    bassEnergy: 0.0,
    vocalMidEnergy: 0.0,
    overallRms: 0.0,
    beatPulse: 0.0,
  );
}

@immutable
class AudioEnergyEnvelope {
  const AudioEnergyEnvelope({
    required this.songId,
    required this.binDurationMs,
    required this.bass,
    required this.mid,
    required this.rms,
  });

  final String songId;
  final int binDurationMs;
  final List<double> bass;
  final List<double> mid;
  final List<double> rms;

  /// Samples linearly interpolated `(bass, mid, rms)` at exact [positionMs].
  VyraAudioEnergySnapshot sampleAt(int positionMs) {
    if (rms.isEmpty || binDurationMs <= 0) {
      return const VyraAudioEnergySnapshot();
    }
    final exactIdx = (positionMs / binDurationMs).clamp(0.0, rms.length - 1.0);
    final i0 = exactIdx.floor();
    final i1 = math.min(i0 + 1, rms.length - 1);
    final frac = exactIdx - i0;

    double lerp(List<double> list) {
      if (list.isEmpty) return 0.0;
      final v0 = list[i0.clamp(0, list.length - 1)];
      final v1 = list[i1.clamp(0, list.length - 1)];
      return (v0 + (v1 - v0) * frac).clamp(0.0, 1.0);
    }

    final b = lerp(bass);
    final m = lerp(mid);
    final r = lerp(rms);
    final prevIdx = math.max(0, i0 - 1);
    final prevB = bass.isEmpty ? 0.0 : bass[prevIdx.clamp(0, bass.length - 1)];
    final pulse = (b - prevB).clamp(0.0, 1.0);

    return VyraAudioEnergySnapshot(
      bassEnergy: b,
      vocalMidEnergy: m,
      overallRms: r,
      beatPulse: pulse,
    );
  }

  static AudioEnergyEnvelope? fromNativeMap(
    String songId,
    Map<String, Object?>? raw,
  ) {
    if (raw == null) return null;
    final binMs = (raw['binDurationMs'] as num?)?.toInt() ?? 62;
    List<double> toDoubles(Object? val) {
      if (val is! List) return const [];
      return val
          .whereType<num>()
          .map((n) => n.toDouble().clamp(0.0, 1.0))
          .toList(growable: false);
    }

    final rms = toDoubles(raw['rms']);
    if (rms.isEmpty) return null;
    return AudioEnergyEnvelope(
      songId: songId,
      binDurationMs: binMs,
      bass: toDoubles(raw['bass']),
      mid: toDoubles(raw['mid']),
      rms: rms,
    );
  }
}

/// Smooth zero-crash live audio energy meter.
/// - Uses deterministic per-song multi-harmonic organic rhythm synced directly
///   to `positionMs` when no envelope is present (ZERO native MediaCodec crashes!).
/// - Also accepts real-time lock-free PCM samples directly from ExoPlayer's
///   in-app `VyraSpatialAudioProcessor` when available.
class VyraLiveAudioMeter {
  VyraLiveAudioMeter._();

  static final ValueNotifier<VyraAudioEnergySnapshot> energy =
      ValueNotifier<VyraAudioEnergySnapshot>(const VyraAudioEnergySnapshot());

  static AudioEnergyEnvelope? _activeEnvelope;
  static double _songPhaseSeed = 0.0;

  static void setEnvelope(AudioEnergyEnvelope? envelope) {
    _activeEnvelope = envelope;
  }

  static void setPlayingSong(String songId) {
    var hash = 0;
    for (var i = 0; i < songId.length; i++) {
      hash = (hash * 31 + songId.codeUnitAt(i)) & 0x7FFFFFFF;
    }
    _songPhaseSeed = (hash % 628) / 100.0;
  }

  static void updateFromPcm(VyraAudioEnergySnapshot snapshot) {
    energy.value = snapshot;
  }

  static void sampleAtPosition(int positionMs) {
    final env = _activeEnvelope;
    final VyraAudioEnergySnapshot target;
    if (env != null) {
      target = env.sampleAt(positionMs);
    } else {
      // Smooth pure-Dart multi-harmonic organic energy synced to playback time.
      final t = positionMs / 1000.0;
      final p = _songPhaseSeed;
      final bass = (0.50 +
              0.24 * math.sin(t * 2.1 + p) +
              0.14 * math.sin(t * 4.3 + p * 0.7))
          .clamp(0.15, 0.96);
      final mid = (0.46 +
              0.22 * math.sin(t * 3.2 + p + 1.1) +
              0.12 * math.cos(t * 5.7 + p * 0.4))
          .clamp(0.14, 0.92);
      final rms = (bass * 0.55 + mid * 0.45).clamp(0.18, 0.94);
      final pulse = math.max(0.0, math.sin(t * 4.2 + p) * 0.35);
      target = VyraAudioEnergySnapshot(
        bassEnergy: bass,
        vocalMidEnergy: mid,
        overallRms: rms,
        beatPulse: pulse,
      );
    }
    final cur = energy.value;

    double smooth(double prev, double next) {
      final alpha = next > prev ? 0.32 : 0.10;
      return (prev + (next - prev) * alpha).clamp(0.0, 1.0);
    }

    energy.value = VyraAudioEnergySnapshot(
      bassEnergy: smooth(cur.bassEnergy, target.bassEnergy),
      vocalMidEnergy: smooth(cur.vocalMidEnergy, target.vocalMidEnergy),
      overallRms: smooth(cur.overallRms, target.overallRms),
      beatPulse: smooth(cur.beatPulse, target.beatPulse),
    );
  }
}
