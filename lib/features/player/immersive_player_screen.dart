import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/liquid_glass_surface.dart';
import '../../ui/components/vyra_artwork_image.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_player_icons.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/theme/vyra_theme.dart';
import '../equalizer/equalizer_controller.dart';
import '../equalizer/unified_equalizer_content.dart';
import '../lyrics/lyric_romanizer.dart';
import '../lyrics/lyrics_repository.dart';
import '../lyrics/lyrics_search_overlay_card.dart';
import '../lyrics/synced_lyrics_view.dart';
import 'audio_output_sheet.dart';
import 'classic_waveform_seekbar.dart';
import 'player_ambient_backdrop.dart';
import 'player_more_menu.dart';
import 'player_queue_view.dart';
import 'player_sheet_host.dart';

enum _ImmersiveSubView { player, lyrics, eq, queue }

/// Immersive Lyrics overlay pill containing `[ ABC | 文A | 🔍 ]`.
class ImmersiveLyricsLeftPill extends StatelessWidget {
  const ImmersiveLyricsLeftPill({
    super.key,
    required this.romanized,
    required this.onToggleRomanize,
    required this.onOpenSearch,
    this.translated = false,
    this.onToggleTranslate,
  });

  final bool romanized;
  final bool translated;
  final VoidCallback onToggleRomanize;
  final VoidCallback? onToggleTranslate;
  final VoidCallback onOpenSearch;

  @override
  Widget build(BuildContext context) {
    return LiquidGlassSurface(
      height: 36,
      borderRadius: BorderRadius.circular(18),
      showShadow: false,
      enableBlur: false,
      tintColor: Colors.white.withValues(alpha: 0.14),
      borderColor: Colors.white.withValues(alpha: 0.22),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          VyraPressScale(
            pressedScale: 0.90,
            onTap: onToggleRomanize,
            child: Container(
              height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: romanized
                    ? Colors.white.withValues(alpha: 0.90)
                    : Colors.transparent,
              ),
              child: Text(
                'ABC',
                style: TextStyle(
                  color: romanized ? const Color(0xFF141418) : Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
          Container(
            key: const ValueKey('imm_lyrics_pill_div_1'),
            width: 1.0,
            height: 16.0,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            color: const Color.fromRGBO(255, 255, 255, 0.22),
          ),
          VyraPressScale(
            pressedScale: 0.90,
            onTap: onToggleTranslate,
            child: Container(
              key: const ValueKey('imm_lyrics_translate_btn'),
              height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: translated
                    ? Colors.white.withValues(alpha: 0.90)
                    : Colors.transparent,
              ),
              child: Text(
                '文A',
                style: TextStyle(
                  color: translated ? const Color(0xFF141418) : Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
          Container(
            key: const ValueKey('imm_lyrics_pill_div_2'),
            width: 1.0,
            height: 16.0,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            color: const Color.fromRGBO(255, 255, 255, 0.22),
          ),
          VyraPressScale(
            pressedScale: 0.90,
            onTap: onOpenSearch,
            child: const SizedBox(
              width: 34,
              height: 28,
              child: Icon(
                Icons.search_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Approved **Apple Music / iOS Style Immersive Player** with dedicated
/// `ImmersiveThemeMode` support (`matchApp` / `light` / `dark`), full-bleed
/// artwork melting seamlessly into warm pearl (`#F2F2F7`) or pure AMOLED
/// `#000000`, Apple-red scrubber with negative remaining time, circular
/// Play/Pause well, real Android media volume slider, and 3-icon utility row.
class ImmersivePlayerScreen extends ConsumerStatefulWidget {
  const ImmersivePlayerScreen({
    super.key,
    required this.song,
    required this.onCollapse,
    required this.onOpenAlbum,
    required this.onOpenArtist,
    this.onSubViewActiveChanged,
    this.onVerticalDragUpdate,
    this.onVerticalDragEnd,
    this.debugMorphValue,
  });

  /// Pure helper selecting top status bar icon brightness based on the
  /// active artwork's top ~14% strip luminance (falls back to resolved theme).
  static Brightness resolveStatusBarBrightness(
    ArtworkPalette? palette, {
    required bool isDark,
  }) {
    if (palette != null) {
      final topLum = palette.topLuminance ??
          Color(palette.primaryArgb).computeLuminance();
      return topLum > 0.58 ? Brightness.dark : Brightness.light;
    }
    return isDark ? Brightness.light : Brightness.dark;
  }

  /// Pure helper resolving Apple Music-style rich artwork-tinted ambient hues
  /// by delegating to the shared [PlayerAmbientBackdrop.resolveRichPalette]
  /// so BOTH Classic and Immersive Players share identical rich color parity.
  static (Color topWash, Color midWash, Color bottomWash) resolveBackdropColors(
    ArtworkPalette? palette, {
    required bool isDark,
  }) {
    final (top, mid, bottom, _, _) =
        PlayerAmbientBackdrop.resolveRichPalette(palette, isLight: !isDark);
    return (top, mid, bottom);
  }

  final Song song;
  final VoidCallback onCollapse;
  final void Function(String albumId) onOpenAlbum;
  final void Function(String artistName) onOpenArtist;
  final ValueChanged<bool>? onSubViewActiveChanged;
  final GestureDragUpdateCallback? onVerticalDragUpdate;
  final GestureDragEndCallback? onVerticalDragEnd;

  /// Optional test seam for inspecting exact intermediate morph frames.
  final double? debugMorphValue;

  @override
  ConsumerState<ImmersivePlayerScreen> createState() =>
      _ImmersivePlayerScreenState();
}

class _ImmersivePlayerScreenState extends ConsumerState<ImmersivePlayerScreen>
    with TickerProviderStateMixin {
  _ImmersiveSubView _subView = _ImmersiveSubView.player;
  bool _romanized = false;
  List<String>? _romanizedLines;
  bool _translated = false;
  List<String>? _translatedLines;
  bool _showSearchOverlay = false;
  bool _lyricsControlsVisible = true;
  bool _isInteractingWithLyricsControls = false;
  Timer? _lyricsHideTimer;
  final _mainMoreBtnKey = GlobalKey();
  double _volume = 0.7;
  StreamSubscription<double>? _volSub;
  String? _loadedSongId;

  late final AnimationController _morphController;
  late final AnimationController _lyricsHiddenController;

  static const SpringDescription _immMorphSpring = SpringDescription(
    mass: 1.0,
    stiffness: 300.0,
    damping: 32.0,
  );

  @override
  void initState() {
    super.initState();
    _morphController = AnimationController(
      vsync: this,
      lowerBound: 0.0,
      upperBound: 1.0,
      value: widget.debugMorphValue ?? 0.0,
    );
    _lyricsHiddenController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
      lowerBound: 0.0,
      upperBound: 1.0,
      value: 0.0,
    );
    if (widget.debugMorphValue != null && widget.debugMorphValue! > 0.0) {
      _subView = _ImmersiveSubView.lyrics;
    }

    _initVolume();
    _ensureLyrics();
  }

  void _driveLyricsHidden(bool hidden) {
    final disableAnim =
        mounted && MediaQuery.maybeDisableAnimationsOf(context) == true;
    final target = hidden ? 1.0 : 0.0;
    if (disableAnim) {
      _lyricsHiddenController.value = target;
      return;
    }
    _lyricsHiddenController.animateTo(
      target,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOutCubicEmphasized,
    );
  }

  void _setSubView(_ImmersiveSubView next) {
    if (_subView == next) return;
    _lyricsHideTimer?.cancel();
    setState(() {
      _subView = next;
      _lyricsControlsVisible = true;
      _isInteractingWithLyricsControls = false;
    });
    _lyricsHiddenController.value = 0.0;
    if (next == _ImmersiveSubView.lyrics && !_showSearchOverlay) {
      _scheduleLyricsAutoHide();
    }
    widget.onSubViewActiveChanged?.call(next != _ImmersiveSubView.player);
    final target = next == _ImmersiveSubView.player ? 0.0 : 1.0;
    _morphController.animateWith(
      SpringSimulation(_immMorphSpring, _morphController.value, target, 0.0),
    );
  }

  void _scheduleLyricsAutoHide() {
    _lyricsHideTimer?.cancel();
    if (_subView != _ImmersiveSubView.lyrics ||
        _showSearchOverlay ||
        _isInteractingWithLyricsControls) {
      return;
    }
    _lyricsHideTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted ||
          _subView != _ImmersiveSubView.lyrics ||
          _showSearchOverlay ||
          _isInteractingWithLyricsControls) {
        return;
      }
      setState(() => _lyricsControlsVisible = false);
      _driveLyricsHidden(true);
    });
  }

  void _revealLyricsControls() {
    if (_subView != _ImmersiveSubView.lyrics) return;
    if (!_lyricsControlsVisible && mounted) {
      setState(() => _lyricsControlsVisible = true);
      _driveLyricsHidden(false);
    }
    _scheduleLyricsAutoHide();
  }

  void _setControlsInteracting(bool interacting) {
    _isInteractingWithLyricsControls = interacting;
    if (interacting) {
      _lyricsHideTimer?.cancel();
    } else if (_subView == _ImmersiveSubView.lyrics && !_showSearchOverlay) {
      _scheduleLyricsAutoHide();
    }
  }

  Future<void> _initVolume() async {
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final v = await bridge.getSystemMusicVolume();
    if (mounted) setState(() => _volume = v);
    _volSub = bridge.systemVolumeChanges.listen((nv) {
      if (mounted) setState(() => _volume = nv);
    });
  }

  void _ensureLyrics() {
    if (_loadedSongId == widget.song.id) return;
    _loadedSongId = widget.song.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(activeLyricsProvider.notifier).ensureLoaded(widget.song);
      }
    });
  }

  @override
  void didUpdateWidget(covariant ImmersivePlayerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.song.id != widget.song.id) {
      _romanized = false;
      _romanizedLines = null;
      _translated = false;
      _translatedLines = null;
      _showSearchOverlay = false;
      _ensureLyrics();
    }
    if (widget.debugMorphValue != null &&
        widget.debugMorphValue != oldWidget.debugMorphValue) {
      _morphController.value = widget.debugMorphValue!.clamp(0.0, 1.0);
    }
  }

  @override
  void dispose() {
    _lyricsHideTimer?.cancel();
    _volSub?.cancel();
    _morphController.dispose();
    _lyricsHiddenController.dispose();
    super.dispose();
  }

  Future<void> _toggleRomanization(LyricsData? lyrics) async {
    final toast = ref.read(vyraToastProvider.notifier);
    if (lyrics == null || lyrics.lines.isEmpty) {
      toast.show('No lyrics to romanize');
      return;
    }
    if (_romanized) {
      setState(() => _romanized = false);
      return;
    }
    final raw = lyrics.lines.map((l) => l.text).toList(growable: false);
    if (!raw.any(LyricRomanizer.hasNonLatinScript)) {
      toast.show('Lyrics are already in Latin script');
      return;
    }
    final converted = await LyricRomanizer.romanizeLines(
      raw,
      ref.read(vyraPlatformBridgeProvider),
    );
    if (!mounted) return;
    setState(() {
      _romanizedLines = converted;
      _romanized = true;
    });
  }

  Future<void> _toggleTranslation(LyricsData? lyrics) async {
    final toast = ref.read(vyraToastProvider.notifier);
    if (lyrics == null || lyrics.lines.isEmpty) {
      toast.show('No lyrics to translate');
      return;
    }
    if (_translated) {
      setState(() => _translated = false);
      return;
    }
    if (_translatedLines != null &&
        _translatedLines!.length == lyrics.lines.length) {
      setState(() => _translated = true);
      return;
    }
    final raw = lyrics.lines.map((l) => l.text).toList(growable: false);
    final res = await ref.read(lyricsRepositoryProvider).translateLines(
          songId: widget.song.id,
          lines: raw,
        );
    if (!mounted) return;
    if (res == null) {
      toast.show('Translation unavailable offline');
      return;
    }
    setState(() {
      _translatedLines = res;
      _translated = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final song = widget.song;
    // Immersive Player is locked strictly to Dark Mode with rich artwork-tinted colors
    // even when the rest of the app uses Light Mode.
    const isDark = true;
    // Unified Listenable so Morph + Lyrics Hidden Choreography stay 100% locked frame-for-frame
    final headerAndLyricsAnim = Listenable.merge([
      _morphController,
      _lyricsHiddenController,
    ]);
    const lyricsHeaderDrop = 50.0;
    final controlsMetaAlpha = _morphController;

    final isPlaying = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.isPlaying ?? false),
    );
    final durationMs = ref.watch(
      playbackSnapshotProvider.select(
        (s) => s.value?.durationMs ?? song.durationMs,
      ),
    );
    final isFav = ref.watch(
      favoriteIdsProvider.select((ids) => ids.contains(song.id)),
    );
    final spatialActive = ref.watch(
      equalizerProvider.select(
        (e) => e.masterEnabled && (e.eightDEnabled || e.reverbEnabled),
      ),
    );
    final lyrics = ref.watch(activeLyricsProvider.select((m) => m[song.id]));
    final hapticsEnabled = ref.watch(
      vyraSettingsProvider.select((s) => s.hapticFeedbackEnabled),
    );
    final waveEnabled = ref.watch(
      vyraSettingsProvider.select((s) => s.immersiveWaveProgressEnabled),
    );
    final palette = ref
        .watch(vyraPaletteProvider(ArtworkRequest.fromSong(song, sizePx: 64)))
        .value;

    final audio = ref.read(vyraAudioHandlerProvider);
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final size = MediaQuery.sizeOf(context);
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final isMain = _subView == _ImmersiveSubView.player;
    final isEq = _subView == _ImmersiveSubView.eq;
    final isLyrics = _subView == _ImmersiveSubView.lyrics;
    final isQueue = _subView == _ImmersiveSubView.queue;
    final isCompactScreen = size.height < 780;
    final glassTintColor =
        palette != null ? Color(palette.primaryArgb) : null;
    final showControls = !isEq && (!isLyrics || _lyricsControlsVisible);

    // Resolve vibrant Classic-matching full-screen ambient hues (never flat #000000 / washed grey!)
    final (topWash, midWash, bottomWash) =
        ImmersivePlayerScreen.resolveBackdropColors(palette, isDark: isDark);
    // Seam color blends smoothly into Layer 1's rich blurred artwork gradient at y = startH
    final heroHeight = math.min(size.width * 1.06, size.height * 0.56);
    final seamColor = Color.lerp(topWash, midWash, 0.58)!;

    // Main face ink & accent tokens (Immersive Player is locked strictly to Dark Mode)
    const primaryInk = Color(0xFFFFFFFF);
    const secondaryInk = Color(0xFFE0E0E5);
    const appleRed = Color(0xFFFF453A);
    const circleFill = Color(0x2EFFFFFF);
    const circleRim = Color(0x26FFFFFF);
    const playWellFill = Color(0x30FFFFFF);
    const trackInactive = Color(0x3DFFFFFF);
    const volumeActive = Color(0xF2FFFFFF);
    const volumeInactive = Color(0x38FFFFFF);

    // Sub-views (Lyrics / Queue) run over dark rich backing so white SyncedLyrics stay razor legible
    final subViewBg = Color.lerp(bottomWash, const Color(0xFF000000), 0.42)!;

    final statusIconBrightness = !isMain
        ? Brightness.light
        : ImmersivePlayerScreen.resolveStatusBarBrightness(
            palette,
            isDark: true,
          );
    const navIconBrightness = Brightness.light;

    // Exact fixed bottom dock height (`0.0px` vertical shift between Main / Lyrics / Queue!)
    const seekH = 44.0;
    final transportH = isCompactScreen ? 66.0 : 72.0;
    const volH = 38.0;
    const utilH = 44.0;
    final gapsH = isCompactScreen ? (16.0 + 16.0 + 12.0) : (24.0 + 24.0 + 18.0);
    final bottomDockPad = bottomPad + (isCompactScreen ? 12.0 : 14.0);
    final bottomDockH =
        seekH + transportH + volH + utilH + gapsH + bottomDockPad;
    const upperSlotH = 74.0;
    final stateAPillTop =
        size.height - bottomDockH - (isCompactScreen ? 16.0 : 24.0) - 52.0;
    final stateBPillTop = topPad + 8.0;

    final staticArtworkChild = RepaintBoundary(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 360),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeOutCubic,
        child: VyraArtworkImage.fromSong(
          song,
          key: ValueKey('imm_flight_art_${song.id}'),
          sizePx: 900,
          width: double.infinity,
          height: double.infinity,
          borderRadius: BorderRadius.zero,
          showBorder: false,
          fit: BoxFit.cover,
          alignment: Alignment.center,
        ),
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: statusIconBrightness,
        statusBarBrightness: statusIconBrightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: navIconBrightness,
        systemNavigationBarContrastEnforced: false,
      ),
      child: PopScope(
        canPop: isMain,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !isMain) {
            _setSubView(_ImmersiveSubView.player);
          }
        },
        child: Material(
          type: MaterialType.transparency,
          child: DefaultTextStyle.merge(
            style: const TextStyle(decoration: TextDecoration.none),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 1. Layer 1 — Shared Classic-Style Full-Screen Blurred Artwork Ambient Backdrop
                //    (Lush saturated colors flowing 100% top-to-bottom in BOTH Light & Dark modes!)
                Positioned.fill(
                  key: const ValueKey('immersive_canvas_bg'),
                  child: PlayerAmbientBackdrop(
                    song: song,
                    isLight: !isDark,
                  ),
                ),

                // Subtle sub-view surface fade when Lyrics / Queue / EQ open
                AnimatedBuilder(
                  animation: _morphController,
                  builder: (_, _) {
                    final m = _morphController.value.clamp(0.0, 1.0);
                    if (m <= 0.01) return const SizedBox.shrink();
                    return Opacity(
                      opacity: m,
                      child: ColoredBox(color: subViewBg),
                    );
                  },
                ),

                // 2. Layer 2 — Natural Un-Zoomed Hero Artwork (`min(w * 1.06, h * 0.56)`)
                //    Slides down cleanly by `lyricsHeaderDrop` in State B (controls hidden)!
                AnimatedBuilder(
                  animation: headerAndLyricsAnim,
                  child: staticArtworkChild,
                  builder: (context, child) {
                    final m = _morphController.value.clamp(0.0, 1.0);
                    final h = isLyrics
                        ? _lyricsHiddenController.value.clamp(0.0, 1.0)
                        : 0.0;
                    final eased = Curves.easeOutCubic.transform(m);
                    final startW = size.width;
                    final startH = heroHeight;
                    final width = ui.lerpDouble(startW, 44.0, eased)!;
                    final height = (m < 0.55
                            ? ui.lerpDouble(
                                startH,
                                width,
                                Curves.easeOutCubic.transform(m / 0.55),
                              )!
                            : width)
                        .clamp(44.0, startH);
                    final left = ui.lerpDouble(0.0, 16.0, eased)!;
                    final top = ui.lerpDouble(0.0, topPad + 10.0, eased)! +
                        (lyricsHeaderDrop * h);
                    final radius = ui.lerpDouble(0.0, 9.0, eased)!;

                    final artworkSurface = GestureDetector(
                      onTap: isMain
                          ? null
                          : () {
                              bridge.triggerHaptic(
                                type: 'click',
                                enabled: hapticsEnabled,
                              );
                              _setSubView(_ImmersiveSubView.player);
                            },
                      onVerticalDragUpdate:
                          isMain ? widget.onVerticalDragUpdate : null,
                      onVerticalDragEnd:
                          isMain ? widget.onVerticalDragEnd : null,
                      onHorizontalDragEnd: isMain
                          ? (d) {
                              final vx = d.primaryVelocity ?? 0.0;
                              if (vx < -320) {
                                bridge.triggerHaptic(
                                  type: 'click',
                                  enabled: hapticsEnabled,
                                );
                                audio.skipToNext();
                              } else if (vx > 320) {
                                bridge.triggerHaptic(
                                  type: 'click',
                                  enabled: hapticsEnabled,
                                );
                                audio.skipToPrevious();
                              }
                            }
                          : null,
                      child: radius > 0.1
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(radius),
                              child: child,
                            )
                          : child,
                    );

                    return Positioned(
                      key: const ValueKey('immersive_hero_artwork_box'),
                      left: left,
                      top: top,
                      width: width,
                      height: height,
                      child: ValueListenableBuilder<bool>(
                        valueListenable: vyraHideRestingArtwork,
                        builder: (_, hideResting, artChild) => Offstage(
                          offstage: hideResting && isMain,
                          child: artChild,
                        ),
                        child: artworkSurface,
                      ),
                    );
                  },
                ),

                // 3. Layer 3 — Compositing-Bulletproof Seamless Vertical Fade Bridge
                //    Single unbroken `LinearGradient` from `heroHeight * 0.44` to `size.height`:
                //    - Reaches full `seamColor` (`alpha: 1.0`) smoothly AT `heroHeight`,
                //      completely eliminating the hero artwork's bottom edge at ALL drag/open states!
                //    - Immediately eases softly back open across the lower half so Layer 1's
                //      vibrant blurred artwork colors glow behind Title, Scrubber, Volume, & icons!
                AnimatedBuilder(
                  animation: _morphController,
                  builder: (_, _) {
                    final m = _morphController.value.clamp(0.0, 1.0);
                    final fadeOpacity = (1.0 - m / 0.25).clamp(0.0, 1.0);
                    if (fadeOpacity <= 0.005) return const SizedBox.shrink();

                    final h = size.height;
                    final s0 = ((heroHeight * 0.40) / h).clamp(0.18, 0.55);
                    final s1 = ((heroHeight * 0.58) / h).clamp(s0 + 0.03, 0.70);
                    final s2 = ((heroHeight * 0.76) / h).clamp(s1 + 0.03, 0.80);
                    final s3 = ((heroHeight * 0.92) / h).clamp(s2 + 0.03, 0.88);
                    final sSeam = (heroHeight / h).clamp(s3 + 0.02, 0.92);
                    final sOpen =
                        ((heroHeight + (h - heroHeight) * 0.45) / h)
                            .clamp(sSeam + 0.03, 0.97);

                    return Positioned.fill(
                      key: const ValueKey('immersive_artwork_fade_bridge'),
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: fadeOpacity,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 380),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: [
                                  0.0,
                                  s0,
                                  s1,
                                  s2,
                                  s3,
                                  sSeam,
                                  sOpen,
                                  1.0,
                                ],
                                colors: [
                                  seamColor.withValues(alpha: 0.0),
                                  seamColor.withValues(alpha: 0.0),
                                  seamColor.withValues(alpha: 0.18),
                                  seamColor.withValues(alpha: 0.52),
                                  seamColor.withValues(alpha: 0.88),
                                  seamColor.withValues(alpha: 1.0),
                                  midWash.withValues(alpha: 0.52),
                                  bottomWash.withValues(alpha: 0.48),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),

                // Subtle top status-bar vignette so grabber pill stays crisp over bright covers
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: topPad + 36,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.28),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // 4. Top Grabber Pill (when in main player)
                AnimatedBuilder(
                  animation: _morphController,
                  builder: (context, _) {
                    final m = _morphController.value.clamp(0.0, 1.0);
                    final handleAlpha = (1.0 - m / 0.24).clamp(0.0, 1.0);
                    if (handleAlpha <= 0.01) return const SizedBox.shrink();
                    return Positioned(
                      top: topPad + 10,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Opacity(
                          opacity: handleAlpha,
                          child: GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onTap: widget.onCollapse,
                            onVerticalDragUpdate: widget.onVerticalDragUpdate,
                            onVerticalDragEnd: widget.onVerticalDragEnd,
                            child: Container(
                              key: const ValueKey('immersive_grabber_pill'),
                              width: 36,
                              height: 4,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.68),
                                borderRadius: BorderRadius.circular(999),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x33000000),
                                    blurRadius: 4,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),

                // 4b. Compact Song Header (`[Title + Artist]` beside `44×44` artwork)
                //     - State A (`h=0`): top row (`topPad + 8`, leaving room for `×` on right)
                //     - State B (`h=1`): glides smoothly DOWN `50px` below `[×] ··· [ABC | 文A | Q]`!
                AnimatedBuilder(
                  animation: headerAndLyricsAnim,
                  builder: (context, _) {
                    final m = _morphController.value.clamp(0.0, 1.0);
                    final h = isLyrics
                        ? _lyricsHiddenController.value.clamp(0.0, 1.0)
                        : 0.0;
                    final compactHeaderAlpha =
                        _showSearchOverlay
                            ? 0.0
                            : ((m - 0.68) / 0.32).clamp(0.0, 1.0);
                    if (compactHeaderAlpha <= 0.005) {
                      return const SizedBox.shrink();
                    }

                    final headerTop = topPad + 8.0 + (lyricsHeaderDrop * h);
                    final rightPad = ui.lerpDouble(64.0, 16.0, h)!;

                    return Positioned(
                      key: const ValueKey('imm_compact_header_pos'),
                      top: headerTop,
                      left: 72.0,
                      right: rightPad,
                      height: 46.0,
                      child: IgnorePointer(
                        ignoring: compactHeaderAlpha < 0.2,
                        child: Opacity(
                          key: const ValueKey('imm_compact_header'),
                          opacity: compactHeaderAlpha,
                          child: Transform.translate(
                            offset: Offset(
                              (1.0 - compactHeaderAlpha) * 8.0,
                              0,
                            ),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _setSubView(
                                _ImmersiveSubView.player,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    song.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                  Text(
                                    song.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white
                                          .withValues(alpha: 0.72),
                                      fontSize: 13,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),

                // 4c. SINGLE Dismiss Button — glides smoothly from TOP-RIGHT `×` (State A)
                //     to TOP-LEFT frosted circular down-chevron `v` (State B, matching Classic Player)!
                AnimatedBuilder(
                  animation: headerAndLyricsAnim,
                  builder: (context, _) {
                    final m = _morphController.value.clamp(0.0, 1.0);
                    final h = isLyrics
                        ? _lyricsHiddenController.value.clamp(0.0, 1.0)
                        : 0.0;
                    final alpha = ((m - 0.68) / 0.32).clamp(0.0, 1.0);
                    if (alpha <= 0.005) return const SizedBox.shrink();

                    final btnSize = ui.lerpDouble(40.0, 46.0, h)!;
                    final leftA = size.width - 16.0 - 40.0;
                    const leftB = 16.0;
                    final curLeft = ui.lerpDouble(leftA, leftB, h)!;
                    final curTop = ui.lerpDouble(topPad + 10.0, topPad + 7.0, h)!;
                    final showChevron = h >= 0.5;

                    return Positioned(
                      key: const ValueKey('imm_lyrics_close_pos'),
                      top: curTop,
                      left: curLeft,
                      width: btnSize,
                      height: btnSize,
                      child: IgnorePointer(
                        ignoring: alpha < 0.2,
                        child: Opacity(
                          opacity: alpha,
                          child: VyraPressScale(
                            pressedScale: 0.90,
                            onTap: () => _setSubView(_ImmersiveSubView.player),
                            child: Container(
                              key: const ValueKey('imm_lyrics_close_btn'),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(
                                  alpha: ui.lerpDouble(0.0, 0.15, h)!,
                                ),
                                border: Border.all(
                                  color: Colors.white.withValues(
                                    alpha: ui.lerpDouble(0.0, 0.24, h)!,
                                  ),
                                  width: 0.7,
                                ),
                              ),
                              child: Center(
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 180),
                                  transitionBuilder: (child, anim) =>
                                      FadeTransition(
                                    opacity: anim,
                                    child: ScaleTransition(
                                      scale: Tween<double>(
                                        begin: 0.80,
                                        end: 1.0,
                                      ).animate(anim),
                                      child: child,
                                    ),
                                  ),
                                  child: Icon(
                                    showChevron
                                        ? Icons.keyboard_arrow_down_rounded
                                        : Icons.close_rounded,
                                    key: ValueKey(
                                      showChevron
                                          ? 'imm_dismiss_chevron'
                                          : 'imm_dismiss_close',
                                    ),
                                    size: showChevron ? 24 : 22,
                                    color: Colors.white.withValues(
                                      alpha: showChevron ? 0.92 : 0.90,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),

                // 5. Sub-view Body (Lyrics / Queue / EQ)
                //    Top & bottom expand smoothly in exact lockstep with `h` so the lowered
                //    header in State B NEVER collides with or covers visible lyrics!
                AnimatedBuilder(
                  animation: headerAndLyricsAnim,
                  builder: (context, _) {
                    final m = _morphController.value.clamp(0.0, 1.0);
                    final h = isLyrics
                        ? _lyricsHiddenController.value.clamp(0.0, 1.0)
                        : 0.0;
                    final bodyAlpha = ((m - 0.40) / 0.52).clamp(0.0, 1.0);
                    final topOffset = topPad + 64.0 + (lyricsHeaderDrop * h);
                    final bottomReserve = isEq
                        ? 0.0
                        : (isLyrics
                            ? ui.lerpDouble(
                                bottomDockH + 46.0,
                                bottomPad + 24.0,
                                h,
                              )!
                            : bottomDockH + 46.0);

                    if (_subView == _ImmersiveSubView.player || m < 0.42) {
                      return const SizedBox.shrink();
                    }

                    return Positioned(
                      key: const ValueKey('imm_subview_body'),
                      top: topOffset,
                      left: 0,
                      right: 0,
                      bottom: bottomReserve,
                      child: Opacity(
                        opacity: bodyAlpha,
                        child: Transform.translate(
                          offset: Offset(0, (1.0 - bodyAlpha) * 14.0),
                          child: switch (_subView) {
                            _ImmersiveSubView.lyrics => _showSearchOverlay
                                ? const SizedBox.shrink(
                                    key: ValueKey(
                                      'imm_lyrics_hidden_for_search',
                                    ),
                                  )
                                : GestureDetector(
                                    key: const ValueKey(
                                      'imm_lyrics_tap_surface',
                                    ),
                                    behavior: HitTestBehavior.translucent,
                                    onTap: _revealLyricsControls,
                                    child: SyncedLyricsView(
                                      key: const ValueKey('imm_lyrics'),
                                      lyrics: lyrics,
                                      isAutoFetching: ref.watch(
                                        lyricsAutoFetchIdsProvider.select(
                                          (ids) => ids.contains(song.id),
                                        ),
                                      ),
                                      romanizedLines:
                                          _romanized ? _romanizedLines : null,
                                      translatedLines:
                                          _translated ? _translatedLines : null,
                                      onSeek: (d) {
                                        _revealLyricsControls();
                                        audio.seek(d);
                                      },
                                      onUserInteract: _revealLyricsControls,
                                      onOpenSearch: () {
                                        setState(() {
                                          _showSearchOverlay = true;
                                          _lyricsControlsVisible = true;
                                        });
                                        _lyricsHideTimer?.cancel();
                                        _driveLyricsHidden(false);
                                      },
                                      bottomPadding: 20,
                                    ),
                                  ),
                            _ImmersiveSubView.queue => PlayerQueueView(
                                key: const ValueKey('imm_queue'),
                                onJumpToIndex: audio.skipToQueueItem,
                                bottomPadding: 16,
                              ),
                            _ImmersiveSubView.eq => UnifiedEqualizerContent(
                                key: const ValueKey('imm_eq'),
                                surfaceMode: EqualizerSurfaceMode.playerOverlay,
                                bottomPadding: bottomPad + 28,
                              ),
                            _ImmersiveSubView.player => const SizedBox.shrink(),
                          },
                        ),
                      ),
                    );
                  },
                ),

                // 6. Track Info + Heart + Horizontal Ellipsis (⋯) on main view
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: bottomDockH + (isCompactScreen ? 16 : 24),
                  height: upperSlotH,
                  child: AnimatedBuilder(
                    animation: controlsMetaAlpha,
                    builder: (context, _) {
                      final m = _morphController.value.clamp(0.0, 1.0);
                      final mainMetaAlpha = (1.0 - m / 0.22).clamp(0.0, 1.0);
                      if (mainMetaAlpha <= 0.01) {
                        return const SizedBox.shrink();
                      }

                      return IgnorePointer(
                        ignoring: m > 0.15,
                        child: Opacity(
                          opacity: mainMetaAlpha,
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        song.title,
                                        key: ValueKey('imm_title_${song.id}'),
                                        maxLines: 1,
                                        softWrap: false,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: primaryInk,
                                          fontSize: isCompactScreen ? 22 : 24,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -0.4,
                                          height: 1.15,
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        song.artist,
                                        maxLines: 1,
                                        softWrap: false,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: secondaryInk,
                                          fontSize: isCompactScreen ? 15.5 : 16,
                                          fontWeight: FontWeight.w400,
                                          height: 1.2,
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: circleFill,
                                    border: Border.all(
                                      color: circleRim,
                                      width: 0.5,
                                    ),
                                  ),
                                  child: VyraHeartButton(
                                    key: const ValueKey(
                                      'immersive_heart_btn',
                                    ),
                                    isFavorite: isFav,
                                    size: 19,
                                    buttonSize: 36,
                                    activeColor: appleRed,
                                    inactiveColor: primaryInk,
                                    onToggle: () {
                                      bridge.triggerHaptic(
                                        type: 'click',
                                        enabled: hapticsEnabled,
                                      );
                                      ref
                                          .read(
                                            favoriteIdsProvider.notifier,
                                          )
                                          .toggle(song.id);
                                    },
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  key: _mainMoreBtnKey,
                                  child: VyraPressScale(
                                    pressedScale: 0.90,
                                    onTap: () {
                                      bridge.triggerHaptic(
                                        type: 'click',
                                        enabled: hapticsEnabled,
                                      );
                                      final rb = _mainMoreBtnKey
                                          .currentContext
                                          ?.findRenderObject() as RenderBox?;
                                      final anchor = rb?.localToGlobal(
                                        Offset(
                                          rb.size.width,
                                          rb.size.height,
                                        ),
                                      );
                                      showPlayerMoreMenu(
                                        context: context,
                                        ref: ref,
                                        song: song,
                                        forceDark: isDark,
                                        tintColor: glassTintColor,
                                        anchorPosition: anchor,
                                        onOpenEqualizer: () => _setSubView(
                                          _ImmersiveSubView.eq,
                                        ),
                                        onShowAlbum: () {
                                          widget.onCollapse();
                                          widget.onOpenAlbum(song.albumId);
                                        },
                                        onShowArtist: () {
                                          widget.onCollapse();
                                          widget.onOpenArtist(song.artist);
                                        },
                                      );
                                    },
                                    child: Container(
                                      key: const ValueKey(
                                        'immersive_more_btn',
                                      ),
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: circleFill,
                                        border: Border.all(
                                          color: circleRim,
                                          width: 0.5,
                                        ),
                                      ),
                                      child: Icon(
                                        Icons.more_horiz_rounded,
                                        color: primaryInk,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // 6b. Floating `[ABC | 文A | Q]` Lyrics Pill — CHOREOGRAPHED FLIGHT!
                //     - State A (`h=0`): bottom-left above the scrubber (exact original spot)
                //     - State B (`h=1`): glides smoothly UP to top-right inline with `[×]`!
                //     Uses real `Positioned` + `Align.lerp` so its hit-box ALWAYS travels with it!
                AnimatedBuilder(
                  animation: headerAndLyricsAnim,
                  builder: (context, _) {
                    if (!isLyrics) return const SizedBox.shrink();
                    final m = _morphController.value.clamp(0.0, 1.0);
                    final pillAlpha = ((m - 0.65) / 0.35).clamp(0.0, 1.0);
                    if (pillAlpha <= 0.005) return const SizedBox.shrink();

                    final h = _lyricsHiddenController.value.clamp(0.0, 1.0);
                    final curTop =
                        ui.lerpDouble(stateAPillTop, stateBPillTop, h)!;
                    final curLeft = ui.lerpDouble(24.0, 16.0, h)!;
                    final curAlign = Alignment.lerp(
                      Alignment.centerLeft,
                      Alignment.centerRight,
                      h,
                    )!;

                    return Positioned(
                      key: const ValueKey('imm_lyrics_pill_pos'),
                      top: curTop,
                      left: curLeft,
                      right: 16.0,
                      height: 44.0,
                      child: Align(
                        alignment: curAlign,
                        child: IgnorePointer(
                          ignoring: pillAlpha < 0.2,
                          child: Opacity(
                            key: const ValueKey('imm_lyrics_pill_opacity'),
                            opacity: pillAlpha,
                            child: ImmersiveLyricsLeftPill(
                              key: const ValueKey('imm_lyrics_pill_widget'),
                              romanized: _romanized,
                              translated: _translated,
                              onToggleRomanize: () {
                                // In State B keep reading cleanly; just reset timer!
                                _scheduleLyricsAutoHide();
                                bridge.triggerHaptic(
                                  type: 'click',
                                  enabled: hapticsEnabled,
                                );
                                _toggleRomanization(lyrics);
                              },
                              onToggleTranslate: () {
                                _scheduleLyricsAutoHide();
                                bridge.triggerHaptic(
                                  type: 'click',
                                  enabled: hapticsEnabled,
                                );
                                _toggleTranslation(lyrics);
                              },
                              onOpenSearch: () {
                                bridge.triggerHaptic(
                                  type: 'click',
                                  enabled: hapticsEnabled,
                                );
                                setState(() {
                                  _showSearchOverlay = !_showSearchOverlay;
                                });
                                if (_showSearchOverlay) {
                                  _lyricsHideTimer?.cancel();
                                } else {
                                  _scheduleLyricsAutoHide();
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),

                // 7. ROCK-SOLID PINNED BOTTOM DOCK (`0.0px` vertical shift between Main / Lyrics / Queue!)
                //    In Lyrics State B (`h=1`), glides gently down & fades out while ignoring taps.
                Positioned(
                  key: const ValueKey('immersive_bottom_dock'),
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: AnimatedBuilder(
                    animation: _lyricsHiddenController,
                    builder: (_, dockChild) {
                      final h = isLyrics
                          ? _lyricsHiddenController.value.clamp(0.0, 1.0)
                          : 0.0;
                      final dockAlpha = isEq ? 0.0 : (1.0 - h).clamp(0.0, 1.0);
                      final dockDy = isEq ? 120.0 : (h * 48.0);
                      return IgnorePointer(
                        key: const ValueKey('immersive_bottom_dock_ignore'),
                        ignoring: !showControls,
                        child: Transform.translate(
                          offset: Offset(0, dockDy),
                          child: Opacity(
                            key: const ValueKey('immersive_bottom_dock_opacity'),
                            opacity: dockAlpha,
                            child: dockChild,
                          ),
                        ),
                      );
                    },
                    child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            24,
                            0,
                            24,
                            bottomDockPad,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Scrubber: compact symmetric dual-side wave OR thin straight Apple-style bar
                              _IosImmersiveScrubber(
                                durationMs: durationMs,
                                isPlaying: isPlaying,
                                waveEnabled: waveEnabled,
                                activeColor: isMain ? appleRed : Colors.white,
                                inactiveColor: isMain
                                    ? trackInactive
                                    : Colors.white.withValues(alpha: 0.24),
                                textColor: isMain
                                    ? secondaryInk
                                    : Colors.white.withValues(alpha: 0.72),
                                thumbColor: isMain ? appleRed : Colors.white,
                                onSeek: (d) {
                                  _revealLyricsControls();
                                  audio.seek(d);
                                },
                                onDragStateChanged: _setControlsInteracting,
                                onScrubHaptic: () => bridge.triggerHaptic(
                                  type: 'tick',
                                  enabled: hapticsEnabled,
                                ),
                              ),
                              SizedBox(height: isCompactScreen ? 16 : 24),

                              // Centered 3-Button Transport Row (Previous / Play-Pause well / Next)
                              SizedBox(
                                height: transportH,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    VyraPressScale(
                                      pressedScale: 0.88,
                                      onTap: () {
                                        HapticFeedback.lightImpact();
                                        audio.skipToPrevious();
                                      },
                                      child: SizedBox(
                                        width: 52,
                                        height: 52,
                                        child: Center(
                                          child: Icon(
                                            Icons.fast_rewind_rounded,
                                            color: isMain
                                                ? primaryInk
                                                : Colors.white,
                                            size: 33,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 26),
                                    VyraPressScale(
                                      pressedScale: 0.91,
                                      onTap: () {
                                        HapticFeedback.lightImpact();
                                        if (isPlaying) {
                                          audio.pause();
                                        } else {
                                          audio.play();
                                        }
                                      },
                                      child: Container(
                                        key: const ValueKey(
                                          'immersive_play_pause_btn',
                                        ),
                                        width: transportH,
                                        height: transportH,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: isMain
                                              ? playWellFill
                                              : Colors.white
                                                  .withValues(alpha: 0.20),
                                        ),
                                        child: Center(
                                          child: Icon(
                                            isPlaying
                                                ? Icons.pause_rounded
                                                : Icons.play_arrow_rounded,
                                            color: isMain
                                                ? primaryInk
                                                : Colors.white,
                                            size: isCompactScreen ? 31 : 34,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 26),
                                    VyraPressScale(
                                      pressedScale: 0.88,
                                      onTap: () {
                                        HapticFeedback.lightImpact();
                                        audio.skipToNext();
                                      },
                                      child: SizedBox(
                                        width: 52,
                                        height: 52,
                                        child: Center(
                                          child: Icon(
                                            Icons.fast_forward_rounded,
                                            color: isMain
                                                ? primaryInk
                                                : Colors.white,
                                            size: 33,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(height: isCompactScreen ? 16 : 24),

                              // Real Android Media Volume Slider Row
                              SizedBox(
                                height: volH,
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.volume_mute_rounded,
                                      color: isMain
                                          ? secondaryInk
                                          : Colors.white.withValues(alpha: 0.72),
                                      size: 16,
                                    ),
                                    Expanded(
                                      child: SliderTheme(
                                        data: SliderTheme.of(context).copyWith(
                                          trackHeight: 3.2,
                                          thumbShape:
                                              const RoundSliderThumbShape(
                                            enabledThumbRadius: 7,
                                            elevation: 2,
                                          ),
                                          overlayShape:
                                              const RoundSliderOverlayShape(
                                            overlayRadius: 14,
                                          ),
                                          activeTrackColor: isMain
                                              ? volumeActive
                                              : Colors.white,
                                          inactiveTrackColor: isMain
                                              ? volumeInactive
                                              : Colors.white
                                                  .withValues(alpha: 0.24),
                                          thumbColor: Colors.white,
                                        ),
                                        child: Slider(
                                          key: const ValueKey(
                                            'immersive_volume_slider',
                                          ),
                                          value: _volume.clamp(0.0, 1.0),
                                          onChangeStart: (_) =>
                                              _setControlsInteracting(true),
                                          onChangeEnd: (_) =>
                                              _setControlsInteracting(false),
                                          onChanged: (v) {
                                            setState(() => _volume = v);
                                            bridge.setSystemMusicVolume(v);
                                          },
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      Icons.volume_up_rounded,
                                      color: isMain
                                          ? secondaryInk
                                          : Colors.white.withValues(alpha: 0.72),
                                      size: 16,
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(height: isCompactScreen ? 12 : 18),

                              // Bottom 3-Icon Utility Row (`Lyrics`, `Audio Output`, `Queue`)
                              SizedBox(
                                height: utilH,
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
                                  children: [
                                    IconButton(
                                      key: const ValueKey(
                                        'immersive_lyrics_btn',
                                      ),
                                      icon: VyraLyricsIcon(
                                        size: 22,
                                        filled: isLyrics,
                                        color: isLyrics
                                            ? appleRed
                                            : (isMain
                                                ? secondaryInk
                                                : Colors.white
                                                    .withValues(alpha: 0.72)),
                                      ),
                                      onPressed: () => _setSubView(
                                        isLyrics
                                            ? _ImmersiveSubView.player
                                            : _ImmersiveSubView.lyrics,
                                      ),
                                    ),
                                    IconButton(
                                      key: const ValueKey(
                                        'immersive_eq_btn',
                                      ),
                                      icon: Icon(
                                        vyraAudioOutputIcon,
                                        size: 22,
                                        color: spatialActive
                                            ? appleRed
                                            : (isMain
                                                ? secondaryInk
                                                : Colors.white
                                                    .withValues(alpha: 0.72)),
                                      ),
                                      onPressed: () {
                                        _revealLyricsControls();
                                        showVyraAudioOutputSheet(
                                          context: context,
                                          ref: ref,
                                          isDark: isDark,
                                          tintColor: glassTintColor,
                                        );
                                      },
                                    ),
                                    IconButton(
                                      key: const ValueKey(
                                        'immersive_queue_btn',
                                      ),
                                      icon: VyraRoundedQueueIcon(
                                        size: 22,
                                        color: isQueue
                                            ? appleRed
                                            : (isMain
                                                ? secondaryInk
                                                : Colors.white
                                                    .withValues(alpha: 0.72)),
                                      ),
                                      onPressed: () => _setSubView(
                                        isQueue
                                            ? _ImmersiveSubView.player
                                            : _ImmersiveSubView.queue,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                // 8. Top-level Floating Search Lyrics Card
                if (_showSearchOverlay && isLyrics) ...[
                  Positioned.fill(
                    child: GestureDetector(
                      key: const ValueKey('imm_search_dismiss_barrier'),
                      behavior: HitTestBehavior.translucent,
                      onTap: () {
                        setState(() => _showSearchOverlay = false);
                        _scheduleLyricsAutoHide();
                      },
                      child: const SizedBox.expand(),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    top: topPad + 68 + (lyricsHeaderDrop * _lyricsHiddenController.value),
                    bottom: ui.lerpDouble(
                      bottomDockH + 56,
                      bottomPad + 24,
                      _lyricsHiddenController.value,
                    )!,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: LyricsSearchOverlayCard(
                        song: song,
                        onDismiss: () {
                          setState(() => _showSearchOverlay = false);
                          _scheduleLyricsAutoHide();
                        },
                        onResultSelected: (res) async {
                          await ref
                              .read(activeLyricsProvider.notifier)
                              .applyOnlineResult(song, res);
                          if (!mounted) return;
                          setState(() {
                            _showSearchOverlay = false;
                            _romanized = false;
                            _romanizedLines = null;
                            _translated = false;
                            _translatedLines = null;
                          });
                          _scheduleLyricsAutoHide();
                          ref
                              .read(vyraToastProvider.notifier)
                              .show('Lyrics saved');
                        },
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Sleek iOS Playback Scrubber supporting both the compact symmetric dual-side
/// sound wave (`VyraSymmetricWavePainter` @ `±6.0px`) and the thin straight
/// Apple-style bar when `immersiveWaveProgressEnabled == false`.
class _IosImmersiveScrubber extends ConsumerStatefulWidget {
  const _IosImmersiveScrubber({
    required this.durationMs,
    required this.isPlaying,
    required this.waveEnabled,
    required this.activeColor,
    required this.inactiveColor,
    required this.textColor,
    required this.thumbColor,
    required this.onSeek,
    required this.onScrubHaptic,
    this.onDragStateChanged,
  });

  final int durationMs;
  final bool isPlaying;
  final bool waveEnabled;
  final Color activeColor;
  final Color inactiveColor;
  final Color textColor;
  final Color thumbColor;
  final ValueChanged<Duration> onSeek;
  final VoidCallback onScrubHaptic;
  final ValueChanged<bool>? onDragStateChanged;

  @override
  ConsumerState<_IosImmersiveScrubber> createState() =>
      _IosImmersiveScrubberState();
}

class _IosImmersiveScrubberState extends ConsumerState<_IosImmersiveScrubber>
    with TickerProviderStateMixin {
  Ticker? _ticker;
  late final AnimationController _ampCtrl;
  double _phase1 = 0.0;
  double _phase2 = 0.0;
  Duration? _lastElapsed;
  bool _disableAnimations = false;
  bool _tickerEnabled = true;

  bool _dragging = false;
  double _dragFrac = 0.0;
  int _lastStep = -1;

  @override
  void initState() {
    super.initState();
    _ampCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
      value: widget.isPlaying ? 1.0 : 0.0,
    );
    _ticker = createTicker(_onTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _IosImmersiveScrubber oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      _ampCtrl.animateTo(
        widget.isPlaying ? 1.0 : 0.0,
        duration: Duration(milliseconds: widget.isPlaying ? 480 : 650),
        curve: Curves.fastOutSlowIn,
      );
    }
    _syncTicker();
  }

  void _syncTicker() {
    final shouldTick = widget.waveEnabled &&
        !_disableAnimations &&
        _tickerEnabled &&
        (widget.isPlaying || _ampCtrl.isAnimating);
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
    final dt = ((elapsed - prev).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _phase1 += dt * 2.05;
    _phase2 += dt * 1.38;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _ampCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final posMs = ref.watch(
      playbackPositionProvider.select((v) => v.value?.inMilliseconds ?? 0),
    );
    final safeDur = widget.durationMs > 0 ? widget.durationMs : 1;
    final frac = _dragging ? _dragFrac : (posMs / safeDur).clamp(0.0, 1.0);
    final shownMs = _dragging
        ? (_dragFrac * widget.durationMs).round()
        : posMs.clamp(0, widget.durationMs > 0 ? widget.durationMs : posMs);
    final remainingMs = (widget.durationMs - shownMs).clamp(0, widget.durationMs);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final thumbSize = _dragging ? 16.0 : 12.0;
            final thumbLeft = (frac * (w - thumbSize)).clamp(0.0, w - thumbSize);

            void scrub(double dx, bool commit) {
              final f = (dx / w).clamp(0.0, 1.0);
              final step = (f * 40).round();
              if (step != _lastStep) {
                _lastStep = step;
                widget.onScrubHaptic();
              }
              if (commit) {
                widget.onSeek(
                  Duration(milliseconds: (f * widget.durationMs).round()),
                );
              } else {
                setState(() => _dragFrac = f);
              }
            }

            return GestureDetector(
              key: const ValueKey('immersive_scrubber'),
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => scrub(d.localPosition.dx, true),
              onHorizontalDragStart: (d) {
                _lastStep = -1;
                widget.onDragStateChanged?.call(true);
                setState(() => _dragging = true);
                scrub(d.localPosition.dx, false);
              },
              onHorizontalDragUpdate: (d) => scrub(d.localPosition.dx, false),
              onHorizontalDragEnd: (_) {
                final f = _dragFrac;
                setState(() => _dragging = false);
                widget.onDragStateChanged?.call(false);
                widget.onSeek(
                  Duration(milliseconds: (f * widget.durationMs).round()),
                );
              },
              child: SizedBox(
                height: 22,
                width: w,
                child: widget.waveEnabled
                    ? RepaintBoundary(
                        child: CustomPaint(
                          key: const ValueKey('immersive_symmetric_wave_paint'),
                          painter: VyraSymmetricWavePainter(
                            progress: frac,
                            phase1: _phase1,
                            phase2: _phase2,
                            amplitudeScale: _ampCtrl.value *
                                (0.76 + 0.16 * math.sin(_phase1 * 0.9)),
                            waveTintColor: Color.lerp(
                              widget.activeColor,
                              Colors.white,
                              0.38,
                            )!,
                            centerlineColor: widget.activeColor,
                            inactiveTrackColor: widget.inactiveColor,
                            knobCoreColor: widget.thumbColor,
                            knobBorderColor: Colors.white,
                            isDragging: _dragging,
                            maxHalfAmpPx:
                                WaveformMath.immersiveCompactHalfAmpPx,
                          ),
                        ),
                      )
                    : Stack(
                        key: const ValueKey('immersive_straight_scrubber'),
                        alignment: Alignment.centerLeft,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            height: _dragging ? 6 : 3.5,
                            width: w,
                            decoration: BoxDecoration(
                              color: widget.inactiveColor,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: frac,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: widget.activeColor,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const SizedBox.expand(),
                              ),
                            ),
                          ),
                          Positioned(
                            left: thumbLeft,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 140),
                              width: thumbSize,
                              height: thumbSize,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: widget.thumbColor,
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x30000000),
                                    blurRadius: 4,
                                    offset: Offset(0, 1),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            );
          },
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            Text(
              formatPlayerTimeMs(shownMs),
              key: const ValueKey('immersive_elapsed_time'),
              style: TextStyle(
                color: widget.textColor,
                fontSize: 12,
                fontFeatures: VyraTheme.tabularFigures,
                decoration: TextDecoration.none,
              ),
            ),
            const Spacer(),
            Text(
              '-${formatPlayerTimeMs(remainingMs)}',
              key: const ValueKey('immersive_remaining_time'),
              style: TextStyle(
                color: widget.textColor,
                fontSize: 12,
                fontFeatures: VyraTheme.tabularFigures,
                decoration: TextDecoration.none,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
