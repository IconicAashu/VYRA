import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import '../../ui/components/song_options_sheet.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/components/vyra_song_row.dart';
import '../../ui/theme/vyra_motion.dart';
import '../../ui/theme/vyra_theme.dart';
import '../root/pinned_settings_gear.dart';
import '../settings/settings_screen.dart';

/// Full **Apple Music / iOS** `Songs` screen (`#FFFFFF` Light / `#000000`
/// AMOLED Dark, `#FF3B30` / `#FF453A` Apple Red accent).
class SongsScreen extends ConsumerStatefulWidget {
  const SongsScreen({
    super.key,
    required this.scrollToTopTrigger,
    required this.onScrolledChanged,
    required this.onCompactChanged,
    required this.onOpenAlbum,
    required this.onOpenArtist,
    this.onOpenLibrary,
  });

  final int scrollToTopTrigger;
  final ValueChanged<bool> onScrolledChanged;
  final ValueChanged<bool> onCompactChanged;
  final void Function(String albumId) onOpenAlbum;
  final void Function(String artistName) onOpenArtist;
  final VoidCallback? onOpenLibrary;

  @override
  ConsumerState<SongsScreen> createState() => _SongsScreenState();
}

class _SongsScreenState extends ConsumerState<SongsScreen>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  final _scrollController = ScrollController();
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

    final added =
        await ref.read(libraryProvider.notifier).scanLibraryIncremental();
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

  void _openSettings() {
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;
    bridge.triggerHaptic(type: 'click', enabled: haptics);
    Navigator.of(context, rootNavigator: true).push(
      vyraPushRoute<void>(const SettingsScreen()),
    );
  }

  void _showFilterSortSheet() {
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;
    bridge.triggerHaptic(type: 'click', enabled: haptics);

    final isDark = VyraTheme.of(context).isDark;
    final appleRed = isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
    final primaryInk = isDark ? Colors.white : Colors.black;
    final secondaryInk =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73);
    final sheetBg = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final chipBg = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7);
    final divider = isDark ? const Color(0xFF38383A) : const Color(0xFFC6C6C8);
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    final quickItems = const <(String, LibrarySortOption, bool)>[
      ('All', LibrarySortOption.mostPlayed, false),
      ('Recent', LibrarySortOption.dateAddedDesc, false),
      ('A–Z', LibrarySortOption.titleAsc, true),
      ('Duration', LibrarySortOption.durationDesc, false),
    ];
    final sortOptions = const <(LibrarySortOption, String, IconData)>[
      (LibrarySortOption.titleAsc, 'Title', Icons.sort_by_alpha_rounded),
      (LibrarySortOption.artistAsc, 'Artist', Icons.account_circle_outlined),
      (LibrarySortOption.albumAsc, 'Album', Icons.album_outlined),
      (
        LibrarySortOption.dateAddedDesc,
        'Date Added',
        Icons.calendar_today_outlined,
      ),
      (
        LibrarySortOption.dateModifiedDesc,
        'Date Modified',
        Icons.edit_calendar_outlined,
      ),
      (LibrarySortOption.mostPlayed, 'Most Played', Icons.trending_up_rounded),
    ];

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        margin: EdgeInsets.fromLTRB(12, 0, 12, bottomPad + 12),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.82,
        ),
        decoration: BoxDecoration(
          color: sheetBg,
          borderRadius: BorderRadius.circular(20),
          border: isDark
              ? Border.all(color: const Color(0x1CFFFFFF), width: 0.5)
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: divider,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Filter & Sort',
                        style: TextStyle(
                          color: primaryInk,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.3,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        setState(() => _asc = !_asc);
                      },
                      icon: Icon(
                        _asc
                            ? Icons.arrow_upward_rounded
                            : Icons.arrow_downward_rounded,
                        size: 16,
                        color: appleRed,
                      ),
                      label: Text(
                        _asc ? 'Ascending' : 'Descending',
                        style: TextStyle(
                          color: appleRed,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final item in quickItems)
                      GestureDetector(
                        onTap: () {
                          Navigator.pop(ctx);
                          bridge.triggerHaptic(type: 'click', enabled: haptics);
                          setState(() {
                            _sort = item.$2;
                            _asc = item.$3;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: _sort == item.$2 ? appleRed : chipBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            item.$1,
                            style: TextStyle(
                              color:
                                  _sort == item.$2 ? Colors.white : primaryInk,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < sortOptions.length; i++) ...[
                  if (i > 0)
                    Padding(
                      padding: const EdgeInsets.only(left: 38),
                      child: Container(height: 0.5, color: divider),
                    ),
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      final opt = sortOptions[i];
                      Navigator.pop(ctx);
                      bridge.triggerHaptic(type: 'click', enabled: haptics);
                      setState(() {
                        if (_sort == opt.$1) {
                          _asc = !_asc;
                        } else {
                          _sort = opt.$1;
                          _asc = opt.$1 == LibrarySortOption.titleAsc ||
                              opt.$1 == LibrarySortOption.artistAsc ||
                              opt.$1 == LibrarySortOption.albumAsc;
                        }
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            sortOptions[i].$3,
                            size: 19,
                            color: _sort == sortOptions[i].$1
                                ? appleRed
                                : secondaryInk,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              sortOptions[i].$2,
                              style: TextStyle(
                                color: primaryInk,
                                fontSize: 15.5,
                                fontWeight: _sort == sortOptions[i].$1
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                          if (_sort == sortOptions[i].$1)
                            Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: appleRed,
                            ),
                        ],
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

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isDark = VyraTheme.of(context).isDark;
    final canvas = isDark ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
    final appleRed = isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
    final redTint =
        isDark ? const Color(0x24FF453A) : const Color(0x16FF3B30);
    final activeTint =
        isDark ? const Color(0x1FFF453A) : const Color(0x12FF3B30);
    final hairline =
        isDark ? const Color(0xFF2C2C2E) : const Color(0xFFC6C6C8);
    final primaryInk = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
    final secondaryInk =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73);

    final rawSongs = ref.watch(libraryProvider.select((s) => s.songs));
    final sorted = _sortSongs(rawSongs);
    final activeSongId = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.currentSong?.id),
    );
    final isPlaying = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.isPlaying ?? false),
    );
    final isShuffleEnabled = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.isShuffleEnabled ?? false),
    );
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;

    return ColoredBox(
      color: canvas,
      child: Stack(
        children: [
          NotificationListener<ScrollNotification>(
            onNotification: _onScrollNotification,
            child: Scrollbar(
              controller: _scrollController,
              thickness: 3.0,
              radius: const Radius.circular(2),
              child: CustomScrollView(
                controller: _scrollController,
                scrollCacheExtent: const ScrollCacheExtent.pixels(700),
                physics: vyraScrollPhysics,
                slivers: [
                  // 1. Large Title Row: "Songs" + subtle inline count (relaxed topInset + 64 posture)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        topPad + VyraTabLayout.tabHeaderTopOffset,
                        16,
                        14,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Flexible(
                            child: Text(
                              'Songs',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: primaryInk,
                                fontSize: 33,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.6,
                                height: 1.08,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${rawSongs.length}',
                            style: TextStyle(
                              color: secondaryInk,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              fontFeatures: VyraTheme.tabularFigures,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 3. Full Apple Music Control Row: solid red Play + soft red Shuffle + ⇅ & Filter circles
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: VyraPressScale(
                              pressedScale: 0.96,
                              onTap: sorted.isEmpty
                                  ? null
                                  : () {
                                      bridge.triggerHaptic(
                                        type: 'click',
                                        enabled: haptics,
                                      );
                                      final handler =
                                          ref.read(vyraAudioHandlerProvider);
                                      handler.setShuffleEnabled(false);
                                      handler.playQueue(sorted, startIndex: 0);
                                    },
                              child: Container(
                                key: const ValueKey('songs_play_btn'),
                                height: 44,
                                decoration: BoxDecoration(
                                  color: appleRed,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                child: const Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.play_arrow_rounded,
                                          color: Colors.white,
                                          size: 21,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'Play',
                                          maxLines: 1,
                                          softWrap: false,
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: -0.2,
                                            decoration: TextDecoration.none,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: VyraPressScale(
                              pressedScale: 0.96,
                              onTap: sorted.isEmpty
                                  ? null
                                  : () {
                                      bridge.triggerHaptic(
                                        type: 'click',
                                        enabled: haptics,
                                      );
                                      final handler =
                                          ref.read(vyraAudioHandlerProvider);
                                      handler.setShuffleEnabled(true);
                                      final shuffled = List<Song>.of(sorted)
                                        ..shuffle();
                                      handler.playQueue(shuffled);
                                    },
                              child: Container(
                                key: const ValueKey('songs_shuffle_btn'),
                                height: 44,
                                decoration: BoxDecoration(
                                  color: redTint,
                                  borderRadius: BorderRadius.circular(12),
                                  border: isShuffleEnabled
                                      ? Border.all(
                                          color:
                                              appleRed.withValues(alpha: 0.55),
                                          width: 1.0,
                                        )
                                      : null,
                                ),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                child: Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.shuffle_rounded,
                                          color: appleRed,
                                          size: 19,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          'Shuffle',
                                          maxLines: 1,
                                          softWrap: false,
                                          style: TextStyle(
                                            color: appleRed,
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: -0.2,
                                            decoration: TextDecoration.none,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          _RedCircleAction(
                            key: const ValueKey('songs_direction_btn'),
                            icon: Icons.swap_vert_rounded,
                            tint: redTint,
                            color: appleRed,
                            size: 44,
                            iconSize: 21,
                            onTap: () {
                              bridge.triggerHaptic(
                                type: 'click',
                                enabled: haptics,
                              );
                              setState(() => _asc = !_asc);
                            },
                          ),
                          const SizedBox(width: 8),
                          _RedCircleAction(
                            key: const ValueKey('songs_sort_btn'),
                            icon: Icons.filter_list_rounded,
                            tint: redTint,
                            color: appleRed,
                            size: 44,
                            iconSize: 21,
                            onTap: _showFilterSortSheet,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 4. Apple Music Song List Rows (fixed 62px extent, zero BackdropFilter)
                  if (sorted.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Text(
                          'No songs in your library yet.',
                          style: TextStyle(color: secondaryInk, fontSize: 15),
                        ),
                      ),
                    )
                  else
                    SliverFixedExtentList(
                      itemExtent: 62.0,
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final song = sorted[index];
                          final isActive = activeSongId == song.id;
                          final isHighlighted = _highlightedSongId == song.id;
                          final isNextActiveOrHighlighted =
                              index + 1 < sorted.length &&
                                  (activeSongId == sorted[index + 1].id ||
                                      _highlightedSongId ==
                                          sorted[index + 1].id);
                          final isLast = index == sorted.length - 1;
                          final showDivider = !isLast &&
                              !isActive &&
                              !isHighlighted &&
                              !isNextActiveOrHighlighted;
                          return RepaintBoundary(
                            child: VyraSongRow(
                              song: song,
                              rowHeight: 60,
                              artworkSize: 46,
                              artworkRadius: 9,
                              isActive: isActive,
                              isPlaying: isActive && isPlaying,
                              isHighlighted: isHighlighted,
                              showDuration: true,
                              showBottomDivider: showDivider,
                              useHorizontalMoreIcon: true,
                              dividerColor: hairline,
                              accentColor: appleRed,
                              activeRowColor: activeTint,
                              activeBorderRadius: 11,
                              showMoreOnActive: true,
                              animateEqualizer: true,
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
                          );
                        },
                        childCount: sorted.length,
                      ),
                    ),

                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: bottomPad + VyraTabLayout.scrollBottomClearance,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // iOS 12-spoke daisy pull-to-refresh spinner
          if (_pullDistance > 8 || _isRefreshing)
            Positioned(
              top: topPad + 14,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: Opacity(
                    opacity: _isRefreshing
                        ? 1.0
                        : (_pullDistance / _refreshTriggerOffset)
                            .clamp(0.0, 1.0),
                    child: AnimatedBuilder(
                      animation: _daisySpinController,
                      builder: (_, _) => SizedBox(
                        width: 22,
                        height: 22,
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

          // Soft top status-bar scrim fading in past 12px (zero setState!)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: topPad + 48,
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
                        canvas.withValues(alpha: 0.96),
                        canvas.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Single circular Apple-red-tinted Settings gear pinned cleanly top-right
          Positioned(
            top: topPad + VyraTabLayout.pinnedGearTopOffset,
            right: 16,
            child: _RedCircleAction(
              key: const ValueKey('songs_top_settings_btn'),
              icon: Icons.settings_rounded,
              tint: redTint,
              color: appleRed,
              size: VyraTabLayout.pinnedGearSize,
              iconSize: 19,
              onTap: _openSettings,
            ),
          ),

          // Slim bottom-edge transparent-to-canvas fade clearing floating bars
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: bottomPad + VyraTabLayout.bottomFadeHeight,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      canvas.withValues(alpha: 0.0),
                      canvas.withValues(alpha: 0.85),
                      canvas,
                    ],
                    stops: const [0.0, 0.55, 1.0],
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

class _RedCircleAction extends StatelessWidget {
  const _RedCircleAction({
    super.key,
    required this.icon,
    required this.tint,
    required this.color,
    required this.size,
    required this.iconSize,
    required this.onTap,
  });

  final IconData icon;
  final Color tint;
  final Color color;
  final double size;
  final double iconSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return VyraPressScale(
      pressedScale: 0.92,
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: tint,
        ),
        child: Center(
          child: Icon(icon, size: iconSize, color: color),
        ),
      ),
    );
  }
}

/// iOS-style 12-spoke radial tick daisy spinner for pull-to-refresh rescan.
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
