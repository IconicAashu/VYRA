import 'dart:ui';

import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../ui/components/liquid_glass_surface.dart';
import '../../ui/components/vyra_artwork_image.dart';
import '../../ui/components/vyra_fading_text.dart';
import '../../ui/components/vyra_nav_icons.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../player/player_sheet_host.dart';
import '../../ui/theme/vyra_motion.dart';
import '../../ui/theme/vyra_theme.dart';
import 'floating_nav_dock.dart';

/// Seamless edge-to-edge full-bleed-left artwork-tinted frosted glass Mini-Player.
/// - Expanded (`compactProgress: 0.0`): `height: 62`, `radius: 31`
/// - Compact (`compactProgress: 1.0`): `height: 54`, `radius: 27` (`Next` collapses!)
/// - Full-height left-bleed cover (`width: 88`) dissolves via horizontal `ShaderMask`
///   into the artwork-tinted glass with ZERO seam and adaptive ink contrast!
/// - Horizontal drag (`±26px` live offset + spring snap-back) skips Next / Previous track.
/// - ONE single widget instance throughout 2-tier <-> 3-island morph (ZERO ghost overlap!).
class VyraFloatingMiniPlayer extends ConsumerStatefulWidget {
  const VyraFloatingMiniPlayer({
    super.key,
    required this.song,
    required this.isPlaying,
    required this.onTap,
    required this.onPlayPause,
    required this.onNext,
    this.onPrevious,
    this.onDismiss,
    this.compact = false,
    this.compactProgress,
  });

  final Song song;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback onPlayPause;
  final VoidCallback onNext;
  final VoidCallback? onPrevious;
  final VoidCallback? onDismiss;
  final bool compact;
  final double? compactProgress;

  /// Resolves frosted glass start/end fill, shadow tint, and high-contrast adaptive ink.
  /// - Dark / saturated covers -> rich tinted glass (`alpha: 0.70–0.76`) + `#FFFFFF` ink.
  /// - Very bright pastel covers -> milky-pastel glass (`alpha: 0.80–0.84`) + `#18181D` ink.
  static (Color start, Color end, Color shadow, Color ink, bool useDarkInk)
      resolveGlassPalette(
    Color? seed,
    Color? secondary,
    bool isDark,
  ) {
    if (seed == null) {
      final base = isDark ? const Color(0xFF232533) : const Color(0xFF393E52);
      return (
        base.withValues(alpha: 0.74),
        base.withValues(alpha: 0.68),
        base.withValues(alpha: isDark ? 0.34 : 0.20),
        Colors.white,
        false,
      );
    }

    final hsl = HSLColor.fromColor(seed);
    final isVeryLightPastel = !isDark && hsl.lightness > 0.72;
    if (isVeryLightPastel) {
      final start = HSLColor.fromAHSL(
        1.0,
        hsl.hue,
        hsl.saturation.clamp(0.18, 0.48),
        hsl.lightness.clamp(0.84, 0.93),
      ).toColor();
      final end = HSLColor.fromAHSL(
        1.0,
        (hsl.hue + 14) % 360,
        hsl.saturation.clamp(0.18, 0.45),
        (hsl.lightness - 0.04).clamp(0.78, 0.90),
      ).toColor();
      return (
        start.withValues(alpha: 0.84),
        end.withValues(alpha: 0.80),
        start.withValues(alpha: 0.20),
        const Color(0xFF18181D),
        true,
      );
    }

    final sat = hsl.saturation < 0.08
        ? 0.22
        : hsl.saturation.clamp(0.42, 0.86);
    final primaryL = isDark
        ? hsl.lightness.clamp(0.24, 0.42)
        : hsl.lightness.clamp(0.30, 0.48);
    final start = HSLColor.fromAHSL(1.0, hsl.hue, sat, primaryL).toColor();

    final secHsl = secondary != null ? HSLColor.fromColor(secondary) : null;
    final endHue = secHsl != null ? secHsl.hue : (hsl.hue + 18) % 360;
    final endSat = secHsl != null
        ? secHsl.saturation.clamp(0.36, 0.82)
        : (sat * 0.90).clamp(0.20, 0.82);
    final endL = isDark
        ? (primaryL - 0.05).clamp(0.18, 0.36)
        : (primaryL - 0.04).clamp(0.24, 0.44);
    final end = HSLColor.fromAHSL(1.0, endHue, endSat, endL).toColor();

    final blendedLum =
        (start.computeLuminance() + end.computeLuminance()) * 0.5;
    final useDarkInk = blendedLum > 0.62;
    return (
      start.withValues(alpha: 0.74),
      end.withValues(alpha: 0.68),
      start.withValues(alpha: isDark ? 0.32 : 0.20),
      useDarkInk ? const Color(0xFF18181D) : Colors.white,
      useDarkInk,
    );
  }

  @override
  ConsumerState<VyraFloatingMiniPlayer> createState() =>
      _VyraFloatingMiniPlayerState();
}

class _VyraFloatingMiniPlayerState extends ConsumerState<VyraFloatingMiniPlayer>
    with TickerProviderStateMixin {
  late final AnimationController _dragOffset;
  late final AnimationController _dragY;
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();
    _dragOffset = AnimationController.unbounded(vsync: this, value: 0.0);
    _dragY = AnimationController.unbounded(vsync: this, value: 0.0);
  }

  @override
  void dispose() {
    _dragOffset.dispose();
    _dragY.dispose();
    super.dispose();
  }

  void _onHorizontalDragUpdate(DragUpdateDetails d) {
    if (_isDismissing) return;
    final next = (_dragOffset.value + (d.primaryDelta ?? 0.0))
        .clamp(-26.0, 26.0);
    _dragOffset.value = next;
  }

  void _onHorizontalDragEnd(DragEndDetails d) {
    if (_isDismissing) return;
    final dx = _dragOffset.value;
    final vx = d.primaryVelocity ?? 0.0;
    if (dx <= -18.0 || vx < -320.0) {
      widget.onNext();
    } else if (dx >= 18.0 || vx > 320.0) {
      (widget.onPrevious ?? widget.onNext)();
    }
    _dragOffset.animateWith(
      SpringSimulation(
        SpringDescription.withDampingRatio(
          mass: 1.0,
          stiffness: 420.0,
          ratio: 0.78,
        ),
        _dragOffset.value,
        0.0,
        0.0,
      ),
    );
  }

  void _onVerticalDragUpdate(DragUpdateDetails d) {
    if (_isDismissing) return;
    final dy = d.primaryDelta ?? 0.0;
    final next = (_dragY.value + dy).clamp(-28.0, 88.0);
    _dragY.value = next;
  }

  void _onVerticalDragEnd(DragEndDetails d) {
    if (_isDismissing) return;
    final dy = _dragY.value;
    final vy = d.primaryVelocity ?? 0.0;
    if (dy <= -24.0 || vy < -260.0) {
      _snapBackY();
      widget.onTap();
      return;
    }
    if ((dy >= 36.0 || vy > 420.0) && widget.onDismiss != null) {
      _isDismissing = true;
      _dragY
          .animateTo(
            96.0,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInCubic,
          )
          .whenComplete(() {
        if (mounted) {
          _isDismissing = false;
          _dragY.value = 0.0;
        }
        widget.onDismiss?.call();
      });
      return;
    }
    _snapBackY();
  }

  void _snapBackY() {
    _dragY.animateWith(
      SpringSimulation(
        SpringDescription.withDampingRatio(
          mass: 1.0,
          stiffness: 420.0,
          ratio: 0.80,
        ),
        _dragY.value,
        0.0,
        0.0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final song = widget.song;
    final isPlaying = widget.isPlaying;
    final palette = ref
        .watch(
          vyraPaletteProvider(
            ArtworkRequest.fromSong(song, sizePx: 64),
          ),
        )
        .value;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final seedColor = palette != null ? Color(palette.primaryArgb) : null;
    final secondaryColor =
        palette != null ? Color(palette.secondaryArgb) : null;
    final (tintStart, tintEnd, shadowColor, ink, useDarkInk) =
        VyraFloatingMiniPlayer.resolveGlassPalette(
      seedColor,
      secondaryColor,
      isDark,
    );

    final ct = (widget.compactProgress ?? (widget.compact ? 1.0 : 0.0))
        .clamp(0.0, 1.0);
    final height = lerpDouble(62.0, 54.0, ct)!;
    final radius = lerpDouble(31.0, 27.0, ct)!;
    final coverWidth = lerpDouble(88.0, 74.0, ct)!;
    final textLeft = lerpDouble(68.0, 58.0, ct)!;
    final nextFactor = (1.0 - ct).clamp(0.0, 1.0);
    final nextOpacity = (1.0 - ct * 1.45).clamp(0.0, 1.0);
    final btnFill = useDarkInk
        ? Colors.black.withValues(alpha: 0.12)
        : Colors.white.withValues(alpha: 0.26);

    return AnimatedBuilder(
      animation: Listenable.merge([_dragOffset, _dragY]),
      builder: (_, child) {
        final dy = _dragY.value;
        final dismissT = dy > 0 ? (dy / 76.0).clamp(0.0, 1.0) : 0.0;
        final opacity = (1.0 - 0.70 * dismissT).clamp(0.0, 1.0);
        return Opacity(
          opacity: opacity,
          child: Transform.translate(
            offset: Offset(_dragOffset.value, dy.clamp(-14.0, 96.0)),
            child: child,
          ),
        );
      },
      child: GestureDetector(
        key: const ValueKey('mini_player_gesture'),
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: _onHorizontalDragUpdate,
        onHorizontalDragEnd: _onHorizontalDragEnd,
        onVerticalDragUpdate: _onVerticalDragUpdate,
        onVerticalDragEnd: _onVerticalDragEnd,
        onVerticalDragCancel: _snapBackY,
        child: VyraPressScale(
          pressedScale: 0.985,
          onTap: widget.onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              boxShadow: [
                BoxShadow(
                  color: shadowColor,
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                  spreadRadius: -3,
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.12),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: ValueListenableBuilder<double>(
                valueListenable: vyraPlayerMorphProgress,
                builder: (_, morphT, child) => morphT > 0.22
                    ? child!
                    : BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                        child: child,
                      ),
                child: SizedBox(
                  height: height,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // 1. Dynamic artwork-tinted frosted glass base (340ms smooth crossfade)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 340),
                        curve: Curves.easeOutCubic,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [tintStart, tintEnd],
                          ),
                        ),
                      ),

                      // 2. Full-height left-bleed seamless dissolving album cover (hidden during shared-cover flight!)
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        width: coverWidth,
                        child: ValueListenableBuilder<bool>(
                          valueListenable: vyraHideRestingArtwork,
                          builder: (_, hideResting, child) => Offstage(
                            offstage: hideResting,
                            child: child,
                          ),
                          child: ShaderMask(
                            key: const ValueKey('mini_player_bleed_mask'),
                            blendMode: BlendMode.dstIn,
                            shaderCallback: (rect) => const LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              stops: [0.0, 0.38, 0.62, 0.85, 1.0],
                              colors: [
                                Colors.white,
                                Color(0xEBFFFFFF),
                                Color(0x73FFFFFF),
                                Color(0x14FFFFFF),
                                Colors.transparent,
                              ],
                            ).createShader(rect),
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 320),
                              child: VyraArtworkImage.fromSong(
                                song,
                                key: ValueKey('mini_art_${song.id}'),
                                sizePx: 220,
                                width: coverWidth,
                                height: height,
                                borderRadius: BorderRadius.zero,
                                showBorder: false,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                      ),

                      // 3. Text & Right Circular Frosted Buttons
                      Padding(
                        padding: EdgeInsets.only(left: textLeft, right: 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 220),
                                transitionBuilder: (child, anim) =>
                                    FadeTransition(
                                  opacity: anim,
                                  child: SlideTransition(
                                    position: Tween<Offset>(
                                      begin: const Offset(0, 0.22),
                                      end: Offset.zero,
                                    ).animate(
                                      CurvedAnimation(
                                        parent: anim,
                                        curve: Curves.easeOutCubic,
                                      ),
                                    ),
                                    child: child,
                                  ),
                                ),
                                child: Column(
                                  key: ValueKey('mini_meta_${song.id}'),
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    VyraFadingText(
                                      song.title,
                                      useShaderFade: true,
                                      fadeWidth: 20,
                                      style: TextStyle(
                                        color: ink,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        height: 1.18,
                                        decoration: TextDecoration.none,
                                      ),
                                    ),
                                    VyraFadingText(
                                      song.artist,
                                      useShaderFade: true,
                                      fadeWidth: 20,
                                      style: TextStyle(
                                        color: ink.withValues(alpha: 0.82),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w400,
                                        height: 1.18,
                                        decoration: TextDecoration.none,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            VyraPressScale(
                              pressedScale: 0.88,
                              onTap: widget.onPlayPause,
                              child: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: btnFill,
                                ),
                                child: Icon(
                                  isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  color: ink,
                                  size: 22,
                                ),
                              ),
                            ),
                            if (nextFactor > 0.005)
                              ClipRect(
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  widthFactor: nextFactor,
                                  child: Opacity(
                                    opacity: nextOpacity,
                                    child: Padding(
                                      padding: const EdgeInsets.only(left: 8),
                                      child: IgnorePointer(
                                        ignoring: ct > 0.5,
                                        child: VyraPressScale(
                                          pressedScale: 0.88,
                                          onTap: widget.onNext,
                                          child: Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: btnFill,
                                            ),
                                            child: Icon(
                                              Icons.skip_next_rounded,
                                              color: ink,
                                              size: 21,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),

                      // 4. Delicate 0.85px specular rim border
                      IgnorePointer(
                        child: CustomPaint(
                          painter: _SpecularRimPainter(
                            radius: radius,
                            strokeWidth: 0.85,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SpecularRimPainter extends CustomPainter {
  const _SpecularRimPainter({
    required this.radius,
    required this.strokeWidth,
  });

  final double radius;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(strokeWidth / 2),
      Radius.circular(radius),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.45, 1.0],
        colors: [
          Colors.white.withValues(alpha: 0.42),
          Colors.white.withValues(alpha: 0.18),
          Colors.white.withValues(alpha: 0.12),
        ],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _SpecularRimPainter old) =>
      old.radius != radius || old.strokeWidth != strokeWidth;
}

/// Standalone 3-Island Compact Row (retained for isolated widget tests / previews).
class VyraCompactThreeIslands extends StatelessWidget {
  const VyraCompactThreeIslands({
    super.key,
    required this.activeTabIndex,
    required this.song,
    required this.isPlaying,
    required this.onExpandTap,
    required this.onMiniPlayerTap,
    required this.onPlayPause,
    required this.onNext,
    required this.onSearchTap,
  });

  final int activeTabIndex;
  final Song? song;
  final bool isPlaying;
  final VoidCallback onExpandTap;
  final VoidCallback onMiniPlayerTap;
  final VoidCallback onPlayPause;
  final VoidCallback onNext;
  final VoidCallback onSearchTap;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final meta = VyraNavTabMeta.all[activeTabIndex.clamp(0, 3)];
    final tint = isDark
        ? const Color(0xFF1E1E24).withValues(alpha: 0.92)
        : Colors.white.withValues(alpha: 0.92);
    final rimColor = isDark
        ? Colors.white.withValues(alpha: 0.22)
        : Colors.white.withValues(alpha: 0.92);
    final iconColor = isDark ? Colors.white : const Color(0xFF141418);
    final isOnSearch = activeTabIndex == 3;

    return SizedBox(
      height: 54,
      child: Row(
        children: [
          VyraPressScale(
            pressedScale: 0.90,
            onTap: onExpandTap,
            child: LiquidGlassSurface(
              width: 52,
              height: 52,
              borderRadius: BorderRadius.circular(50),
              enableBlur: false,
              tintColor: tint,
              borderColor: rimColor,
              borderWidth: 0.8,
              child: Center(
                child: SizedBox.square(
                  dimension: 22.0,
                  child: isOnSearch
                      ? VyraHomeNavIcon(
                          isActive: false,
                          color: iconColor,
                          size: 22.0,
                        )
                      : VyraNavIcon(
                          tabIndex: meta.tabIndex,
                          isActive: true,
                          color: iconColor,
                          size: 22.0,
                        ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: song != null
                ? VyraFloatingMiniPlayer(
                    song: song!,
                    isPlaying: isPlaying,
                    compact: true,
                    onTap: onMiniPlayerTap,
                    onPlayPause: onPlayPause,
                    onNext: onNext,
                  )
                : const SizedBox.shrink(),
          ),
          const SizedBox(width: 10),
          VyraPressScale(
            pressedScale: 0.90,
            onTap: onSearchTap,
            child: LiquidGlassSurface(
              width: 52,
              height: 52,
              borderRadius: BorderRadius.circular(50),
              enableBlur: false,
              tintColor: tint,
              borderColor: rimColor,
              borderWidth: 0.8,
              child: Center(
                child: SizedBox.square(
                  dimension: 22.0,
                  child: VyraSearchNavIcon(
                    isActive: isOnSearch,
                    color: iconColor,
                    size: 22.0,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// TRUE SINGLE-MINI-PLAYER spring morph (`SpringSimulation(0.86, 380)`).
/// Guarantees ZERO ghost/double mini-player overlap!
class VyraDockCompactMorph extends StatefulWidget {
  const VyraDockCompactMorph({
    super.key,
    required this.isCompact,
    required this.activeTabIndex,
    required this.song,
    required this.isPlaying,
    required this.onExpandTap,
    required this.onMiniPlayerTap,
    required this.onPlayPause,
    required this.onNext,
    this.onPrevious,
    this.onDismissMiniPlayer,
    required this.onSearchTap,
    this.onTabSelected,
    this.onActiveTabReselected,
    this.onHaptic,
    this.splashNavProgress = 1.0,
    this.splashMiniProgress = 1.0,
  });

  final bool isCompact;
  final int activeTabIndex;
  final Song? song;
  final bool isPlaying;
  final VoidCallback onExpandTap;
  final VoidCallback onMiniPlayerTap;
  final VoidCallback onPlayPause;
  final VoidCallback onNext;
  final VoidCallback? onPrevious;
  final VoidCallback? onDismissMiniPlayer;
  final VoidCallback onSearchTap;
  final ValueChanged<int>? onTabSelected;
  final ValueChanged<int>? onActiveTabReselected;
  final ValueChanged<String>? onHaptic;
  final double splashNavProgress;
  final double splashMiniProgress;

  @override
  State<VyraDockCompactMorph> createState() => _VyraDockCompactMorphState();
}

class _VyraDockCompactMorphState extends State<VyraDockCompactMorph>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(
      vsync: this,
      value: widget.isCompact && widget.song != null ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant VyraDockCompactMorph oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldShow = oldWidget.isCompact && oldWidget.song != null;
    final newShow = widget.isCompact && widget.song != null;
    if (oldShow != newShow) {
      final sim = SpringSimulation(
        VyraMotion.compactMorphSpring,
        _controller.value,
        newShow ? 1.0 : 0.0,
        0.0,
      );
      _controller.animateWith(sim);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasSong = widget.song != null;
    final navT = widget.splashNavProgress;
    final miniT = widget.splashMiniProgress;
    final navDy = (1.0 - navT) * 110.0;
    final navEntranceScale = 0.94 + 0.06 * navT.clamp(0.0, 1.15);
    final navAlpha = (navT / 0.35).clamp(0.0, 1.0);
    final miniDy = (1.0 - miniT) * 115.0;
    final miniEntranceScale = 0.95 + 0.05 * miniT.clamp(0.0, 1.15);
    final miniAlpha = (miniT / 0.35).clamp(0.0, 1.0);

    if (!hasSong) {
      return Opacity(
        opacity: navAlpha,
        child: Transform.translate(
          offset: Offset(0, navDy),
          child: Transform.scale(
            scale: navEntranceScale,
            alignment: Alignment.bottomCenter,
            child: VyraFloatingNavDock(
              selectedIndex: widget.activeTabIndex,
              onTabSelected: widget.onTabSelected ?? (_) {},
              onActiveTabReselected: widget.onActiveTabReselected ?? (_) {},
              onHaptic: widget.onHaptic ?? (_) {},
            ),
          ),
        ),
      );
    }

    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final meta = VyraNavTabMeta.all[widget.activeTabIndex.clamp(0, 3)];
    final circleTint = isDark
        ? const Color(0xFF1E1E24).withValues(alpha: 0.92)
        : Colors.white.withValues(alpha: 0.92);
    final circleRim = isDark
        ? Colors.white.withValues(alpha: 0.22)
        : Colors.white.withValues(alpha: 0.92);
    final iconColor = isDark ? Colors.white : const Color(0xFF141418);
    final isOnSearch = widget.activeTabIndex == 3;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final ct = _controller.value.clamp(0.0, 1.0);
        final navOpacity = (1.0 - ct / 0.55).clamp(0.0, 1.0);
        final navScale = 1.0 - 0.06 * ct;
        final islandT = ((ct - 0.35) / 0.65).clamp(0.0, 1.0);
        final islandScale = 0.72 + 0.28 * islandT;

        final sideInset = lerpDouble(0.0, 62.0, ct)!;
        final miniBottom = lerpDouble(74.0, 0.0, ct)!;
        final totalHeight = lerpDouble(136.0, 54.0, ct)!;

        return SizedBox(
          height: totalHeight,
          child: Stack(
            alignment: Alignment.bottomCenter,
            clipBehavior: Clip.none,
            children: [
              // 1. Icon-Only Nav Dock
              if (navOpacity > 0.01)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    ignoring: ct > 0.5,
                    child: Opacity(
                      opacity: navOpacity * navAlpha,
                      child: Transform.translate(
                        offset: Offset(0, navDy),
                        child: Transform.scale(
                          scale: navScale * navEntranceScale,
                          alignment: Alignment.bottomCenter,
                          child: ValueListenableBuilder<double>(
                            valueListenable: vyraPlayerMorphProgress,
                            builder: (_, morphT, dockChild) {
                              final slideT =
                                  ((morphT - 0.18) / 0.27).clamp(0.0, 1.0);
                              return Opacity(
                                opacity: (1.0 - slideT).clamp(0.0, 1.0),
                                child: Transform.translate(
                                  offset: Offset(0, 28.0 * slideT),
                                  child: dockChild,
                                ),
                              );
                            },
                            child: Center(
                              child: VyraFloatingNavDock(
                                selectedIndex: widget.activeTabIndex,
                                onTabSelected: widget.onTabSelected ?? (_) {},
                                onActiveTabReselected:
                                    widget.onActiveTabReselected ?? (_) {},
                                onHaptic: widget.onHaptic ?? (_) {},
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              // 2. Left 52×52 Active-Tab Glass Circle
              if (islandT > 0.01)
                Positioned(
                  left: 0,
                  bottom: 1,
                  child: IgnorePointer(
                    ignoring: ct <= 0.5,
                    child: Opacity(
                      opacity: islandT,
                      child: Transform.scale(
                        scale: islandScale,
                        child: VyraPressScale(
                          pressedScale: 0.90,
                          onTap: widget.onExpandTap,
                          child: LiquidGlassSurface(
                            key: const ValueKey('compact_left_island'),
                            width: 52,
                            height: 52,
                            borderRadius: BorderRadius.circular(50),
                            enableBlur: false,
                            tintColor: circleTint,
                            borderColor: circleRim,
                            borderWidth: 0.8,
                            child: Center(
                              child: SizedBox.square(
                                dimension: 22.0,
                                child: isOnSearch
                                    ? VyraHomeNavIcon(
                                        isActive: false,
                                        color: iconColor,
                                        size: 22.0,
                                      )
                                    : VyraNavIcon(
                                        tabIndex: meta.tabIndex,
                                        isActive: true,
                                        color: iconColor,
                                        size: 22.0,
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              // 3. Right 52×52 Search Glass Circle
              if (islandT > 0.01)
                Positioned(
                  right: 0,
                  bottom: 1,
                  child: IgnorePointer(
                    ignoring: ct <= 0.5,
                    child: Opacity(
                      opacity: islandT,
                      child: Transform.scale(
                        scale: islandScale,
                        child: VyraPressScale(
                          pressedScale: 0.90,
                          onTap: widget.onSearchTap,
                          child: LiquidGlassSurface(
                            key: const ValueKey('compact_right_island'),
                            width: 52,
                            height: 52,
                            borderRadius: BorderRadius.circular(50),
                            enableBlur: false,
                            tintColor: circleTint,
                            borderColor: circleRim,
                            borderWidth: 0.8,
                            child: Center(
                              child: SizedBox.square(
                                dimension: 22.0,
                                child: VyraSearchNavIcon(
                                  isActive: isOnSearch,
                                  color: iconColor,
                                  size: 22.0,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              // 4. SINGLE Continuous Full-Bleed-Left Mini-Player
              Positioned(
                left: sideInset,
                right: sideInset,
                bottom: miniBottom,
                child: Opacity(
                  opacity: miniAlpha,
                  child: Transform.translate(
                    offset: Offset(0, miniDy),
                    child: Transform.scale(
                      scale: miniEntranceScale,
                      alignment: Alignment.bottomCenter,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: ValueListenableBuilder<double>(
                            valueListenable: vyraPlayerMorphProgress,
                            builder: (_, morphT, miniChild) {
                              // Smoothly reveal resting Mini-Player capsule + Play/Next + blur
                              // across 0.24 -> 0.12 (ALREADY 1.0 BEFORE morph fill fades!)
                              final restAlpha =
                                  ((0.24 - morphT) / 0.12).clamp(0.0, 1.0);
                              return Opacity(
                                opacity: restAlpha,
                                child: miniChild,
                              );
                            },
                            child: VyraFloatingMiniPlayer(
                              key: vyraMiniPlayerAnchorKey,
                              song: widget.song!,
                              isPlaying: widget.isPlaying,
                              compactProgress: ct,
                              onTap: widget.onMiniPlayerTap,
                              onPlayPause: widget.onPlayPause,
                              onNext: widget.onNext,
                              onPrevious: widget.onPrevious,
                              onDismiss: widget.onDismissMiniPlayer,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Directional scroll hysteresis tracker that ignores overscroll bounce (`metrics.outOfRange`)
/// so bottom rubber-band bounce NEVER flickers 3-island compact mode!
class VyraCompactScrollTracker {
  double _lastPixels = 0;
  double _downAccum = 0;
  double _upAccum = 0;
  bool isCompact = false;

  bool handleNotification(ScrollNotification notification) {
    final metrics = notification.metrics;
    if (metrics.axis != Axis.vertical) return false;
    if (notification.depth > 1) return false;

    if (metrics.outOfRange ||
        metrics.pixels < 0 ||
        metrics.pixels > metrics.maxScrollExtent) {
      _lastPixels = metrics.pixels.clamp(0.0, metrics.maxScrollExtent);
      return false;
    }

    final pixels = metrics.pixels;
    if (pixels <= 12.0) {
      _downAccum = 0;
      _upAccum = 0;
      _lastPixels = pixels;
      if (isCompact) {
        isCompact = false;
        return true;
      }
      return false;
    }

    final delta = pixels - _lastPixels;
    _lastPixels = pixels;
    if (delta.abs() < 0.5) return false;

    if (delta > 0) {
      _upAccum = 0;
      _downAccum += delta;
      if (!isCompact && _downAccum >= 28.0 && pixels > 64.0) {
        isCompact = true;
        _downAccum = 0;
        return true;
      }
    } else {
      _downAccum = 0;
      _upAccum += (-delta);
      if (isCompact && _upAccum >= 20.0) {
        isCompact = false;
        _upAccum = 0;
        return true;
      }
    }
    return false;
  }

  bool handleOffset(double offset, {double? maxScrollExtent}) {
    if (offset < 0 || (maxScrollExtent != null && offset > maxScrollExtent)) {
      return false;
    }
    if (offset <= 12.0) {
      _downAccum = 0;
      _upAccum = 0;
      _lastPixels = offset;
      if (isCompact) {
        isCompact = false;
        return true;
      }
      return false;
    }
    final delta = offset - _lastPixels;
    _lastPixels = offset;
    if (delta > 0) {
      _upAccum = 0;
      _downAccum += delta;
      if (!isCompact && _downAccum >= 28.0 && offset > 64.0) {
        isCompact = true;
        _downAccum = 0;
        return true;
      }
    } else if (delta < 0) {
      _downAccum = 0;
      _upAccum += (-delta);
      if (isCompact && _upAccum >= 20.0) {
        isCompact = false;
        _upAccum = 0;
        return true;
      }
    }
    return false;
  }

  void reset() {
    _lastPixels = 0;
    _downAccum = 0;
    _upAccum = 0;
    isCompact = false;
  }
}
