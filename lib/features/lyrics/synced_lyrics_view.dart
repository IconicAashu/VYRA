import 'dart:async';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import 'lrc_parser.dart';

/// Pure anti-flicker helper: blur is ONLY softened during genuine manual user
/// dragging (`dragDetails != null`) and smoothly restores after cooldown.
class LyricsBlurPolicy {
  const LyricsBlurPolicy._();

  static double blurSigmaForDistance({
    required int distanceFromActive,
    required bool userDragging,
    required bool isSynced,
  }) {
    if (!isSynced || userDragging) return 0.0;
    final d = distanceFromActive.abs();
    if (d == 0) return 0.0;
    if (d == 1) return 1.8;
    if (d == 2) return 3.2;
    return 4.8;
  }

  static double opacityForDistance({
    required int distanceFromActive,
    required bool userDragging,
    required bool isSynced,
  }) {
    if (!isSynced) return 0.90;
    if (userDragging) return distanceFromActive == 0 ? 1.0 : 0.72;
    final d = distanceFromActive.abs();
    if (d == 0) return 1.0;
    if (d == 1) return 0.44;
    if (d == 2) return 0.34;
    return 0.28;
  }

  /// Returns `true` when [posMs] falls inside an instrumental intro or interlude
  /// gap (`>= 3.5s` before the first line OR between consecutive synced lines).
  static bool isInstrumentalGap(List<LyricLine> lines, int posMs) {
    if (lines.isEmpty) return false;
    final firstTs = lines.first.timestampMs;
    if (firstTs != null && firstTs >= 3500 && posMs < firstTs) return true;
    for (var i = 0; i < lines.length - 1; i++) {
      final a = lines[i].timestampMs;
      final b = lines[i + 1].timestampMs;
      if (a != null && b != null && (b - a) >= 3500) {
        if (posMs >= a + 2200 && posMs < b) return true;
      }
    }
    return false;
  }
}

/// Leaf-isolated single-line live synced lyric preview shown on Classic main view.
/// Derived selector emits ONLY when active line index or instrumental gap flips!
class InlineLiveLyricLine extends ConsumerWidget {
  const InlineLiveLyricLine({
    super.key,
    required this.lyrics,
    this.romanizedLines,
    this.onTap,
  });

  final LyricsData? lyrics;
  final List<String>? romanizedLines;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = lyrics;
    if (data == null || data.lines.isEmpty) {
      return const SizedBox(height: 24);
    }
    final (int idx, bool inGap) = data.isSynced
        ? ref.watch(
            playbackPositionProvider.select((v) {
              final ms = (v.value?.inMilliseconds ?? 0) + 180;
              return (
                LrcParser.findActiveLineIndex(data.lines, ms),
                LyricsBlurPolicy.isInstrumentalGap(data.lines, ms),
              );
            }),
          )
        : (0, false);
    String? text;
    if (data.isSynced && idx >= 0 && idx < data.lines.length) {
      text = (romanizedLines != null && idx < romanizedLines!.length)
          ? romanizedLines![idx]
          : data.lines[idx].text;
    }
    final showNotes =
        data.isSynced && ((text == null || text.trim().isEmpty) || inGap);

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        height: 24,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.25),
                end: Offset.zero,
              ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
              child: child,
            ),
          ),
          child: showNotes
              ? Icon(
                  Icons.music_note_rounded,
                  key: const ValueKey('instrumental_notes'),
                  size: 17,
                  color: Colors.white.withValues(alpha: 0.88),
                )
              : Text(
                  text ?? '',
                  key: ValueKey(text ?? ''),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.1,
                    decoration: TextDecoration.none,
                  ),
                ),
        ),
      ),
    );
  }
}

/// Rock-solid centered synced lyrics view using `SingleChildScrollView` + `Column`
/// + per-line `GlobalKey` + `Scrollable.ensureVisible(alignment: 0.32)`!
/// - ZERO fixed-row-height drift across wrapped multi-line or translated lyrics!
/// - Immediately glides straight to the live singing line when opened mid-song.
/// - Derived `(activeIdx, inGap)` selector rebuilds ONLY when the line changes!
/// - 2.2s resume cooldown after manual user drag (`notification.dragDetails != null`).
class SyncedLyricsView extends ConsumerStatefulWidget {
  const SyncedLyricsView({
    super.key,
    required this.lyrics,
    required this.onSeek,
    this.isAutoFetching = false,
    this.romanizedLines,
    this.translatedLines,
    this.fontScale = 1.0,
    this.onOpenSearch,
    this.onPasteLyrics,
    this.onImportLrcFile,
    this.onUserInteract,
    this.bottomPadding = 24,
  });

  final LyricsData? lyrics;
  final ValueChanged<Duration> onSeek;
  final bool isAutoFetching;
  final List<String>? romanizedLines;
  final List<String>? translatedLines;
  final double fontScale;
  final VoidCallback? onOpenSearch;
  final VoidCallback? onPasteLyrics;
  final VoidCallback? onImportLrcFile;
  final VoidCallback? onUserInteract;
  final double bottomPadding;

  @override
  ConsumerState<SyncedLyricsView> createState() => _SyncedLyricsViewState();
}

class _SyncedLyricsViewState extends ConsumerState<SyncedLyricsView> {
  final _scrollController = ScrollController();
  final Map<int, GlobalKey> _lineKeys = {};
  bool _isUserDragging = false;
  Timer? _resumeTimer;
  int _lastActiveIdx = -999;
  String? _lastLyricsSignature;

  @override
  void dispose() {
    _resumeTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  GlobalKey _keyForLine(int index) =>
      _lineKeys.putIfAbsent(index, () => GlobalKey(debugLabel: 'lyric_$index'));

  void _syncKeysIfNeeded(LyricsData data) {
    final sig = '${data.songId}_${data.lines.length}_${data.provider}_${data.lines.isNotEmpty ? data.lines.first.text : ''}';
    if (_lastLyricsSignature != sig) {
      _lastLyricsSignature = sig;
      _lineKeys.clear();
      _lastActiveIdx = -999;
    }
  }

  void _onScrollNotification(ScrollNotification notification) {
    final isManualStart = notification is ScrollStartNotification &&
        notification.dragDetails != null;
    final isManualUpdate = notification is ScrollUpdateNotification &&
        notification.dragDetails != null;

    if (isManualStart || isManualUpdate) {
      _resumeTimer?.cancel();
      widget.onUserInteract?.call();
      if (!_isUserDragging) setState(() => _isUserDragging = true);
    } else if (notification is ScrollEndNotification && _isUserDragging) {
      _resumeTimer?.cancel();
      _resumeTimer = Timer(const Duration(milliseconds: 2200), () {
        if (!mounted) return;
        setState(() => _isUserDragging = false);
        if (_lastActiveIdx >= 0) {
          _scrollToActiveLine(_lastActiveIdx);
        }
      });
    }
  }

  void _scrollToActiveLine(int index) {
    if (_isUserDragging || index < 0 || !mounted) return;
    final ctx = _lineKeys[index]?.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.32,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.lyrics;
    if (data == null || data.lines.isEmpty) {
      if (widget.isAutoFetching) {
        return Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Finding synced lyrics...',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.84),
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
        );
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'No lyrics found',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  _LyricsEmptyPill(
                    label: 'Search online',
                    onTap: widget.onOpenSearch,
                  ),
                  _LyricsEmptyPill(
                    label: 'Paste lyrics',
                    onTap: widget.onPasteLyrics,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _LyricsEmptyPill(
                label: 'Allow access to .lrc files',
                onTap: widget.onImportLrcFile,
              ),
            ],
          ),
        ),
      );
    }

    _syncKeysIfNeeded(data);

    // Derived integer selector with +180ms visual lead — rebuilds ONLY when active line flips!
    final (int activeIdx, bool inGap) = data.isSynced
        ? ref.watch(
            playbackPositionProvider.select((v) {
              final ms = (v.value?.inMilliseconds ?? 0) + 180;
              return (
                LrcParser.findActiveLineIndex(data.lines, ms),
                LyricsBlurPolicy.isInstrumentalGap(data.lines, ms),
              );
            }),
          )
        : (0, false);

    if (data.isSynced && activeIdx != _lastActiveIdx) {
      _lastActiveIdx = activeIdx;
      if (activeIdx >= 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _scrollToActiveLine(activeIdx);
        });
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final vpH = constraints.maxHeight.clamp(120.0, 1200.0);
        final topPad = vpH * 0.28;
        final bottomPad = vpH * 0.45 + widget.bottomPadding;

        final children = <Widget>[];
        if (inGap && activeIdx < 0) {
          children.add(
            const Padding(
              key: ValueKey('lyrics_intro_dots'),
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: InstrumentalBreathingDots(),
              ),
            ),
          );
        }

        for (var index = 0; index < data.lines.length; index++) {
          final line = data.lines[index];
          final romanLine = (widget.romanizedLines != null &&
                  index < widget.romanizedLines!.length)
              ? widget.romanizedLines![index]
              : null;
          final translatedLine = (widget.translatedLines != null &&
                  index < widget.translatedLines!.length)
              ? widget.translatedLines![index]
              : null;
          final distance = activeIdx < 0 ? index : index - activeIdx;
          final isActive = data.isSynced && distance == 0 && !inGap;
          final targetBlur = LyricsBlurPolicy.blurSigmaForDistance(
            distanceFromActive: distance,
            userDragging: _isUserDragging,
            isSynced: data.isSynced,
          );
          final targetOpacity = LyricsBlurPolicy.opacityForDistance(
            distanceFromActive: distance,
            userDragging: _isUserDragging,
            isSynced: data.isSynced,
          );

          children.add(
            RepaintBoundary(
              key: _keyForLine(index),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: line.timestampMs != null
                    ? () =>
                        widget.onSeek(Duration(milliseconds: line.timestampMs!))
                    : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: targetBlur),
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.fastOutSlowIn,
                    builder: (context, sigma, child) {
                      final inner = AnimatedOpacity(
                        opacity: targetOpacity,
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.fastOutSlowIn,
                        child: child,
                      );
                      if (sigma < 0.1) return inner;
                      return ImageFiltered(
                        imageFilter: ImageFilter.blur(
                          sigmaX: sigma,
                          sigmaY: sigma,
                          tileMode: TileMode.decal,
                        ),
                        child: inner,
                      );
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          line.text,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize:
                                (isActive ? 25.0 : 22.0) * widget.fontScale,
                            fontWeight:
                                isActive ? FontWeight.w800 : FontWeight.w700,
                            height: 1.24,
                            letterSpacing: -0.3,
                            decoration: TextDecoration.none,
                          ),
                        ),
                        if (romanLine != null &&
                            romanLine.trim().isNotEmpty &&
                            romanLine.trim() != line.text.trim()) ...[
                          const SizedBox(height: 4),
                          Text(
                            romanLine,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.78),
                              fontSize: 14 * widget.fontScale,
                              fontStyle: FontStyle.italic,
                              fontWeight: FontWeight.w500,
                              height: 1.25,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ],
                        if (translatedLine != null &&
                            translatedLine.trim().isNotEmpty &&
                            translatedLine.trim() != line.text.trim()) ...[
                          const SizedBox(height: 3),
                          Text(
                            translatedLine,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.66),
                              fontSize: 13.5 * widget.fontScale,
                              fontStyle: FontStyle.italic,
                              fontWeight: FontWeight.w400,
                              height: 1.25,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );

          if (inGap && index == activeIdx) {
            children.add(
              const Padding(
                key: ValueKey('lyrics_instrumental_dots'),
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: InstrumentalBreathingDots(),
                ),
              ),
            );
          }
        }

        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Row(
              children: [
                Text(
                  'Source: ${data.provider}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.45),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    decoration: TextDecoration.none,
                  ),
                ),
                if (widget.onOpenSearch != null) ...[
                  const Spacer(),
                  GestureDetector(
                    onTap: widget.onOpenSearch,
                    child: Text(
                      'Search lyrics online',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.72),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: widget.onUserInteract,
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.0, 0.08, 0.88, 1.0],
              colors: [
                Colors.transparent,
                Colors.white,
                Colors.white,
                Colors.transparent,
              ],
            ).createShader(rect),
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                _onScrollNotification(n);
                return false;
              },
              child: SingleChildScrollView(
                controller: _scrollController,
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                padding: EdgeInsets.fromLTRB(20, topPad, 20, bottomPad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: children,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LyricsEmptyPill extends StatelessWidget {
  const _LyricsEmptyPill({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(19),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.26),
            width: 0.7,
          ),
        ),
        child: Center(
          widthFactor: 1.0,
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.none,
            ),
          ),
        ),
      ),
    );
  }
}

/// Animated 3-dot (`• • •`) instrumental/interlude breathing indicator:
/// `8px` circular dots, `7px` spacing, staggered `220ms`, opacity `0.35 -> 1.0`, scale `0.85 -> 1.15`.
class InstrumentalBreathingDots extends StatefulWidget {
  const InstrumentalBreathingDots({super.key});

  @override
  State<InstrumentalBreathingDots> createState() =>
      _InstrumentalBreathingDotsState();
}

class _InstrumentalBreathingDotsState extends State<InstrumentalBreathingDots>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1320),
    )..repeat();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_ctrl.isAnimating) unawaited(_ctrl.repeat());
    } else {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final shifted = (_ctrl.value - i * (220 / 1320)) % 1.0;
            final wave = shifted < 0.5 ? shifted * 2.0 : (1.0 - shifted) * 2.0;
            final eased = Curves.easeInOutSine.transform(wave);
            final opacity = 0.35 + 0.65 * eased;
            final scale = 0.85 + 0.30 * eased;
            return Padding(
              padding: EdgeInsets.only(right: i < 2 ? 7 : 0),
              child: Transform.scale(
                scale: scale,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: opacity),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
