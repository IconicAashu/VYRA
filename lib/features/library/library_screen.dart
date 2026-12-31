import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/library_aggregator.dart';
import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/vyra_artist_avatar.dart';
import '../../ui/components/vyra_artwork_image.dart';
import '../../ui/components/vyra_fading_text.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/theme/vyra_motion.dart';
import '../../ui/theme/vyra_theme.dart';
import '../albums/albums_screen.dart';
import '../artists/artists_screen.dart';
import '../home/home_detail_screens.dart';
import '../home/playlist_detail_screen.dart';
import '../root/pinned_settings_gear.dart';
import 'history_screen.dart';
import '../../widgets/vyra_ios_menu.dart';

enum _PlaylistSortMode {
  dateCreated('Date Created'),
  name('Name'),
  trackCount('Track Count');

  const _PlaylistSortMode(this.label);
  final String label;
}

/// Dedicated `Library` tab uniting:
/// 1. Plush 2×2 category grid (`Albums`, `Artists`, `Folders`, `Genres`)
/// 2. Full-width `History` entry card opening `HistoryScreen`
/// 3. Exact 1:1 `My Playlists` section moved from Home (Sort popup + Grid/List + `+`)
/// 4. Exact 1:1 `On Your Phone` section moved from Home (Grid/List + `⋮`)
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({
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
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen>
    with AutomaticKeepAliveClientMixin {
  final _scrollController = ScrollController();
  final _sortButtonKey = GlobalKey();
  final _isScrolledNotifier = ValueNotifier<bool>(false);
  double _lastScrollOffset = 0;
  bool _isScrolled = false;

  _PlaylistSortMode _playlistSort = _PlaylistSortMode.dateCreated;
  bool _playlistSortAsc = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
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
  void didUpdateWidget(covariant LibraryScreen oldWidget) {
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

  List<Playlist> _sortedPlaylists(List<Playlist> raw) {
    final copy = List<Playlist>.of(raw);
    copy.sort((a, b) => switch (_playlistSort) {
          _PlaylistSortMode.dateCreated =>
            a.createdAtMs.compareTo(b.createdAtMs),
          _PlaylistSortMode.name =>
            a.title.toLowerCase().compareTo(b.title.toLowerCase()),
          _PlaylistSortMode.trackCount =>
            a.songs.length.compareTo(b.songs.length),
        });
    return _playlistSortAsc ? copy : copy.reversed.toList(growable: false);
  }

  void _showPlaylistSortPopup() {
    final box =
        _sortButtonKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    final anchorPos = box != null && overlay != null
        ? box.localToGlobal(Offset(0, box.size.height + 6), ancestor: overlay)
        : const Offset(16, 200);
    final screenW = MediaQuery.sizeOf(context).width;
    const popupW = 206.0;
    final left = (anchorPos.dx - popupW + 34).clamp(12.0, screenW - popupW - 12.0);
    final top = anchorPos.dy.clamp(60.0, MediaQuery.sizeOf(context).height - 200);

    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss sort menu',
      barrierColor: Colors.black.withValues(alpha: 0.30),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (ctx, anim, _) => Stack(
        children: [
          Positioned(
            left: left,
            top: top,
            child: _PlaylistSortPopupCard(
              width: popupW,
              currentMode: _playlistSort,
              ascending: _playlistSortAsc,
              onSelect: (mode) {
                Navigator.pop(ctx);
                setState(() {
                  if (_playlistSort == mode) {
                    _playlistSortAsc = !_playlistSortAsc;
                  } else {
                    _playlistSort = mode;
                    _playlistSortAsc = mode == _PlaylistSortMode.name;
                  }
                });
              },
            ),
          ),
        ],
      ),
      transitionBuilder: (ctx, anim, _, child) {
        final fade = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        final scale = Tween<double>(begin: 0.90, end: 1.0).animate(
          CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
        );
        return FadeTransition(
          opacity: fade,
          child: ScaleTransition(
            scale: scale,
            alignment: Alignment.topRight,
            child: child,
          ),
        );
      },
    );
  }

  void _openPlaylist(BuildContext context, String playlistId) {
    Navigator.push(
      context,
      vyraPushRoute<void>(
        PlaylistDetailScreen(
          playlistId: playlistId,
          onOpenAlbum: widget.onOpenAlbum,
          onOpenArtist: widget.onOpenArtist,
        ),
      ),
    );
  }

  Future<void> _pickPlaylistCover(Playlist playlist) async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final picked = await ref
        .read(vyraPlatformBridgeProvider)
        .pickImageFile(prefix: 'playlist_${playlist.id}_$ts');
    if (picked == null || picked.isEmpty) return;
    await ref
        .read(playlistsProvider.notifier)
        .updateCustomCover(playlist.id, picked);
    ref.read(vyraToastProvider.notifier).show('Playlist cover updated');
  }

  Future<void> _renamePlaylistDialog(Playlist playlist) async {
    final tokens = VyraTheme.of(context);
    final controller = TextEditingController(text: playlist.title);
    final nextName = await showDialog<String>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.isDark ? const Color(0xFF1F1F25) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('Rename playlist'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Playlist title'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (nextName != null && nextName.isNotEmpty && nextName != playlist.title) {
      await ref.read(playlistsProvider.notifier).rename(playlist.id, nextName);
      ref.read(vyraToastProvider.notifier).show('Playlist renamed');
    }
  }

  Future<void> _showPlaylistQuickMenu(Playlist playlist) async {
    final hasCustom = playlist.customCoverPath != null &&
        playlist.customCoverPath!.isNotEmpty;
    await showVyraIosMenuSheet<void>(
      context: context,
      header: VyraIosMenuHeader(
        artworkPath: hasCustom ? playlist.customCoverPath : null,
        song: hasCustom ? null : playlist.songs.firstOrNull,
        title: playlist.title,
        subtitle:
            '${playlist.songs.length} ${playlist.songs.length == 1 ? 'song' : 'songs'}',
        leadingIcon: Icons.queue_music_rounded,
      ),
      items: [
        VyraIosMenuItem(
          label: 'Change cover photo',
          icon: Icons.image_outlined,
          onTap: () => _pickPlaylistCover(playlist),
        ),
        if (hasCustom)
          VyraIosMenuItem(
            label: 'Remove custom cover',
            icon: Icons.hide_image_outlined,
            onTap: () async {
              await ref
                  .read(playlistsProvider.notifier)
                  .updateCustomCover(playlist.id, null);
              ref
                  .read(vyraToastProvider.notifier)
                  .show('Custom cover removed');
            },
          ),
        VyraIosMenuItem(
          label: 'Rename playlist',
          icon: Icons.edit_outlined,
          onTap: () => _renamePlaylistDialog(playlist),
        ),
      ],
      destructiveItems: [
        VyraIosMenuItem(
          label: 'Delete playlist',
          icon: Icons.delete_outline_rounded,
          isDestructive: true,
          onTap: () async {
            await ref.read(playlistsProvider.notifier).delete(playlist.id);
            ref.read(vyraToastProvider.notifier).show('Playlist deleted');
          },
        ),
      ],
    );
  }

  Future<void> _showCreatePlaylistDialog(BuildContext context) async {
    final controller = TextEditingController();
    final tokens = VyraTheme.of(context);
    final createdName = await showDialog<String>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.isDark ? const Color(0xFF1F1F25) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('New Playlist'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Playlist title'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (createdName != null && createdName.isNotEmpty) {
      await ref.read(playlistsProvider.notifier).createPlaylist(
            title: createdName,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final tokens = VyraTheme.of(context);
    final aggregated = ref.watch(aggregatedLibraryProvider);
    final viewPrefs = ref.watch(vyraViewPrefsProvider);
    final playlists = _sortedPlaylists(ref.watch(playlistsProvider));
    final playlistsGrid = viewPrefs.homePlaylistsGridMode;
    final historyCount = ref.watch(listeningHistoryProvider).value?.length ??
        ref.watch(recentSongIdsProvider).length;
    final favoritesCount = ref.watch(favoriteIdsProvider).length;
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final isDark = tokens.isDark;
    final albumCovers = aggregated.albums
        .where((a) => a.tracks.isNotEmpty)
        .take(2)
        .map((a) => a.tracks.first)
        .toList();
    final artistThumbs = aggregated.artists.take(3).toList();

    return Stack(
      children: [
        Scrollbar(
          controller: _scrollController,
          thickness: 3,
          radius: const Radius.circular(2),
          child: CustomScrollView(
            controller: _scrollController,
            scrollCacheExtent: const ScrollCacheExtent.pixels(700),
            physics: vyraScrollPhysics,
            slivers: [
              // 1. Clean Header ("Library") cleanly below pinned Settings gear lane
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    topPad + VyraTabLayout.tabHeaderTopOffset,
                    16,
                    16,
                  ),
                  child: Text(
                    'Library',
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                      height: 1.12,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ),

              // 2. Curated 2×2 Visual Bento Cards (Albums, Artists, Favorites, History)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _BentoLibraryCard(
                              key: const ValueKey('library_card_albums'),
                              title: 'Albums',
                              count: aggregated.albums.length,
                              backgroundColor: isDark
                                  ? const Color(0xFF221F1B)
                                  : const Color(0xFFF2ECE3),
                              countColor: tokens.textSecondary,
                              graphic: _AlbumsFannedStackGraphic(
                                songs: albumCovers,
                                isDark: isDark,
                              ),
                              onTap: () {
                                bridge.triggerHaptic(
                                  type: 'click',
                                  enabled: haptics,
                                );
                                Navigator.push(
                                  context,
                                  vyraPushRoute<void>(
                                    AlbumsScreen(
                                      scrollToTopTrigger: 0,
                                      onScrolledChanged: (_) {},
                                      onCompactChanged: (_) {},
                                      onOpenAlbum: widget.onOpenAlbum,
                                      showBackButton: true,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _BentoLibraryCard(
                              key: const ValueKey('library_card_artists'),
                              title: 'Artists',
                              count: aggregated.artists.length,
                              backgroundColor: isDark
                                  ? const Color(0xFF1B2028)
                                  : const Color(0xFFE7ECF3),
                              countColor: tokens.textSecondary,
                              graphic: _ArtistsOverlapGraphic(
                                artists: artistThumbs,
                                ringColor: isDark
                                    ? const Color(0xFF1B2028)
                                    : const Color(0xFFE7ECF3),
                              ),
                              onTap: () {
                                bridge.triggerHaptic(
                                  type: 'click',
                                  enabled: haptics,
                                );
                                Navigator.push(
                                  context,
                                  vyraPushRoute<void>(
                                    ArtistsScreen(
                                      scrollToTopTrigger: 0,
                                      onScrolledChanged: (_) {},
                                      onCompactChanged: (_) {},
                                      onOpenArtist: widget.onOpenArtist,
                                      showBackButton: true,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _BentoLibraryCard(
                              key: const ValueKey('library_card_favorites'),
                              title: 'Favorites',
                              count: favoritesCount,
                              backgroundColor: isDark
                                  ? const Color(0xFF251B1E)
                                  : const Color(0xFFF5E7EA),
                              countColor: tokens.microAccent,
                              graphic: Positioned(
                                right: -6,
                                bottom: -10,
                                child: Transform.rotate(
                                  angle: -0.12,
                                  child: Icon(
                                    Icons.favorite_outline_rounded,
                                    size: 74,
                                    color: tokens.microAccent.withValues(
                                      alpha: isDark ? 0.24 : 0.18,
                                    ),
                                  ),
                                ),
                              ),
                              onTap: () {
                                bridge.triggerHaptic(
                                  type: 'click',
                                  enabled: haptics,
                                );
                                Navigator.push(
                                  context,
                                  vyraPushRoute<void>(
                                    QuickAccessDetailScreen(
                                      title: 'Favorites',
                                      isFavorites: true,
                                      songsOverride: null,
                                      onOpenAlbum: widget.onOpenAlbum,
                                      onOpenArtist: widget.onOpenArtist,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _BentoLibraryCard(
                              key: const ValueKey('library_card_history'),
                              title: 'History',
                              count: historyCount,
                              backgroundColor: isDark
                                  ? const Color(0xFF221F1D)
                                  : const Color(0xFFEAE5DE),
                              countColor: tokens.textSecondary,
                              graphic: Positioned(
                                right: -14,
                                bottom: -14,
                                child: CustomPaint(
                                  size: const Size(82, 82),
                                  painter: _HistoryVinylMotifPainter(
                                    color: tokens.textPrimary.withValues(
                                      alpha: isDark ? 0.12 : 0.10,
                                    ),
                                  ),
                                ),
                              ),
                              onTap: () {
                                bridge.triggerHaptic(
                                  type: 'click',
                                  enabled: haptics,
                                );
                                Navigator.push(
                                  context,
                                  vyraPushRoute<void>(
                                    HistoryScreen(
                                      onOpenAlbum: widget.onOpenAlbum,
                                      onOpenArtist: widget.onOpenArtist,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 24)),

              // 3. Playlists Section (Balanced 2-column grid + dashed Create playlist slot)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Playlists',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.25,
                                color: tokens.textPrimary,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                          _SlidingSegmentedToggle(
                            isGrid: playlistsGrid,
                            onChanged: (v) => ref
                                .read(vyraViewPrefsProvider.notifier)
                                .setHomePlaylistsGridMode(v),
                          ),
                          const SizedBox(width: 6),
                          VyraPressScale(
                            pressedScale: 0.90,
                            onTap: _showPlaylistSortPopup,
                            child: Container(
                              key: _sortButtonKey,
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: tokens.elevatedSurface,
                              ),
                              child: Icon(
                                Icons.sort_rounded,
                                color: tokens.textPrimary,
                                size: 17,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          VyraPressScale(
                            pressedScale: 0.94,
                            onTap: () => _showCreatePlaylistDialog(context),
                            child: Container(
                              key: const ValueKey('lib_pl_new_btn'),
                              height: 34,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 13),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                color: tokens.isDark
                                    ? const Color(0xFFFF453A)
                                    : const Color(0xFFFF3B30),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.add_rounded,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                  SizedBox(width: 3),
                                  Text(
                                    'New',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          switchInCurve: Curves.easeOutCubic,
                          child: playlists.isEmpty
                              ? Padding(
                                  key: const ValueKey('lib_pl_empty'),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 28,
                                    horizontal: 16,
                                  ),
                                  child: Center(
                                    child: Text(
                                      'No playlists yet',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: tokens.textMuted,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        decoration: TextDecoration.none,
                                      ),
                                    ),
                                  ),
                                )
                              : playlistsGrid
                                  ? LayoutBuilder(
                                      key: const ValueKey('lib_pl_grid'),
                                      builder: (context, constraints) {
                                        final cardW =
                                            (constraints.maxWidth - 12) / 2;
                                        return Wrap(
                                          spacing: 12,
                                          runSpacing: 14,
                                          children: [
                                            ...playlists.map((pl) {
                                              return SizedBox(
                                                width: cardW,
                                                child: VyraPressScale(
                                                  onTap: () => _openPlaylist(
                                                    context,
                                                    pl.id,
                                                  ),
                                                  onLongPress: () =>
                                                      _showPlaylistQuickMenu(
                                                    pl,
                                                  ),
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      AspectRatio(
                                                        aspectRatio: 1,
                                                        child:
                                                            _PlaylistArtworkBox(
                                                          playlist: pl,
                                                          sizePx: 380,
                                                          borderRadius: 18,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 6),
                                                      VyraFadingText(
                                                        pl.title,
                                                        style: TextStyle(
                                                          color: tokens
                                                              .textPrimary,
                                                          fontSize: 14,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          decoration:
                                                              TextDecoration
                                                                  .none,
                                                        ),
                                                      ),
                                                      Text(
                                                        '${pl.songs.length} ${pl.songs.length == 1 ? 'song' : 'songs'}',
                                                        style: TextStyle(
                                                          color:
                                                              tokens.textMuted,
                                                          fontSize: 12,
                                                          decoration:
                                                              TextDecoration
                                                                  .none,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              );
                                            }),
                                          ],
                                        );
                                      },
                                    )
                                  : Column(
                                      key: const ValueKey('lib_pl_list'),
                                      children: playlists.map((pl) {
                                        return InkWell(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          onTap: () =>
                                              _openPlaylist(context, pl.id),
                                          onLongPress: () =>
                                              _showPlaylistQuickMenu(pl),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 7,
                                            ),
                                            child: Row(
                                              children: [
                                                SizedBox(
                                                  width: 48,
                                                  height: 48,
                                                  child: _PlaylistArtworkBox(
                                                    playlist: pl,
                                                    sizePx: 160,
                                                    borderRadius: 10,
                                                    emptyIconSize: 22,
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      VyraFadingText(
                                                        pl.title,
                                                        style: TextStyle(
                                                          color: tokens
                                                              .textPrimary,
                                                          fontSize: 15,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          decoration:
                                                              TextDecoration
                                                                  .none,
                                                        ),
                                                      ),
                                                      Text(
                                                        '${pl.songs.length} ${pl.songs.length == 1 ? 'song' : 'songs'}',
                                                        style: TextStyle(
                                                          color:
                                                              tokens.textMuted,
                                                          fontSize: 12.5,
                                                          decoration:
                                                              TextDecoration
                                                                  .none,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                IconButton(
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  icon: Icon(
                                                    Icons.more_vert_rounded,
                                                    size: 19,
                                                    color: tokens.textMuted,
                                                  ),
                                                  onPressed: () =>
                                                      _showPlaylistQuickMenu(
                                                    pl,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                        ),
                      ),
                    ],
                  ),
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

        // Slim bottom-edge transparent-to-canvas fade mask clearing merged dock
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
                    tokens.canvas.withValues(alpha: 0.0),
                    tokens.canvas.withValues(alpha: 0.85),
                    tokens.canvas,
                  ],
                  stops: const [0.0, 0.55, 1.0],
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
          height: topPad + 64,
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

class _PlaylistArtworkBox extends StatelessWidget {
  const _PlaylistArtworkBox({
    required this.playlist,
    required this.sizePx,
    required this.borderRadius,
    this.emptyIconSize = 36,
  });

  final Playlist playlist;
  final int sizePx;
  final double borderRadius;
  final double emptyIconSize;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final customPath = playlist.customCoverPath;
    if (customPath != null && customPath.isNotEmpty) {
      final file = File(customPath);
      if (file.existsSync()) {
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.08),
              width: 0.7,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(borderRadius),
            child: Image.file(
              file,
              key: ValueKey('pl_custom_cover_${playlist.id}_$customPath'),
              fit: BoxFit.cover,
              gaplessPlayback: true,
              cacheWidth: sizePx,
              errorBuilder: (_, _, _) => _SongsArtworkCollage(
                songs: playlist.songs,
                preferMosaic: sizePx >= 240,
                sizePx: sizePx,
                borderRadius: borderRadius,
                fallbackIcon: Icons.queue_music_rounded,
                fallbackIconSize: emptyIconSize,
              ),
            ),
          ),
        );
      }
    }
    return _SongsArtworkCollage(
      songs: playlist.songs,
      preferMosaic: sizePx >= 240,
      sizePx: sizePx,
      borderRadius: borderRadius,
      fallbackIcon: Icons.queue_music_rounded,
      fallbackIconSize: emptyIconSize,
    );
  }
}

/// Renders real song cover art cleanly:
/// - `>= 4` unique covers (or `>= 2` when [preferMosaic] is true): gapless `2×2` mosaic collage.
/// - `1` unique cover (or `2–3` in compact list mode): crisp single full-bleed `VyraArtworkImage`.
/// - `0` songs with artwork: soft rounded fallback box with [fallbackIcon].
class _SongsArtworkCollage extends StatelessWidget {
  const _SongsArtworkCollage({
    required this.songs,
    required this.preferMosaic,
    required this.sizePx,
    required this.borderRadius,
    this.fallbackIcon = Icons.music_note_rounded,
    this.fallbackIconSize = 24,
  });

  final List<Song> songs;
  final bool preferMosaic;
  final int sizePx;
  final double borderRadius;
  final IconData fallbackIcon;
  final double fallbackIconSize;

  List<Song> _uniqueArtworkSongs() {
    final seen = <String>{};
    final out = <Song>[];
    for (final s in songs) {
      final hasArt = s.albumId.isNotEmpty ||
          s.contentUri.isNotEmpty ||
          s.filePath.isNotEmpty;
      if (!hasArt) continue;
      final key = ArtworkRequest.dedupKeyForSong(s);
      if (seen.add(key)) out.add(s);
      if (out.length >= 4) break;
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final unique = _uniqueArtworkSongs();

    if (unique.isEmpty) {
      return Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1C1C22) : const Color(0xFFF3F3F7),
          borderRadius: BorderRadius.circular(borderRadius),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.05),
            width: 0.7,
          ),
        ),
        child: Center(
          child: Icon(
            fallbackIcon,
            size: fallbackIconSize,
            color: isDark
                ? Colors.white.withValues(alpha: 0.62)
                : const Color(0xFF71717A),
          ),
        ),
      );
    }

    final useMosaic =
        unique.length >= 4 || (preferMosaic && unique.length >= 2);
    final outerBorder = Border.all(
      color: isDark
          ? Colors.white.withValues(alpha: 0.10)
          : Colors.black.withValues(alpha: 0.07),
      width: 0.7,
    );

    if (!useMosaic) {
      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          border: outerBorder,
        ),
        child: VyraArtworkImage.fromSong(
          unique.first,
          sizePx: sizePx,
          borderRadius: BorderRadius.circular(borderRadius),
          showBorder: false,
        ),
      );
    }

    final tilePx = (sizePx * 0.55).round().clamp(80, 260);
    Widget cell(int i) => Expanded(
          child: VyraArtworkImage.fromSong(
            unique[i % unique.length],
            sizePx: tilePx,
            borderRadius: BorderRadius.zero,
            showBorder: false,
          ),
        );

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        border: outerBorder,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Column(
          children: [
            Expanded(child: Row(children: [cell(0), cell(1)])),
            Expanded(child: Row(children: [cell(2), cell(3)])),
          ],
        ),
      ),
    );
  }
}

class _BentoLibraryCard extends StatelessWidget {
  const _BentoLibraryCard({
    super.key,
    required this.title,
    required this.count,
    required this.backgroundColor,
    required this.countColor,
    required this.graphic,
    required this.onTap,
  });

  final String title;
  final int count;
  final Color backgroundColor;
  final Color countColor;
  final Widget graphic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    return VyraPressScale(
      pressedScale: 0.97,
      onTap: onTap,
      child: Container(
        height: 112,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: tokens.softCardShadow,
        ),
        child: Stack(
          children: [
            graphic,
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  Text(
                    '$count',
                    style: TextStyle(
                      color: countColor,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      height: 1.0,
                      fontFeatures: VyraTheme.tabularFigures,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AlbumsFannedStackGraphic extends StatelessWidget {
  const _AlbumsFannedStackGraphic({
    required this.songs,
    required this.isDark,
  });

  final List<Song> songs;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    if (songs.isEmpty) {
      return Positioned(
        right: 10,
        bottom: 10,
        child: Icon(
          Icons.album_outlined,
          size: 46,
          color: (isDark ? Colors.white : const Color(0xFF141416))
              .withValues(alpha: 0.14),
        ),
      );
    }

    Widget cover(Song song, double angle) => Transform.rotate(
          angle: angle,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.36 : 0.16),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: VyraArtworkImage.fromSong(
              song,
              sizePx: 140,
              width: 48,
              height: 48,
              borderRadius: BorderRadius.circular(10),
              showBorder: false,
              fit: BoxFit.cover,
              alignment: Alignment.center,
            ),
          ),
        );

    return Positioned(
      right: 12,
      bottom: 10,
      child: SizedBox(
        width: 68,
        height: 58,
        child: Stack(
          alignment: Alignment.bottomRight,
          children: [
            if (songs.length > 1)
              Positioned(
                left: 0,
                bottom: 4,
                child: cover(songs[1], -0.14),
              ),
            Positioned(
              right: 2,
              bottom: 0,
              child: cover(songs.first, 0.10),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArtistsOverlapGraphic extends StatelessWidget {
  const _ArtistsOverlapGraphic({
    required this.artists,
    required this.ringColor,
  });

  final List<ArtistListEntry> artists;
  final Color ringColor;

  @override
  Widget build(BuildContext context) {
    if (artists.isEmpty) {
      return Positioned(
        right: 12,
        bottom: 10,
        child: Icon(
          Icons.people_outline_rounded,
          size: 46,
          color: VyraTheme.of(context).textPrimary.withValues(alpha: 0.14),
        ),
      );
    }

    const size = 36.0;
    const step = 22.0;
    final count = artists.length.clamp(1, 3);
    final totalW = size + (count - 1) * step;

    return Positioned(
      right: 12,
      bottom: 12,
      child: SizedBox(
        width: totalW,
        height: size,
        child: Stack(
          children: [
            for (var i = 0; i < count; i++)
              Positioned(
                left: i * step,
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: ringColor, width: 2.0),
                  ),
                  child: ClipOval(
                    child: VyraArtistAvatar(
                      size: size - 4,
                      albumId: artists[i].representativeAlbumId,
                      contentUri: artists[i].representativeContentUri,
                      filePath: artists[i].representativeFilePath,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HistoryVinylMotifPainter extends CustomPainter {
  const _HistoryVinylMotifPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.5;
    canvas.drawCircle(center, size.width * 0.42, stroke);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: size.width * 0.25),
      -math.pi * 0.35,
      math.pi * 1.35,
      false,
      stroke..strokeWidth = 4.5,
    );
    canvas.drawCircle(
      center,
      size.width * 0.08,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _HistoryVinylMotifPainter old) =>
      old.color != color;
}

class _PlaylistSortPopupCard extends StatelessWidget {
  const _PlaylistSortPopupCard({
    required this.width,
    required this.currentMode,
    required this.ascending,
    required this.onSelect,
  });

  final double width;
  final _PlaylistSortMode currentMode;
  final bool ascending;
  final ValueChanged<_PlaylistSortMode> onSelect;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final bg = isDark ? const Color(0xFF0B0B0E) : Colors.white;

    Widget row(_PlaylistSortMode mode, Widget trailingIcon) {
      final selected = currentMode == mode;
      return InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => onSelect(mode),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  mode.label,
                  style: TextStyle(
                    color: selected ? tokens.accent : tokens.textPrimary,
                    fontSize: 14.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
              if (selected) ...[
                Icon(
                  ascending
                      ? Icons.arrow_upward_rounded
                      : Icons.arrow_downward_rounded,
                  size: 16,
                  color: tokens.accent,
                ),
                const SizedBox(width: 6),
              ],
              trailingIcon,
            ],
          ),
        ),
      );
    }

    return Material(
      type: MaterialType.transparency,
      child: Container(
        width: width,
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: tokens.divider,
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.12),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            row(
              _PlaylistSortMode.dateCreated,
              Icon(
                Icons.calendar_today_outlined,
                size: 17,
                color: currentMode == _PlaylistSortMode.dateCreated
                    ? tokens.accent
                    : tokens.textSecondary,
              ),
            ),
            row(
              _PlaylistSortMode.name,
              Text(
                'A-Z',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: currentMode == _PlaylistSortMode.name
                      ? tokens.accent
                      : tokens.textSecondary,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
            row(
              _PlaylistSortMode.trackCount,
              Icon(
                Icons.format_list_bulleted_rounded,
                size: 18,
                color: currentMode == _PlaylistSortMode.trackCount
                    ? tokens.accent
                    : tokens.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlidingSegmentedToggle extends StatelessWidget {
  const _SlidingSegmentedToggle({
    required this.isGrid,
    required this.onChanged,
  });

  final bool isGrid;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final thumbColor = isDark ? Colors.white : const Color(0xFF141418);
    final activeIcon = isDark ? const Color(0xFF141418) : Colors.white;

    return Container(
      width: 66,
      height: 34,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: tokens.softPill,
        borderRadius: BorderRadius.circular(50),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: isGrid ? Alignment.centerLeft : Alignment.centerRight,
            child: Container(
              width: 30,
              height: 28,
              decoration: BoxDecoration(
                color: thumbColor,
                borderRadius: BorderRadius.circular(50),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(true),
                  child: Center(
                    child: Icon(
                      Icons.grid_view_rounded,
                      size: 16,
                      color: isGrid ? activeIcon : tokens.textMuted,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(false),
                  child: Center(
                    child: Icon(
                      Icons.format_list_bulleted_rounded,
                      size: 16,
                      color: !isGrid ? activeIcon : tokens.textMuted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
