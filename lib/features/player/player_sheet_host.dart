import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/vyra_artwork_image.dart';
import '../root/floating_mini_player.dart';
import 'classic_player_screen.dart';
import 'immersive_player_screen.dart';

/// Live `GlobalKey` attached to the resting `VyraFloatingMiniPlayer` so
/// `PlayerSheetHost` measures its exact pixel-for-pixel screen `Rect`.
final GlobalKey vyraMiniPlayerAnchorKey = GlobalKey(
  debugLabel: 'vyra_mini_player_anchor',
);

/// Shared zero-rebuild morph progress notifier (`0.0` = resting Mini-Player,
/// `1.0` = open Full Player).
final ValueNotifier<double> vyraPlayerMorphProgress =
    ValueNotifier<double>(0.0);

/// Lightweight transition flag (`true` while opening, closing, or dragging) so
/// heavy full-screen decorative work pauses cleanly during flight.
final ValueNotifier<bool> vyraPlayerTransitioning = ValueNotifier<bool>(false);

/// Strictly guarantees ONE visible album cover during `0.002 < t < 0.998`:
/// hides the resting cover inside `VyraFloatingMiniPlayer`,
/// `ClassicPlayerScreen`, and `ImmersivePlayerScreen` while `PlayerSheetHost`
/// flies the single shared cover pixel-for-pixel into the curved left bleed!
final ValueNotifier<bool> vyraHideRestingArtwork = ValueNotifier<bool>(false);

/// Controls whether the hybrid Player Sheet is expanded.
class PlayerExpansionNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void expand() => state = true;
  void collapse() => state = false;
}

final playerExpandedProvider =
    NotifierProvider<PlayerExpansionNotifier, bool>(PlayerExpansionNotifier.new);

/// Seamless Two-Phase Hybrid Sheet + Curved Left-Bleed Cover Landing Host:
/// - **Phase A (`t: 1.0 <-> 0.26`)**: Full-width rounded card (`32px` top
///   corners) glides vertically over pure `#000000` while the underlying tab
///   scales `1.0 -> 0.92`, shifts down, rounds corners `0 -> 28px`, dims
///   `0 -> 0.24`, and blocks touches via `AbsorbPointer`.
/// - **Phase B (`t: 0.26 <-> 0.0`)**:
///   - All 4 edges (`left`, `right`, `top`, **`bottom`**) pinch strictly into
///     the live measured `miniRect` — pulling cleanly UP above the Nav Dock!
///   - Morphing capsule fill smoothly interpolates from opaque Player ambient
///     color directly into `VyraFloatingMiniPlayer`'s exact resting frosted
///     fill (NEVER dipping invisible/transparent!).
///   - Resting `VyraFloatingMiniPlayer` capsule, live `BackdropFilter` blur,
///     and `Play / Next` buttons activate smoothly over `t: 0.24 -> 0.08` so
///     there is **zero late blur or capsule pop-in!**
///   - Single shared flying cover lerps pixel-for-pixel into
///     `miniArtworkRect` (`coverWidth: 88 / 74`, `height: 62 / 54`,
///     curved left `BorderRadius.horizontal(left: Radius.circular(miniRadius))`
///     + horizontal right-edge fade mask over `coverT: 0.45 -> 1.0`!).
class VyraPlayerSheetHost extends ConsumerStatefulWidget {
  const VyraPlayerSheetHost({
    super.key,
    required this.child,
    required this.onOpenAlbum,
    required this.onOpenArtist,
  });

  final Widget child;
  final void Function(String albumId) onOpenAlbum;
  final void Function(String artistName) onOpenArtist;

  @override
  ConsumerState<VyraPlayerSheetHost> createState() =>
      _VyraPlayerSheetHostState();
}

class _VyraPlayerSheetHostState extends ConsumerState<VyraPlayerSheetHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  bool _isDragging = false;
  bool _isClosing = false;
  double _dragStartValue = 1.0;
  double _dragStartGlobalY = 0.0;
  bool _suppressNextListen = false;
  bool _playerInSubView = false;
  String? _prewarmedSongId;
  Rect? _cachedMiniRect;
  bool? _cachedMiniCompact;
  Size? _cachedScreenSize;

  static const Curve _openCurve = Cubic(0.18, 0.90, 0.26, 1.0);
  static const Curve _closeCurve = Cubic(0.28, 0.0, 0.20, 1.0);
  static const Duration _openDuration = Duration(milliseconds: 380);
  static const Duration _closeDuration = Duration(milliseconds: 320);
  static const SpringDescription _releaseSpring = SpringDescription(
    mass: 1.0,
    stiffness: 290.0,
    damping: 31.0,
  );
  static const Tolerance _closeTolerance = Tolerance(
    distance: 0.008,
    velocity: 0.02,
  );

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      lowerBound: 0.0,
      upperBound: 1.0,
      value: 0.0,
    )
      ..addListener(_onTick)
      ..addStatusListener((_) => _syncFlags());
  }

  void _onTick() {
    final v = _controller.value.clamp(0.0, 1.0);
    // Eliminate slow invisible SpringSimulation tail when closing!
    if (!_isDragging && _isClosing && _controller.isAnimating && v <= 0.015) {
      _isClosing = false;
      _controller.stop();
      _controller.value = 0.0;
      vyraPlayerMorphProgress.value = 0.0;
      vyraHideRestingArtwork.value = false;
      vyraPlayerTransitioning.value = false;
      return;
    }
    vyraPlayerMorphProgress.value = v;
    final hideResting = v > 0.002 && v < 0.998;
    if (vyraHideRestingArtwork.value != hideResting) {
      vyraHideRestingArtwork.value = hideResting;
    }
  }

  void _syncFlags() {
    final v = _controller.value.clamp(0.0, 1.0);
    if (!_controller.isAnimating && !_isDragging) {
      _isClosing = false;
    }
    final active = _isDragging ||
        (_controller.isAnimating && v > 0.002 && v < 0.998);
    if (vyraPlayerTransitioning.value != active) {
      vyraPlayerTransitioning.value = active;
    }
    final hideResting = v > 0.002 && v < 0.998;
    if (vyraHideRestingArtwork.value != hideResting) {
      vyraHideRestingArtwork.value = hideResting;
    }
  }

  void _prewarmSong(Song? song) {
    if (song == null || _prewarmedSongId == song.id) return;
    _prewarmedSongId = song.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(VyraArtworkImage.precacheForSong(context, ref, song));
    });
  }

  void _animateTapTo(double target) {
    final opening = target > 0.5;
    _isClosing = !opening;
    vyraPlayerTransitioning.value = true;
    _controller
        .animateTo(
          target,
          duration: opening ? _openDuration : _closeDuration,
          curve: opening ? _openCurve : _closeCurve,
        )
        .whenComplete(_syncFlags);
  }

  void _springTo(double target, {double velocity = 0.0}) {
    _isClosing = target <= 0.5;
    vyraPlayerTransitioning.value = true;
    final sim = SpringSimulation(
      _releaseSpring,
      _controller.value,
      target,
      velocity,
      tolerance: _closeTolerance,
    );
    _controller.animateWith(sim).whenComplete(_syncFlags);
  }

  void _handleDragStart(DragStartDetails details) {
    if (_controller.value <= 0.01) return;
    _controller.stop();
    _isClosing = false;
    setState(() => _isDragging = true);
    _dragStartValue = _controller.value;
    _dragStartGlobalY = details.globalPosition.dy;
    _syncFlags();
  }

  void _handleDragUpdate(DragUpdateDetails details, double height) {
    final span = height * 0.80;
    if (span <= 0) return;
    if (!_isDragging) {
      _controller.stop();
      _isDragging = true;
      _isClosing = false;
      _dragStartValue = _controller.value;
      _dragStartGlobalY =
          details.globalPosition.dy - (details.primaryDelta ?? 0.0);
      _syncFlags();
    }
    final nextVal = (_dragStartValue -
            (details.globalPosition.dy - _dragStartGlobalY) / span)
        .clamp(0.0, 1.0);
    _controller.value = nextVal;
  }

  void _handleDragEnd(DragEndDetails details, double height) {
    final velocity = details.primaryVelocity ?? 0.0;
    final normVel =
        height > 0 ? (-velocity / (height * 0.80)).clamp(-4.0, 4.0) : 0.0;
    final shouldCollapse =
        velocity > 420.0 || (velocity > -420.0 && _controller.value < 0.76);
    if (mounted) setState(() => _isDragging = false);

    if (shouldCollapse) {
      _springTo(0.0, velocity: normVel);
      if (ref.read(playerExpandedProvider)) {
        _suppressNextListen = true;
        ref.read(playerExpandedProvider.notifier).collapse();
      }
    } else {
      _springTo(1.0, velocity: normVel);
      if (!ref.read(playerExpandedProvider)) {
        _suppressNextListen = true;
        ref.read(playerExpandedProvider.notifier).expand();
      }
    }
  }

  void _handleDragCancel() {
    if (mounted) setState(() => _isDragging = false);
    final shouldCollapse = _controller.value < 0.76;
    if (shouldCollapse) {
      _springTo(0.0);
      if (ref.read(playerExpandedProvider)) {
        _suppressNextListen = true;
        ref.read(playerExpandedProvider.notifier).collapse();
      }
    } else {
      _springTo(1.0);
    }
  }

  @override
  void dispose() {
    vyraHideRestingArtwork.value = false;
    vyraPlayerTransitioning.value = false;
    vyraPlayerMorphProgress.value = 0.0;
    _controller.dispose();
    super.dispose();
  }

  void _scheduleMiniRectMeasure(Size size, bool isCompact) {
    if (_cachedScreenSize == size &&
        _cachedMiniCompact == isCompact &&
        _cachedMiniRect != null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _controller.value > 0.001 || _isDragging) return;
      final box = vyraMiniPlayerAnchorKey.currentContext?.findRenderObject()
          as RenderBox?;
      if (box != null && box.hasSize && box.attached) {
        try {
          final pos = box.localToGlobal(Offset.zero);
          if (box.size.width > 80 && box.size.height >= 40) {
            _cachedMiniRect = pos & box.size;
            _cachedMiniCompact = isCompact;
            _cachedScreenSize = size;
          }
        } catch (_) {}
      }
    });
  }

  Rect _measureMiniRect(Size size, EdgeInsets padding, bool isCompact) {
    if (_cachedScreenSize == size &&
        _cachedMiniCompact == isCompact &&
        _cachedMiniRect != null) {
      return _cachedMiniRect!;
    }
    _scheduleMiniRectMeasure(size, isCompact);
    final bottomInset = padding.bottom;
    if (isCompact) {
      final miniW = (size.width - 32.0 - 124.0).clamp(120.0, 420.0);
      final left = (size.width - miniW) / 2.0;
      return Rect.fromLTWH(
        left,
        size.height - bottomInset - 12.0 - 54.0,
        miniW,
        54.0,
      );
    }
    final miniW = (size.width - 32.0).clamp(120.0, 420.0);
    final left = (size.width - miniW) / 2.0;
    return Rect.fromLTWH(
      left,
      size.height - bottomInset - 12.0 - 64.0 - 10.0 - 62.0,
      miniW,
      62.0,
    );
  }

  static Color _makeOpaque(Color c, bool isDark) {
    final backing = isDark ? const Color(0xFF0E0E13) : const Color(0xFF1A1A22);
    return Color.alphaBlend(c, backing).withValues(alpha: 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final expanded = ref.watch(playerExpandedProvider);
    final currentSong = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.currentSong),
    );
    final isPlaying = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.isPlaying ?? false),
    );
    final playerStyle = ref.watch(
      vyraSettingsProvider.select((s) => s.playerUiStyle),
    );
    final isCompact = ref.watch(compactDockProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    _prewarmSong(currentSong);

    ref.listen<bool>(playerExpandedProvider, (prev, next) {
      if (_suppressNextListen) {
        _suppressNextListen = false;
        return;
      }
      if (next != prev) {
        _animateTapTo(next ? 1.0 : 0.0);
      }
    });

    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final topPad = padding.top;
    final bottomPad = padding.bottom;
    final isClassic = playerStyle == VyraPlayerUiStyle.classic;

    final palette = currentSong != null
        ? ref
            .watch(
              vyraPaletteProvider(
                ArtworkRequest.fromSong(currentSong, sizePx: 64),
              ),
            )
            .value
        : null;
    final (rawTintStart, rawTintEnd, _, ink, _) =
        VyraFloatingMiniPlayer.resolveGlassPalette(
      palette != null ? Color(palette.primaryArgb) : null,
      palette != null ? Color(palette.secondaryArgb) : null,
      isDark,
    );
    final opaqueStart = _makeOpaque(rawTintStart, isDark);
    final opaqueEnd = _makeOpaque(rawTintEnd, isDark);

    // Pre-compute resting hero cover rect for exact seamless single-cover flight!
    final Rect expandedArtRect;
    if (isClassic) {
      final areaH = (size.height - (topPad + 64.0) - (234.0 + bottomPad))
          .clamp(160.0, size.height);
      final maxHeroByH = (areaH - 126.0).clamp(150.0, 360.0);
      final heroSize = math.min(size.width * 0.86, maxHeroByH).clamp(150.0, 360.0);
      final heroY = ((areaH - (heroSize + 104.0)).clamp(8.0, 300.0)) * 0.56;
      final visualSize = heroSize * (isPlaying ? 1.0 : 0.81);
      expandedArtRect = Rect.fromCenter(
        center: Offset(
          size.width / 2.0,
          topPad + 64.0 + heroY + heroSize / 2.0,
        ),
        width: visualSize,
        height: visualSize,
      );
    } else {
      expandedArtRect = Rect.fromLTWH(0.0, 0.0, size.width, size.height * 0.59);
    }

    // ONE kept-alive RepaintBoundary player subtree keyed by song.id (zero cold reload!).
    final playerScreen = currentSong == null
        ? const SizedBox.shrink()
        : RepaintBoundary(
            key: const ValueKey('player_static_repaint_boundary'),
            child: SizedBox(
              key: ValueKey('player_warm_${currentSong.id}_$isClassic'),
              width: size.width,
              height: size.height,
              child: isClassic
                  ? ClassicPlayerScreen(
                      song: currentSong,
                      isVisible: expanded,
                      onCollapse: () =>
                          ref.read(playerExpandedProvider.notifier).collapse(),
                      onSubViewActiveChanged: (inSub) {
                        if (_playerInSubView != inSub && mounted) {
                          setState(() => _playerInSubView = inSub);
                        }
                      },
                      onOpenAlbum: widget.onOpenAlbum,
                      onOpenArtist: widget.onOpenArtist,
                    )
                  : ImmersivePlayerScreen(
                      song: currentSong,
                      onCollapse: () =>
                          ref.read(playerExpandedProvider.notifier).collapse(),
                      onSubViewActiveChanged: (inSub) {
                        if (_playerInSubView != inSub && mounted) {
                          setState(() => _playerInSubView = inSub);
                        }
                      },
                      onOpenAlbum: widget.onOpenAlbum,
                      onOpenArtist: widget.onOpenArtist,
                    ),
            ),
          );

    // ONE static high-res flying cover child built OUTSIDE AnimatedBuilder!
    final sharedFlyingCover = currentSong == null
        ? null
        : RepaintBoundary(
            child: VyraArtworkImage.fromSong(
              currentSong,
              key: ValueKey('player_shared_flying_art_${currentSong.id}'),
              sizePx: 900,
              borderRadius: BorderRadius.zero,
              showBorder: false,
              alignment: isClassic ? Alignment.center : Alignment.topCenter,
            ),
          );

    final backgroundApp = RepaintBoundary(child: widget.child);

    return PopScope(
      canPop: !expanded,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && expanded) {
          ref.read(playerExpandedProvider.notifier).collapse();
        }
      },
      child: ColoredBox(
        key: const ValueKey('player_root_black_backdrop'),
        color: const Color(0xFF000000),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Synchronized Background Depth Scale (`1.0 -> 0.92`, top radius `0 -> 28px`)
            AnimatedBuilder(
              animation: _controller,
              child: backgroundApp,
              builder: (context, cachedChild) {
                final t = _controller.value.clamp(0.0, 1.0);
                final blockUnderlying = t > 0.01 || _isDragging;
                if (t <= 0.001 && !blockUnderlying) return cachedChild!;

                final scale = lerpDouble(1.0, 0.92, t)!;
                final translateY = lerpDouble(0.0, topPad * 0.42 + 6.0, t)!;
                final cornerRadius = lerpDouble(0.0, 28.0, t)!;

                return Transform.translate(
                  offset: Offset(0, translateY),
                  child: Transform.scale(
                    scale: scale,
                    alignment: Alignment.topCenter,
                    child: ClipRRect(
                      clipBehavior: Clip.hardEdge,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(cornerRadius),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          AbsorbPointer(
                            key: const ValueKey('underlying_app_absorber'),
                            absorbing: blockUnderlying,
                            child: cachedChild!,
                          ),
                          IgnorePointer(
                            child: ColoredBox(
                              color: Colors.black.withValues(alpha: 0.24 * t),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),

            // 2. Seamless Two-Phase Hybrid Sheet + Curved Left-Bleed Flying Cover
            if (currentSong != null)
              AnimatedBuilder(
                animation: _controller,
                child: playerScreen,
                builder: (context, cachedPlayer) {
                  final t = _controller.value.clamp(0.0, 1.0);
                  final isHidden = t <= 0.001 && !expanded && !_isDragging;
                  if (isHidden) {
                    return Offstage(
                      offstage: true,
                      child: cachedPlayer!,
                    );
                  }

                  final miniRect = _measureMiniRect(size, padding, isCompact);
                  final miniRadius = isCompact ? 27.0 : 31.0;
                  final miniCoverW = isCompact ? 74.0 : 88.0;
                  final miniTextLeft = isCompact ? 58.0 : 68.0;
                  final miniArtworkRect = Rect.fromLTWH(
                    miniRect.left,
                    miniRect.top,
                    miniCoverW,
                    miniRect.height,
                  );

                  // Phase A (t: 1.0 <-> 0.26): full-width rounded sheet slide
                  // Phase B (t: 0.26 <-> 0.0): ALL 4 edges (`left`, `right`, `top`, `bottom`)
                  // pinch strictly into `miniRect` — pulling UP cleanly above the Nav Dock!
                  final pinchT = Curves.easeInOutCubic.transform(
                    (t / 0.26).clamp(0.0, 1.0),
                  );
                  final bottomPinchT =
                      math.pow((t / 0.26).clamp(0.0, 1.0), 4.0).toDouble();
                  final sheetTop = t >= 0.26
                      ? size.height * (1.0 - t)
                      : lerpDouble(miniRect.top, size.height * 0.74, pinchT)!;
                  final sheetBottom = t >= 0.26
                      ? 0.0
                      : lerpDouble(
                          size.height - miniRect.bottom,
                          0.0,
                          bottomPinchT,
                        )!;
                  final sheetLeft = t >= 0.26
                      ? 0.0
                      : lerpDouble(miniRect.left, 0.0, pinchT)!;
                  final sheetRight = t >= 0.26
                      ? 0.0
                      : lerpDouble(size.width - miniRect.right, 0.0, pinchT)!;
                  final sheetHeight =
                      (size.height - sheetTop - sheetBottom).clamp(1.0, size.height);
                  final sheetWidth =
                      (size.width - sheetLeft - sheetRight).clamp(1.0, size.width);
                  final sheetRect = Rect.fromLTWH(
                    sheetLeft,
                    sheetTop,
                    sheetWidth,
                    sheetHeight,
                  );
                  final sheetRadius = t >= 0.26
                      ? lerpDouble(
                          32.0,
                          0.0,
                          ((t - 0.80) / 0.20).clamp(0.0, 1.0),
                        )!
                      : lerpDouble(miniRadius, 32.0, pinchT)!;

                  // Continuous non-disappearing capsule fill!
                  // Morph fill stays 1.0 down to t = 0.14, then crossfades 1.0 -> 0.0
                  // over 0.14 -> 0.0 WHILE resting VyraFloatingMiniPlayer underneath
                  // is ALREADY at restAlpha == 1.0 (with live BackdropFilter + Play/Next!).
                  final tintT = Curves.easeOut.transform(
                    (t / 0.26).clamp(0.0, 1.0),
                  );
                  final fillOpacity =
                      t >= 0.14 ? 1.0 : (t / 0.14).clamp(0.0, 1.0);
                  final cardStartColor = Color.lerp(
                    rawTintStart,
                    opaqueStart,
                    tintT,
                  )!
                      .withValues(alpha: fillOpacity);
                  final cardEndColor = Color.lerp(
                    rawTintEnd,
                    opaqueEnd,
                    tintT,
                  )!
                      .withValues(alpha: fillOpacity);

                  final showFullControls = t > 0.16;
                  final showMiniText = t > 0.10 && t < 0.22;
                  final miniTextAlpha = showMiniText
                      ? (1.0 - (t - 0.16).abs() / 0.06).clamp(0.0, 1.0)
                      : 0.0;
                  final shadowAlpha = (0.26 * (1.0 - t * 0.30)).clamp(0.0, 0.26);
                  final allowSheetDrag = !_playerInSubView && t > 0.01;

                  // Single Shared Flying Cover strictly during `0.002 < t < 0.998`
                  final showFlyingCover =
                      !_playerInSubView &&
                      t > 0.002 &&
                      t < 0.998 &&
                      sharedFlyingCover != null;
                  final Rect flightRect;
                  final BorderRadius flightRadius;
                  final double bleedFadeT;
                  if (t >= 0.26) {
                    flightRect = expandedArtRect.shift(Offset(0, sheetTop));
                    flightRadius = BorderRadius.circular(isClassic ? 18.0 : 0.0);
                    bleedFadeT = 0.0;
                  } else {
                    final coverT =
                        Curves.easeOutCubic.transform(1.0 - t / 0.26);
                    final atPinchRect =
                        expandedArtRect.shift(Offset(0, size.height * 0.74));
                    flightRect =
                        Rect.lerp(atPinchRect, miniArtworkRect, coverT)!;
                    flightRadius = BorderRadius.lerp(
                      BorderRadius.circular(isClassic ? 18.0 : 0.0),
                      BorderRadius.horizontal(
                        left: Radius.circular(miniRadius),
                      ),
                      coverT,
                    )!;
                    bleedFadeT = ((coverT - 0.45) / 0.55).clamp(0.0, 1.0);
                  }

                  return GestureDetector(
                    key: const ValueKey('player_fixed_drag_detector'),
                    behavior: HitTestBehavior.translucent,
                    onVerticalDragStart:
                        allowSheetDrag ? _handleDragStart : null,
                    onVerticalDragUpdate: allowSheetDrag
                        ? (d) => _handleDragUpdate(d, size.height)
                        : null,
                    onVerticalDragEnd: allowSheetDrag
                        ? (d) => _handleDragEnd(d, size.height)
                        : null,
                    onVerticalDragCancel:
                        allowSheetDrag ? _handleDragCancel : null,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (t > 0.01 || _isDragging)
                          const Positioned.fill(
                            child: ColoredBox(color: Colors.transparent),
                          ),
                        // Pinching sheet card (bottom edge strictly pulls UP to miniRect.bottom!)
                        Positioned.fromRect(
                          rect: sheetRect,
                          child: DecoratedBox(
                            key: const ValueKey('player_morph_container'),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(sheetRadius),
                                bottom: Radius.circular(
                                  t >= 0.26 ? 0.0 : sheetRadius,
                                ),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black
                                      .withValues(alpha: shadowAlpha),
                                  blurRadius: 24,
                                  offset: const Offset(0, -4),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              clipBehavior: Clip.antiAlias,
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(sheetRadius),
                                bottom: Radius.circular(
                                  t >= 0.26 ? 0.0 : sheetRadius,
                                ),
                              ),
                              child: Material(
                                type: MaterialType.transparency,
                                child: DefaultTextStyle.merge(
                                  style: const TextStyle(
                                    decoration: TextDecoration.none,
                                  ),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      // Continuous filled capsule gradient (never dips transparent!)
                                      DecoratedBox(
                                        key: const ValueKey(
                                          'player_morph_bg_fill',
                                        ),
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [
                                              cardStartColor,
                                              cardEndColor,
                                            ],
                                          ),
                                          border: t < 0.26
                                              ? Border.all(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.16),
                                                  width: 0.8,
                                                )
                                              : null,
                                        ),
                                      ),

                                      // Full Player subtree (ZERO Opacity saveLayer!)
                                      if (showFullControls)
                                        IgnorePointer(
                                          ignoring: t < 0.5,
                                          child: OverflowBox(
                                            minWidth: size.width,
                                            maxWidth: size.width,
                                            minHeight: size.height,
                                            maxHeight: size.height,
                                            alignment: Alignment.topCenter,
                                            child: cachedPlayer!,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Compact Mini-Player preview text strictly pinned inside miniRect bounds!
                        if (showMiniText && miniTextAlpha > 0.01)
                          Positioned.fromRect(
                            key: const ValueKey('player_hybrid_mini_text'),
                            rect: miniRect,
                            child: IgnorePointer(
                              child: Opacity(
                                opacity: miniTextAlpha,
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    left: miniTextLeft,
                                    right: 12,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              currentSong.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: ink,
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w700,
                                                decoration: TextDecoration.none,
                                              ),
                                            ),
                                            Text(
                                              currentSong.artist,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: ink.withValues(
                                                  alpha: 0.80,
                                                ),
                                                fontSize: 12,
                                                decoration: TextDecoration.none,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        color: ink,
                                        size: 22,
                                      ),
                                      if (!isCompact) ...[
                                        const SizedBox(width: 8),
                                        Icon(
                                          Icons.skip_next_rounded,
                                          color: ink,
                                          size: 21,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),

                        // SINGLE SHARED FLYING COVER morphing pixel-for-pixel into curved left-bleed!
                        if (showFlyingCover)
                          Positioned.fromRect(
                            key: const ValueKey('player_shared_flying_cover'),
                            rect: flightRect,
                            child: IgnorePointer(
                              child: ClipRRect(
                                borderRadius: flightRadius,
                                child: bleedFadeT > 0.01
                                    ? ShaderMask(
                                        blendMode: BlendMode.dstIn,
                                        shaderCallback: (rect) =>
                                            LinearGradient(
                                          begin: Alignment.centerLeft,
                                          end: Alignment.centerRight,
                                          stops: const [
                                            0.0,
                                            0.38,
                                            0.62,
                                            0.85,
                                            1.0,
                                          ],
                                          colors: [
                                            Colors.white,
                                            Color.lerp(
                                              Colors.white,
                                              const Color(0xEBFFFFFF),
                                              bleedFadeT,
                                            )!,
                                            Color.lerp(
                                              Colors.white,
                                              const Color(0x73FFFFFF),
                                              bleedFadeT,
                                            )!,
                                            Color.lerp(
                                              Colors.white,
                                              const Color(0x14FFFFFF),
                                              bleedFadeT,
                                            )!,
                                            Color.lerp(
                                              Colors.white,
                                              Colors.transparent,
                                              bleedFadeT,
                                            )!,
                                          ],
                                        ).createShader(rect),
                                        child: sharedFlyingCover,
                                      )
                                    : sharedFlyingCover,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
