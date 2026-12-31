import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../providers/vyra_providers.dart';
import '../../ui/components/vyra_dividers.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/theme/vyra_theme.dart';
import 'equalizer_controller.dart';

enum EqualizerSurfaceMode { settings, playerOverlay }

/// ONE single identical Unified Equalizer widget rendered in ALL 3 places:
/// 1. Settings -> Equalizer (`EqualizerSurfaceMode.settings`)
/// 2. Classic Player -> Equalizer sub-view (`EqualizerSurfaceMode.playerOverlay`)
/// 3. Immersive Player -> Equalizer sub-view (`EqualizerSurfaceMode.playerOverlay`)
class UnifiedEqualizerContent extends ConsumerWidget {
  const UnifiedEqualizerContent({
    super.key,
    required this.surfaceMode,
    this.bottomPadding = 48,
  });

  final EqualizerSurfaceMode surfaceMode;
  final double bottomPadding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eq = ref.watch(equalizerProvider);
    final ctrl = ref.read(equalizerProvider.notifier);
    final tokens = VyraTheme.of(context);
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final hapticsEnabled = ref.watch(
      vyraSettingsProvider.select((s) => s.hapticFeedbackEnabled),
    );
    final isOverlay = surfaceMode == EqualizerSurfaceMode.playerOverlay;
    final fg = isOverlay ? Colors.white : tokens.textPrimary;
    final muted = isOverlay
        ? Colors.white.withValues(alpha: 0.68)
        : tokens.textSecondary;
    final cardBg = isOverlay
        ? Colors.white.withValues(alpha: 0.11)
        : tokens.surface;
    final activeBg = isOverlay ? Colors.white : tokens.accent;
    final activeFg = isOverlay ? const Color(0xFF09090B) : tokens.onAccent;
    final inactiveChipBg = isOverlay
        ? Colors.white.withValues(alpha: 0.12)
        : tokens.softPill;

    final pinnedHeader = Padding(
      padding: EdgeInsets.fromLTRB(18, isOverlay ? 6 : 4, 18, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Equalizer',
                    style: TextStyle(
                      color: fg,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
                Switch(
                  value: eq.masterEnabled,
                  activeThumbColor: activeFg,
                  activeTrackColor: activeBg,
                  inactiveThumbColor: fg.withValues(alpha: 0.72),
                  inactiveTrackColor: fg.withValues(alpha: 0.16),
                  onChanged: ctrl.setMasterEnabled,
                ),
              ],
            ),
          ),
          VyraDashedDivider(
            horizontalPadding: 0,
            color: fg.withValues(alpha: 0.18),
          ),
        ],
      ),
    );

    final list = ListView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: EdgeInsets.fromLTRB(
        18,
        14,
        18,
        bottomPadding + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        // 1. 9-band EQ
        _EqSectionCard(
          bg: cardBg,
          title: '9-band EQ',
          subtitle: eq.selectedPreset,
          fg: fg,
          muted: muted,
          trailing: Switch(
            value: eq.eqEnabled,
            activeThumbColor: activeFg,
            activeTrackColor: activeBg,
            onChanged: ctrl.setEqEnabled,
          ),
          children: [
            const SizedBox(height: 8),
            // 3 circular action buttons: (+ Save, ↓ Import, ↑ Share)
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _EqCircleIconBtn(
                  icon: Icons.add_rounded,
                  tooltip: 'Save preset',
                  fg: fg,
                  bg: inactiveChipBg,
                  onTap: () async {
                    final nameCtrl = TextEditingController();
                    final saved = await showDialog<String>(
                      context: context,
                      useRootNavigator: true,
                      builder: (ctx) => AlertDialog(
                        backgroundColor:
                            tokens.isDark ? const Color(0xFF0B0B0E) : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: tokens.divider, width: 1.0),
                        ),
                        title: Text(
                          'Save custom preset',
                          style: TextStyle(
                            color: tokens.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        content: TextField(
                          controller: nameCtrl,
                          autofocus: true,
                          maxLength: 24,
                          style: TextStyle(color: tokens.textPrimary),
                          decoration: const InputDecoration(
                            hintText: 'Preset name (e.g. Late Night)',
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: () =>
                                Navigator.pop(ctx, nameCtrl.text.trim()),
                            child: const Text('Save'),
                          ),
                        ],
                      ),
                    );
                    nameCtrl.dispose();
                    if (saved != null && saved.isNotEmpty) {
                      final ok = ctrl.saveCustomPreset(saved);
                      if (ok) {
                        ref
                            .read(vyraToastProvider.notifier)
                            .show('Saved preset "$saved"');
                      }
                    }
                  },
                ),
                const SizedBox(width: 8),
                _EqCircleIconBtn(
                  icon: Icons.arrow_downward_rounded,
                  tooltip: 'Import preset',
                  fg: fg,
                  bg: inactiveChipBg,
                  onTap: () async {
                    final raw = await ref
                        .read(vyraPlatformBridgeProvider)
                        .pickJsonBackupFile();
                    if (raw == null) return;
                    final ok = ctrl.importPresetJson(raw);
                    ref.read(vyraToastProvider.notifier).show(
                          ok ? 'EQ preset imported' : 'Invalid EQ JSON file',
                        );
                  },
                ),
                const SizedBox(width: 8),
                _EqCircleIconBtn(
                  icon: Icons.arrow_upward_rounded,
                  tooltip: 'Export preset',
                  fg: fg,
                  bg: inactiveChipBg,
                  onTap: () => SharePlus.instance.share(
                    ShareParams(
                      text: eq.toExportJson(),
                      subject: 'VYRA EQ Preset — ${eq.selectedPreset}',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 152,
              child: Row(
                children: List.generate(9, (i) {
                  return Expanded(
                    child: Column(
                      children: [
                        Expanded(
                          child: RotatedBox(
                            quarterTurns: 3,
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 3.5,
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 7,
                                ),
                                activeTrackColor: activeBg,
                                inactiveTrackColor: muted.withValues(alpha: 0.25),
                                thumbColor: activeBg,
                                overlayShape: const RoundSliderOverlayShape(
                                  overlayRadius: 12,
                                ),
                              ),
                              child: Slider(
                                value: eq.nineBands[i],
                                min: -1.0,
                                max: 1.0,
                                onChanged: (v) => ctrl.setBandLevel(i, v),
                              ),
                            ),
                          ),
                        ),
                        Text(
                          VyraEqualizerModel.bandLabels[i],
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: TextStyle(
                            color: muted,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 12),
            // 2x3 preset grid
            GridView(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                mainAxisExtent: 38 *
                    MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.35),
              ),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: VyraEqualizerModel.eqPresets.keys.map((name) {
                final selected = eq.selectedPreset == name;
                return GestureDetector(
                  onTap: () => ctrl.selectPreset(name),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? activeBg : inactiveChipBg,
                      borderRadius: BorderRadius.circular(50),
                    ),
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? activeFg : fg,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            if (eq.savedCustomPresets.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: eq.savedCustomPresets.keys.map((name) {
                  final selected = eq.selectedPreset == name;
                  return GestureDetector(
                    onTap: () => ctrl.selectPreset(name),
                    onLongPress: () {
                      ctrl.deleteCustomPreset(name);
                      ref
                          .read(vyraToastProvider.notifier)
                          .show('Deleted preset "$name"');
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: selected ? activeBg : inactiveChipBg,
                        borderRadius: BorderRadius.circular(50),
                        border: Border.all(
                          color: selected
                              ? activeBg
                              : fg.withValues(alpha: 0.14),
                          width: 0.7,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            name,
                            style: TextStyle(
                              color: selected ? activeFg : fg,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.close_rounded,
                            size: 13,
                            color: (selected ? activeFg : muted)
                                .withValues(alpha: 0.78),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),

        // 2. Sound effects
        _EqSectionCard(
          bg: cardBg,
          title: 'Sound effects',
          subtitle: 'Go beyond the bars',
          fg: fg,
          muted: muted,
          trailing: Switch(
            value: eq.soundEffectsEnabled,
            activeThumbColor: activeFg,
            activeTrackColor: activeBg,
            onChanged: ctrl.setSoundEffectsEnabled,
          ),
          children: [
            _SwitchSliderRow(
              label: 'Bass boost',
              description: 'Add punch to the low end.',
              enabled: eq.bassBoostEnabled,
              value: eq.bassBoostStrength / 1000.0,
              fg: fg,
              muted: muted,
              activeBg: activeBg,
              activeFg: activeFg,
              onToggle: (v) => ctrl.setBassBoost(enabled: v),
              onChanged: (v) => ctrl.setBassBoost(strength: (v * 1000).round()),
            ),
            _MiniCategory('SPATIAL', muted),
            _SwitchRow(
              label: 'Crossfeed',
              description:
                  'Blends the ears a little, like speakers. For headphones.',
              enabled: eq.crossfeedEnabled,
              fg: fg,
              muted: muted,
              activeBg: activeBg,
              activeFg: activeFg,
              onToggle: (v) => ctrl.setCrossfeed(enabled: v),
            ),
            _LabeledSlider(
              label: 'Head shadow',
              description: 'What crosses over: lower is subtler.',
              valueLabel: '${eq.crossfeedCutoffHz} Hz',
              value: (eq.crossfeedCutoffHz - 300) / 1200.0,
              fg: fg,
              muted: muted,
              activeBg: activeBg,
              onChanged: (v) =>
                  ctrl.setCrossfeed(cutoffHz: (300 + v * 1200).round()),
            ),
            _MiniCategory('LOUDNESS', muted),
            _SwitchSliderRow(
              label: 'Volume boost',
              description: 'Louder output; high levels may distort.',
              enabled: eq.volumeBoostEnabled,
              value: eq.volumeBoostStrength,
              fg: fg,
              muted: muted,
              activeBg: activeBg,
              activeFg: activeFg,
              onToggle: (v) => ctrl.setVolumeBoost(enabled: v),
              onChanged: (v) => ctrl.setVolumeBoost(strength: v),
            ),
            _SwitchSliderRow(
              label: 'Compression',
              description: 'Lifts quiet parts toward the loud ones.',
              enabled: eq.compressionEnabled,
              value: eq.compressionStrength,
              fg: fg,
              muted: muted,
              activeBg: activeBg,
              activeFg: activeFg,
              onToggle: (v) => ctrl.setCompression(enabled: v),
              onChanged: (v) => ctrl.setCompression(strength: v),
            ),
            _SwitchRow(
              label: 'Normalize audio',
              description: 'Keeps songs at a similar loudness.',
              enabled: eq.normalizeAudioEnabled,
              fg: fg,
              muted: muted,
              activeBg: activeBg,
              activeFg: activeFg,
              onToggle: ctrl.setNormalizeAudio,
            ),
            _SwitchRow(
              label: 'ReplayGain',
              description:
                  'Uses the loudness tag in your files, when a song has one.',
              enabled: eq.replayGainEnabled,
              fg: fg,
              muted: muted,
              activeBg: activeBg,
              activeFg: activeFg,
              onToggle: ctrl.setReplayGain,
            ),
            _MiniCategory('OUTPUT', muted),
            _SwitchRow(
              label: 'Mono audio',
              description: 'Both ears hear the whole mix: for one earbud.',
              enabled: eq.monoAudioEnabled,
              fg: fg,
              muted: muted,
              activeBg: activeBg,
              activeFg: activeFg,
              onToggle: ctrl.setMonoAudio,
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 3. Tempo and pitch
        _EqSectionCard(
          bg: cardBg,
          title: 'Tempo and pitch',
          subtitle: 'Play songs faster or slower, and shift their key',
          fg: fg,
          muted: muted,
          trailing: Switch(
            value: eq.tempoPitchEnabled,
            activeThumbColor: activeFg,
            activeTrackColor: activeBg,
            onChanged: ctrl.setTempoPitchEnabled,
          ),
          children: [
            const SizedBox(height: 8),
            GridView(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                mainAxisExtent: 38 *
                    MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.35),
              ),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: VyraEqualizerModel.tempoPitchPresets.keys.map((name) {
                final selected = eq.tempoPitchPreset == name;
                return GestureDetector(
                  onTap: () => ctrl.selectTempoPitchPreset(name),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? activeBg : inactiveChipBg,
                      borderRadius: BorderRadius.circular(50),
                    ),
                    child: Text(
                      name,
                      style: TextStyle(
                        color: selected ? activeFg : fg,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            _LabeledSlider(
              label: 'Tempo',
              description: 'Faster or slower, the key stays the same.',
              valueLabel: '${eq.tempo.toStringAsFixed(2)}x',
              value: ((eq.tempo - 0.5) / 1.5).clamp(0.0, 1.0),
              fg: fg,
              muted: muted,
              activeBg: activeBg,
              onChanged: (v) => ctrl.setTempo(0.5 + v * 1.5),
            ),
            _LabeledSlider(
              label: 'Pitch',
              description: 'Higher or lower, the speed stays the same.',
              valueLabel: '${eq.pitchSemitones.round()}',
              value: ((eq.pitchSemitones + 12.0) / 24.0).clamp(0.0, 1.0),
              fg: fg,
              muted: muted,
              activeBg: activeBg,
              onChanged: (v) => ctrl.setPitchSemitones(-12.0 + v * 24.0),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 4. Stereo enhancer
        _EqSectionCard(
          bg: cardBg,
          title: 'Stereo enhancer',
          subtitle: 'Wider, roomier sound. Best with headphones.',
          fg: fg,
          muted: muted,
          trailing: Switch(
            value: eq.stereoEnhancerEnabled,
            activeThumbColor: activeFg,
            activeTrackColor: activeBg,
            onChanged: (v) => ctrl.setStereoEnhancer(enabled: v),
          ),
          children: [
            _LabeledSlider(
              label: 'Width',
              valueLabel: '${(eq.stereoEnhancerStrength / 10).round()}%',
              value: eq.stereoEnhancerStrength / 1000.0,
              fg: fg,
              muted: muted,
              activeBg: activeBg,
              onChanged: (v) =>
                  ctrl.setStereoEnhancer(strength: (v * 1000).round()),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 5. Reverb
        _EqSectionCard(
          bg: cardBg,
          title: 'Reverb',
          subtitle: "Wanna feel like you're in a concert?",
          fg: fg,
          muted: muted,
          trailing: Switch(
            value: eq.reverbEnabled,
            activeThumbColor: activeFg,
            activeTrackColor: activeBg,
            onChanged: (v) => ctrl.setReverb(enabled: v),
          ),
          children: [
            _LabeledSlider(
              label: 'Amount',
              description: 'How much reverb you hear.',
              valueLabel: eq.reverbAmount <= 0.005
                  ? 'Off'
                  : '${(eq.reverbAmount * 100).round()}%',
              value: eq.reverbAmount,
              fg: fg,
              muted: muted,
              activeBg: activeBg,
              onChanged: (v) => ctrl.setReverb(amount: v),
            ),
            _LabeledSlider(
              label: 'Room size',
              description: 'Small and tight, or big and long.',
              valueLabel: '${(eq.reverbRoomSize * 100).round()}%',
              value: eq.reverbRoomSize,
              fg: fg,
              muted: muted,
              activeBg: activeBg,
              onChanged: (v) => ctrl.setReverb(roomSize: v),
            ),
            _LabeledSlider(
              label: 'Damping',
              description: 'Higher = darker; lower = brighter.',
              valueLabel: '${(eq.reverbDamping * 100).round()}%',
              value: eq.reverbDamping,
              fg: fg,
              muted: muted,
              activeBg: activeBg,
              onChanged: (v) => ctrl.setReverb(damping: v),
            ),
            _LabeledSlider(
              label: 'Stereo width',
              description: 'From centered to spread wide.',
              valueLabel: '${(eq.reverbStereoWidth * 100).round()}%',
              value: eq.reverbStereoWidth,
              fg: fg,
              muted: muted,
              activeBg: activeBg,
              onChanged: (v) => ctrl.setReverb(stereoWidth: v),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 6. 8D audio with AnimatedSize orbiting purple-dot visualizer
        _EqSectionCard(
          bg: cardBg,
          title: '8D audio',
          subtitle: 'The sound circles around your head. Use headphones.',
          fg: fg,
          muted: muted,
          trailing: Switch(
            value: eq.eightDEnabled,
            activeThumbColor: activeFg,
            activeTrackColor: activeBg,
            onChanged: (v) => ctrl.setEightD(enabled: v),
          ),
          children: [
            ClipRect(
              child: AnimatedAlign(
                alignment: Alignment.topCenter,
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                heightFactor: eq.eightDEnabled ? 1.0 : 0.0,
                child: AnimatedOpacity(
                  opacity: eq.eightDEnabled ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: Column(
                      children: [
                        const SizedBox(height: 8),
                        _EightDOrbitVisualizer(
                          enabled: eq.masterEnabled && eq.eightDEnabled,
                          pattern: eq.eightDPattern,
                          speed: eq.eightDSpeed,
                          depth: eq.eightDDepth,
                          headColor: fg,
                        ),
                        const SizedBox(height: 10),
                        Column(
                          children: EightDPattern.values.map((p) {
                            final sel = eq.eightDPattern == p;
                            final desc = switch (p) {
                              EightDPattern.orbit => 'A full circle around you',
                              EightDPattern.bounce => 'Left and right, side to side',
                              EightDPattern.figure8 => 'Swings in front and behind too',
                              EightDPattern.drift => 'A slow, wandering path',
                            };
                            const accentPurple = Color(0xFF9061FF);
                            final rowBg = isOverlay
                                ? (sel
                                    ? Color.alphaBlend(
                                        accentPurple.withValues(alpha: 0.12),
                                        Colors.white.withValues(alpha: 0.20),
                                      )
                                    : Colors.white.withValues(alpha: 0.07))
                                : (sel
                                    ? tokens.accent.withValues(
                                        alpha: tokens.isDark ? 0.20 : 0.11,
                                      )
                                    : inactiveChipBg);
                            final borderColor = isOverlay
                                ? (sel
                                    ? Colors.white.withValues(alpha: 0.48)
                                    : Colors.white.withValues(alpha: 0.12))
                                : (sel
                                    ? tokens.accent.withValues(alpha: 0.42)
                                    : tokens.divider.withValues(alpha: 0.45));
                            final titleColor = isOverlay
                                ? (sel
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.82))
                                : fg;
                            final subtitleColor = isOverlay
                                ? (sel
                                    ? Colors.white.withValues(alpha: 0.80)
                                    : Colors.white.withValues(alpha: 0.56))
                                : muted;
                            final ringColor = isOverlay
                                ? (sel
                                    ? Colors.white.withValues(alpha: 0.94)
                                    : Colors.white.withValues(alpha: 0.38))
                                : (sel ? tokens.accent : muted);
                            final dotColor = isOverlay
                                ? Colors.white
                                : tokens.accent;

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 7),
                              child: VyraPressScale(
                                pressedScale: 0.97,
                                onTap: () {
                                  bridge.triggerHaptic(
                                    type: 'tick',
                                    enabled: hapticsEnabled,
                                  );
                                  ctrl.setEightD(pattern: p);
                                },
                                child: AnimatedContainer(
                                  key: ValueKey('eight_d_pattern_${p.name}'),
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutCubic,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: rowBg,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: borderColor,
                                      width: sel ? 1.0 : 0.6,
                                    ),
                                    boxShadow: (isOverlay && sel)
                                        ? [
                                            BoxShadow(
                                              color: accentPurple.withValues(
                                                alpha: 0.16,
                                              ),
                                              blurRadius: 12,
                                              spreadRadius: 0,
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Row(
                                    children: [
                                      AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 200),
                                        width: 15,
                                        height: 15,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: ringColor,
                                            width: 1.5,
                                          ),
                                          boxShadow: (isOverlay && sel)
                                              ? [
                                                  BoxShadow(
                                                    color: accentPurple
                                                        .withValues(alpha: 0.45),
                                                    blurRadius: 6,
                                                  ),
                                                ]
                                              : null,
                                        ),
                                        child: sel
                                            ? Center(
                                                child: Container(
                                                  width: 7,
                                                  height: 7,
                                                  decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    color: dotColor,
                                                  ),
                                                ),
                                              )
                                            : null,
                                      ),
                                      const SizedBox(width: 11),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              p.label,
                                              style: TextStyle(
                                                color: titleColor,
                                                fontSize: 14,
                                                fontWeight: sel
                                                    ? FontWeight.w700
                                                    : FontWeight.w600,
                                                decoration: TextDecoration.none,
                                              ),
                                            ),
                                            const SizedBox(height: 1),
                                            Text(
                                              desc,
                                              style: TextStyle(
                                                color: subtitleColor,
                                                fontSize: 12,
                                                decoration: TextDecoration.none,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 8),
                        _LabeledSlider(
                          label: 'Speed',
                          description: 'How fast it goes around.',
                          valueLabel:
                              '${(1.0 / eq.eightDSpeed.clamp(0.04, 0.5)).round()} s a lap',
                          value: (eq.eightDSpeed / 0.5).clamp(0.0, 1.0),
                          fg: fg,
                          muted: muted,
                          activeBg: activeBg,
                          onChanged: (v) => ctrl.setEightD(speed: 0.04 + v * 0.46),
                        ),
                        _LabeledSlider(
                          label: 'Depth',
                          description:
                              'How far it goes to the sides. Best with Crossfeed and the Stereo enhancer off.',
                          valueLabel: '${(eq.eightDDepth * 100).round()}%',
                          value: eq.eightDDepth,
                          fg: fg,
                          muted: muted,
                          activeBg: activeBg,
                          onChanged: (v) => ctrl.setEightD(depth: v),
                        ),
                      ],
                    ),
                ),
              ),
            ),
          ],
        ),

        if (!isOverlay) ...[
          const SizedBox(height: 22),
          const VyraDashedDivider(horizontalPadding: 0),
          const SizedBox(height: 14),
          Text(
            'Looking for something else?',
            style: TextStyle(color: muted, fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            'All changes sync live with Classic & Immersive Players.',
            style: TextStyle(color: muted, fontSize: 12.5),
          ),
        ],
      ],
    );

    if (!isOverlay) {
      return Column(
        children: [
          pinnedHeader,
          Expanded(child: list),
        ],
      );
    }

    return Column(
      children: [
        pinnedHeader,
        Expanded(
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.0, 0.04, 0.94, 1.0],
              colors: [
                Colors.transparent,
                Colors.white,
                Colors.white,
                Colors.transparent,
              ],
            ).createShader(rect),
            child: list,
          ),
        ),
      ],
    );
  }
}

class _EqCircleIconBtn extends StatelessWidget {
  const _EqCircleIconBtn({
    required this.icon,
    required this.tooltip,
    required this.fg,
    required this.bg,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final Color fg;
  final Color bg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: bg,
          ),
          child: Icon(icon, color: fg, size: 18),
        ),
      ),
    );
  }
}

class _EqSectionCard extends StatelessWidget {
  const _EqSectionCard({
    required this.bg,
    required this.title,
    required this.subtitle,
    required this.fg,
    required this.muted,
    required this.trailing,
    required this.children,
  });

  final Color bg;
  final String title;
  final String subtitle;
  final Color fg;
  final Color muted;
  final Widget trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isTransparentOverlay = fg == Colors.white && !tokens.isDark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        boxShadow: isTransparentOverlay ? null : tokens.softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: fg,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              trailing,
            ],
          ),
          ...children,
        ],
      ),
    );
  }
}

class _MiniCategory extends StatelessWidget {
  const _MiniCategory(this.label, this.color);
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 2),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.0,
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.enabled,
    required this.fg,
    required this.activeBg,
    required this.activeFg,
    required this.onToggle,
    this.description,
    this.muted,
  });

  final String label;
  final String? description;
  final bool enabled;
  final Color fg;
  final Color? muted;
  final Color activeBg;
  final Color activeFg;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: fg, fontSize: 14)),
                if (description != null && description!.isNotEmpty)
                  Text(
                    description!,
                    style: TextStyle(
                      color: muted ?? fg.withValues(alpha: 0.62),
                      fontSize: 11.5,
                      height: 1.25,
                    ),
                  ),
              ],
            ),
          ),
          Switch(
            value: enabled,
            activeThumbColor: activeFg,
            activeTrackColor: activeBg,
            onChanged: onToggle,
          ),
        ],
      ),
    );
  }
}

class _SwitchSliderRow extends StatelessWidget {
  const _SwitchSliderRow({
    required this.label,
    required this.enabled,
    required this.value,
    required this.fg,
    required this.muted,
    required this.activeBg,
    required this.activeFg,
    required this.onToggle,
    required this.onChanged,
    this.description,
  });

  final String label;
  final String? description;
  final bool enabled;
  final double value;
  final Color fg;
  final Color muted;
  final Color activeBg;
  final Color activeFg;
  final ValueChanged<bool> onToggle;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _SwitchRow(
          label: label,
          description: description,
          enabled: enabled,
          fg: fg,
          muted: muted,
          activeBg: activeBg,
          activeFg: activeFg,
          onToggle: onToggle,
        ),
        if (enabled)
          Slider(
            value: value.clamp(0.0, 1.0),
            activeColor: activeBg,
            inactiveColor: muted.withValues(alpha: 0.25),
            onChanged: onChanged,
          ),
      ],
    );
  }
}

class _LabeledSlider extends StatelessWidget {
  const _LabeledSlider({
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.fg,
    required this.muted,
    required this.activeBg,
    required this.onChanged,
    this.description,
  });

  final String label;
  final String? description;
  final String valueLabel;
  final double value;
  final Color fg;
  final Color muted;
  final Color activeBg;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: fg, fontSize: 13.5),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              valueLabel,
              style: TextStyle(
                color: muted,
                fontSize: 12.5,
                fontFeatures: VyraTheme.tabularFigures,
              ),
            ),
          ],
        ),
        if (description != null && description!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(
              description!,
              style: TextStyle(color: muted, fontSize: 11.5, height: 1.25),
            ),
          ),
        Slider(
          value: value.clamp(0.0, 1.0),
          activeColor: activeBg,
          inactiveColor: muted.withValues(alpha: 0.25),
          onChanged: onChanged,
        ),
      ],
    );
  }
}

/// Canonical parametric coordinates shared 1:1 with `VyraSpatialAudioProcessor.kt`.
/// Phase `p ∈ [0, 1)`, `theta = p * 2π`, returning `(x, y)` where:
/// - `x ∈ [-1 FULL LEFT, +1 FULL RIGHT]`
/// - `y ∈ [-1 BEHIND, +1 FRONT]`
class EightDSpatialMath {
  const EightDSpatialMath._();

  static (double x, double y) position(EightDPattern pattern, double phase01) {
    final p = phase01 % 1.0;
    final wrapped = p < 0 ? p + 1.0 : p;
    final theta = wrapped * 2.0 * math.pi;
    return switch (pattern) {
      EightDPattern.orbit => (
          math.cos(theta),
          math.sin(theta),
        ),
      EightDPattern.bounce => (
          math.cos(theta),
          0.0,
        ),
      EightDPattern.figure8 => (
          math.sin(theta),
          math.sin(2.0 * theta) * 0.65,
        ),
      EightDPattern.drift => (
          0.72 * math.sin(theta) + 0.28 * math.cos(theta * 1.618),
          0.68 * math.cos(theta * 0.75) + 0.32 * math.sin(theta * 1.35),
        ),
    };
  }

  /// Shortest signed circular delta from [current] to [target] in `[-0.5, 0.5]`.
  static double shortestCircularDelta(double current, double target) {
    var delta = (target - current) % 1.0;
    if (delta > 0.5) delta -= 1.0;
    if (delta < -0.5) delta += 1.0;
    return delta;
  }
}

class _EightDOrbitVisualizer extends ConsumerStatefulWidget {
  const _EightDOrbitVisualizer({
    required this.enabled,
    required this.pattern,
    required this.speed,
    required this.depth,
    required this.headColor,
  });

  final bool enabled;
  final EightDPattern pattern;
  final double speed;
  final double depth;
  final Color headColor;

  @override
  ConsumerState<_EightDOrbitVisualizer> createState() =>
      _EightDOrbitVisualizerState();
}

class _EightDOrbitVisualizerState extends ConsumerState<_EightDOrbitVisualizer>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  Ticker? _ticker;
  Timer? _syncTimer;
  double _phase01 = 0.0;
  Duration? _lastElapsed;
  bool _appResumed = true;
  bool _nativePlaying = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_onTick);
    _syncFromNative(force: true);
    _syncTickerAndTimer();
  }

  @override
  void didUpdateWidget(covariant _EightDOrbitVisualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pattern != widget.pattern ||
        (oldWidget.speed - widget.speed).abs() > 0.002 ||
        oldWidget.enabled != widget.enabled) {
      _syncFromNative(force: true);
    }
    _syncTickerAndTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    if (_appResumed) {
      _syncFromNative(force: true);
    }
    _syncTickerAndTimer();
  }

  bool get _shouldAnimate {
    final streamPlaying =
        ref.read(playbackSnapshotProvider).value?.isPlaying ?? false;
    return widget.enabled && _appResumed && (streamPlaying || _nativePlaying);
  }

  void _syncTickerAndTimer() {
    final active = _shouldAnimate;
    if (active) {
      if (_ticker != null && !_ticker!.isActive) {
        _lastElapsed = null;
        _ticker!.start();
      }
      _syncTimer ??= Timer.periodic(
        const Duration(milliseconds: 1200),
        (_) => _syncFromNative(force: false),
      );
    } else {
      _ticker?.stop();
      _syncTimer?.cancel();
      _syncTimer = null;
    }
  }

  Future<void> _syncFromNative({required bool force}) async {
    if (!mounted) return;
    final state = await ref.read(vyraPlatformBridgeProvider).get8dSpatialState();
    if (!mounted || state == null) return;
    final remotePhase = (state['phase'] as num?)?.toDouble();
    final remotePlaying = (state['isPlaying'] as bool?) ?? false;
    var changed = remotePlaying != _nativePlaying;
    _nativePlaying = remotePlaying;
    if (remotePhase != null) {
      final delta = EightDSpatialMath.shortestCircularDelta(_phase01, remotePhase);
      if (force || delta.abs() > 0.015) {
        _phase01 = (force ? remotePhase : (_phase01 + delta * 0.45)) % 1.0;
        if (_phase01 < 0) _phase01 += 1.0;
        changed = true;
      }
    }
    _syncTickerAndTimer();
    if (changed && mounted) setState(() {});
  }

  void _onTick(Duration elapsed) {
    final prev = _lastElapsed;
    _lastElapsed = elapsed;
    if (prev == null) return;
    final dt = ((elapsed - prev).inMicroseconds / 1e6).clamp(0.0, 0.05);
    final lapSeconds = (1.0 / widget.speed.clamp(0.04, 0.50)).clamp(2.0, 25.0);
    _phase01 = (_phase01 + dt / lapSeconds) % 1.0;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _syncTimer?.cancel();
    _ticker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      playbackSnapshotProvider.select((s) => s.value?.isPlaying ?? false),
      (prev, next) {
        if (prev != next) {
          _syncFromNative(force: true);
          _syncTickerAndTimer();
        }
      },
    );

    return RepaintBoundary(
      child: SizedBox(
        height: 122,
        width: double.infinity,
        child: CustomPaint(
          painter: _OrbitPainter(
            phase01: _phase01,
            pattern: widget.pattern,
            depth: widget.depth,
            headColor: widget.headColor.withValues(alpha: 0.82),
          ),
        ),
      ),
    );
  }
}

class _OrbitPainter extends CustomPainter {
  _OrbitPainter({
    required this.phase01,
    required this.pattern,
    required this.depth,
    required this.headColor,
  });

  final double phase01;
  final EightDPattern pattern;
  final double depth;
  final Color headColor;

  static const Color _violet = Color(0xFF9061FF);

  final Paint _trackPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.25
    ..strokeCap = StrokeCap.round;
  final Paint _headFillPaint = Paint()..style = PaintingStyle.fill;
  final Paint _headStrokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0
    ..strokeCap = StrokeCap.round;
  final Paint _cupPaint = Paint()..style = PaintingStyle.fill;
  final Paint _tailPaint = Paint()..style = PaintingStyle.fill;
  final Paint _glowPaint = Paint()
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9);
  final Paint _corePaint = Paint()..style = PaintingStyle.fill;

  Offset _screenPos(double p01, Offset center, double rx, double ry) {
    final (x, y) = EightDSpatialMath.position(pattern, p01);
    return Offset(center.dx + x * rx, center.dy + y * ry);
  }

  void _paintTrack(Canvas canvas, Offset center, double rx, double ry) {
    _trackPaint.color = Colors.white.withValues(alpha: 0.28);
    switch (pattern) {
      case EightDPattern.orbit:
        canvas.drawOval(
          Rect.fromCenter(center: center, width: rx * 2, height: ry * 2),
          _trackPaint,
        );
      case EightDPattern.bounce:
        canvas.drawLine(
          Offset(center.dx - rx, center.dy),
          Offset(center.dx + rx, center.dy),
          _trackPaint,
        );
        // Subtle end ticks
        canvas.drawCircle(
          Offset(center.dx - rx, center.dy),
          2.2,
          _cupPaint..color = Colors.white.withValues(alpha: 0.34),
        );
        canvas.drawCircle(
          Offset(center.dx + rx, center.dy),
          2.2,
          _cupPaint..color = Colors.white.withValues(alpha: 0.34),
        );
      case EightDPattern.figure8:
        final path = Path();
        const segs = 72;
        for (var i = 0; i <= segs; i++) {
          final pt = _screenPos(i / segs, center, rx, ry);
          if (i == 0) {
            path.moveTo(pt.dx, pt.dy);
          } else {
            path.lineTo(pt.dx, pt.dy);
          }
        }
        path.close();
        canvas.drawPath(path, _trackPaint);
      case EightDPattern.drift:
        canvas.drawOval(
          Rect.fromCenter(center: center, width: rx * 2.04, height: ry * 2.04),
          _trackPaint..color = Colors.white.withValues(alpha: 0.20),
        );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final rx = (size.width * 0.34) * (0.5 + 0.5 * depth);
    final ry = (size.height * 0.36) * (0.5 + 0.5 * depth);

    // 1. Exact pattern guide track
    _paintTrack(canvas, center, rx, ry);

    // 2. Top-down head-with-headphones silhouette at center
    _headFillPaint.color = headColor.withValues(alpha: 0.16);
    _headStrokePaint.color = headColor.withValues(alpha: 0.78);
    _cupPaint.color = headColor.withValues(alpha: 0.84);

    canvas.drawOval(
      Rect.fromCenter(center: center, width: 22, height: 26),
      _headFillPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: center, width: 22, height: 26),
      _headStrokePaint,
    );
    canvas.drawArc(
      Rect.fromCenter(center: center, width: 32, height: 18),
      math.pi,
      math.pi,
      false,
      _headStrokePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(center.dx - 16, center.dy + 1),
          width: 6,
          height: 14,
        ),
        const Radius.circular(3),
      ),
      _cupPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(center.dx + 16, center.dy + 1),
          width: 6,
          height: 14,
        ),
        const Radius.circular(3),
      ),
      _cupPaint,
    );

    // 3. Tapered parametric comet tail behind orbiting dot
    const steps = 14;
    const stepPhase = 0.0135;
    for (var i = steps; i >= 1; i--) {
      final frac = 1.0 - (i / (steps + 1));
      final p = _screenPos(phase01 - i * stepPhase, center, rx, ry);
      _tailPaint.color = _violet.withValues(alpha: 0.36 * frac * frac);
      canvas.drawCircle(p, 2.0 + 3.8 * frac, _tailPaint);
    }

    // 4. Glowing purple comet head locked to canonical (x, y)
    final dot = _screenPos(phase01, center, rx, ry);
    _glowPaint.color = _violet.withValues(alpha: 0.40);
    canvas.drawCircle(dot, 15, _glowPaint);
    _corePaint.color = _violet;
    canvas.drawCircle(dot, 6.5, _corePaint);
    _corePaint.color = Colors.white.withValues(alpha: 0.88);
    canvas.drawCircle(dot, 3.0, _corePaint);
  }

  @override
  bool shouldRepaint(covariant _OrbitPainter old) =>
      old.phase01 != phase01 ||
      old.pattern != pattern ||
      old.depth != depth ||
      old.headColor != headColor;
}
