import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/library_aggregator.dart';
import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/vyra_artwork_image.dart';
import '../../ui/components/vyra_dividers.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/theme/vyra_motion.dart';
import '../../ui/theme/vyra_theme.dart';
import '../wrapped/your_year_replayed_screen.dart';
import 'home_detail_screens.dart';
import 'your_listening_section.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({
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
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with AutomaticKeepAliveClientMixin {
  final _scrollController = ScrollController();
  final _isScrolledNotifier = ValueNotifier<bool>(false);
  double _lastScrollOffset = 0;
  int _mixSeed = 0;
  double _refreshTurns = 0.0;
  bool _isScrolled = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
  }

  void _handleScroll() {
    final offset = _scrollController.offset;
    final scrolled = offset > 12;
    if (scrolled != _isScrolled) {
      _isScrolled = scrolled;
      _isScrolledNotifier.value = scrolled;
    }
    widget.onScrolledChanged(offset > 24);
    final delta = offset - _lastScrollOffset;
    if (offset > 120 && delta > 8) {
      widget.onCompactChanged(true);
    } else if (delta < -8 || offset < 60) {
      widget.onCompactChanged(false);
    }
    _lastScrollOffset = offset;
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final library = ref.watch(libraryProvider);
    final aggregated = ref.watch(aggregatedLibraryProvider);
    final dashboard = ref.watch(listeningDashboardProvider).value ??
        const ListeningDashboardData();
    final hourlyPlays = ref.watch(hourlyPlaysProvider).value ?? const <int>[];
    final viewPrefs = ref.watch(vyraViewPrefsProvider);
    final recentSongs = ref.watch(recentSongsProvider);
    final topPad = MediaQuery.paddingOf(context).top;

    // Lossy / Lossless ratio for Your Library bar
    var losslessCount = 0;
    for (final s in aggregated.songs) {
      final f = s.formatLabel.toUpperCase();
      if (f == 'FLAC' || f == 'WAV' || f == 'ALAC' || f == 'AIFF') {
        losslessCount++;
      }
    }
    final totalCount = aggregated.songs.length;
    final losslessPct =
        totalCount > 0 ? ((losslessCount * 100) / totalCount).round() : 0;
    final lossyPct = totalCount > 0 ? (100 - losslessPct) : 100;
    final fannedSongs = aggregated.songs.take(3).toList();

    // Build ordered section slivers dynamically respecting EDIT HOME order
    final orderedSlivers = <Widget>[];
    var emittedAnySection = false;

    void addDividerIfNeeded() {
      if (emittedAnySection) {
        orderedSlivers.add(
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 22),
              child: VyraDashedDivider(),
            ),
          ),
        );
      }
      emittedAnySection = true;
    }

    for (final key in viewPrefs.homeSectionOrder) {
      if (viewPrefs.hiddenHomeSections.contains(key)) continue;
      switch (key) {
        case 'listening':
          addDividerIfNeeded();
          orderedSlivers.add(
            SliverToBoxAdapter(
              child: RepaintBoundary(
                child: YourListeningSection(
                  dashboard: dashboard,
                  allSongs: aggregated.songs,
                  hourlyPlays: hourlyPlays,
                  onSongTap: (song, queue) => ref
                      .read(vyraAudioHandlerProvider)
                      .playQueue(
                        queue,
                        startIndex:
                            queue.indexOf(song).clamp(0, queue.length - 1),
                      ),
                  onOpenAlbum: widget.onOpenAlbum,
                  onOpenYearReplayed: () {
                    Navigator.push(
                      context,
                      vyraPushRoute<void>(const YourYearReplayedScreen()),
                    );
                  },
                ),
              ),
            ),
          );

        case 'made_for_you':
          if (aggregated.smartMixes.isEmpty) break;
          addDividerIfNeeded();
          orderedSlivers.add(
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Made for you',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.25,
                              color: tokens.textPrimary,
                            ),
                          ),
                        ),
                        VyraPressScale(
                          pressedScale: 0.88,
                          onTap: () => setState(() {
                            _mixSeed++;
                            _refreshTurns += 1.0;
                          }),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: tokens.softPill,
                            ),
                            child: AnimatedRotation(
                              turns: _refreshTurns,
                              duration: const Duration(milliseconds: 520),
                              curve: Curves.easeOutCubic,
                              child: Icon(
                                Icons.refresh_rounded,
                                size: 18,
                                color: tokens.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 186 +
                        (MediaQuery.textScalerOf(context).scale(1.0) - 1.0)
                                .clamp(0.0, 0.5) *
                            36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: aggregated.smartMixes.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final mix = aggregated.smartMixes[index];
                        final rotatedSongs =
                            _mixSeed > 0 && mix.songs.length > 1
                                ? [
                                    ...mix.songs
                                        .skip(_mixSeed % mix.songs.length),
                                    ...mix.songs
                                        .take(_mixSeed % mix.songs.length),
                                  ]
                                : mix.songs;
                        // Deduplicate & rotate preview covers per mix index so adjacent cards look distinct!
                        final seenCov = <String>{};
                        final uniquePool = <Song>[];
                        for (final s in rotatedSongs) {
                          final key = s.albumId.isNotEmpty ? s.albumId : s.id;
                          if (seenCov.add(key)) uniquePool.add(s);
                        }
                        final fallbackPool = <Song>[...uniquePool];
                        if (fallbackPool.length < 3) {
                          for (final s in aggregated.songs) {
                            final key = s.albumId.isNotEmpty ? s.albumId : s.id;
                            if (seenCov.add(key)) fallbackPool.add(s);
                            if (fallbackPool.length >= 6) break;
                          }
                        }
                        final offset =
                            fallbackPool.isEmpty ? 0 : (index * 3 + _mixSeed) % fallbackPool.length;
                        final previewCovers = <Song>[
                          for (var k = 0; k < 3 && k < fallbackPool.length; k++)
                            fallbackPool[(offset + k) % fallbackPool.length],
                        ];
                        return _VibrantMixCard(
                          mix: mix,
                          songs: rotatedSongs,
                          previewCovers: previewCovers,
                          onTap: () => Navigator.push(
                            context,
                            vyraPushRoute<void>(
                              MixDetailScreen(
                                title: mix.title,
                                songs: rotatedSongs,
                                onOpenAlbum: widget.onOpenAlbum,
                                onOpenArtist: widget.onOpenArtist,
                              ),
                            ),
                          ),
                          onPlayTap: () {
                            if (rotatedSongs.isNotEmpty) {
                              ref
                                  .read(vyraAudioHandlerProvider)
                                  .playQueue(rotatedSongs);
                            }
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );

        case 'quick_access':
          addDividerIfNeeded();
          orderedSlivers.add(
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Quick Access',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.25,
                        color: tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _StackedSleeveQuickTile(
                            title: 'Most Played',
                            coverSong: aggregated.mostPlayed.firstOrNull,
                            sleeveColor: const Color(0xFF4ADE80),
                            fallbackIcon: Icons.trending_up_rounded,
                            onTap: () => _openQuickAccess(
                              context,
                              'Most Played',
                              false,
                              aggregated.mostPlayed,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StackedSleeveQuickTile(
                            title: 'Recently Added',
                            coverSong: aggregated.recentlyAdded.firstOrNull,
                            sleeveColor: const Color(0xFF94A3B8),
                            fallbackIcon: Icons.schedule_rounded,
                            onTap: () => _openQuickAccess(
                              context,
                              'Recently Added',
                              false,
                              aggregated.recentlyAdded,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StackedSleeveQuickTile(
                            title: 'Recently Played',
                            coverSong: recentSongs.firstOrNull,
                            sleeveColor: const Color(0xFFFBBF24),
                            fallbackIcon: Icons.history_rounded,
                            onTap: () => _openQuickAccess(
                              context,
                              'Recently Played',
                              false,
                              recentSongs,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StackedSleeveQuickTile(
                            title: 'Favorites',
                            isFavoritesCard: true,
                            sleeveColor: const Color(0xFFFF5D9E),
                            fallbackIcon: Icons.favorite_rounded,
                            onTap: () => _openQuickAccess(
                              context,
                              'Favorites',
                              true,
                              null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );

        case 'your_library':
          if (aggregated.formats.isEmpty) break;
          addDividerIfNeeded();
          orderedSlivers.add(
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Your Library',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.25,
                        color: tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '$totalCount',
                                style: TextStyle(
                                  color: tokens.textPrimary,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: VyraTheme.tabularFigures,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                totalCount == 1 ? 'song' : 'songs',
                                style: TextStyle(
                                  color: tokens.textMuted,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (fannedSongs.isNotEmpty)
                          _FannedMiniCovers(songs: fannedSongs),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // Full-width 6px rounded ratio progress bar (#7A7A82 Lossy / emerald Lossless)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(50),
                      child: SizedBox(
                        height: 6,
                        width: double.infinity,
                        child: Row(
                          children: [
                            if (lossyPct > 0)
                              Expanded(
                                flex: lossyPct,
                                child: Container(
                                  color: const Color(0xFF7A7A82),
                                ),
                              ),
                            if (losslessPct > 0)
                              Expanded(
                                flex: losslessPct,
                                child: Container(
                                  color: const Color(0xFF10B981),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0xFF7A7A82),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Lossy $lossyPct%',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: tokens.textMuted,
                            fontFeatures: VyraTheme.tabularFigures,
                          ),
                        ),
                        if (losslessPct > 0) ...[
                          const SizedBox(width: 14),
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(0xFF10B981),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Lossless $losslessPct%',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF10B981),
                              fontFeatures: VyraTheme.tabularFigures,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    ...aggregated.formats.map((fmt) {
                      final ratio = totalCount > 0
                          ? (fmt.songs.length / totalCount).clamp(0.04, 1.0)
                          : 0.0;
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => Navigator.push(
                          context,
                          vyraPushRoute<void>(
                            FormatDetailScreen(
                              formatLabel: fmt.formatLabel,
                              songs: fmt.songs,
                              onOpenAlbum: widget.onOpenAlbum,
                              onOpenArtist: widget.onOpenArtist,
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 2,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 46,
                                child: Text(
                                  fmt.formatLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: tokens.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: LayoutBuilder(
                                  builder: (context, c) => Container(
                                    height: 4,
                                    alignment: Alignment.centerLeft,
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF222228)
                                          : const Color(0xFFECECF0),
                                      borderRadius: BorderRadius.circular(50),
                                    ),
                                    child: Container(
                                      height: 4,
                                      width: c.maxWidth * ratio,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF72727A),
                                        borderRadius: BorderRadius.circular(50),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                '${fmt.songs.length}',
                                style: TextStyle(
                                  color: tokens.textPrimary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: VyraTheme.tabularFigures,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: tokens.textDisabled,
                                size: 18,
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
          );
      }
    }

    return Stack(
      children: [
        Scrollbar(
          controller: _scrollController,
          thickness: 3,
          radius: const Radius.circular(2),
          child: CustomScrollView(
            controller: _scrollController,
            scrollCacheExtent: const ScrollCacheExtent.pixels(700),
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              // 1. Top Header ("Home" 30px ExtraBold -0.5 tracking) + thin hairline divider
              SliverToBoxAdapter(
                child: ColoredBox(
                  color: tokens.canvas,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(16, topPad + 54, 16, 12),
                        child: Text(
                          'Home',
                          style: TextStyle(
                            color: tokens.textPrimary,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            height: 1.12,
                          ),
                        ),
                      ),
                      Container(
                        height: 0.75,
                        color: tokens.divider,
                      ),
                      const SizedBox(height: 18),
                    ],
                  ),
                ),
              ),

              // Permission / Empty library card
              if (!library.hasPermission && library.songs.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: tokens.surface,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Grant audio permission',
                            style: TextStyle(
                              color: tokens.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Allow VYRA to read local music files on your device.',
                            style: TextStyle(
                              color: tokens.textSecondary,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 14),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: tokens.accent,
                              foregroundColor: tokens.onAccent,
                              shape: const StadiumBorder(),
                            ),
                            onPressed: () => ref
                                .read(libraryProvider.notifier)
                                .requestPermissionAndScan(),
                            child: const Text('Allow Access'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              // Ordered Home Sections
              ...orderedSlivers,

              // Dashed divider -> Centered soft grey pill EDIT HOME
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(top: 22, bottom: 20),
                  child: VyraDashedDivider(),
                ),
              ),
              SliverToBoxAdapter(
                child: Center(
                  child: VyraPressScale(
                    pressedScale: 0.94,
                    onTap: () => _showEditHomeSheet(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1E1E24)
                            : const Color(0xFFEFEFF3),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'EDIT HOME',
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: SizedBox(
                  height: MediaQuery.paddingOf(context).bottom + 176,
                ),
              ),
            ],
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

  void _openQuickAccess(
    BuildContext context,
    String title,
    bool isFav,
    List<Song>? songs,
  ) {
    Navigator.push(
      context,
      vyraPushRoute<void>(
        QuickAccessDetailScreen(
          title: title,
          isFavorites: isFav,
          songsOverride: songs,
          onOpenAlbum: widget.onOpenAlbum,
          onOpenArtist: widget.onOpenArtist,
        ),
      ),
    );
  }

  void _showEditHomeSheet(BuildContext context) {
    const labels = <String, String>{
      'listening': 'Your Listening',
      'made_for_you': 'Made for you',
      'quick_access': 'Quick Access',
      'your_library': 'Your Library',
    };
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Consumer(
        builder: (context, ref, _) {
          final tokens = VyraTheme.of(context);
          final prefs = ref.watch(vyraViewPrefsProvider);
          final order = prefs.homeSectionOrder;
          final bottomPad = MediaQuery.paddingOf(context).bottom;

          void moveItem(int from, int to) {
            if (to < 0 || to >= order.length) return;
            final next = List<String>.of(order);
            final item = next.removeAt(from);
            next.insert(to, item);
            ref.read(vyraViewPrefsProvider.notifier).setHomeSectionOrder(next);
          }

          return Container(
            margin: EdgeInsets.fromLTRB(12, 0, 12, bottomPad + 20),
            decoration: BoxDecoration(
              color: tokens.isDark ? const Color(0xFF1E1E24) : Colors.white,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: tokens.isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : Colors.black.withValues(alpha: 0.06),
                width: 0.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black
                      .withValues(alpha: tokens.isDark ? 0.45 : 0.14),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(25),
              child: Material(
                type: MaterialType.transparency,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 12, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: tokens.isDark
                                ? Colors.white.withValues(alpha: 0.24)
                                : Colors.black.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(50),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Edit Home',
                              style: TextStyle(
                                color: tokens.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Done'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Flexible(
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: order.length,
                          itemBuilder: (_, idx) {
                            final key = order[idx];
                            final label = labels[key] ?? key;
                            final visible =
                                !prefs.hiddenHomeSections.contains(key);
                            return Row(
                              children: [
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(
                                    Icons.arrow_upward_rounded,
                                    size: 16,
                                    color: idx > 0
                                        ? tokens.textSecondary
                                        : tokens.textDisabled,
                                  ),
                                  onPressed: idx > 0
                                      ? () => moveItem(idx, idx - 1)
                                      : null,
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(
                                    Icons.arrow_downward_rounded,
                                    size: 16,
                                    color: idx < order.length - 1
                                        ? tokens.textSecondary
                                        : tokens.textDisabled,
                                  ),
                                  onPressed: idx < order.length - 1
                                      ? () => moveItem(idx, idx + 1)
                                      : null,
                                ),
                                Expanded(
                                  child: Text(
                                    label,
                                    style: TextStyle(
                                      color: tokens.textPrimary,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w500,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                ),
                                Switch(
                                  value: visible,
                                  onChanged: (_) => ref
                                      .read(vyraViewPrefsProvider.notifier)
                                      .toggleHomeSection(key),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _VibrantMixCard extends StatelessWidget {
  const _VibrantMixCard({
    required this.mix,
    required this.songs,
    required this.previewCovers,
    required this.onTap,
    required this.onPlayTap,
  });

  final SmartMix mix;
  final List<Song> songs;
  final List<Song> previewCovers;
  final VoidCallback onTap;
  final VoidCallback onPlayTap;

  @override
  Widget build(BuildContext context) {
    final (c1, c2, badgeIcon, badgeSub) = switch (mix.id) {
      'mix_today' => (
          const Color(0xFFFF6E6E),
          const Color(0xFFF04141),
          Icons.auto_awesome_rounded,
          '${songs.length} songs · daily',
        ),
      'mix_never' => (
          const Color(0xFF1FD2D8),
          const Color(0xFF0C9BB2),
          Icons.check_rounded,
          '${songs.length} songs waiting',
        ),
      'mix_rediscover' => (
          const Color(0xFF557BFF),
          const Color(0xFF3858F5),
          Icons.history_rounded,
          'Old favorites return',
        ),
      _ => (
          const Color(0xFFFF6B4A),
          const Color(0xFFE53838),
          Icons.swap_horiz_rounded,
          '${songs.length} this week',
        ),
    };

    final isRediscover = mix.id == 'mix_rediscover';

    return VyraPressScale(
      pressedScale: 0.96,
      onTap: onTap,
      child: Container(
        width: 158,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [c1, c2],
          ),
          boxShadow: [
            BoxShadow(
              color: c2.withValues(alpha: 0.28),
              blurRadius: 14,
              offset: const Offset(0, 6),
              spreadRadius: -3,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Center(
                    child: isRediscover || previewCovers.isEmpty
                        ? Icon(
                            Icons.restore_rounded,
                            size: 46,
                            color: Colors.white.withValues(alpha: 0.92),
                          )
                        : _FannedMixCovers(songs: previewCovers),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: GestureDetector(
                      onTap: onPlayTap,
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.22),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.play_arrow_rounded,
                          color: c2,
                          size: 23,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  badgeIcon,
                  size: 12,
                  color: Colors.white.withValues(alpha: 0.86),
                ),
                const SizedBox(width: 4),
                Text(
                  'Mix',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.86),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              mix.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
              ),
            ),
            Text(
              badgeSub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.86),
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FannedMixCovers extends StatelessWidget {
  const _FannedMixCovers({required this.songs});
  final List<Song> songs;

  @override
  Widget build(BuildContext context) {
    final s0 = songs[0];
    final s1 = songs.length > 1 ? songs[1] : s0;
    final s2 = songs.length > 2 ? songs[2] : s0;

    return SizedBox(
      width: 110,
      height: 76,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.translate(
            offset: const Offset(-22, 4),
            child: Transform.rotate(
              angle: -10 * math.pi / 180,
              child: VyraArtworkImage.fromSong(
                s1,
                sizePx: 140,
                width: 52,
                height: 52,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          Transform.translate(
            offset: const Offset(22, 4),
            child: Transform.rotate(
              angle: 10 * math.pi / 180,
              child: VyraArtworkImage.fromSong(
                s2,
                sizePx: 140,
                width: 52,
                height: 52,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: VyraArtworkImage.fromSong(
              s0,
              sizePx: 160,
              width: 56,
              height: 56,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ],
      ),
    );
  }
}

/// Signature 3D Stacked Sleeve Quick Access tile.
/// 2 curved pastel/tinted back-sleeves peek `4.5px` and `9px` above the top edge
/// (inset `7px` and `14px` horizontally).
class _StackedSleeveQuickTile extends StatelessWidget {
  const _StackedSleeveQuickTile({
    required this.title,
    required this.sleeveColor,
    required this.fallbackIcon,
    required this.onTap,
    this.coverSong,
    this.isFavoritesCard = false,
  });

  final String title;
  final Color sleeveColor;
  final IconData fallbackIcon;
  final VoidCallback onTap;
  final Song? coverSong;
  final bool isFavoritesCard;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;

    return VyraPressScale(
      pressedScale: 0.94,
      onTap: onTap,
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Back-most sleeve (`top: -9`, inset `14px` horizontally)
                Positioned(
                  top: -9,
                  left: 14,
                  right: 14,
                  height: 18,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: sleeveColor.withValues(
                        alpha: isDark ? 0.24 : 0.26,
                      ),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(10),
                      ),
                    ),
                  ),
                ),
                // Middle sleeve (`top: -4.5`, inset `7px` horizontally)
                Positioned(
                  top: -4.5,
                  left: 7,
                  right: 7,
                  height: 18,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: sleeveColor.withValues(
                        alpha: isDark ? 0.42 : 0.46,
                      ),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(12),
                      ),
                    ),
                  ),
                ),
                // Front square tile (`radius: 14`)
                Positioned.fill(
                  child: isFavoritesCard
                      ? Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF5D9E),
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFFF5D9E)
                                    .withValues(alpha: 0.28),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.favorite_rounded,
                              color: Colors.white,
                              size: 30,
                            ),
                          ),
                        )
                      : coverSong != null
                          ? VyraArtworkImage.fromSong(
                              coverSong!,
                              sizePx: 220,
                              borderRadius: BorderRadius.circular(14),
                            )
                          : Container(
                              decoration: BoxDecoration(
                                color: sleeveColor.withValues(
                                  alpha: isDark ? 0.22 : 0.16,
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Center(
                                child: Icon(
                                  fallbackIcon,
                                  color: sleeveColor,
                                  size: 26,
                                ),
                              ),
                            ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
              height: 1.18,
            ),
          ),
        ],
      ),
    );
  }
}

/// 3 fanned overlapping tilted album covers (`-12°`, `0°`, `+12°`, `38×38` each, `8px` radius).
class _FannedMiniCovers extends StatelessWidget {
  const _FannedMiniCovers({required this.songs});
  final List<Song> songs;

  @override
  Widget build(BuildContext context) {
    final s0 = songs[0];
    final s1 = songs.length > 1 ? songs[1] : s0;
    final s2 = songs.length > 2 ? songs[2] : s0;

    Widget card(Song s, double deg, double dx) => Transform.translate(
          offset: Offset(dx, deg == 0 ? 0 : 2),
          child: Transform.rotate(
            angle: deg * math.pi / 180,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.24),
                    blurRadius: 6,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: VyraArtworkImage.fromSong(
                s,
                sizePx: 120,
                width: 38,
                height: 38,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: SizedBox(
        width: 96,
        height: 46,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            card(s1, -12, -22),
            card(s2, 12, 22),
            card(s0, 0, 0),
          ],
        ),
      ),
    );
  }
}
