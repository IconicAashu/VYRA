import 'package:flutter/physics.dart';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/vyra_artwork_image.dart';
import '../../ui/components/vyra_fading_text.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/theme/vyra_theme.dart';
import '../root/pinned_settings_gear.dart';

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
    final activeAlbumId = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.currentSong?.albumId),
    );
    final customCovers = ref.watch(albumCustomCoversProvider);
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
          physics: vyraScrollPhysics,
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

            // Rounded & Bold Action Controls (Locked to 3-col grid — NO view switcher!)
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
                        height: 41,
                        padding: const EdgeInsets.symmetric(horizontal: 17),
                        decoration: BoxDecoration(
                          color: tokens.isDark
                              ? const Color(0xFF1C1C1E)
                              : const Color(0xFFFFFFFF),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: tokens.isDark
                                ? const Color(0x28FFFFFF)
                                : const Color(0x14000000),
                            width: tokens.isDark ? 0.8 : 0.6,
                          ),
                          boxShadow: tokens.isDark
                              ? null
                              : const [
                                  BoxShadow(
                                    color: Color(0x0D000000),
                                    blurRadius: 10,
                                    offset: Offset(0, 3),
                                  ),
                                ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.sort_rounded,
                              size: 19,
                              color: tokens.isDark
                                  ? const Color(0xFFFFFFFF)
                                  : const Color(0xFF000000),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              _sort.label,
                              style: TextStyle(
                                color: tokens.isDark
                                    ? const Color(0xFFFFFFFF)
                                    : const Color(0xFF000000),
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    VyraPressScale(
                      pressedScale: 0.90,
                      onTap: () {
                        bridge.triggerHaptic(type: 'click', enabled: haptics);
                        setState(() => _asc = !_asc);
                      },
                      child: Container(
                        width: 41,
                        height: 41,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: tokens.isDark
                              ? const Color(0xFF1C1C1E)
                              : const Color(0xFFFFFFFF),
                          border: Border.all(
                            color: tokens.isDark
                                ? const Color(0x28FFFFFF)
                                : const Color(0x14000000),
                            width: tokens.isDark ? 0.8 : 0.6,
                          ),
                          boxShadow: tokens.isDark
                              ? null
                              : const [
                                  BoxShadow(
                                    color: Color(0x0D000000),
                                    blurRadius: 10,
                                    offset: Offset(0, 3),
                                  ),
                                ],
                        ),
                        child: Center(
                          child: Icon(
                            _asc
                                ? Icons.arrow_upward_rounded
                                : Icons.arrow_downward_rounded,
                            size: 20,
                            weight: 700,
                            color: tokens.isDark
                                ? const Color(0xFFFFFFFF)
                                : const Color(0xFF000000),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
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
                        final rowOffset = (idx ~/ 3) * 165.0;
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
                        width: 41,
                        height: 41,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: tokens.isDark
                              ? const Color(0xFF1C1C1E)
                              : const Color(0xFFFFFFFF),
                          border: Border.all(
                            color: tokens.isDark
                                ? const Color(0x28FFFFFF)
                                : const Color(0x14000000),
                            width: tokens.isDark ? 0.8 : 0.6,
                          ),
                          boxShadow: tokens.isDark
                              ? null
                              : const [
                                  BoxShadow(
                                    color: Color(0x0D000000),
                                    blurRadius: 10,
                                    offset: Offset(0, 3),
                                  ),
                                ],
                        ),
                        child: Center(
                          child: Icon(
                            Icons.near_me_rounded,
                            size: 19,
                            color: tokens.isDark
                                ? const Color(0xFFFFFFFF)
                                : const Color(0xFF000000),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Permanently locked 3-column grid view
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
                child: _AlbumsGrid(
                  albums: sorted,
                  cols: 3,
                  highlightedAlbumId: _highlightedAlbumId,
                  customCovers: customCovers,
                  onOpenAlbum: widget.onOpenAlbum,
                ),
              ),

            SliverToBoxAdapter(
              child: SizedBox(
                height: MediaQuery.paddingOf(context).bottom +
                    VyraTabLayout.scrollBottomClearance,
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

class _AlbumsGrid extends StatelessWidget {
  const _AlbumsGrid({
    required this.albums,
    required this.cols,
    required this.highlightedAlbumId,
    required this.customCovers,
    required this.onOpenAlbum,
  });

  final List<Album> albums;
  final int cols;
  final String? highlightedAlbumId;
  final Map<String, String> customCovers;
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
                          child: () {
                            final cp = customCovers[album.id];
                            final hasCustom = cp != null &&
                                cp.isNotEmpty &&
                                File(cp).existsSync();
                            if (hasCustom) {
                              return ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  isCompact3 ? 12 : 16,
                                ),
                                child: Image.file(
                                  File(cp),
                                  key: ValueKey('album_grid_custom_$cp'),
                                  fit: BoxFit.cover,
                                  alignment: Alignment.center,
                                  cacheWidth: isCompact3 ? 280 : 420,
                                  errorBuilder: (_, _, _) => VyraArtworkImage(
                                    songId: first?.id ?? '',
                                    albumId: album.id,
                                    albumName: album.title,
                                    contentUri: first?.contentUri ?? '',
                                    filePath: first?.filePath ?? '',
                                    fileSize: first?.sizeBytes ?? 0,
                                    dateModified: first?.dateModified ?? 0,
                                    isAlbumEntity: true,
                                    sizePx: isCompact3 ? 280 : 420,
                                    borderRadius: BorderRadius.circular(
                                      isCompact3 ? 12 : 16,
                                    ),
                                  ),
                                ),
                              );
                            }
                            return VyraArtworkImage(
                              songId: first?.id ?? '',
                              albumId: album.id,
                              albumName: album.title,
                              contentUri: first?.contentUri ?? '',
                              filePath: first?.filePath ?? '',
                              fileSize: first?.sizeBytes ?? 0,
                              dateModified: first?.dateModified ?? 0,
                              isAlbumEntity: true,
                              sizePx: isCompact3 ? 280 : 420,
                              borderRadius: BorderRadius.circular(
                                isCompact3 ? 12 : 16,
                              ),
                            );
                          }(),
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
