import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/vyra_providers.dart';
import 'player_ambient_backdrop.dart';
import 'player_sheet_host.dart';
import 'vyra_live_audio_meter.dart';

/// Pure mathematical helpers for the Classic Player dual-ribbon liquid wave seekbar.
/// Exported for deterministic unit testing.
class WaveformMath {
  const WaveformMath._();

  static const double wavelength1Px = 112.0;
  static const double wavelength2Px = 84.0;
  static const double leftTaperPx = 28.0;
  static const double rightTaperPx = 32.0;

  /// Hermite smoothstep interpolation clamped to `[0, 1]`.
  static double smoothstep(double edge0, double edge1, double x) {
    final denom = (edge1 - edge0).abs() < 1e-6 ? 1e-6 : (edge1 - edge0);
    final t = ((x - edge0) / denom).clamp(0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
  }

  /// Computes normalized `(ribbon1, ribbon2)` heights at horizontal pixel [xPx]
  /// with constant spatial wavelength and zero-cliff Hermite smoothstep tapering.
  static (double, double) computeRibbonHeights({
    required double xPx,
    required double activeEndXPx,
    required double phase1,
    required double phase2,
    required double amplitudeScale,
    double leftTaperWidthPx = leftTaperPx,
    double rightTaperWidthPx = rightTaperPx,
    double wave1Px = wavelength1Px,
    double wave2Px = wavelength2Px,
  }) {
    if (activeEndXPx <= 1.0 || amplitudeScale <= 0.001) return (0.0, 0.0);
    const twoPi = math.pi * 2.0;
    final leftTaper = smoothstep(
      0.0,
      math.min(leftTaperWidthPx, activeEndXPx * 0.35),
      xPx,
    );
    final rightTaper = smoothstep(
      0.0,
      math.min(rightTaperWidthPx, activeEndXPx * 0.35),
      activeEndXPx - xPx,
    );
    final envelope = leftTaper * rightTaper * amplitudeScale;

    final raw1 = 0.50 +
        0.36 * math.sin((xPx / wave1Px) * twoPi - phase1) +
        0.14 * math.sin((xPx / (wave1Px * 0.62)) * twoPi + phase1 * 0.6);
    final raw2 = 0.46 +
        0.38 * math.sin((xPx / wave2Px) * twoPi + phase2 + 1.7) +
        0.14 * math.cos((xPx / (wave2Px * 0.7)) * twoPi - phase2 * 0.5);

    return (
      raw1.clamp(0.0, 1.0) * envelope,
      raw2.clamp(0.0, 1.0) * envelope,
    );
  }
}

/// Luminous dual-ribbon liquid waveform seekbar for Classic Player.
/// - Strictly isolates `playbackPositionProvider` inside this leaf widget.
/// - Lifecycle-gated 60/120fps `Ticker` running ONLY while `isPlaying && isVisible && appResumed`.
/// - Smoothly melts vertically to `0.0` over `750ms` (`Curves.fastOutSlowIn`) when paused.
class ClassicWaveformSeekbar extends ConsumerStatefulWidget {
  const ClassicWaveformSeekbar({
    super.key,
    required this.durationMs,
    required this.isPlaying,
    required this.isPlayerVisible,
    required this.accentColor,
    required this.badgeLabel,
    required this.onSeek,
    required this.onScrubHaptic,
  });

  final int durationMs;
  final bool isPlaying;
  final bool isPlayerVisible;
  final Color accentColor;
  final String badgeLabel;
  final ValueChanged<Duration> onSeek;
  final VoidCallback onScrubHaptic;

  @override
  ConsumerState<ClassicWaveformSeekbar> createState() =>
      _ClassicWaveformSeekbarState();
}

class _ClassicWaveformSeekbarState extends ConsumerState<ClassicWaveformSeekbar>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  Ticker? _ticker;
  late final AnimationController _amplitudeController;

  double _phase1 = 0.0;
  double _phase2 = 0.0;
  Duration? _lastElapsed;
  bool _appResumed = true;

  bool _isDragging = false;
  double _dragFraction = 0.0;
  int _lastHapticStep = -1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _amplitudeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
      value: widget.isPlaying ? 1.0 : 0.0,
    );
    _ticker = createTicker(_onTick);
    vyraPlayerTransitioning.addListener(_syncTicker);
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant ClassicWaveformSeekbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      if (widget.isPlaying) {
        _amplitudeController.animateTo(
          1.0,
          duration: const Duration(milliseconds: 520),
          curve: Curves.fastOutSlowIn,
        );
      } else {
        _amplitudeController.animateTo(
          0.0,
          duration: const Duration(milliseconds: 700),
          curve: Curves.fastOutSlowIn,
        );
      }
    }
    _syncTicker();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    _syncTicker();
  }

  void _syncTicker() {
    final shouldTick = widget.isPlayerVisible &&
        _appResumed &&
        !vyraPlayerTransitioning.value &&
        (widget.isPlaying || _amplitudeController.isAnimating);
    if (shouldTick) {
      if (_ticker != null && !_ticker!.isActive) {
        _lastElapsed = null;
        _ticker!.start();
      }
    } else {
      if (_ticker != null && _ticker!.isActive) {
        _ticker!.stop();
      }
    }
  }

  void _onTick(Duration elapsed) {
    final prev = _lastElapsed;
    _lastElapsed = elapsed;
    if (prev == null) return;
    final dt = (elapsed - prev).inMicroseconds / 1e6;
    final clampedDt = dt.clamp(0.0, 0.05);
    final posMs = ref.read(playbackPositionProvider).value?.inMilliseconds ?? 0;
    VyraLiveAudioMeter.sampleAtPosition(posMs);
    final energy = VyraLiveAudioMeter.energy.value;
    final speedBoost = 0.85 + 0.35 * energy.overallRms;
    _phase1 += clampedDt * 2.15 * speedBoost;
    _phase2 += clampedDt * 1.45 * speedBoost;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    vyraPlayerTransitioning.removeListener(_syncTicker);
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.dispose();
    _amplitudeController.dispose();
    super.dispose();
  }

  double _fractionFromLocalX(double x, double width) =>
      width <= 0 ? 0.0 : (x / width).clamp(0.0, 1.0);

  void _handleScrub(double fraction, {required bool isCommit}) {
    final step = (fraction * 40).round();
    if (step != _lastHapticStep) {
      _lastHapticStep = step;
      widget.onScrubHaptic();
    }
    if (isCommit) {
      final targetMs = (fraction * widget.durationMs).round();
      widget.onSeek(Duration(milliseconds: targetMs));
    }
  }

  @override
  Widget build(BuildContext context) {
    final posMs = ref.watch(
      playbackPositionProvider.select((v) => v.value?.inMilliseconds ?? 0),
    );
    final safeDuration = widget.durationMs > 0 ? widget.durationMs : 1;
    final liveFraction = (posMs / safeDuration).clamp(0.0, 1.0);
    final progress = _isDragging ? _dragFraction : liveFraction;
    final shownCurrentMs = _isDragging
        ? (_dragFraction * widget.durationMs).round()
        : posMs;

    final waveTint = Color.lerp(widget.accentColor, Colors.white, 0.58)!;
    // Smooth organic shimmer fallback before PCM envelope finishes decoding (0:01–0:04).
    final energy = VyraLiveAudioMeter.energy.value;
    final hasLiveEnergy = energy.overallRms > 0.04;
    final fallbackOrganic = 0.66 + 0.14 * math.sin(_phase1 * 0.9);
    final organicAmp = hasLiveEnergy
        ? (0.72 + 0.28 * (energy.bassEnergy * 0.6 + energy.vocalMidEnergy * 0.4))
        : fallbackOrganic;
    final ampScale = _amplitudeController.value * organicAmp;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) {
                final f = _fractionFromLocalX(d.localPosition.dx, width);
                _handleScrub(f, isCommit: true);
              },
              onHorizontalDragStart: (d) {
                _lastHapticStep = -1;
                setState(() {
                  _isDragging = true;
                  _dragFraction = _fractionFromLocalX(d.localPosition.dx, width);
                });
                _handleScrub(_dragFraction, isCommit: false);
              },
              onHorizontalDragUpdate: (d) {
                final f = _fractionFromLocalX(d.localPosition.dx, width);
                setState(() => _dragFraction = f);
                _handleScrub(f, isCommit: false);
              },
              onHorizontalDragEnd: (_) {
                final commit = _dragFraction;
                setState(() => _isDragging = false);
                _handleScrub(commit, isCommit: true);
              },
              onHorizontalDragCancel: () => setState(() => _isDragging = false),
              child: SizedBox(
                height: 48,
                width: width,
                child: CustomPaint(
                  painter: _DualRibbonWavePainter(
                    progress: progress,
                    phase1: _phase1,
                    phase2: _phase2,
                    amplitudeScale: ampScale,
                    waveTintColor: waveTint,
                    knobCoreColor: Color.lerp(widget.accentColor, Colors.white, 0.28)!,
                    isDragging: _isDragging,
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text(
              formatPlayerTimeMs(shownCurrentMs),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.84),
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
                decoration: TextDecoration.none,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Container(
                    height: 22,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color.fromRGBO(255, 255, 255, 0.18),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Text(
                      widget.badgeLabel,
                      maxLines: 1,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.86),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.7,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatPlayerTimeMs(widget.durationMs),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.84),
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
                decoration: TextDecoration.none,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DualRibbonWavePainter extends CustomPainter {
  const _DualRibbonWavePainter({
    required this.progress,
    required this.phase1,
    required this.phase2,
    required this.amplitudeScale,
    required this.waveTintColor,
    required this.knobCoreColor,
    required this.isDragging,
  });

  final double progress;
  final double phase1;
  final double phase2;
  final double amplitudeScale;
  final Color waveTintColor;
  final Color knobCoreColor;
  final bool isDragging;

  @override
  void paint(Canvas canvas, Size size) {
    final baselineY = size.height - 14.0;
    final activeX = (size.width * progress).clamp(0.0, size.width);
    final maxWaveH = size.height - 20.0;

    // 1. Unplayed baseline (4.0px, White 26%)
    canvas.drawLine(
      Offset(activeX, baselineY),
      Offset(size.width, baselineY),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.26)
        ..strokeWidth = 4.0
        ..strokeCap = StrokeCap.round,
    );

    // 2. Dual silk-ribbon waves (clipped strictly to activeX, faded smoothly at tiny progress to avoid vertical spike!)
    final widthFade = WaveformMath.smoothstep(4.0, 26.0, activeX);
    final effectiveAmp = amplitudeScale * widthFade;
    if (activeX > 4.0 && effectiveAmp > 0.01) {
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, 0, activeX, size.height));
      const step = 3.0;
      final p1 = Path()..moveTo(0, baselineY);
      final p1Top = Path();
      final p2 = Path()..moveTo(0, baselineY);

      var first = true;
      for (double x = 0; x <= activeX; x += step) {
        final (h1, h2) = WaveformMath.computeRibbonHeights(
          xPx: x,
          activeEndXPx: activeX,
          phase1: phase1,
          phase2: phase2,
          amplitudeScale: effectiveAmp,
        );
        final y1 = baselineY - h1 * maxWaveH;
        final y2 = baselineY - h2 * maxWaveH * 0.88;
        p1.lineTo(x, y1);
        p2.lineTo(x, y2);
        if (first) {
          p1Top.moveTo(x, y1);
          first = false;
        } else {
          p1Top.lineTo(x, y1);
        }
      }
      p1
        ..lineTo(activeX, baselineY)
        ..close();
      p2
        ..lineTo(activeX, baselineY)
        ..close();

      // Ribbon 2 (back silk fill — NO outline!)
      canvas.drawPath(
        p2,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              waveTintColor.withValues(alpha: 0.22),
              waveTintColor.withValues(alpha: 0.40),
            ],
          ).createShader(Rect.fromLTWH(0, 0, activeX, baselineY)),
      );

      // Ribbon 1 (front luminous silk fill + ultra-soft 0.6px top sheen)
      canvas.drawPath(
        p1,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              waveTintColor.withValues(alpha: 0.32),
              waveTintColor.withValues(alpha: 0.56),
            ],
          ).createShader(Rect.fromLTWH(0, 0, activeX, baselineY)),
      );
      canvas.drawPath(
        p1Top,
        Paint()
          ..color = waveTintColor.withValues(alpha: 0.40)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6
          ..strokeCap = StrokeCap.round,
      );
      canvas.restore();
    }

    // 3. Glowing played baseline (4.8px played + 9px soft halo @ 18%, clipped to playedRect!)
    if (activeX > 1.5) {
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, baselineY - 12, activeX, 24));
      canvas.drawLine(
        Offset(0, baselineY),
        Offset(activeX, baselineY),
        Paint()
          ..color = waveTintColor.withValues(alpha: 0.18)
          ..strokeWidth = 9.0
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawLine(
        Offset(0, baselineY),
        Offset(activeX, baselineY),
        Paint()
          ..color = waveTintColor.withValues(alpha: 0.94)
          ..strokeWidth = 4.8
          ..strokeCap = StrokeCap.round,
      );
      canvas.restore();
    }

    // 4. Glowing ring-knob thumb (16px resting, 19px on drag)
    final center = Offset(activeX, baselineY);
    final outerRadius = (isDragging ? 19.0 : 16.0) / 2.0;

    // Soft radial outer halo (`16px` radius)
    canvas.drawCircle(
      center,
      16.0,
      Paint()
        ..shader = RadialGradient(
          colors: [
            waveTintColor.withValues(alpha: isDragging ? 0.56 : 0.44),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: center, radius: 16.0)),
    );

    // Bright harmonious inner core (NEVER dark muddy black!)
    canvas.drawCircle(center, outerRadius, Paint()..color = knobCoreColor);

    // Crisp 2.8px pure white outer ring
    canvas.drawCircle(
      center,
      outerRadius,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8,
    );
  }

  @override
  bool shouldRepaint(covariant _DualRibbonWavePainter old) =>
      old.progress != progress ||
      old.phase1 != phase1 ||
      old.phase2 != phase2 ||
      old.amplitudeScale != amplitudeScale ||
      old.waveTintColor != waveTintColor ||
      old.isDragging != isDragging;
}
