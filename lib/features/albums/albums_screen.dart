import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/vyra_artwork_image.dart';
import '../../ui/components/vyra_dividers.dart';
import '../../ui/components/vyra_fading_text.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/components/vyra_view_mode_switcher.dart';
import '../../ui/theme/vyra_theme.dart';

/// Exact 5 sort options for Albums tab.
enum _AlbumSort {
  name('Name'),
  artist('Artist'),
  dateAdded('Date Added'),
  year('Year'),
  newest('Newest');

  const _AlbumSort(this.label);
  final String label;
}

class AlbumsScreen extends ConsumerStatefulWidget {
  const AlbumsScreen({
    super.key,
    required this.scrollToTopTrigger,
    required this.onScrolledChanged,
    required this.onCompactChanged,
    required this.onOpenAlbum,
    this.showBackButton = true,
  });

  final int scrollToTopTrigger;
  final ValueChanged<bool> onScrolledChanged;
  final ValueChanged<bool> onCompactChanged;
  final void Function(String albumId) onOpenAlbum;
  final bool showBackButton;

  @override
  ConsumerState<AlbumsScreen> createState() => _AlbumsScreenState();
}

class _AlbumsScreenState extends ConsumerState<AlbumsScreen>
    with AutomaticKeepAliveClientMixin {
  final _scrollController = ScrollController();
  final _sortBtnKey = GlobalKey();
  final _isScrolledNotifier = ValueNotifier<bool>(false);
  double _lastOffset = 0;

  _AlbumSort _sort = _AlbumSort.name;
  bool _asc = true;
  bool _isScrolled = false;
  String? _highlightedAlbumId;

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
  void didUpdateWidget(covariant AlbumsScreen oldWidget) {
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

  int _maxDateAdded(Album a) => a.tracks.isEmpty
      ? 0
      : a.tracks.map((t) => t.dateAdded).reduce((x, y) => x > y ? x : y);

  List<Album> _sortAlbums(List<Album> albums) {
    final list = List<Album>.of(albums);
    list.sort((a, b) => switch (_sort) {
          _AlbumSort.name =>
            a.title.toLowerCase().compareTo(b.title.toLowerCase()),
          _AlbumSort.artist =>
            a.artist.toLowerCase().compareTo(b.artist.toLowerCase()),
          _AlbumSort.dateAdded => _maxDateAdded(b).compareTo(_maxDateAdded(a)),
          _AlbumSort.year => (int.tryParse(b.releaseYear) ?? 0)
              .compareTo(int.tryParse(a.releaseYear) ?? 0),
          _AlbumSort.newest => () {
              final yc = (int.tryParse(b.releaseYear) ?? 0)
                  .compareTo(int.tryParse(a.releaseYear) ?? 0);
              if (yc != 0) return yc;
              return _maxDateAdded(b).compareTo(_maxDateAdded(a));
            }(),
        });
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
        : topPad + 190.0;

    await showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Dismiss sort menu',
      barrierColor: const Color.fromRGBO(0, 0, 0, 0.34),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (ctx, _, _) => _AlbumsSortPopup(
        anchorTop: anchorBottom + 8,
        current: _sort,
        ascending: _asc,
        onSelect: (opt) {
          setState(() {
            if (_sort == opt) {
              _asc = !_asc;
            } else {
              _sort = opt;
              _asc = opt == _AlbumSort.name || opt == _AlbumSort.artist;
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
    final albums = ref.watch(aggregatedLibraryProvider.select((l) => l.albums));
    final sorted = _sortAlbums(albums);
    final viewMode = ref.watch(
      vyraViewPrefsProvider.select((p) => p.albumsViewMode),
    );
    final activeAlbumId = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.currentSong?.albumId),
    );
    final topAlbum = albums.isNotEmpty
        ? (List<Album>.of(albums)
              ..sort((a, b) {
                final bp = b.tracks.fold<int>(0, (s, t) => s + t.playCount);
                final ap = a.tracks.fold<int>(0, (s, t) => s + t.playCount);
                return bp.compareTo(ap);
              }))
            .first
        : null;
    final topPad = MediaQuery.paddingOf(context).top;
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;
    final isDark = tokens.isDark;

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
            // Header ("Albums" 30px ExtraBold + right disc icon+count, below gear lane)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, topPad + 54, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Albums',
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
                          Icons.album_outlined,
                          size: 16,
                          color: tokens.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${albums.length}',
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

            // TOP ALBUM spotlight banner (artwork-tinted pastel gradient + sheen)
            if (topAlbum != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: _TopAlbumSpotlightCard(
                    album: topAlbum,
                    onTap: () => widget.onOpenAlbum(topAlbum.id),
                  ),
                ),
              ),

            // Action Controls Row: 38×38 Sort | 38×38 Locate | 40px 3-Mode View Switcher
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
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
                          color: tokens.isDark
                              ? const Color(0xFF1E1E24)
                              : Colors.white,
                          border: Border.all(
                            color: tokens.isDark
                                ? Colors.white.withValues(alpha: 0.10)
                                : Colors.black.withValues(alpha: 0.06),
                            width: 0.6,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: tokens.isDark ? 0.34 : 0.08,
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
                        if (activeAlbumId == null || activeAlbumId.isEmpty) {
                          ref
                              .read(vyraToastProvider.notifier)
                              .show('Nothing is playing');
                          return;
                        }
                        final idx =
                            sorted.indexWhere((a) => a.id == activeAlbumId);
                        if (idx < 0) {
                          ref
                              .read(vyraToastProvider.notifier)
                              .show('Nothing is playing');
                          return;
                        }
                        setState(() => _highlightedAlbumId = activeAlbumId);
                        final rowOffset = switch (viewMode) {
                          VyraViewMode.grid3 => (idx ~/ 3) * 165.0,
                          VyraViewMode.grid2 => (idx ~/ 2) * 225.0,
                          VyraViewMode.list => idx * 66.0,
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
                            setState(() => _highlightedAlbumId = null);
                          }
                        });
                      },
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: tokens.isDark
                              ? const Color(0xFF1E1E24)
                              : Colors.white,
                          border: Border.all(
                            color: tokens.isDark
                                ? Colors.white.withValues(alpha: 0.10)
                                : Colors.black.withValues(alpha: 0.06),
                            width: 0.6,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: tokens.isDark ? 0.34 : 0.08,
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
                          .setAlbumsViewMode(m),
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
                    'No albums found.',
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
                    key: ValueKey('albums_mode_${viewMode.name}'),
                    child: switch (viewMode) {
                      VyraViewMode.grid2 => _AlbumsGrid(
                          albums: sorted,
                          cols: 2,
                          highlightedAlbumId: _highlightedAlbumId,
                          onOpenAlbum: widget.onOpenAlbum,
                        ),
                      VyraViewMode.grid3 => _AlbumsGrid(
                          albums: sorted,
                          cols: 3,
                          highlightedAlbumId: _highlightedAlbumId,
                          onOpenAlbum: widget.onOpenAlbum,
                        ),
                      VyraViewMode.list => _AlbumsList(
                          albums: sorted,
                          highlightedAlbumId: _highlightedAlbumId,
                          onOpenAlbum: widget.onOpenAlbum,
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
                  key: const ValueKey('albums_back_pill'),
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

class _TopAlbumSpotlightCard extends ConsumerWidget {
  const _TopAlbumSpotlightCard({
    required this.album,
    required this.onTap,
  });

  final Album album;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final first = album.tracks.firstOrNull;
    final palette = first != null
        ? ref
            .watch(
              vyraPaletteProvider(
                ArtworkRequest(
                  songId: first.id,
                  albumId: album.id,
                  albumName: album.title,
                  sizePx: 64,
                  contentUri: first.contentUri,
                  filePath: first.filePath,
                  fileSize: first.sizeBytes,
                  dateModified: first.dateModified,
                  isAlbumEntity: true,
                ),
              ),
            )
            .value
        : null;
    final seed = palette != null ? Color(palette.primaryArgb) : null;
    final Color bgStart;
    final Color bgEnd;
    final Color mutedInk;
    final Color shadowTint;

    if (seed != null) {
      final hsl = HSLColor.fromColor(seed);
      final isMono = hsl.saturation < 0.10;
      if (isDark) {
        bgStart = HSLColor.fromAHSL(
          1.0,
          hsl.hue,
          isMono ? 0.08 : 0.34,
          0.22,
        ).toColor();
        bgEnd = HSLColor.fromAHSL(
          1.0,
          (hsl.hue + 14) % 360,
          isMono ? 0.06 : 0.30,
          0.14,
        ).toColor();
        mutedInk = Colors.white.withValues(alpha: 0.78);
        shadowTint = Colors.black;
      } else {
        bgStart = HSLColor.fromAHSL(
          1.0,
          hsl.hue,
          isMono ? 0.06 : 0.56,
          0.93,
        ).toColor();
        bgEnd = HSLColor.fromAHSL(
          1.0,
          (hsl.hue + 16) % 360,
          isMono ? 0.10 : 0.62,
          isMono ? 0.85 : 0.82,
        ).toColor();
        mutedInk = HSLColor.fromAHSL(
          1.0,
          hsl.hue,
          isMono ? 0.08 : 0.46,
          0.26,
        ).toColor();
        shadowTint = bgEnd;
      }
    } else {
      bgStart = isDark ? const Color(0xFF1A2520) : const Color(0xFFDFF6CE);
      bgEnd = isDark ? const Color(0xFF131918) : const Color(0xFFA4EAA8);
      mutedInk = isDark ? Colors.white70 : const Color(0xFF2D5B34);
      shadowTint = isDark ? Colors.black : const Color(0xFF6BC978);
    }
    final plays = album.tracks.fold<int>(0, (s, t) => s + t.playCount);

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
            colors: [bgStart, bgEnd],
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
              // Subtle diagonal specular sheen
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
                    painter: _TopAlbumPatternPainter(
                      ink: mutedInk,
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
                            color: Colors.black.withValues(
                              alpha: isDark ? 0.40 : 0.18,
                            ),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: VyraArtworkImage(
                        songId: first?.id ?? '',
                        albumId: album.id,
                        albumName: album.title,
                        contentUri: first?.contentUri ?? '',
                        filePath: first?.filePath ?? '',
                        fileSize: first?.sizeBytes ?? 0,
                        dateModified: first?.dateModified ?? 0,
                        isAlbumEntity: true,
                        sizePx: 220,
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
                          // TOP-RIGHT anchored plays pill on same line as "TOP ALBUM"!
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'TOP ALBUM',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: mutedInk,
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
                                      '$plays plays',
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
                          // FULL unobstructed width for Title & Artist!
                          VyraFadingText(
                            album.title,
                            useShaderFade: true,
                            style: TextStyle(
                              color: tokens.textPrimary,
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                          VyraFadingText(
                            album.artist,
                            useShaderFade: true,
                            style: TextStyle(
                              color: mutedInk,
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

class _TopAlbumPatternPainter extends CustomPainter {
  const _TopAlbumPatternPainter({required this.ink, required this.isDark});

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

    final noteColor = ink.withValues(alpha: isDark ? 0.16 : 0.15);
    _drawNoteGlyph(canvas, '♫', Offset(w - 28, h - 18), 22, -0.22, noteColor);
    _drawNoteGlyph(canvas, '♪', Offset(w - 64, h - 22), 16, 0.24, noteColor);
    _drawNoteGlyph(canvas, '♪', Offset(w - 44, h - 42), 13, -0.35, noteColor);
    _drawNoteGlyph(canvas, '♫', Offset(w - 94, h - 16), 14, 0.14, noteColor);
  }

  @override
  bool shouldRepaint(covariant _TopAlbumPatternPainter old) =>
      old.ink != ink || old.isDark != isDark;
}

class _AlbumsGrid extends StatelessWidget {
  const _AlbumsGrid({
    required this.albums,
    required this.cols,
    required this.highlightedAlbumId,
    required this.onOpenAlbum,
  });

  final List<Album> albums;
  final int cols;
  final String? highlightedAlbumId;
  final void Function(String albumId) onOpenAlbum;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isCompact3 = cols == 3;
    final gap = isCompact3 ? 10.0 : 14.0;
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
            itemCount: albums.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              crossAxisSpacing: gap,
              mainAxisSpacing: isCompact3 ? 14 : 18,
              mainAxisExtent: extent,
            ),
            itemBuilder: (context, index) {
              final album = albums[index];
              final highlighted = highlightedAlbumId == album.id;
              final first = album.tracks.firstOrNull;
              return VyraPressScale(
                pressedScale: 0.96,
                onTap: () => onOpenAlbum(album.id),
                child: Container(
                  decoration: highlighted
                      ? BoxDecoration(
                          borderRadius:
                              BorderRadius.circular(isCompact3 ? 14 : 18),
                          border: Border.all(
                            color: tokens.accent,
                            width: 1.5,
                          ),
                        )
                      : null,
                  child: Column(
                    crossAxisAlignment: isCompact3
                        ? CrossAxisAlignment.center
                        : CrossAxisAlignment.start,
                    children: [
                      AspectRatio(
                        aspectRatio: 1,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius:
                                BorderRadius.circular(isCompact3 ? 12 : 16),
                            boxShadow: isCompact3
                                ? null
                                : [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: tokens.isDark ? 0.34 : 0.10,
                                      ),
                                      blurRadius: 12,
                                      offset: const Offset(0, 5),
                                    ),
                                  ],
                          ),
                          child: VyraArtworkImage(
                            songId: first?.id ?? '',
                            albumId: album.id,
                            albumName: album.title,
                            contentUri: first?.contentUri ?? '',
                            filePath: first?.filePath ?? '',
                            fileSize: first?.sizeBytes ?? 0,
                            dateModified: first?.dateModified ?? 0,
                            isAlbumEntity: true,
                            sizePx: isCompact3 ? 280 : 420,
                            borderRadius:
                                BorderRadius.circular(isCompact3 ? 12 : 16),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (isCompact3)
                        // 3×3 Compact Grid: centered single-line title ONLY (NO artist!)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Text(
                            album.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: tokens.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      else ...[
                        VyraFadingText(
                          album.title,
                          style: TextStyle(
                            color: tokens.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 1),
                        VyraFadingText(
                          album.artist,
                          style: TextStyle(
                            color: tokens.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _AlbumsList extends StatelessWidget {
  const _AlbumsList({
    required this.albums,
    required this.highlightedAlbumId,
    required this.onOpenAlbum,
  });

  final List<Album> albums;
  final String? highlightedAlbumId;
  final void Function(String albumId) onOpenAlbum;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    return Column(
      children: [
        for (var i = 0; i < albums.length; i++) ...[
          if (i > 0) const VyraInsetDivider(startIndent: 76, endIndent: 16),
          Builder(
            builder: (context) {
              final album = albums[i];
              final first = album.tracks.firstOrNull;
              final highlighted = highlightedAlbumId == album.id;
              return InkWell(
                onTap: () => onOpenAlbum(album.id),
                child: Container(
                  color: highlighted
                      ? tokens.accent.withValues(alpha: 0.08)
                      : Colors.transparent,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      VyraArtworkImage(
                        songId: first?.id ?? '',
                        albumId: album.id,
                        albumName: album.title,
                        contentUri: first?.contentUri ?? '',
                        filePath: first?.filePath ?? '',
                        fileSize: first?.sizeBytes ?? 0,
                        dateModified: first?.dateModified ?? 0,
                        isAlbumEntity: true,
                        sizePx: 160,
                        width: 48,
                        height: 48,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            VyraFadingText(
                              album.title,
                              style: TextStyle(
                                color: tokens.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 1),
                            VyraFadingText(
                              album.artist,
                              style: TextStyle(
                                color: tokens.textMuted,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}

class _AlbumsSortPopup extends StatefulWidget {
  const _AlbumsSortPopup({
    required this.anchorTop,
    required this.current,
    required this.ascending,
    required this.onSelect,
  });

  final double anchorTop;
  final _AlbumSort current;
  final bool ascending;
  final ValueChanged<_AlbumSort> onSelect;

  @override
  State<_AlbumsSortPopup> createState() => _AlbumsSortPopupState();
}

class _AlbumsSortPopupState extends State<_AlbumsSortPopup>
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

  IconData _iconFor(_AlbumSort opt) => switch (opt) {
        _AlbumSort.name => Icons.sort_by_alpha_rounded,
        _AlbumSort.artist => Icons.account_circle_outlined,
        _AlbumSort.dateAdded => Icons.calendar_today_outlined,
        _AlbumSort.year => Icons.calendar_month_outlined,
        _AlbumSort.newest => Icons.new_releases_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final topPad = MediaQuery.paddingOf(context).top;
    final screenH = MediaQuery.sizeOf(context).height;
    final clampedTop = widget.anchorTop.clamp(topPad + 12, screenH - 280);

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
                width: 248,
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
                    for (var i = 0; i < _AlbumSort.values.length; i++) ...[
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
                          final opt = _AlbumSort.values[i];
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
                                    _iconFor(opt),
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
