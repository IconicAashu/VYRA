import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/liquid_glass_surface.dart';
import '../../ui/components/vyra_artwork_image.dart';
import '../../ui/components/vyra_audio_output_icons.dart';
import '../../ui/components/vyra_fading_text.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_player_icons.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../equalizer/unified_equalizer_content.dart';
import '../lyrics/lyric_romanizer.dart';
import '../lyrics/lyrics_repository.dart';
import '../lyrics/lyrics_search_overlay_card.dart';
import '../lyrics/synced_lyrics_view.dart';
import 'audio_output_popup.dart';
import 'player_ambient_backdrop.dart';
import 'player_more_menu.dart';
import 'player_queue_view.dart';
import 'player_sheet_host.dart';

enum _ImmersiveSubView { player, lyrics, eq, queue }

/// Immersive Lyrics overlay pill containing `[ ABC | 文A | 🔍 ]`
/// with crisp thin vertical dividers (`width: 1.0, height: 16.0, White 22%`).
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
  bool _hasExternalOutput = false;
  final _immersiveOutputButtonKey = GlobalKey();
  final _mainMoreBtnKey = GlobalKey();
  double _volume = 0.7;
  StreamSubscription<double>? _volSub;
  String? _loadedSongId;

  late final AnimationController _morphController;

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
    if (widget.debugMorphValue != null && widget.debugMorphValue! > 0.0) {
      _subView = _ImmersiveSubView.lyrics;
    }

    _initVolume();
    _refreshOutputIcon();
    _ensureLyrics();
  }

  Future<void> _refreshOutputIcon() async {
    final devices =
        await ref.read(vyraPlatformBridgeProvider).getAudioOutputDevices();
    if (!mounted) return;
    final hasExt = devices.any(
      (d) =>
          (d['type'] == 'bluetooth' || d['type'] == 'wired') &&
          d['isActive'] == true,
    );
    if (hasExt != _hasExternalOutput) {
      setState(() => _hasExternalOutput = hasExt);
    }
  }

  void _setSubView(_ImmersiveSubView next) {
    if (_subView == next) return;
    setState(() => _subView = next);
    widget.onSubViewActiveChanged?.call(next != _ImmersiveSubView.player);
    final target = next == _ImmersiveSubView.player ? 0.0 : 1.0;
    _morphController.animateWith(
      SpringSimulation(_immMorphSpring, _morphController.value, target, 0.0),
    );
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
    _volSub?.cancel();
    _morphController.dispose();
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
    final lyrics = ref.watch(activeLyricsProvider.select((m) => m[song.id]));
    final hapticsEnabled = ref.watch(
      vyraSettingsProvider.select((s) => s.hapticFeedbackEnabled),
    );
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

    // Exact fixed height of the pinned bottom transport dock (`0.0px` vertical shake!)
    final seekH = 54.0;
    final transportH = isCompactScreen ? 68.0 : 76.0;
    final volH = 44.0;
    final dualPillH = 44.0;
    final gapsH = isCompactScreen ? (10.0 + 10.0 + 6.0) : (16.0 + 16.0 + 10.0);
    final bottomDockPad = bottomPad + (isCompactScreen ? 10.0 : 16.0);
    final bottomDockH = seekH + transportH + volH + dualPillH + gapsH + bottomDockPad;
    const upperSlotH = 112.0;

    // Single constant-cache artwork child built OUTSIDE AnimatedBuilder!
    final staticArtworkChild = RepaintBoundary(
      child: VyraArtworkImage.fromSong(
        song,
        key: ValueKey('imm_flight_art_${song.id}'),
        sizePx: 900,
        borderRadius: BorderRadius.zero,
        showBorder: false,
        alignment: Alignment.topCenter,
      ),
    );

    return PopScope(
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
              // 1. Opaque deep backing + smooth ambient backdrop crossfade
              const ColoredBox(color: Color(0xFF0D0D12)),
              AnimatedBuilder(
                animation: _morphController,
                child: PlayerAmbientBackdrop(song: song),
                builder: (_, cachedBackdrop) {
                  final m = _morphController.value.clamp(0.0, 1.0);
                  final backdropAlpha = Curves.easeOut.transform(
                    (m.clamp(0.0, 0.5) * 2.0),
                  );
                  return Opacity(
                    opacity: backdropAlpha.clamp(0.35, 1.0),
                    child: cachedBackdrop,
                  );
                },
              ),

              // 2. Aspect-safe Hero Artwork -> 46x46 top-left thumbnail (forms true square by t=0.55!)
              AnimatedBuilder(
                animation: _morphController,
                child: staticArtworkChild,
                builder: (context, child) {
                  final m = _morphController.value.clamp(0.0, 1.0);
                  final eased = Curves.easeOutCubic.transform(m);
                  final startW = size.width;
                  final startH = size.height * 0.59;
                  final width = ui.lerpDouble(startW, 46.0, eased)!;
                  final height = (m < 0.55
                          ? ui.lerpDouble(
                              startH,
                              width,
                              Curves.easeOutCubic.transform(m / 0.55),
                            )!
                          : width)
                      .clamp(46.0, startH);
                  final left = ui.lerpDouble(0.0, 16.0, eased)!;
                  final top = ui.lerpDouble(0.0, topPad + 12.0, eased)!;
                  final radius = ui.lerpDouble(0.0, 10.0, eased)!;

                  return Positioned(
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
                      child: GestureDetector(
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
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(radius),
                        child: m < 0.80
                            ? ShaderMask(
                                blendMode: BlendMode.dstIn,
                                shaderCallback: (rect) => LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  stops: const [
                                    0.00,
                                    0.55,
                                    0.72,
                                    0.85,
                                    0.94,
                                    1.00,
                                  ],
                                  colors: [
                                    Colors.black,
                                    Colors.black,
                                    Color.lerp(
                                      const Color(0xB8000000),
                                      Colors.black,
                                      m,
                                    )!,
                                    Color.lerp(
                                      const Color(0x47000000),
                                      Colors.black,
                                      m,
                                    )!,
                                    Color.lerp(
                                      const Color(0x14000000),
                                      Colors.black,
                                      m,
                                    )!,
                                    Color.lerp(
                                      Colors.transparent,
                                      Colors.black,
                                      m,
                                    )!,
                                  ],
                                ).createShader(rect),
                                child: child,
                              )
                            : child,
                      ),
                    ),
                    ),
                  );
                },
              ),

              // 3. Top Header (drag handle pill OR compact header strictly gated to t in 0.68..1.0!)
              AnimatedBuilder(
                animation: _morphController,
                builder: (context, _) {
                  final m = _morphController.value.clamp(0.0, 1.0);
                  final handleAlpha = (1.0 - m / 0.24).clamp(0.0, 1.0);
                  final compactHeaderAlpha =
                      ((m - 0.68) / 0.32).clamp(0.0, 1.0);

                  return Positioned(
                    top: topPad + 12,
                    left: 16,
                    right: 16,
                    height: 46,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (handleAlpha > 0.01)
                          Opacity(
                            opacity: handleAlpha,
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onTap: widget.onCollapse,
                              onVerticalDragUpdate:
                                  widget.onVerticalDragUpdate,
                              onVerticalDragEnd: widget.onVerticalDragEnd,
                              child: Center(
                                child: Container(
                                  width: 38,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.45),
                                    borderRadius: BorderRadius.circular(50),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (compactHeaderAlpha > 0.005)
                          IgnorePointer(
                            ignoring: compactHeaderAlpha < 0.2,
                            child: Opacity(
                              key: const ValueKey('imm_compact_header'),
                              opacity: compactHeaderAlpha,
                              child: Transform.translate(
                                offset: Offset(
                                  (1.0 - compactHeaderAlpha) * 8.0,
                                  0,
                                ),
                                child: Row(
                                  children: [
                                    const SizedBox(width: 58),
                                    Expanded(
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () => _setSubView(
                                          _ImmersiveSubView.player,
                                        ),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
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
                                    IconButton(
                                      icon: Icon(
                                        Icons.close_rounded,
                                        color: Colors.white
                                            .withValues(alpha: 0.85),
                                      ),
                                      onPressed: () => _setSubView(
                                        _ImmersiveSubView.player,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),

              // 4. Sub-view body (Lyrics / Queue / EQ) strictly gated to t >= 0.40 so zero text/cover collision!
              AnimatedBuilder(
                animation: _morphController,
                builder: (context, _) {
                  final m = _morphController.value.clamp(0.0, 1.0);
                  final bodyAlpha =
                      ((m - 0.40) / 0.52).clamp(0.0, 1.0);
                  final bottomReserve = isEq ? 0.0 : (bottomDockH + 46.0);

                  if (_subView == _ImmersiveSubView.player || m < 0.42) {
                    return const SizedBox.shrink();
                  }

                  return Positioned(
                    top: topPad + 66,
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
                                  key: ValueKey('imm_lyrics_hidden_for_search'),
                                )
                              : SyncedLyricsView(
                                  key: const ValueKey('imm_lyrics'),
                                  lyrics: lyrics,
                                  isAutoFetching: ref.watch(
                                    lyricsAutoFetchIdsProvider
                                        .select((ids) => ids.contains(song.id)),
                                  ),
                                  romanizedLines:
                                      _romanized ? _romanizedLines : null,
                                  translatedLines:
                                      _translated ? _translatedLines : null,
                                  onSeek: audio.seek,
                                  onOpenSearch: () => setState(
                                    () => _showSearchOverlay = true,
                                  ),
                                  bottomPadding: 20,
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

              // 5. Fixed-height slot DIRECTLY ABOVE pinned seekbar:
              //    Main Metadata (fades out 0.0 -> 0.22) <-> Lyrics Pill `[ ABC | 文A | 🔍 ]` (fades in 0.65 -> 1.0!)
              Positioned(
                left: 22,
                right: 22,
                bottom: bottomDockH + 4,
                height: upperSlotH,
                child: AnimatedBuilder(
                  animation: _morphController,
                  builder: (context, _) {
                    final m = _morphController.value.clamp(0.0, 1.0);
                    final mainMetaAlpha = (1.0 - m / 0.22).clamp(0.0, 1.0);
                    final pillAlpha = isLyrics
                        ? ((m - 0.65) / 0.35).clamp(0.0, 1.0)
                        : 0.0;

                    return Stack(
                      alignment: Alignment.bottomLeft,
                      children: [
                        if (mainMetaAlpha > 0.01)
                          IgnorePointer(
                            ignoring: m > 0.15,
                            child: Opacity(
                              opacity: mainMetaAlpha,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            VyraFadingText(
                                              song.title,
                                              key: ValueKey(song.id),
                                              fadeColor: Colors.transparent,
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize:
                                                    isCompactScreen ? 20 : 22,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: -0.3,
                                                decoration: TextDecoration.none,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              song.artist,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: Colors.white
                                                    .withValues(alpha: 0.78),
                                                fontSize:
                                                    isCompactScreen ? 14 : 15,
                                                decoration: TextDecoration.none,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      LiquidGlassSurface(
                                        width: 40,
                                        height: 40,
                                        borderRadius: BorderRadius.circular(50),
                                        showShadow: false,
                                        enableBlur: false,
                                        tintColor:
                                            Colors.white.withValues(alpha: 0.14),
                                        child: VyraHeartButton(
                                          key: const ValueKey(
                                            'immersive_heart_btn',
                                          ),
                                          isFavorite: isFav,
                                          size: 21,
                                          buttonSize: 40,
                                          inactiveColor: Colors.white,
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
                                      const SizedBox(width: 8),
                                      Container(
                                        key: _mainMoreBtnKey,
                                        child: GestureDetector(
                                          onTap: () {
                                            final rb = _mainMoreBtnKey
                                                .currentContext
                                                ?.findRenderObject()
                                                as RenderBox?;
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
                                              anchorPosition: anchor,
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
                                          child: LiquidGlassSurface(
                                            width: 40,
                                            height: 40,
                                            borderRadius:
                                                BorderRadius.circular(50),
                                            showShadow: false,
                                            enableBlur: false,
                                            tintColor: Colors.white
                                                .withValues(alpha: 0.14),
                                            child: const Icon(
                                              Icons.more_vert_rounded,
                                              color: Colors.white,
                                              size: 21,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  InlineLiveLyricLine(
                                    lyrics: lyrics,
                                    romanizedLines:
                                        _romanized ? _romanizedLines : null,
                                    onTap: () => _setSubView(
                                      _ImmersiveSubView.lyrics,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                ],
                              ),
                            ),
                          ),
                        if (isLyrics && pillAlpha > 0.005)
                          IgnorePointer(
                            ignoring: pillAlpha < 0.2,
                            child: Opacity(
                              key: const ValueKey('imm_lyrics_pill_opacity'),
                              opacity: pillAlpha,
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: ImmersiveLyricsLeftPill(
                                  romanized: _romanized,
                                  translated: _translated,
                                  onToggleRomanize: () {
                                    bridge.triggerHaptic(
                                      type: 'click',
                                      enabled: hapticsEnabled,
                                    );
                                    _toggleRomanization(lyrics);
                                  },
                                  onToggleTranslate: () {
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
                                    setState(
                                      () => _showSearchOverlay =
                                          !_showSearchOverlay,
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),

              // 6. ROCK-SOLID PINNED BOTTOM DOCK (`0.0px` vertical shift between Main / Lyrics / Queue!)
              Positioned(
                key: const ValueKey('immersive_bottom_dock'),
                left: 0,
                right: 0,
                bottom: 0,
                child: IgnorePointer(
                  ignoring: isEq,
                  child: AnimatedSlide(
                    offset: isEq ? const Offset(0, 1.0) : Offset.zero,
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 180),
                      opacity: isEq ? 0.0 : 1.0,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          22,
                          4,
                          22,
                          bottomDockPad,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Leaf-isolated 5px capsule seekbar (8px on drag)
                            _ImmersiveCapsuleSeekbar(
                              durationMs: durationMs,
                              badgeLabel: formatAudioQualityBadge(song),
                              onSeek: audio.seek,
                              onScrubHaptic: () => bridge.triggerHaptic(
                                type: 'tick',
                                enabled: hapticsEnabled,
                              ),
                            ),
                            SizedBox(height: isCompactScreen ? 10 : 16),

                            // Unified skip-bar transport controls (matching ClassicPlayerScreen!)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                VyraPressScale(
                                  pressedScale: 0.90,
                                  onTap: () {
                                    bridge.triggerHaptic(
                                      type: 'click',
                                      enabled: hapticsEnabled,
                                    );
                                    audio.skipToPrevious();
                                  },
                                  child: LiquidGlassSurface(
                                    width: isCompactScreen ? 52 : 58,
                                    height: isCompactScreen ? 52 : 58,
                                    borderRadius: BorderRadius.circular(50),
                                    showShadow: false,
                                    enableBlur: false,
                                    tintColor:
                                        Colors.white.withValues(alpha: 0.16),
                                    child: const Icon(
                                      Icons.skip_previous_rounded,
                                      color: Colors.white,
                                      size: 28,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 22),
                                VyraPressScale(
                                  pressedScale: 0.91,
                                  onTap: () {
                                    bridge.triggerHaptic(
                                      type: 'click',
                                      enabled: hapticsEnabled,
                                    );
                                    if (isPlaying) {
                                      audio.pause();
                                    } else {
                                      audio.play();
                                    }
                                  },
                                  child: LiquidGlassSurface(
                                    width: isCompactScreen ? 68 : 76,
                                    height: isCompactScreen ? 68 : 76,
                                    borderRadius: BorderRadius.circular(50),
                                    showShadow: false,
                                    enableBlur: false,
                                    tintColor:
                                        Colors.white.withValues(alpha: 0.24),
                                    child: Icon(
                                      isPlaying
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      color: Colors.white,
                                      size: isCompactScreen ? 40 : 44,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 22),
                                VyraPressScale(
                                  pressedScale: 0.90,
                                  onTap: () {
                                    bridge.triggerHaptic(
                                      type: 'click',
                                      enabled: hapticsEnabled,
                                    );
                                    audio.skipToNext();
                                  },
                                  child: LiquidGlassSurface(
                                    width: isCompactScreen ? 52 : 58,
                                    height: isCompactScreen ? 52 : 58,
                                    borderRadius: BorderRadius.circular(50),
                                    showShadow: false,
                                    enableBlur: false,
                                    tintColor:
                                        Colors.white.withValues(alpha: 0.16),
                                    child: const Icon(
                                      Icons.skip_next_rounded,
                                      color: Colors.white,
                                      size: 28,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: isCompactScreen ? 10 : 16),

                            // Hardware-synced 4.5px Volume Slider
                            SizedBox(
                              height: volH,
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.volume_down_rounded,
                                    color: Colors.white.withValues(alpha: 0.72),
                                    size: 18,
                                  ),
                                  Expanded(
                                    child: SliderTheme(
                                      data: SliderTheme.of(context).copyWith(
                                        trackHeight: 4.5,
                                        thumbShape: const RoundSliderThumbShape(
                                          enabledThumbRadius: 7,
                                        ),
                                        activeTrackColor: Colors.white,
                                        inactiveTrackColor: Colors.white
                                            .withValues(alpha: 0.22),
                                        thumbColor: Colors.white,
                                      ),
                                      child: Slider(
                                        value: _volume.clamp(0.0, 1.0),
                                        onChanged: (v) {
                                          setState(() => _volume = v);
                                          bridge.setSystemMusicVolume(v);
                                        },
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.volume_up_rounded,
                                    color: Colors.white.withValues(alpha: 0.72),
                                    size: 18,
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: isCompactScreen ? 6 : 10),

                            // Bottom Dual-Pill Dock (with matching crisp 1.0×18.0 dividers in BOTH pills!)
                            Row(
                              children: [
                                LiquidGlassSurface(
                                  height: 44,
                                  borderRadius: BorderRadius.circular(50),
                                  showShadow: false,
                                  enableBlur: false,
                                  tintColor:
                                      Colors.white.withValues(alpha: 0.14),
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 6),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        key: const ValueKey(
                                          'immersive_eq_btn',
                                        ),
                                        icon: const VyraEqualizerIcon(
                                          color: Colors.white,
                                          size: 21,
                                        ),
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => _setSubView(
                                          _ImmersiveSubView.eq,
                                        ),
                                      ),
                                      Container(
                                        key: const ValueKey(
                                          'imm_bottom_left_divider',
                                        ),
                                        width: 1.0,
                                        height: 18.0,
                                        color: const Color.fromRGBO(
                                          255,
                                          255,
                                          255,
                                          0.22,
                                        ),
                                      ),
                                      Container(
                                        key: _immersiveOutputButtonKey,
                                        child: IconButton(
                                          key: const ValueKey(
                                            'immersive_output_btn',
                                          ),
                                          icon: _hasExternalOutput
                                              ? VyraEarbudsIcon(
                                                  size: 20,
                                                  color: Colors.white
                                                      .withValues(alpha: 0.94),
                                                )
                                              : VyraPhoneIcon(
                                                  size: 19,
                                                  color: Colors.white
                                                      .withValues(alpha: 0.94),
                                                ),
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () async {
                                            final picked =
                                                await showAudioOutputPopup(
                                              context: context,
                                              ref: ref,
                                              anchorKey:
                                                  _immersiveOutputButtonKey,
                                              openUpward: true,
                                              alignLeft: true,
                                            );
                                            if (!mounted) return;
                                            if (picked != null) {
                                              setState(
                                                () => _hasExternalOutput =
                                                    picked == 'bluetooth' ||
                                                        picked == 'wired',
                                              );
                                            } else {
                                              await _refreshOutputIcon();
                                            }
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Spacer(),
                                LiquidGlassSurface(
                                  height: 44,
                                  borderRadius: BorderRadius.circular(50),
                                  showShadow: false,
                                  enableBlur: false,
                                  tintColor:
                                      Colors.white.withValues(alpha: 0.14),
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 6),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        key: const ValueKey(
                                          'immersive_lyrics_btn',
                                        ),
                                        icon: VyraLyricsIcon(
                                          size: 22,
                                          filled: isLyrics,
                                          color: isLyrics
                                              ? Colors.white
                                              : Colors.white
                                                  .withValues(alpha: 0.80),
                                        ),
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => _setSubView(
                                          isLyrics
                                              ? _ImmersiveSubView.player
                                              : _ImmersiveSubView.lyrics,
                                        ),
                                      ),
                                      Container(
                                        key: const ValueKey(
                                          'imm_bottom_right_divider',
                                        ),
                                        width: 1.0,
                                        height: 18.0,
                                        color: const Color.fromRGBO(
                                          255,
                                          255,
                                          255,
                                          0.22,
                                        ),
                                      ),
                                      IconButton(
                                        key: const ValueKey(
                                          'immersive_queue_btn',
                                        ),
                                        icon: VyraRoundedQueueIcon(
                                          size: 22,
                                          color: isQueue
                                              ? Colors.white
                                              : Colors.white
                                                  .withValues(alpha: 0.72),
                                        ),
                                        visualDensity: VisualDensity.compact,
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
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // 7. Top-level Floating Search Lyrics Card (STRICTLY ABOVE SyncedLyricsView,
              //    ZERO side black strip, ALL 4 rounded corners unobstructed!)
              if (_showSearchOverlay && isLyrics) ...[
                Positioned.fill(
                  child: GestureDetector(
                    key: const ValueKey('imm_search_dismiss_barrier'),
                    behavior: HitTestBehavior.translucent,
                    onTap: () => setState(() => _showSearchOverlay = false),
                    child: const SizedBox.expand(),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  top: topPad + 68,
                  bottom: bottomDockH + 56,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: LyricsSearchOverlayCard(
                      song: song,
                      onDismiss: () =>
                          setState(() => _showSearchOverlay = false),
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
    );
  }
}

class _ImmersiveCapsuleSeekbar extends ConsumerStatefulWidget {
  const _ImmersiveCapsuleSeekbar({
    required this.durationMs,
    required this.badgeLabel,
    required this.onSeek,
    required this.onScrubHaptic,
  });

  final int durationMs;
  final String badgeLabel;
  final ValueChanged<Duration> onSeek;
  final VoidCallback onScrubHaptic;

  @override
  ConsumerState<_ImmersiveCapsuleSeekbar> createState() =>
      _ImmersiveCapsuleSeekbarState();
}

class _ImmersiveCapsuleSeekbarState
    extends ConsumerState<_ImmersiveCapsuleSeekbar> {
  bool _dragging = false;
  double _dragFrac = 0.0;
  int _lastStep = -1;

  @override
  Widget build(BuildContext context) {
    final posMs = ref.watch(
      playbackPositionProvider.select((v) => v.value?.inMilliseconds ?? 0),
    );
    final safeDur = widget.durationMs > 0 ? widget.durationMs : 1;
    final frac = _dragging ? _dragFrac : (posMs / safeDur).clamp(0.0, 1.0);
    final shownMs = _dragging ? (_dragFrac * widget.durationMs).round() : posMs;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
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
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => scrub(d.localPosition.dx, true),
              onHorizontalDragStart: (d) {
                _lastStep = -1;
                setState(() => _dragging = true);
                scrub(d.localPosition.dx, false);
              },
              onHorizontalDragUpdate: (d) => scrub(d.localPosition.dx, false),
              onHorizontalDragEnd: (_) {
                final f = _dragFrac;
                setState(() => _dragging = false);
                widget.onSeek(
                  Duration(milliseconds: (f * widget.durationMs).round()),
                );
              },
              child: SizedBox(
                height: 24,
                width: w,
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    height: _dragging ? 8 : 5,
                    width: w,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.24),
                      borderRadius: BorderRadius.circular(50),
                    ),
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: frac,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(50),
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Text(
              formatPlayerTimeMs(shownMs),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.78),
                fontSize: 12,
                fontFeatures: const [FontFeature.tabularFigures()],
                decoration: TextDecoration.none,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(50),
              ),
              child: Text(
                widget.badgeLabel,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.90),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
            const Spacer(),
            Text(
              formatPlayerTimeMs(widget.durationMs),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.78),
                fontSize: 12,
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
