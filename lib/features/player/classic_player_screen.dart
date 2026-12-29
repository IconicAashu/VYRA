import 'dart:async';
import 'dart:math' as math;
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
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_player_icons.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/theme/vyra_motion.dart';
import '../equalizer/unified_equalizer_content.dart';
import '../lyrics/lyric_romanizer.dart';
import '../lyrics/lyrics_repository.dart';
import '../lyrics/lyrics_search_overlay_card.dart';
import '../lyrics/synced_lyrics_view.dart';
import 'audio_output_popup.dart';
import 'classic_waveform_seekbar.dart';
import 'player_ambient_backdrop.dart';
import 'player_more_menu.dart';
import 'player_queue_view.dart';
import 'player_sheet_host.dart';

enum _PlayerSubView { main, lyrics, queue, eq }

class ClassicPlayerScreen extends ConsumerStatefulWidget {
  const ClassicPlayerScreen({
    super.key,
    required this.song,
    required this.isVisible,
    required this.onCollapse,
    required this.onOpenAlbum,
    required this.onOpenArtist,
    this.onSubViewActiveChanged,
    this.onVerticalDragUpdate,
    this.onVerticalDragEnd,
  });

  final Song song;
  final bool isVisible;
  final VoidCallback onCollapse;
  final void Function(String albumId) onOpenAlbum;
  final void Function(String artistName) onOpenArtist;
  final ValueChanged<bool>? onSubViewActiveChanged;
  final GestureDragUpdateCallback? onVerticalDragUpdate;
  final GestureDragEndCallback? onVerticalDragEnd;

  @override
  ConsumerState<ClassicPlayerScreen> createState() =>
      _ClassicPlayerScreenState();
}

class _ClassicPlayerScreenState extends ConsumerState<ClassicPlayerScreen>
    with TickerProviderStateMixin {
  _PlayerSubView _subView = _PlayerSubView.main;
  bool _romanized = false;
  List<String>? _romanizedLines;
  bool _translated = false;
  List<String>? _translatedLines;
  bool _showSearchOverlay = false;
  bool _hasExternalOutput = false;
  final _classicOutputButtonKey = GlobalKey();
  final _mainMoreBtnKey = GlobalKey();
  final _lyricsMoreBtnKey = GlobalKey();

  late final AnimationController _morphController;
  late final AnimationController _coverScaleController;
  bool? _lastIsPlaying;
  String? _loadedLyricsSongId;

  @override
  void initState() {
    super.initState();
    _morphController = AnimationController(
      vsync: this,
      lowerBound: 0.0,
      upperBound: 1.0,
      value: 0.0,
    );
    _coverScaleController = AnimationController.unbounded(
      vsync: this,
      value: 1.0,
    );
    _ensureLyrics();
    _refreshOutputIcon();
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

  void _syncCoverBreathScale(bool isPlaying) {
    if (_lastIsPlaying == isPlaying) return;
    _lastIsPlaying = isPlaying;
    final target = isPlaying ? 1.0 : 0.81;
    final sim = SpringSimulation(
      VyraMotion.artworkBreathSpring,
      _coverScaleController.value,
      target,
      0.0,
    );
    _coverScaleController.animateWith(sim);
  }

  void _setSubView(_PlayerSubView next) {
    if (_subView == next) return;
    setState(() => _subView = next);
    widget.onSubViewActiveChanged?.call(next != _PlayerSubView.main);
    final target = next == _PlayerSubView.main ? 0.0 : 1.0;
    final sim = SpringSimulation(
      VyraMotion.playerMorphSpring,
      _morphController.value,
      target,
      0.0,
    );
    _morphController.animateWith(sim);
  }

  @override
  void didUpdateWidget(covariant ClassicPlayerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.song.id != widget.song.id) {
      _romanized = false;
      _romanizedLines = null;
      _translated = false;
      _translatedLines = null;
      _showSearchOverlay = false;
      _ensureLyrics();
    }
  }

  void _ensureLyrics() {
    if (_loadedLyricsSongId == widget.song.id) return;
    _loadedLyricsSongId = widget.song.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Defer non-critical lyrics fetch until any active morph animation finishes.
      if (_morphController.isAnimating) {
        void onStatus(AnimationStatus status) {
          if (status == AnimationStatus.completed ||
              status == AnimationStatus.dismissed) {
            _morphController.removeStatusListener(onStatus);
            if (mounted) {
              ref.read(activeLyricsProvider.notifier).ensureLoaded(widget.song);
            }
          }
        }
        _morphController.addStatusListener(onStatus);
      } else {
        ref.read(activeLyricsProvider.notifier).ensureLoaded(widget.song);
      }
    });
  }

  @override
  void dispose() {
    _morphController.dispose();
    _coverScaleController.dispose();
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
    final rawLines = lyrics.lines.map((l) => l.text).toList(growable: false);
    final hasNonLatin = rawLines.any(LyricRomanizer.hasNonLatinScript);
    if (!hasNonLatin) {
      toast.show('Lyrics are already in Latin script');
      return;
    }
    final converted = await LyricRomanizer.romanizeLines(
      rawLines,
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
    final rawLines = lyrics.lines.map((l) => l.text).toList(growable: false);
    final res = await ref.read(lyricsRepositoryProvider).translateLines(
          songId: widget.song.id,
          lines: rawLines,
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

  Future<void> _openPasteLyricsDialog() async {
    final ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Paste lyrics',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        content: SizedBox(
          width: 300,
          child: TextField(
            controller: ctrl,
            maxLines: 8,
            style: const TextStyle(color: Colors.white, fontSize: 13.5),
            decoration: InputDecoration(
              hintText: 'Paste plain or [mm:ss.xx] LRC lyrics...',
              hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.45)),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final text = ctrl.text;
              Navigator.pop(ctx);
              final saved = await ref
                  .read(activeLyricsProvider.notifier)
                  .saveRawLyrics(widget.song, text, provider: 'Pasted');
              if (mounted) {
                setState(() {
                  _romanized = false;
                  _romanizedLines = null;
                  _translated = false;
                  _translatedLines = null;
                });
                ref.read(vyraToastProvider.notifier).show(
                      saved != null ? 'Lyrics saved' : 'Nothing to save',
                    );
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }

  Future<void> _importLrcFromFile() async {
    final content = await ref.read(vyraPlatformBridgeProvider).pickLrcFile();
    if (content == null || content.trim().isEmpty) return;
    final saved = await ref
        .read(activeLyricsProvider.notifier)
        .saveRawLyrics(widget.song, content, provider: 'Local LRC');
    if (!mounted) return;
    if (saved != null) {
      setState(() {
        _romanized = false;
        _romanizedLines = null;
        _translated = false;
        _translatedLines = null;
      });
      ref.read(vyraToastProvider.notifier).show('LRC lyrics imported');
    } else {
      ref.read(vyraToastProvider.notifier).show('Unable to read LRC file');
    }
  }

  Offset _anchorFromKey(GlobalKey key) {
    final rb = key.currentContext?.findRenderObject() as RenderBox?;
    if (rb == null) {
      return Offset(
        MediaQuery.sizeOf(context).width - 16,
        MediaQuery.paddingOf(context).top + 54,
      );
    }
    return rb.localToGlobal(Offset(rb.size.width, rb.size.height));
  }

  @override
  Widget build(BuildContext context) {
    final song = widget.song;
    final isPlaying = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.isPlaying ?? false),
    );
    _syncCoverBreathScale(isPlaying);
    final durationMs = ref.watch(
      playbackSnapshotProvider.select(
        (s) => s.value?.durationMs ?? song.durationMs,
      ),
    );
    final isShuffle = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.isShuffleEnabled ?? false),
    );
    final repeatMode = ref.watch(
      playbackSnapshotProvider.select(
        (s) => s.value?.repeatMode ?? VyraRepeatMode.off,
      ),
    );
    final isFav = ref.watch(
      favoriteIdsProvider.select((ids) => ids.contains(song.id)),
    );
    final lyrics = ref.watch(activeLyricsProvider.select((m) => m[song.id]));
    final palette = ref.watch(
      vyraPaletteProvider(
        ArtworkRequest.fromSong(song, sizePx: 64),
      ),
    ).value;
    final hapticsEnabled = ref.watch(
      vyraSettingsProvider.select((s) => s.hapticFeedbackEnabled),
    );

    final audio = ref.read(vyraAudioHandlerProvider);
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final accentColor = palette != null
        ? Color(palette.primaryArgb)
        : const Color(0xFFB8A8FF);

    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final isLyrics = _subView == _PlayerSubView.lyrics;
    final isQueue = _subView == _PlayerSubView.queue;
    final isEq = _subView == _PlayerSubView.eq;
    final isMain = _subView == _PlayerSubView.main;
    final showBottomControls = isMain || isLyrics || isQueue;

    return PopScope(
      canPop: isMain,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !isMain) {
          _setSubView(_PlayerSubView.main);
        }
      },
      child: Material(
        type: MaterialType.transparency,
        child: DefaultTextStyle.merge(
          style: const TextStyle(decoration: TextDecoration.none),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 1. Single-pass luminous blurred ambient backdrop (380ms crossfade)
              PlayerAmbientBackdrop(song: song),

              // 2. Foreground column
              Column(
                children: [
                  // Top Header Row: Left 46px ⌄ circle | Right 46px dynamic morphing capsule
                  GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onVerticalDragUpdate:
                        isMain ? widget.onVerticalDragUpdate : null,
                    onVerticalDragEnd: isMain ? widget.onVerticalDragEnd : null,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16, topPad + 12, 16, 6),
                      child: Row(
                        children: [
                          VyraPressScale(
                            pressedScale: 0.90,
                            onTap: () {
                              bridge.triggerHaptic(
                                type: 'click',
                                enabled: hapticsEnabled,
                              );
                              widget.onCollapse();
                            },
                            child: LiquidGlassSurface(
                              width: 46,
                              height: 46,
                              borderRadius: BorderRadius.circular(50),
                              showShadow: false,
                              enableBlur: false,
                              tintColor: Colors.white.withValues(alpha: 0.15),
                              borderColor: Colors.white.withValues(alpha: 0.24),
                              borderWidth: 0.7,
                              child: Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: Colors.white.withValues(alpha: 0.92),
                                size: 24,
                              ),
                            ),
                          ),
                          const Spacer(),
                          // Non-colliding top-right pill morph: outgoing 0..0.28, width spring, incoming 0.45..1.0
                          AnimatedSize(
                            duration: const Duration(milliseconds: 240),
                            curve: const Interval(0.15, 0.75, curve: Curves.easeOutCubic),
                            child: LiquidGlassSurface(
                              height: 46,
                              borderRadius: BorderRadius.circular(23),
                              showShadow: false,
                              enableBlur: false,
                              tintColor: Colors.white.withValues(alpha: 0.15),
                              borderColor: Colors.white.withValues(alpha: 0.24),
                              borderWidth: 0.7,
                              padding: const EdgeInsets.symmetric(horizontal: 5),
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 260),
                                switchOutCurve: const Interval(0.0, 0.42, curve: Curves.easeIn),
                                switchInCurve: const Interval(0.38, 1.0, curve: Curves.easeOut),
                                layoutBuilder: (currentChild, _) =>
                                    currentChild ?? const SizedBox.shrink(),
                                child: isLyrics
                                    ? Row(
                                        key: const ValueKey('lyrics_capsule'),
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          _HeaderTextBtn(
                                            label: 'ABC',
                                            active: _romanized,
                                            onTap: () =>
                                                _toggleRomanization(lyrics),
                                          ),
                                          _HeaderIconBtn(
                                            icon: Icons.translate_rounded,
                                            active: _translated,
                                            onTap: () =>
                                                _toggleTranslation(lyrics),
                                          ),
                                          // RED-MARKED 3rd SLOT: Search Lyrics 🔍 opens LyricsSearchOverlayCard!
                                          _HeaderIconBtn(
                                            key: const ValueKey('classic_lyrics_search_btn'),
                                            icon: Icons.search_rounded,
                                            active: _showSearchOverlay,
                                            subtleActive: true,
                                            onTap: () {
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
                                          Container(
                                            key: _lyricsMoreBtnKey,
                                            child: _HeaderIconBtn(
                                              icon: Icons.more_vert_rounded,
                                              onTap: () => showPlayerMoreMenu(
                                                context: context,
                                                ref: ref,
                                                song: song,
                                                anchorPosition: _anchorFromKey(
                                                  _lyricsMoreBtnKey,
                                                ),
                                                onShowAlbum: () {
                                                  widget.onCollapse();
                                                  widget.onOpenAlbum(song.albumId);
                                                },
                                                onShowArtist: () {
                                                  widget.onCollapse();
                                                  widget.onOpenArtist(song.artist);
                                                },
                                              ),
                                            ),
                                          ),
                                        ],
                                      )
                                    : Row(
                                        key: const ValueKey('main_capsule'),
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            key: _classicOutputButtonKey,
                                            child: SizedBox(
                                              width: 42,
                                              height: 42,
                                              child: GestureDetector(
                                                behavior: HitTestBehavior.opaque,
                                                onTap: () async {
                                                  final picked =
                                                      await showAudioOutputPopup(
                                                    context: context,
                                                    ref: ref,
                                                    anchorKey:
                                                        _classicOutputButtonKey,
                                                    openUpward: false,
                                                    alignLeft: false,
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
                                                child: Center(
                                                  child: AnimatedSwitcher(
                                                    duration: const Duration(
                                                      milliseconds: 200,
                                                    ),
                                                    transitionBuilder:
                                                        (child, anim) =>
                                                            FadeTransition(
                                                      opacity: anim,
                                                      child: ScaleTransition(
                                                        scale: Tween<double>(
                                                          begin: 0.75,
                                                          end: 1.0,
                                                        ).animate(anim),
                                                        child: child,
                                                      ),
                                                    ),
                                                    child: _hasExternalOutput
                                                        ? VyraEarbudsIcon(
                                                            key: const ValueKey(
                                                              'output_earbuds',
                                                            ),
                                                            size: 21,
                                                            color: Colors.white
                                                                .withValues(
                                                              alpha: 0.94,
                                                            ),
                                                          )
                                                        : VyraPhoneIcon(
                                                            key: const ValueKey(
                                                              'output_phone',
                                                            ),
                                                            size: 20,
                                                            color: Colors.white
                                                                .withValues(
                                                              alpha: 0.94,
                                                            ),
                                                          ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                          _HeaderIconWidgetBtn(
                                            key: const ValueKey('classic_eq_btn'),
                                            active: isEq,
                                            subtlePill: true,
                                            onTap: () => _setSubView(
                                              isEq
                                                  ? _PlayerSubView.main
                                                  : _PlayerSubView.eq,
                                            ),
                                            child: VyraEqualizerIcon(
                                              size: 21,
                                              color: Colors.white.withValues(
                                                alpha: isEq ? 1.0 : 0.92,
                                              ),
                                            ),
                                          ),
                                          Container(
                                            key: _mainMoreBtnKey,
                                            child: _HeaderIconBtn(
                                              icon: Icons.more_vert_rounded,
                                              onTap: () => showPlayerMoreMenu(
                                                context: context,
                                                ref: ref,
                                                song: song,
                                                anchorPosition: _anchorFromKey(
                                                  _mainMoreBtnKey,
                                                ),
                                                onShowAlbum: () {
                                                  widget.onCollapse();
                                                  widget.onOpenAlbum(song.albumId);
                                                },
                                                onShowArtist: () {
                                                  widget.onCollapse();
                                                  widget.onOpenArtist(song.artist);
                                                },
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Unified Hero-to-Compact-Header Morphing Area
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final areaW = constraints.maxWidth;
                        final areaH = constraints.maxHeight;

                        // Responsive hero square sized cleanly to fit ALL phones (16:9..20:9)
                        final maxHeroByH = (areaH - 126.0).clamp(150.0, 360.0);
                        final heroSize = math
                            .min(areaW * 0.86, maxHeroByH)
                            .clamp(150.0, 360.0);
                        final totalHeroMetaH = heroSize + 104.0;
                        final heroY =
                            ((areaH - totalHeroMetaH).clamp(8.0, 300.0)) * 0.56;

                        const compactSize = 46.0;
                        const compactX = 16.0;
                        const compactY = 8.0;

                        final expandedCenter = Offset(
                          areaW / 2.0,
                          heroY + heroSize / 2.0,
                        );
                        const compactArtRect =
                            Rect.fromLTWH(compactX, compactY, compactSize, compactSize);

                        // Single static constant-size artwork child built OUTSIDE AnimatedBuilder
                        // so cacheWidth / ResizeImage key NEVER changes during the 120fps flight!
                        final staticArtworkChild = RepaintBoundary(
                          child: SizedBox.square(
                            dimension: heroSize,
                            child: VyraArtworkImage.fromSong(
                              song,
                              key: ValueKey('classic_flight_art_${song.id}'),
                              sizePx: 900,
                              borderRadius: BorderRadius.zero,
                              showBorder: false,
                            ),
                          ),
                        );

                        return AnimatedBuilder(
                          animation: Listenable.merge([
                            _morphController,
                            _coverScaleController,
                          ]),
                          child: staticArtworkChild,
                          builder: (context, cachedArtwork) {
                            final m = _morphController.value.clamp(0.0, 1.0);
                            final breath = _coverScaleController.value.clamp(0.76, 1.08);
                            final expandedVisualSize = heroSize * breath;
                            final expandedVisualRect = Rect.fromCenter(
                              center: expandedCenter,
                              width: expandedVisualSize,
                              height: expandedVisualSize,
                            );
                            final curRect =
                                Rect.lerp(expandedVisualRect, compactArtRect, m)!;
                            final curSize = curRect.width;
                            final curRadius = ui.lerpDouble(18.0, 10.0, m)!;

                            // Staggered pure-GPU crossfades (ZERO cover/text collision!)
                            final metaAlpha = (1.0 - m / 0.22).clamp(0.0, 1.0);
                            final compactHeaderAlpha =
                                ((m - 0.68) / 0.32).clamp(0.0, 1.0);
                            final subBodyAlpha =
                                ((m - 0.36) / 0.64).clamp(0.0, 1.0);

                            return Stack(
                              clipBehavior: Clip.none,
                              children: [
                                // Sub-view & compact header beside morphed 46x46 artwork
                                if (m > 0.02 || _subView != _PlayerSubView.main)
                                  Positioned.fill(
                                    child: IgnorePointer(
                                      ignoring: _subView == _PlayerSubView.main || m < 0.25,
                                      child: Column(
                                        children: [
                                          Opacity(
                                            opacity: compactHeaderAlpha,
                                            child: Transform.translate(
                                              offset: Offset(
                                                (1.0 - compactHeaderAlpha) * 10.0,
                                                0,
                                              ),
                                              child: GestureDetector(
                                              behavior: HitTestBehavior.opaque,
                                              onTap: () {
                                                bridge.triggerHaptic(
                                                  type: 'click',
                                                  enabled: hapticsEnabled,
                                                );
                                                _setSubView(_PlayerSubView.main);
                                              },
                                              child: Container(
                                                height: compactSize + compactY * 2,
                                                padding: const EdgeInsets.only(
                                                  left: compactX + compactSize + 12,
                                                  right: 16,
                                                ),
                                                alignment: Alignment.centerLeft,
                                                child: Column(
                                                  mainAxisSize: MainAxisSize.min,
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      song.title,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 15.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        decoration:
                                                            TextDecoration.none,
                                                      ),
                                                    ),
                                                    Text(
                                                      song.artist,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: Colors.white
                                                            .withValues(
                                                          alpha: 0.72,
                                                        ),
                                                        fontSize: 13,
                                                        decoration:
                                                            TextDecoration.none,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            ),
                                          ),
                                          Expanded(
                                            child: Opacity(
                                              opacity: subBodyAlpha,
                                              child: Transform.translate(
                                                offset: Offset(
                                                  0,
                                                  (1.0 - subBodyAlpha) * 18,
                                                ),
                                                child: subBodyAlpha <= 0.005 &&
                                                        _subView != _PlayerSubView.eq
                                                    ? const SizedBox.shrink()
                                                    : switch (_subView) {
                                                        _PlayerSubView.lyrics => _showSearchOverlay
                                                            ? const SizedBox.shrink(
                                                                key: ValueKey('classic_lyrics_hidden_for_search'),
                                                              )
                                                            : SyncedLyricsView(
                                                                key: const ValueKey('classic_lyrics_view'),
                                                                lyrics: lyrics,
                                                                isAutoFetching: ref.watch(
                                                                  lyricsAutoFetchIdsProvider
                                                                      .select((ids) => ids.contains(song.id)),
                                                                ),
                                                                romanizedLines: _romanized
                                                                    ? _romanizedLines
                                                                    : null,
                                                                translatedLines: _translated
                                                                    ? _translatedLines
                                                                    : null,
                                                                onSeek: audio.seek,
                                                                onOpenSearch: () =>
                                                                    setState(
                                                                  () =>
                                                                      _showSearchOverlay =
                                                                          true,
                                                                ),
                                                                onPasteLyrics:
                                                                    _openPasteLyricsDialog,
                                                                onImportLrcFile:
                                                                    _importLrcFromFile,
                                                                bottomPadding: 12,
                                                              ),
                                                        _PlayerSubView.queue =>
                                                          PlayerQueueView(
                                                            onJumpToIndex:
                                                                audio.skipToQueueItem,
                                                            bottomPadding:
                                                                bottomPad + 32,
                                                          ),
                                                        _PlayerSubView.eq =>
                                                          UnifiedEqualizerContent(
                                                            surfaceMode:
                                                                EqualizerSurfaceMode
                                                                    .playerOverlay,
                                                            bottomPadding:
                                                                bottomPad + 32,
                                                          ),
                                                        _PlayerSubView.main =>
                                                          const SizedBox.shrink(),
                                                      },
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),

                                // Centered Main Title + Artist + Inline Live Lyric (fades out 0..0.24)
                                if (metaAlpha > 0.01)
                                  Positioned(
                                    left: 24,
                                    right: 24,
                                    top: heroY + heroSize + 18,
                                    child: IgnorePointer(
                                      ignoring: m > 0.15,
                                      child: Opacity(
                                        opacity: metaAlpha,
                                        child: Transform.translate(
                                          offset: Offset(0, -10.0 * (1.0 - metaAlpha)),
                                          child: GestureDetector(
                                          behavior: HitTestBehavior.translucent,
                                          onVerticalDragUpdate: isMain
                                              ? widget.onVerticalDragUpdate
                                              : null,
                                          onVerticalDragEnd: isMain
                                              ? widget.onVerticalDragEnd
                                              : null,
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              AnimatedSwitcher(
                                                duration: const Duration(
                                                  milliseconds: 240,
                                                ),
                                                transitionBuilder:
                                                    (child, anim) =>
                                                        FadeTransition(
                                                  opacity: anim,
                                                  child: SlideTransition(
                                                    position: Tween<Offset>(
                                                      begin: const Offset(
                                                        0,
                                                        0.28,
                                                      ),
                                                      end: Offset.zero,
                                                    ).animate(
                                                      CurvedAnimation(
                                                        parent: anim,
                                                        curve: Curves.easeOut,
                                                      ),
                                                    ),
                                                    child: child,
                                                  ),
                                                ),
                                                child: _PlayerMarqueeTitle(
                                                  song.title,
                                                  key: ValueKey(song.id),
                                                  active: widget.isVisible && isMain,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 20.0,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: -0.3,
                                                    decoration:
                                                        TextDecoration.none,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                song.artist,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.82),
                                                  fontSize: 14.5,
                                                  fontWeight: FontWeight.w400,
                                                  decoration:
                                                      TextDecoration.none,
                                                ),
                                              ),
                                              const SizedBox(height: 8),
                                              InlineLiveLyricLine(
                                                lyrics: lyrics,
                                                romanizedLines: _romanized
                                                    ? _romanizedLines
                                                    : null,
                                                onTap: () => _setSubView(
                                                  _PlayerSubView.lyrics,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        ),
                                      ),
                                    ),
                                  ),

                                // SINGLE SHARED MORPHED ARTWORK (Pure Rect.lerp + RepaintBoundary — hidden cleanly during PlayerSheetHost flight!)
                                Positioned.fromRect(
                                  rect: curRect,
                                  child: ValueListenableBuilder<bool>(
                                    valueListenable: vyraHideRestingArtwork,
                                    builder: (_, hideResting, child) =>
                                        Offstage(
                                      offstage: hideResting && isMain,
                                      child: child,
                                    ),
                                    child: RepaintBoundary(
                                      child: GestureDetector(
                                    onTap: isMain
                                        ? null
                                        : () {
                                            bridge.triggerHaptic(
                                              type: 'click',
                                              enabled: hapticsEnabled,
                                            );
                                            _setSubView(_PlayerSubView.main);
                                          },
                                    onVerticalDragUpdate: isMain
                                        ? widget.onVerticalDragUpdate
                                        : null,
                                    onVerticalDragEnd: isMain
                                        ? widget.onVerticalDragEnd
                                        : null,
                                    child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          if (m < 0.7)
                                            Positioned(
                                              bottom: 0,
                                              child: Opacity(
                                                opacity: (1.0 - m / 0.7)
                                                    .clamp(0.0, 1.0),
                                                child: Container(
                                                  width: curSize * 0.86,
                                                  height: 28,
                                                  decoration: BoxDecoration(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      curRadius,
                                                    ),
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: Colors.black
                                                            .withValues(
                                                          alpha: 0.34,
                                                        ),
                                                        blurRadius: 28,
                                                        offset:
                                                            const Offset(0, 16),
                                                      ),
                                                      BoxShadow(
                                                        color: Colors.black
                                                            .withValues(
                                                          alpha: 0.22,
                                                        ),
                                                        blurRadius: 6,
                                                        offset:
                                                            const Offset(0, 4),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          Container(
                                            width: curSize,
                                            height: curSize,
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                curRadius,
                                              ),
                                              border: Border.all(
                                                color: Colors.white
                                                    .withValues(alpha: 0.14),
                                                width: 0.5,
                                              ),
                                            ),
                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                curRadius,
                                              ),
                                              child: FittedBox(
                                                fit: BoxFit.cover,
                                                child: cachedArtwork!,
                                              ),
                                            ),
                                          ),
                                        ],
                                    ),
                                    ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        );
                      },
                    ),
                  ),

                  // Fixed invisible reservation ONLY when bottom dock is visible so Main/Lyrics/Queue
                  // share the EXACT same vertical height while Equalizer smoothly expands to bottom!
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    height: showBottomControls ? (234.0 + bottomPad) : 0.0,
                  ),
                ],
              ),

              // 3. SINGLE FIXED BOTTOM CONTROLS DOCK (0.0px vertical shake between Main / Lyrics / Queue!)
              Positioned(
                key: const ValueKey('classic_bottom_dock'),
                left: 0,
                right: 0,
                bottom: 0,
                child: IgnorePointer(
                  ignoring: !showBottomControls,
                  child: AnimatedSlide(
                    offset: showBottomControls
                        ? Offset.zero
                        : const Offset(0, 1.0),
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 180),
                      opacity: showBottomControls ? 1.0 : 0.0,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          20,
                          0,
                          20,
                          bottomPad + 24,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Bare 3-icon row aligned FAR-LEFT (💬), DEAD CENTER (♡), FAR-RIGHT (≡♪)!
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: Row(
                                key: const ValueKey('classic_mid_icon_row'),
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                      IconButton(
                                        key: const ValueKey('classic_lyrics_btn'),
                                        icon: VyraLyricsIcon(
                                          size: 22,
                                          filled: isLyrics,
                                          color: Colors.white.withValues(
                                            alpha: isLyrics ? 1.0 : 0.88,
                                          ),
                                        ),
                                        onPressed: () {
                                          bridge.triggerHaptic(
                                            type: 'click',
                                            enabled: hapticsEnabled,
                                          );
                                          _setSubView(
                                            isLyrics
                                                ? _PlayerSubView.main
                                                : _PlayerSubView.lyrics,
                                          );
                                        },
                                      ),
                                      // Center Heart with signature spring + 360ms coral radial ring & sparkle burst!
                                      VyraHeartButton(
                                        key: const ValueKey('classic_heart_btn'),
                                        isFavorite: isFav,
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
                                      IconButton(
                                        key: const ValueKey('classic_queue_btn'),
                                        icon: VyraRoundedQueueIcon(
                                          size: 23,
                                          color: Colors.white.withValues(
                                            alpha: isQueue ? 1.0 : 0.88,
                                          ),
                                        ),
                                        onPressed: () {
                                          bridge.triggerHaptic(
                                            type: 'click',
                                            enabled: hapticsEnabled,
                                          );
                                          _setSubView(
                                            isQueue
                                                ? _PlayerSubView.main
                                                : _PlayerSubView.queue,
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                  ),
                                  const SizedBox(height: 8),

                                  // Luminous Dual-Ribbon Liquid Waveform Seekbar
                                  ClassicWaveformSeekbar(
                                    durationMs: durationMs,
                                    isPlaying: isPlaying,
                                    isPlayerVisible:
                                        widget.isVisible && showBottomControls,
                                    accentColor: accentColor,
                                    badgeLabel: formatAudioQualityBadge(song),
                                    onSeek: audio.seek,
                                    onScrubHaptic: () => bridge.triggerHaptic(
                                      type: 'tick',
                                      enabled: hapticsEnabled,
                                    ),
                                  ),
                                  const SizedBox(height: 16),

                                  // Bottom 5-Control Row (56px / 72px / 56px borderless frosted circles)
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: SizedBox(
                                      width: (MediaQuery.sizeOf(context).width - 48)
                                          .clamp(284.0, 500.0),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                      _TransportEdgeIcon(
                                        key: const ValueKey('classic_shuffle_btn'),
                                        iconWidget: VyraRoundedShuffleIcon(
                                          size: 22,
                                          color: Colors.white.withValues(
                                            alpha: isShuffle ? 1.0 : 0.78,
                                          ),
                                        ),
                                        active: isShuffle,
                                        onTap: () {
                                          bridge.triggerHaptic(
                                            type: 'click',
                                            enabled: hapticsEnabled,
                                          );
                                          audio.toggleShuffle();
                                        },
                                      ),
                                      VyraPressScale(
                                        pressedScale: 0.88,
                                        onTap: () {
                                          bridge.triggerHaptic(
                                            type: 'click',
                                            enabled: hapticsEnabled,
                                          );
                                          audio.skipToPrevious();
                                        },
                                        child: Container(
                                          width: 56,
                                          height: 56,
                                          decoration: const BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: Color.fromRGBO(255, 255, 255, 0.22),
                                          ),
                                          child: Icon(
                                            Icons.skip_previous_rounded,
                                            color: Colors.white.withValues(alpha: 0.96),
                                            size: 26,
                                          ),
                                        ),
                                      ),
                                      VyraPressScale(
                                        pressedScale: 0.90,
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
                                        child: Container(
                                          width: 72,
                                          height: 72,
                                          decoration: const BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: Color.fromRGBO(255, 255, 255, 0.26),
                                          ),
                                          child: AnimatedSwitcher(
                                            duration: const Duration(
                                              milliseconds: 160,
                                            ),
                                            transitionBuilder: (child, anim) =>
                                                FadeTransition(
                                              opacity: anim,
                                              child: ScaleTransition(
                                                scale: Tween<double>(
                                                  begin: 0.78,
                                                  end: 1.0,
                                                ).animate(anim),
                                                child: child,
                                              ),
                                            ),
                                            child: Icon(
                                              isPlaying
                                                  ? Icons.pause_rounded
                                                  : Icons.play_arrow_rounded,
                                              key: ValueKey(isPlaying),
                                              color: Colors.white.withValues(alpha: 0.98),
                                              size: 32,
                                            ),
                                          ),
                                        ),
                                      ),
                                      VyraPressScale(
                                        pressedScale: 0.88,
                                        onTap: () {
                                          bridge.triggerHaptic(
                                            type: 'click',
                                            enabled: hapticsEnabled,
                                          );
                                          audio.skipToNext();
                                        },
                                        child: Container(
                                          width: 56,
                                          height: 56,
                                          decoration: const BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: Color.fromRGBO(255, 255, 255, 0.22),
                                          ),
                                          child: Icon(
                                            Icons.skip_next_rounded,
                                            color: Colors.white.withValues(alpha: 0.96),
                                            size: 26,
                                          ),
                                        ),
                                      ),
                                      _TransportEdgeIcon(
                                        key: const ValueKey('classic_repeat_btn'),
                                        iconWidget: VyraRoundedRepeatIcon(
                                          size: 22,
                                          isOne:
                                              repeatMode == VyraRepeatMode.one,
                                          color: Colors.white.withValues(
                                            alpha: repeatMode !=
                                                    VyraRepeatMode.off
                                                ? 1.0
                                                : 0.78,
                                          ),
                                        ),
                                        active:
                                            repeatMode != VyraRepeatMode.off,
                                        onTap: () {
                                          bridge.triggerHaptic(
                                            type: 'click',
                                            enabled: hapticsEnabled,
                                          );
                                          audio.cycleRepeatMode();
                                        },
                                      ),
                                        ],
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

              // 4. Top-level Floating Search Lyrics Card (STRICTLY ABOVE SyncedLyricsView,
              //    ZERO side black strip, ALL 4 rounded corners unobstructed!)
              if (_showSearchOverlay && isLyrics) ...[
                Positioned.fill(
                  child: GestureDetector(
                    key: const ValueKey('classic_search_dismiss_barrier'),
                    behavior: HitTestBehavior.translucent,
                    onTap: () => setState(() => _showSearchOverlay = false),
                    child: const SizedBox.expand(),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  top: topPad + 68,
                  bottom: 244.0 + bottomPad,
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

class _TransportEdgeIcon extends StatelessWidget {
  const _TransportEdgeIcon({
    super.key,
    required this.iconWidget,
    required this.active,
    required this.onTap,
  });

  final Widget iconWidget;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            iconWidget,
            const SizedBox(height: 3),
            AnimatedOpacity(
              opacity: active ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 160),
              child: Container(
                width: 4,
                height: 4,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderIconWidgetBtn extends StatelessWidget {
  const _HeaderIconWidgetBtn({
    super.key,
    required this.child,
    required this.onTap,
    this.active = false,
    this.subtlePill = false,
  });

  final Widget child;
  final VoidCallback onTap;
  final bool active;
  final bool subtlePill;

  @override
  Widget build(BuildContext context) {
    final bg = active
        ? (subtlePill
            ? Colors.white.withValues(alpha: 0.24)
            : Colors.white.withValues(alpha: 0.90))
        : Colors.transparent;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        margin: const EdgeInsets.symmetric(horizontal: 1.5),
        decoration: BoxDecoration(shape: BoxShape.circle, color: bg),
        alignment: Alignment.center,
        child: child,
      ),
    );
  }
}

class _HeaderIconBtn extends StatelessWidget {
  const _HeaderIconBtn({
    super.key,
    required this.icon,
    required this.onTap,
    this.active = false,
    this.subtleActive = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool active;
  final bool subtleActive;

  @override
  Widget build(BuildContext context) {
    final bg = active
        ? (subtleActive
            ? Colors.white.withValues(alpha: 0.24)
            : Colors.white.withValues(alpha: 0.90))
        : Colors.transparent;
    final fg = active && !subtleActive ? const Color(0xFF141418) : Colors.white;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        margin: const EdgeInsets.symmetric(horizontal: 1.5),
        decoration: BoxDecoration(shape: BoxShape.circle, color: bg),
        child: Icon(icon, size: 20, color: fg),
      ),
    );
  }
}

class _HeaderTextBtn extends StatelessWidget {
  const _HeaderTextBtn({
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        margin: const EdgeInsets.symmetric(horizontal: 1.5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(50),
          color: active
              ? Colors.white.withValues(alpha: 0.90)
              : Colors.transparent,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? const Color(0xFF141418) : Colors.white,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }
}

/// Seamless continuous looping horizontal marquee for long song titles:
/// - `1.8s` pause at start, `~36px/s` scroll speed, `52px` gap before repeat
/// - Soft `18px` left/right `ShaderMask` alpha fade, ZERO underline
/// - Lifecycle-gated so it pauses off-screen / when player is collapsed
class _PlayerMarqueeTitle extends StatefulWidget {
  const _PlayerMarqueeTitle(
    this.text, {
    super.key,
    required this.style,
    this.active = true,
  });

  final String text;
  final TextStyle style;
  final bool active;

  @override
  State<_PlayerMarqueeTitle> createState() => _PlayerMarqueeTitleState();
}

class _PlayerMarqueeTitleState extends State<_PlayerMarqueeTitle>
    with WidgetsBindingObserver {
  final _scrollCtrl = ScrollController();
  Timer? _marqueeTimer;
  bool _resumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scheduleStart());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    if (_resumed && widget.active) {
      _scheduleStart();
    } else {
      _marqueeTimer?.cancel();
    }
  }

  @override
  void didUpdateWidget(covariant _PlayerMarqueeTitle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.active != widget.active) {
      _marqueeTimer?.cancel();
      if (_scrollCtrl.hasClients) _scrollCtrl.jumpTo(0);
      if (widget.active && _resumed) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _scheduleStart());
      }
    }
  }

  void _scheduleStart({Duration delay = const Duration(milliseconds: 1500)}) {
    _marqueeTimer?.cancel();
    if (!mounted || !widget.active || !_resumed) return;
    _marqueeTimer = Timer(delay, _runScrollStep);
  }

  Future<void> _runScrollStep() async {
    if (!mounted || !widget.active || !_resumed || !_scrollCtrl.hasClients) {
      return;
    }
    final extent = _scrollCtrl.position.maxScrollExtent;
    if (extent <= 4) return;
    final durMs = (extent / 36.0 * 1000).round().clamp(2400, 14000);
    await _scrollCtrl.animateTo(
      extent,
      duration: Duration(milliseconds: durMs),
      curve: Curves.linear,
    );
    if (!mounted || !widget.active || !_resumed || !_scrollCtrl.hasClients) {
      return;
    }
    _scrollCtrl.jumpTo(0);
    _scheduleStart();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _marqueeTimer?.cancel();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final resolvedStyle = widget.style.copyWith(decoration: TextDecoration.none);
    return LayoutBuilder(
      builder: (context, constraints) {
        final tp = TextPainter(
          text: TextSpan(text: widget.text, style: resolvedStyle),
          maxLines: 1,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: double.infinity);
        final overflows = tp.width > constraints.maxWidth - 2;
        tp.dispose();

        if (!overflows) {
          return Text(
            widget.text,
            style: resolvedStyle,
            maxLines: 1,
            textAlign: TextAlign.center,
            overflow: TextOverflow.clip,
          );
        }

        return ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) {
            final edge =
                (18.0 / rect.width.clamp(36.0, 2000.0)).clamp(0.02, 0.14);
            return LinearGradient(
              stops: [0.0, edge, 1.0 - edge, 1.0],
              colors: const [
                Colors.transparent,
                Colors.white,
                Colors.white,
                Colors.transparent,
              ],
            ).createShader(rect);
          },
          child: SingleChildScrollView(
            controller: _scrollCtrl,
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.text,
                    style: resolvedStyle,
                    maxLines: 1,
                    softWrap: false,
                  ),
                  const SizedBox(width: 56),
                  Text(
                    widget.text,
                    style: resolvedStyle,
                    maxLines: 1,
                    softWrap: false,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
