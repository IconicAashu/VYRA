import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/song_options_sheet.dart';
import '../../ui/components/vyra_artwork_image.dart';
import '../../ui/components/vyra_dividers.dart';
import '../../ui/components/vyra_fading_text.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/components/vyra_song_row.dart';
import '../../ui/theme/vyra_motion.dart';
import '../../ui/theme/vyra_theme.dart';

class SongsScreen extends ConsumerStatefulWidget {
  const SongsScreen({
    super.key,
    required this.scrollToTopTrigger,
    required this.onScrolledChanged,
    required this.onCompactChanged,
    required this.onOpenAlbum,
    required this.onOpenArtist,
  });

  final int scrollToTopTrigger;
  final ValueChanged<bool> onScrolledChanged;
  final ValueChanged<bool> onCompactChanged;
  final void Function(String albumId) onOpenAlbum;
  final void Function(String artistName) onOpenArtist;

  @override
  ConsumerState<SongsScreen> createState() => _SongsScreenState();
}

class _SongsScreenState extends ConsumerState<SongsScreen>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  final _scrollController = ScrollController();
  final _sortButtonKey = GlobalKey();
  final _isScrolledNotifier = ValueNotifier<bool>(false);
  late final AnimationController _daisySpinController;

  double _lastOffset = 0;
  double _pullDistance = 0;
  bool _isRefreshing = false;
  bool _isScrolled = false;

  @override
  bool get wantKeepAlive => true;

  LibrarySortOption _sort = LibrarySortOption.titleAsc;
  bool _asc = true;
  String? _highlightedSongId;

  static const double _refreshTriggerOffset = 68.0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    _daisySpinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final offset = _scrollController.offset;
    final scrolled = offset > 12;
    if (scrolled != _isScrolled) {
      _isScrolled = scrolled;
      _isScrolledNotifier.value = scrolled;
    }
    final nextPull = offset < 0 ? (-offset).clamp(0.0, 120.0) : 0.0;
    if (!_isRefreshing && (nextPull - _pullDistance).abs() > 0.5) {
      setState(() => _pullDistance = nextPull);
    }
    widget.onScrolledChanged(offset > 24);
    final delta = offset - _lastOffset;
    if (offset > 120 && delta > 8) {
      widget.onCompactChanged(true);
    } else if (delta < -8 || offset < 60) {
      widget.onCompactChanged(false);
    }
    _lastOffset = offset;
  }

  Future<void> _triggerRefresh() async {
    if (_isRefreshing) return;
    setState(() {
      _isRefreshing = true;
      _pullDistance = _refreshTriggerOffset;
    });
    _daisySpinController.repeat();

    final bridge = ref.read(vyraPlatformBridgeProvider);
    final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;
    bridge.triggerHaptic(type: 'tick', enabled: haptics);

    final added = await ref.read(libraryProvider.notifier).scanLibraryIncremental();
    await Future<void>.delayed(const Duration(milliseconds: 360));

    if (!mounted) return;
    _daisySpinController.stop();
    setState(() {
      _isRefreshing = false;
      _pullDistance = 0;
    });

    final toast = ref.read(vyraToastProvider.notifier);
    if (added <= 0) {
      toast.show('No new songs found');
    } else if (added == 1) {
      toast.show('1 new song found');
    } else {
      toast.show('$added new songs found');
    }
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification is ScrollEndNotification &&
        !_isRefreshing &&
        _pullDistance >= _refreshTriggerOffset) {
      _triggerRefresh();
    }
    return false;
  }

  @override
  void didUpdateWidget(covariant SongsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollToTopTrigger != widget.scrollToTopTrigger &&
        _scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _isScrolledNotifier.dispose();
    _daisySpinController.dispose();
    super.dispose();
  }

  List<Song> _sortSongs(List<Song> songs) {
    final list = List<Song>.of(songs);
    list.sort((a, b) => switch (_sort) {
          LibrarySortOption.titleAsc =>
            a.title.toLowerCase().compareTo(b.title.toLowerCase()),
          LibrarySortOption.artistAsc =>
            a.artist.toLowerCase().compareTo(b.artist.toLowerCase()),
          LibrarySortOption.albumAsc =>
            a.album.toLowerCase().compareTo(b.album.toLowerCase()),
          LibrarySortOption.dateAddedDesc => b.dateAdded.compareTo(a.dateAdded),
          LibrarySortOption.dateModifiedDesc =>
            b.dateModified.compareTo(a.dateModified),
          LibrarySortOption.durationDesc =>
            b.durationMs.compareTo(a.durationMs),
          LibrarySortOption.mostPlayed => b.playCount.compareTo(a.playCount),
        });
    return _asc ? list : list.reversed.toList(growable: false);
  }

  void _locatePlaying(List<Song> sortedSongs, String? activeId) {
    if (activeId == null) {
      ref.read(vyraToastProvider.notifier).show('Nothing is playing');
      return;
    }
    final idx = sortedSongs.indexWhere((s) => s.id == activeId);
    if (idx < 0) {
      ref.read(vyraToastProvider.notifier).show('Nothing is playing');
      return;
    }
    setState(() => _highlightedSongId = activeId);
    final target = (200.0 + idx * 62.5).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
    Future.delayed(const Duration(milliseconds: 2200), () {
      if (mounted && _highlightedSongId == activeId) {
        setState(() => _highlightedSongId = null);
      }
    });
  }

  void _showFloatingSortPopup() {
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;
    bridge.triggerHaptic(type: 'click', enabled: haptics);

    final box =
        _sortButtonKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.of(context, rootOverlay: true).context.findRenderObject()
            as RenderBox?;
    final anchorPos = box != null && overlay != null
        ? box.localToGlobal(Offset(0, box.size.height + 6), ancestor: overlay)
        : Offset(16, MediaQuery.paddingOf(context).top + 220);

    final media = MediaQuery.of(context);
    const popupW = 248.0;
    final left = anchorPos.dx.clamp(16.0, media.size.width - popupW - 16.0);
    final top = anchorPos.dy.clamp(
      media.padding.top + 12,
      media.size.height - media.padding.bottom - 310,
    );

    showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Dismiss sort menu',
      barrierColor: const Color.fromRGBO(0, 0, 0, 0.34),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (ctx, _, _) => _SongsSortPopupOverlay(
        left: left,
        top: top,
        width: popupW,
        currentSort: _sort,
        ascending: _asc,
        onSelect: (opt) {
          Navigator.of(ctx).pop();
          bridge.triggerHaptic(type: 'click', enabled: haptics);
          setState(() {
            if (_sort == opt) {
              _asc = !_asc;
            } else {
              _sort = opt;
              _asc = opt == LibrarySortOption.titleAsc ||
                  opt == LibrarySortOption.artistAsc ||
                  opt == LibrarySortOption.albumAsc;
            }
          });
        },
      ),
      transitionBuilder: (ctx, anim, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final rawSongs = ref.watch(libraryProvider.select((s) => s.songs));
    final sorted = _sortSongs(rawSongs);
    final activeSongId = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.currentSong?.id),
    );
    final isPlaying = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.isPlaying ?? false),
    );
    final showDuration = ref.watch(
      vyraSettingsProvider.select((s) => s.showSongDurationInLists),
    );
    final showTopSong = ref.watch(
      vyraViewPrefsProvider.select((p) => p.showTopSongBanner),
    );
    final topSong = showTopSong && rawSongs.isNotEmpty
        ? (List<Song>.of(rawSongs)
              ..sort((a, b) => b.playCount.compareTo(a.playCount)))
            .first
        : null;
    final topPad = MediaQuery.paddingOf(context).top;
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;

    return Stack(
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: _onScrollNotification,
          child: Scrollbar(
            controller: _scrollController,
            thickness: 3.5,
            radius: const Radius.circular(2),
            child: CustomScrollView(
              controller: _scrollController,
              scrollCacheExtent: const ScrollCacheExtent.pixels(700),
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                // 1. Clean Header: "Songs" + count below shared PinnedSettingsGear lane
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16, topPad + 54, 16, 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            'Songs',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: tokens.textPrimary,
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              height: 1.12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.music_note_outlined,
                              size: 16,
                              color: isDark
                                  ? tokens.textMuted
                                  : const Color(0xFF7A7A84),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '${rawSongs.length}',
                              style: TextStyle(
                                color: isDark
                                    ? tokens.textMuted
                                    : const Color(0xFF7A7A84),
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                fontFeatures: VyraTheme.tabularFigures,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // 2. TOP SONG Artwork-Tinted Pastel Spotlight Banner (`minHeight: 82`, `radius: 22`)
                if (topSong != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      child: _TopSongSpotlightBanner(
                        song: topSong,
                        onTap: () {
                          bridge.triggerHaptic(
                            type: 'click',
                            enabled: haptics,
                          );
                          final idx =
                              sorted.indexWhere((s) => s.id == topSong.id);
                          ref.read(vyraAudioHandlerProvider).playQueue(
                                sorted,
                                startIndex: idx >= 0 ? idx : 0,
                              );
                        },
                      ),
                    ),
                  ),

                // 3. Exact Sleek Action Controls Row: 38×38 Sort | 38×38 Locate | 40px Nested Play/Shuffle Split-Pill
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Row(
                      children: [
                        VyraPressScale(
                          pressedScale: 0.90,
                          onTap: _showFloatingSortPopup,
                          child: Container(
                            key: _sortButtonKey,
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isDark
                                  ? const Color(0xFF1E1E24)
                                  : Colors.white,
                              border: Border.all(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.10)
                                    : Colors.black.withValues(alpha: 0.06),
                                width: 0.6,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: isDark ? 0.34 : 0.08,
                                  ),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.sort_rounded,
                              size: 18,
                              color: tokens.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        VyraPressScale(
                          pressedScale: 0.90,
                          onTap: () {
                            bridge.triggerHaptic(
                              type: 'click',
                              enabled: haptics,
                            );
                            _locatePlaying(sorted, activeSongId);
                          },
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isDark
                                  ? const Color(0xFF1E1E24)
                                  : Colors.white,
                              border: Border.all(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.10)
                                    : Colors.black.withValues(alpha: 0.06),
                                width: 0.6,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: isDark ? 0.34 : 0.08,
                                  ),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.near_me_rounded,
                              size: 18,
                              color: tokens.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        // Sleek Raised Nested Split-Pill (`height: 40`, `radius: 20`) — scales down cleanly on compact @1.15x!
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Container(
                                key: const ValueKey('songs_play_shuffle_pill'),
                                height: 40,
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF1E1E24)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.10)
                                        : Colors.black.withValues(alpha: 0.06),
                                    width: 0.6,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: isDark ? 0.34 : 0.08,
                                      ),
                                      blurRadius: 10,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    VyraPressScale(
                                      pressedScale: 0.94,
                                      onTap: sorted.isEmpty
                                          ? null
                                          : () {
                                              bridge.triggerHaptic(
                                                type: 'click',
                                                enabled: haptics,
                                              );
                                              ref
                                                  .read(
                                                    vyraAudioHandlerProvider,
                                                  )
                                                  .playQueue(sorted);
                                            },
                                      child: Container(
                                        height: 34,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? Colors.white
                                              : const Color(0xFF0F0F12),
                                          borderRadius:
                                              BorderRadius.circular(17),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.play_arrow_rounded,
                                              size: 16,
                                              color: isDark
                                                  ? const Color(0xFF0F0F12)
                                                  : Colors.white,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Play',
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w600,
                                                color: isDark
                                                    ? const Color(0xFF0F0F12)
                                                    : Colors.white,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    VyraPressScale(
                                      pressedScale: 0.94,
                                      onTap: sorted.isEmpty
                                          ? null
                                          : () {
                                              bridge.triggerHaptic(
                                                type: 'click',
                                                enabled: haptics,
                                              );
                                              final shuffled =
                                                  List<Song>.of(sorted)
                                                    ..shuffle();
                                              ref
                                                  .read(
                                                    vyraAudioHandlerProvider,
                                                  )
                                                  .playQueue(shuffled);
                                            },
                                      child: Container(
                                        height: 34,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 13,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.shuffle_rounded,
                                              size: 16,
                                              color: tokens.textPrimary,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              'Shuffle',
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w600,
                                                color: tokens.textPrimary,
                                              ),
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
                      ],
                    ),
                  ),
                ),

                // 4. Sleek compact song rows with 70px indented 0.5px hairline dividers
                if (sorted.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Text(
                        'No songs in your library yet.',
                        style: TextStyle(color: tokens.textMuted, fontSize: 15),
                      ),
                    ),
                  )
                else ...[
                  SliverFixedExtentList(
                    itemExtent: 56.0,
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final song = sorted[index];
                        final isLast = index == sorted.length - 1;
                        return RepaintBoundary(
                          child: Stack(
                            children: [
                              VyraSongRow(
                                song: song,
                                rowHeight: 54,
                                artworkSize: 42,
                                artworkRadius: 9,
                                isActive: activeSongId == song.id,
                                isPlaying:
                                    activeSongId == song.id && isPlaying,
                                isHighlighted: _highlightedSongId == song.id,
                                showDuration: showDuration,
                                onTap: () => ref
                                    .read(vyraAudioHandlerProvider)
                                    .playQueue(sorted, startIndex: index),
                                onMoreTapAt: (globalPos) =>
                                    showVyraSongOptionsSheet(
                                  context: context,
                                  song: song,
                                  anchorPosition: globalPos,
                                  onShowAlbum: () =>
                                      widget.onOpenAlbum(song.albumId),
                                  onShowArtist: () =>
                                      widget.onOpenArtist(song.artist),
                                ),
                              ),
                              if (!isLast)
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  child: IgnorePointer(
                                    child: VyraInsetDivider(
                                      startIndent: 70,
                                      endIndent: 16,
                                      color: isDark
                                          ? Colors.white
                                              .withValues(alpha: 0.08)
                                          : Colors.black
                                              .withValues(alpha: 0.07),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                      childCount: sorted.length,
                    ),
                  ),
                  // Bottom horizontal dashed hairline divider right after the last song row
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: VyraDashedDivider(),
                    ),
                  ),
                ],

                SliverToBoxAdapter(
                  child: SizedBox(
                    height: MediaQuery.paddingOf(context).bottom + 176,
                  ),
                ),
              ],
            ),
          ),
        ),

        // iOS-style 12-spoke daisy pull-to-refresh spinner in upper lane
        if (_pullDistance > 8 || _isRefreshing)
          Positioned(
            top: topPad + 16,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: Opacity(
                  opacity: _isRefreshing
                      ? 1.0
                      : (_pullDistance / _refreshTriggerOffset).clamp(0.0, 1.0),
                  child: AnimatedBuilder(
                    animation: _daisySpinController,
                    builder: (_, _) => SizedBox(
                      width: 24,
                      height: 24,
                      child: CustomPaint(
                        painter: _DaisySpinnerPainter(
                          progress: _isRefreshing
                              ? 1.0
                              : (_pullDistance / _refreshTriggerOffset)
                                  .clamp(0.0, 1.0),
                          spinPhase:
                              _isRefreshing ? _daisySpinController.value : 0.0,
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.85)
                              : const Color(0xFF4B4B55),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

        // Soft top status-bar gradient scrim fading in past 12px (zero setState!)
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: topPad + 58,
          child: IgnorePointer(
            child: ValueListenableBuilder<bool>(
              valueListenable: _isScrolledNotifier,
              builder: (_, scrolled, child) => AnimatedOpacity(
                opacity: scrolled ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: child,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      tokens.canvas.withValues(alpha: 0.96),
                      tokens.canvas.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),

      ],
    );
  }
}

/// Plush, thick elevated `TOP SONG` spotlight banner (`minHeight: 86`, `radius: 22`):
/// - Multi-layer tinted drop shadow + crisp glossy `1.1px` inner specular rim
/// - Rich artwork-tinted gradient + layered `CustomPainter` wave, disc silhouette & notes
/// - `▷ X plays` frosted pill anchored strictly TOP-RIGHT on same row as `TOP SONG`
///   so Title & Artist get FULL unobstructed width underneath!
class _TopSongSpotlightBanner extends ConsumerWidget {
  const _TopSongSpotlightBanner({
    required this.song,
    required this.onTap,
  });

  final Song song;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final palette = ref
        .watch(
          vyraPaletteProvider(
            ArtworkRequest.fromSong(song, sizePx: 64),
          ),
        )
        .value;

    final Color startBg;
    final Color endBg;
    final Color inkTint;
    final Color shadowTint;

    if (palette != null) {
      final hsl = HSLColor.fromColor(Color(palette.primaryArgb));
      final isMono = hsl.saturation < 0.10;
      if (isDark) {
        startBg = HSLColor.fromAHSL(
          1.0,
          hsl.hue,
          isMono ? 0.08 : 0.34,
          0.22,
        ).toColor();
        endBg = HSLColor.fromAHSL(
          1.0,
          (hsl.hue + 14) % 360,
          isMono ? 0.06 : 0.30,
          0.14,
        ).toColor();
        inkTint = Colors.white.withValues(alpha: 0.78);
        shadowTint = Colors.black;
      } else {
        startBg = HSLColor.fromAHSL(
          1.0,
          hsl.hue,
          isMono ? 0.06 : 0.56,
          0.93,
        ).toColor();
        endBg = HSLColor.fromAHSL(
          1.0,
          (hsl.hue + 16) % 360,
          isMono ? 0.10 : 0.62,
          isMono ? 0.85 : 0.82,
        ).toColor();
        inkTint = HSLColor.fromAHSL(
          1.0,
          hsl.hue,
          isMono ? 0.08 : 0.46,
          0.26,
        ).toColor();
        shadowTint = endBg;
      }
    } else {
      startBg = isDark ? const Color(0xFF1A2E22) : const Color(0xFFE8F7DC);
      endBg = isDark ? const Color(0xFF121F18) : const Color(0xFFA4EAA8);
      inkTint = isDark ? const Color(0xFFA7F3D0) : const Color(0xFF285936);
      shadowTint = isDark ? Colors.black : const Color(0xFF6BC978);
    }

    return VyraPressScale(
      pressedScale: 0.97,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 86),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [startBg, endBg],
          ),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.18)
                : Colors.white.withValues(alpha: 0.70),
            width: 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: shadowTint.withValues(alpha: isDark ? 0.42 : 0.24),
              blurRadius: 20,
              offset: const Offset(0, 8),
              spreadRadius: -2,
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.08),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(21),
          child: Stack(
            children: [
              // Subtle diagonal specular light-sheen sweep
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: const Alignment(-0.9, -1.0),
                        end: const Alignment(0.7, 1.0),
                        stops: const [0.0, 0.38, 0.52, 1.0],
                        colors: [
                          Colors.white.withValues(alpha: isDark ? 0.08 : 0.34),
                          Colors.white.withValues(alpha: isDark ? 0.04 : 0.14),
                          Colors.white.withValues(alpha: 0.0),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // Rich decorative curved wave band + disc silhouette + scattered musical notes
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _TopCardPatternPainter(
                      ink: inkTint,
                      isDark: isDark,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black
                                .withValues(alpha: isDark ? 0.40 : 0.18),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: VyraArtworkImage.fromSong(
                        song,
                        sizePx: 200,
                        width: 58,
                        height: 58,
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // TOP-RIGHT anchored plays pill on same line as "TOP SONG"!
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'TOP SONG',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: inkTint,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3.5,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.18)
                                      : Colors.white.withValues(alpha: 0.68),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.16)
                                        : Colors.white.withValues(alpha: 0.85),
                                    width: 0.8,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: isDark ? 0.22 : 0.06,
                                      ),
                                      blurRadius: 4,
                                      offset: const Offset(0, 1.5),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.play_arrow_outlined,
                                      size: 13.5,
                                      color: tokens.textPrimary,
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      '${song.playCount} plays',
                                      style: TextStyle(
                                        color: tokens.textPrimary,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: VyraTheme.tabularFigures,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          // FULL unobstructed horizontal width for bold Title & Artist!
                          VyraFadingText(
                            song.title,
                            useShaderFade: true,
                            style: TextStyle(
                              color: tokens.textPrimary,
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                          VyraFadingText(
                            song.artist,
                            useShaderFade: true,
                            style: TextStyle(
                              color: inkTint,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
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
  }
}

class _TopCardPatternPainter extends CustomPainter {
  const _TopCardPatternPainter({required this.ink, required this.isDark});

  final Color ink;
  final bool isDark;

  void _drawNoteGlyph(
    Canvas canvas,
    String glyph,
    Offset center,
    double size,
    double angleRad,
    Color color,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: glyph,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: FontWeight.w700,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angleRad);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Large soft sweeping curved wave band rising from bottom-right
    final wavePath = Path()
      ..moveTo(w * 0.44, h)
      ..quadraticBezierTo(w * 0.68, h * 0.34, w, h * 0.14)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      wavePath,
      Paint()
        ..color = Colors.white.withValues(alpha: isDark ? 0.05 : 0.24),
    );

    // 2. Subtle rounded disc silhouette peeking behind bottom-right corner
    final discCenter = Offset(w - 14, h + 6);
    canvas.drawCircle(
      discCenter,
      44,
      Paint()..color = ink.withValues(alpha: isDark ? 0.08 : 0.07),
    );
    canvas.drawCircle(
      discCenter,
      18,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = ink.withValues(alpha: isDark ? 0.10 : 0.09),
    );

    // 3. 4 gently tilted musical notes scattered in the lower-right quadrant
    final noteColor = ink.withValues(alpha: isDark ? 0.16 : 0.15);
    _drawNoteGlyph(canvas, '♫', Offset(w - 28, h - 18), 22, -0.22, noteColor);
    _drawNoteGlyph(canvas, '♪', Offset(w - 64, h - 22), 16, 0.24, noteColor);
    _drawNoteGlyph(canvas, '♪', Offset(w - 44, h - 42), 13, -0.35, noteColor);
    _drawNoteGlyph(canvas, '♫', Offset(w - 94, h - 16), 14, 0.14, noteColor);
  }

  @override
  bool shouldRepaint(covariant _TopCardPatternPainter old) =>
      old.ink != ink || old.isDark != isDark;
}

/// Exact 6-option Floating Sort Context Popup (`SpringSimulation(0.82, 420)`
/// pivoting from `Alignment.topLeft`).
class _SongsSortPopupOverlay extends StatefulWidget {
  const _SongsSortPopupOverlay({
    required this.left,
    required this.top,
    required this.width,
    required this.currentSort,
    required this.ascending,
    required this.onSelect,
  });

  final double left;
  final double top;
  final double width;
  final LibrarySortOption currentSort;
  final bool ascending;
  final ValueChanged<LibrarySortOption> onSelect;

  @override
  State<_SongsSortPopupOverlay> createState() => _SongsSortPopupOverlayState();
}

class _SongsSortPopupOverlayState extends State<_SongsSortPopupOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spring;

  @override
  void initState() {
    super.initState();
    _spring = AnimationController.unbounded(vsync: this, value: 0.0);
    _spring.animateWith(
      SpringSimulation(
        VyraMotion.springSpec(dampingRatio: 0.82, stiffness: 420.0),
        0.0,
        1.0,
        0.0,
      ),
    );
  }

  @override
  void dispose() {
    _spring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final bg = isDark ? const Color(0xFF1E1E24) : Colors.white;
    final hairline = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.07);
    final activePill =
        isDark ? const Color(0xFF2A2A32) : const Color(0xFFF2F2F7);

    final options = <(LibrarySortOption, String, Widget)>[
      (
        LibrarySortOption.titleAsc,
        'Title',
        Text(
          'A-Z',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: widget.currentSort == LibrarySortOption.titleAsc
                ? tokens.textPrimary
                : tokens.textSecondary,
            decoration: TextDecoration.none,
          ),
        ),
      ),
      (
        LibrarySortOption.artistAsc,
        'Artist',
        Icon(
          Icons.account_circle_outlined,
          size: 19,
          color: widget.currentSort == LibrarySortOption.artistAsc
              ? tokens.textPrimary
              : tokens.textSecondary,
        ),
      ),
      (
        LibrarySortOption.albumAsc,
        'Album',
        Icon(
          Icons.album_outlined,
          size: 19,
          color: widget.currentSort == LibrarySortOption.albumAsc
              ? tokens.textPrimary
              : tokens.textSecondary,
        ),
      ),
      (
        LibrarySortOption.dateAddedDesc,
        'Date Added',
        Icon(
          Icons.calendar_today_outlined,
          size: 17,
          color: widget.currentSort == LibrarySortOption.dateAddedDesc
              ? tokens.textPrimary
              : tokens.textSecondary,
        ),
      ),
      (
        LibrarySortOption.dateModifiedDesc,
        'Date Modified',
        Icon(
          Icons.edit_calendar_outlined,
          size: 18,
          color: widget.currentSort == LibrarySortOption.dateModifiedDesc
              ? tokens.textPrimary
              : tokens.textSecondary,
        ),
      ),
      (
        LibrarySortOption.mostPlayed,
        'Most Played',
        Icon(
          Icons.trending_up_rounded,
          size: 19,
          color: widget.currentSort == LibrarySortOption.mostPlayed
              ? tokens.textPrimary
              : tokens.textSecondary,
        ),
      ),
    ];

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).pop(),
          ),
        ),
        Positioned(
          left: widget.left,
          top: widget.top,
          width: widget.width,
          child: AnimatedBuilder(
            animation: _spring,
            builder: (_, child) {
              final t = _spring.value;
              final scale = 0.78 + 0.22 * t;
              return Opacity(
                opacity: t.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: scale,
                  alignment: Alignment.topLeft,
                  child: child,
                ),
              );
            },
            child: Material(
              type: MaterialType.transparency,
              child: Container(
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.14)
                        : Colors.black.withValues(alpha: 0.06),
                    width: 0.75,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color:
                          Colors.black.withValues(alpha: isDark ? 0.48 : 0.18),
                      blurRadius: 28,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < options.length; i++) ...[
                        if (i > 0) Container(height: 0.5, color: hairline),
                        Builder(builder: (_) {
                          final (opt, label, trailingIcon) = options[i];
                          final selected = widget.currentSort == opt;
                          return InkWell(
                            onTap: () => widget.onSelect(opt),
                            child: Container(
                              height: 46,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              color: selected ? activePill : Colors.transparent,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      label,
                                      style: TextStyle(
                                        color: tokens.textPrimary,
                                        fontSize: 14.5,
                                        fontWeight: selected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        decoration: TextDecoration.none,
                                      ),
                                    ),
                                  ),
                                  if (selected) ...[
                                    Icon(
                                      widget.ascending
                                          ? Icons.arrow_upward_rounded
                                          : Icons.arrow_downward_rounded,
                                      size: 16,
                                      color: tokens.textPrimary,
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  trailingIcon,
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// iOS-style 12-spoke radial tick daisy spinner matching the reference video.
class _DaisySpinnerPainter extends CustomPainter {
  const _DaisySpinnerPainter({
    required this.progress,
    required this.spinPhase,
    required this.color,
  });

  final double progress;
  final double spinPhase;
  final Color color;

  static const int _spokeCount = 12;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final innerR = size.shortestSide * 0.25;
    final outerR = size.shortestSide * 0.48;
    final strokeW = size.shortestSide * 0.085;
    final visibleSpokes = (progress * _spokeCount).ceil().clamp(0, _spokeCount);

    for (var i = 0; i < visibleSpokes; i++) {
      final angle = -math.pi / 2 + (i * 2 * math.pi / _spokeCount);
      final double alpha;
      if (spinPhase > 0.0 || progress >= 1.0) {
        final activeIdx = (spinPhase * _spokeCount).floor();
        final dist = (i - activeIdx + _spokeCount) % _spokeCount;
        alpha = (0.24 + 0.76 * (1.0 - dist / _spokeCount)).clamp(0.24, 1.0);
      } else {
        alpha = (0.32 + 0.68 * (i / _spokeCount)).clamp(0.32, 1.0);
      }

      final start = Offset(
        center.dx + math.cos(angle) * innerR,
        center.dy + math.sin(angle) * innerR,
      );
      final end = Offset(
        center.dx + math.cos(angle) * outerR,
        center.dy + math.sin(angle) * outerR,
      );
      canvas.drawLine(
        start,
        end,
        Paint()
          ..color = color.withValues(alpha: alpha)
          ..strokeWidth = strokeW
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DaisySpinnerPainter old) =>
      old.progress != progress ||
      old.spinPhase != spinPhase ||
      old.color != color;
}
