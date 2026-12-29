import 'dart:io';

import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/library_aggregator.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/vyra_artist_avatar.dart';
import '../../ui/components/vyra_fading_text.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/components/vyra_view_mode_switcher.dart';
import '../../ui/theme/vyra_theme.dart';

/// Exact 2 sort options for Artists tab.
enum _ArtistSortOption {
  artist('Artist'),
  trackCount('Track Count');

  const _ArtistSortOption(this.label);
  final String label;
}

class ArtistsScreen extends ConsumerStatefulWidget {
  const ArtistsScreen({
    super.key,
    required this.scrollToTopTrigger,
    required this.onScrolledChanged,
    required this.onCompactChanged,
    required this.onOpenArtist,
    this.showBackButton = true,
  });

  final int scrollToTopTrigger;
  final ValueChanged<bool> onScrolledChanged;
  final ValueChanged<bool> onCompactChanged;
  final void Function(String artistName) onOpenArtist;
  final bool showBackButton;

  @override
  ConsumerState<ArtistsScreen> createState() => _ArtistsScreenState();
}

class _ArtistsScreenState extends ConsumerState<ArtistsScreen>
    with AutomaticKeepAliveClientMixin {
  final _scrollController = ScrollController();
  final _sortBtnKey = GlobalKey();
  final _isScrolledNotifier = ValueNotifier<bool>(false);
  double _lastOffset = 0;

  _ArtistSortOption _sort = _ArtistSortOption.artist;
  bool _asc = true;
  bool _isScrolled = false;
  String? _highlightedArtist;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final offset = pos.pixels;
    final scrolled = offset > 12;
    if (scrolled != _isScrolled) {
      _isScrolled = scrolled;
      _isScrolledNotifier.value = scrolled;
    }
    widget.onScrolledChanged(offset > 24);
    if (!pos.outOfRange) {
      final delta = offset - _lastOffset;
      if (offset > 120 && delta > 8) {
        widget.onCompactChanged(true);
      } else if (delta < -8 || offset < 60) {
        widget.onCompactChanged(false);
      }
    }
    _lastOffset = offset;
  }

  @override
  void didUpdateWidget(covariant ArtistsScreen oldWidget) {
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

  List<ArtistListEntry> _sortArtists(List<ArtistListEntry> items) {
    final list = List<ArtistListEntry>.of(items);
    if (_sort == _ArtistSortOption.artist) {
      list.sort(
        (a, b) => a.summary.name
            .toLowerCase()
            .compareTo(b.summary.name.toLowerCase()),
      );
    } else {
      list.sort((a, b) {
        final c = b.songCount.compareTo(a.songCount);
        if (c != 0) return c;
        return a.summary.name
            .toLowerCase()
            .compareTo(b.summary.name.toLowerCase());
      });
    }
    return _asc ? list : list.reversed.toList(growable: false);
  }

  Future<void> _openSortPopup(BuildContext context) async {
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;
    bridge.triggerHaptic(type: 'click', enabled: haptics);

    final box = _sortBtnKey.currentContext?.findRenderObject() as RenderBox?;
    final topPad = MediaQuery.paddingOf(context).top;
    final anchorBottom = box != null
        ? box.localToGlobal(Offset(0, box.size.height)).dy
        : topPad + 230.0;

    await showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Dismiss sort menu',
      barrierColor: const Color.fromRGBO(0, 0, 0, 0.34),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (ctx, _, _) => _ArtistsSortPopup(
        anchorTop: anchorBottom + 8,
        current: _sort,
        ascending: _asc,
        onSelect: (opt) {
          setState(() {
            if (_sort == opt) {
              _asc = !_asc;
            } else {
              _sort = opt;
              _asc = true;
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

  (Color bg, Color fg) _rankBadgeColors(int index, bool isDark) =>
      switch (index) {
        0 => (const Color(0xFFF5B73B), const Color(0xFF1F1600)), // #1 Gold
        1 => (const Color(0xFFD1D6E0), const Color(0xFF1C1E26)), // #2 Silver
        2 => (const Color(0xFFE0965E), const Color(0xFF2A1200)), // #3 Bronze
        _ => isDark
            ? (const Color(0xFF26262E), const Color(0xFFF2F2F5))
            : (const Color(0xFFF4F4F7), const Color(0xFF18181D)), // #4-#10 Light pill
      };

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final artists =
        ref.watch(aggregatedLibraryProvider.select((l) => l.artists));
    final customizations = ref.watch(artistCustomizationsProvider);
    final sorted = _sortArtists(artists);
    final viewMode = ref.watch(
      vyraViewPrefsProvider.select((p) => p.artistsViewMode),
    );
    final activeArtist = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.currentSong?.artist),
    );
    final topArtists = (List<ArtistListEntry>.of(artists)
          ..sort((a, b) => b.totalPlays.compareTo(a.totalPlays)))
        .take(10)
        .toList(growable: false);
    final topPad = MediaQuery.paddingOf(context).top;
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;

    return Material(
      color: tokens.canvas,
      child: Stack(
        children: [
        CustomScrollView(
          controller: _scrollController,
          scrollCacheExtent: const ScrollCacheExtent.pixels(700),
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            // Header ("Artists" 30px ExtraBold + right person icon+count, below gear lane)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, topPad + 54, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Artists',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.person_outline_rounded,
                          size: 16,
                          color: tokens.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${artists.length}',
                          style: TextStyle(
                            color: tokens.textMuted,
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

            // Plush elevated "Your top artists" sparkle card (top 10, #1-#10 pills)
            if (topArtists.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isDark
                            ? const [Color(0xFF1F1F26), Color(0xFF15151B)]
                            : const [Color(0xFFF2F3F6), Color(0xFFDDDFE5)],
                      ),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.14)
                            : Colors.white.withValues(alpha: 0.85),
                        width: 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.36 : 0.10,
                          ),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(23),
                      child: Stack(
                        children: [
                          // Clearly visible geometric cosmic orbital arcs & 4-point sparkles
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _TopArtistsSparklePainter(
                                  isDark: isDark,
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 0, 16, 12),
                                  child: Text(
                                    'Your top artists',
                                    style: TextStyle(
                                      color: tokens.textPrimary,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  height: 112,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    physics: const BouncingScrollPhysics(),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                    itemCount: topArtists.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(width: 12),
                                    itemBuilder: (context, index) {
                                      final entry = topArtists[index];
                                      final key = LibraryAggregator.normalize(
                                        entry.summary.name,
                                      );
                                      final customPic =
                                          customizations[key]?.picturePath;
                                      final (badgeBg, badgeFg) =
                                          _rankBadgeColors(index, isDark);
                                      return VyraPressScale(
                                        pressedScale: 0.94,
                                        onTap: () => widget
                                            .onOpenArtist(entry.summary.name),
                                        child: SizedBox(
                                          width: 82,
                                          child: Column(
                                            children: [
                                              SizedBox(
                                                width: 74,
                                                height: 74,
                                                child: Stack(
                                                  clipBehavior: Clip.none,
                                                  children: [
                                                    Container(
                                                      decoration: BoxDecoration(
                                                        shape: BoxShape.circle,
                                                        boxShadow: [
                                                          BoxShadow(
                                                            color: Colors.black
                                                                .withValues(
                                                              alpha: isDark
                                                                  ? 0.36
                                                                  : 0.12,
                                                            ),
                                                            blurRadius: 10,
                                                            offset:
                                                                const Offset(
                                                              0,
                                                              4,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                      child:
                                                          _ArtistPortraitCircle(
                                                        size: 74,
                                                        entry: entry,
                                                        customPicturePath:
                                                            customPic,
                                                      ),
                                                    ),
                                                    Positioned(
                                                      top: -3,
                                                      left: -4,
                                                      child: Container(
                                                        key: ValueKey(
                                                          'top_artist_rank_${index + 1}',
                                                        ),
                                                        constraints:
                                                            const BoxConstraints(
                                                          minWidth: 26,
                                                          minHeight: 22,
                                                        ),
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 5,
                                                        ),
                                                        alignment:
                                                            Alignment.center,
                                                        decoration:
                                                            BoxDecoration(
                                                          color: badgeBg,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(11),
                                                          border: Border.all(
                                                            color: isDark
                                                                ? const Color(
                                                                    0xFF1B1B22,
                                                                  )
                                                                : const Color(
                                                                    0xFFECEDF1,
                                                                  ),
                                                            width: 2.0,
                                                          ),
                                                          boxShadow: [
                                                            BoxShadow(
                                                              color: Colors
                                                                  .black
                                                                  .withValues(
                                                                alpha: isDark
                                                                    ? 0.36
                                                                    : 0.12,
                                                              ),
                                                              blurRadius: 5,
                                                              offset:
                                                                  const Offset(
                                                                0,
                                                                2,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                        child: Text(
                                                          '#${index + 1}',
                                                          style: TextStyle(
                                                            color: badgeFg,
                                                            fontSize: 10,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                            fontFeatures: VyraTheme
                                                                .tabularFigures,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              VyraFadingText(
                                                entry.summary.name,
                                                useShaderFade: true,
                                                style: TextStyle(
                                                  color: tokens.textPrimary,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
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
              ),

            // Action Controls Row: 38×38 Sort | 38×38 Locate | 40px 3-Mode View Switcher
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Row(
                  children: [
                    VyraPressScale(
                      pressedScale: 0.90,
                      onTap: () => _openSortPopup(context),
                      child: Container(
                        key: _sortBtnKey,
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
                        if (activeArtist == null || activeArtist.isEmpty) {
                          ref
                              .read(vyraToastProvider.notifier)
                              .show('Nothing is playing');
                          return;
                        }
                        final idx = sorted.indexWhere(
                          (a) =>
                              a.summary.name.toLowerCase() ==
                              activeArtist.toLowerCase(),
                        );
                        if (idx < 0) {
                          ref
                              .read(vyraToastProvider.notifier)
                              .show('Nothing is playing');
                          return;
                        }
                        setState(() => _highlightedArtist = activeArtist);
                        final rowOffset = switch (viewMode) {
                          VyraViewMode.grid3 => (idx ~/ 3) * 165.0,
                          VyraViewMode.grid2 => (idx ~/ 2) * 225.0,
                          VyraViewMode.list => idx * 64.0,
                        };
                        _scrollController.animateTo(
                          (160.0 + rowOffset).clamp(
                            0.0,
                            _scrollController.position.maxScrollExtent,
                          ),
                          duration: const Duration(milliseconds: 360),
                          curve: Curves.easeOutCubic,
                        );
                        Future.delayed(const Duration(seconds: 2), () {
                          if (mounted) {
                            setState(() => _highlightedArtist = null);
                          }
                        });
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
                    const Spacer(),
                    VyraViewModeSwitcher(
                      mode: viewMode,
                      onChanged: (m) => ref
                          .read(vyraViewPrefsProvider.notifier)
                          .setArtistsViewMode(m),
                    ),
                  ],
                ),
              ),
            ),

            // Smooth 220ms AnimatedSwitcher across 3 view modes
            if (sorted.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Text(
                    'No artists found.',
                    style: TextStyle(color: tokens.textMuted, fontSize: 15),
                  ),
                ),
              )
            else
              SliverToBoxAdapter(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: KeyedSubtree(
                    key: ValueKey('artists_mode_${viewMode.name}'),
                    child: switch (viewMode) {
                      VyraViewMode.grid2 => _ArtistsCircularGrid(
                          artists: sorted,
                          cols: 2,
                          customizations: customizations,
                          highlightedArtist: _highlightedArtist,
                          onOpenArtist: widget.onOpenArtist,
                        ),
                      VyraViewMode.grid3 => _ArtistsCircularGrid(
                          artists: sorted,
                          cols: 3,
                          customizations: customizations,
                          highlightedArtist: _highlightedArtist,
                          onOpenArtist: widget.onOpenArtist,
                        ),
                      VyraViewMode.list => _ArtistsList(
                          artists: sorted,
                          customizations: customizations,
                          onOpenArtist: widget.onOpenArtist,
                        ),
                    },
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
        // Scroll-adaptive 42×42 frosted circular < Back pill when pushed from Library
        if (widget.showBackButton)
          Positioned(
            top: topPad + 10,
            left: 16,
            child: ValueListenableBuilder<bool>(
              valueListenable: _isScrolledNotifier,
              builder: (_, scrolled, _) => VyraPressScale(
                pressedScale: 0.90,
                onTap: () {
                  bridge.triggerHaptic(type: 'click', enabled: haptics);
                  Navigator.maybePop(context);
                },
                child: AnimatedContainer(
                  key: const ValueKey('artists_back_pill'),
                  duration: const Duration(milliseconds: 200),
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: scrolled
                        ? (isDark
                            ? const Color(0xFF1E1E24).withValues(alpha: 0.94)
                            : Colors.white.withValues(alpha: 0.94))
                        : Colors.transparent,
                    border: scrolled
                        ? Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.14)
                                : Colors.black.withValues(alpha: 0.08),
                            width: 0.7,
                          )
                        : null,
                    boxShadow: scrolled
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.34 : 0.10,
                              ),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    Icons.chevron_left_rounded,
                    size: 28,
                    color: isDark
                        ? const Color(0xFFF2F2F5)
                        : const Color(0xFF1A1A1E),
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

class _ArtistPortraitCircle extends StatelessWidget {
  const _ArtistPortraitCircle({
    required this.size,
    required this.entry,
    this.customPicturePath,
  });

  final double size;
  final ArtistListEntry entry;
  final String? customPicturePath;

  @override
  Widget build(BuildContext context) {
    final pic = customPicturePath;
    if (pic != null && pic.isNotEmpty) {
      final file = File(pic);
      if (file.existsSync()) {
        return ClipOval(
          child: Image.file(
            file,
            width: size,
            height: size,
            fit: BoxFit.cover,
            alignment: const Alignment(0.0, -0.35),
            errorBuilder: (_, _, _) => VyraArtistAvatar(
              size: size,
              albumId: entry.representativeAlbumId,
              contentUri: entry.representativeContentUri,
              filePath: entry.representativeFilePath,
            ),
          ),
        );
      }
    }
    return VyraArtistAvatar(
      size: size,
      albumId: entry.representativeAlbumId,
      contentUri: entry.representativeContentUri,
      filePath: entry.representativeFilePath,
    );
  }
}

class _ArtistsCircularGrid extends StatelessWidget {
  const _ArtistsCircularGrid({
    required this.artists,
    required this.cols,
    required this.customizations,
    required this.highlightedArtist,
    required this.onOpenArtist,
  });

  final List<ArtistListEntry> artists;
  final int cols;
  final Map<String, dynamic> customizations;
  final String? highlightedArtist;
  final void Function(String artistName) onOpenArtist;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isCompact3 = cols == 3;
    final gap = isCompact3 ? 12.0 : 16.0;
    final textScale =
        MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5);

    return LayoutBuilder(
      builder: (context, constraints) {
        final innerW = constraints.maxWidth - 32.0;
        final tileW = (innerW - gap * (cols - 1)) / cols;
        final extent = tileW + (isCompact3 ? 34.0 : 54.0) * textScale;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: artists.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              crossAxisSpacing: gap,
              mainAxisSpacing: isCompact3 ? 16 : 20,
              mainAxisExtent: extent,
            ),
            itemBuilder: (context, index) {
              final entry = artists[index];
              final key = LibraryAggregator.normalize(entry.summary.name);
              final customPic = customizations[key]?.picturePath as String?;
              final highlighted = highlightedArtist?.toLowerCase() ==
                  entry.summary.name.toLowerCase();
              return VyraPressScale(
                pressedScale: 0.96,
                onTap: () => onOpenArtist(entry.summary.name),
                child: Column(
                  children: [
                    Container(
                      padding: highlighted
                          ? const EdgeInsets.all(3)
                          : EdgeInsets.zero,
                      decoration: highlighted
                          ? BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: tokens.accent,
                                width: 1.5,
                              ),
                            )
                          : null,
                      child: _ArtistPortraitCircle(
                        size: tileW - (highlighted ? 6 : 0),
                        entry: entry,
                        customPicturePath: customPic,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      entry.summary.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontSize: isCompact3 ? 12 : 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (!isCompact3) ...[
                      const SizedBox(height: 2),
                      Text(
                        entry.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: tokens.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _ArtistsList extends StatelessWidget {
  const _ArtistsList({
    required this.artists,
    required this.customizations,
    required this.onOpenArtist,
  });

  final List<ArtistListEntry> artists;
  final Map<String, dynamic> customizations;
  final void Function(String artistName) onOpenArtist;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    return Column(
      children: [
        for (final entry in artists)
          InkWell(
            onTap: () => onOpenArtist(entry.summary.name),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  _ArtistPortraitCircle(
                    size: 48,
                    entry: entry,
                    customPicturePath: customizations[
                            LibraryAggregator.normalize(entry.summary.name)]
                        ?.picturePath as String?,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        VyraFadingText(
                          entry.summary.name,
                          style: TextStyle(
                            color: tokens.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          entry.subtitle,
                          style: TextStyle(
                            color: tokens.textMuted,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _TopArtistsSparklePainter extends CustomPainter {
  const _TopArtistsSparklePainter({required this.isDark});

  final bool isDark;

  void _drawSparkle(Canvas canvas, Offset center, double r, Paint paint) {
    final path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - r)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.14)
          : Colors.black.withValues(alpha: 0.12);
    final origin = Offset(size.width - 14, 14);
    canvas.drawCircle(origin, 26, arcPaint);
    canvas.drawCircle(origin, 48, arcPaint);
    canvas.drawCircle(origin, 72, arcPaint);

    final sparklePaint = Paint()
      ..style = PaintingStyle.fill
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.26)
          : Colors.black.withValues(alpha: 0.22);
    _drawSparkle(canvas, Offset(size.width - 30, 24), 12, sparklePaint);
    _drawSparkle(canvas, Offset(size.width - 66, 20), 7.5, sparklePaint);
    _drawSparkle(canvas, Offset(size.width - 18, 54), 6.5, sparklePaint);
    _drawSparkle(canvas, Offset(size.width - 96, 36), 6, sparklePaint);
  }

  @override
  bool shouldRepaint(covariant _TopArtistsSparklePainter old) =>
      old.isDark != isDark;
}

class _ArtistsSortPopup extends StatefulWidget {
  const _ArtistsSortPopup({
    required this.anchorTop,
    required this.current,
    required this.ascending,
    required this.onSelect,
  });

  final double anchorTop;
  final _ArtistSortOption current;
  final bool ascending;
  final ValueChanged<_ArtistSortOption> onSelect;

  @override
  State<_ArtistsSortPopup> createState() => _ArtistsSortPopupState();
}

class _ArtistsSortPopupState extends State<_ArtistsSortPopup>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spring;

  @override
  void initState() {
    super.initState();
    _spring = AnimationController.unbounded(vsync: this, value: 0.0);
    _spring.animateWith(
      SpringSimulation(
        SpringDescription.withDampingRatio(
          mass: 1.0,
          stiffness: 420.0,
          ratio: 0.82,
        ),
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
    final topPad = MediaQuery.paddingOf(context).top;
    final screenH = MediaQuery.sizeOf(context).height;
    final clampedTop = widget.anchorTop.clamp(topPad + 12, screenH - 160);

    return Stack(
      children: [
        Positioned(
          left: 16,
          top: clampedTop,
          child: AnimatedBuilder(
            animation: _spring,
            builder: (_, child) {
              final t = _spring.value;
              final scale = 0.78 + 0.22 * t;
              return Opacity(
                opacity: t.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: scale.clamp(0.7, 1.08),
                  alignment: Alignment.topLeft,
                  child: child,
                ),
              );
            },
            child: Material(
              type: MaterialType.transparency,
              child: Container(
                width: 228,
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1E24) : Colors.white,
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
                        alpha: isDark ? 0.52 : 0.16,
                      ),
                      blurRadius: 28,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < _ArtistSortOption.values.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 0.5,
                          thickness: 0.5,
                          indent: 12,
                          endIndent: 12,
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : Colors.black.withValues(alpha: 0.06),
                        ),
                      Builder(
                        builder: (context) {
                          final opt = _ArtistSortOption.values[i];
                          final selected = opt == widget.current;
                          return InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              widget.onSelect(opt);
                              Navigator.pop(context);
                            },
                            child: Container(
                              height: 46,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              decoration: selected
                                  ? BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF2A2A32)
                                          : const Color(0xFFF2F2F7),
                                      borderRadius: BorderRadius.circular(14),
                                    )
                                  : null,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      opt.label,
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
                                  Icon(
                                    opt == _ArtistSortOption.artist
                                        ? Icons.sort_by_alpha_rounded
                                        : Icons.format_list_bulleted_rounded,
                                    size: 19,
                                    color: selected
                                        ? tokens.textPrimary
                                        : tokens.textMuted,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
