import 'dart:io';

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
import '../../ui/theme/vyra_motion.dart';
import '../../ui/theme/vyra_theme.dart';
import '../albums/albums_screen.dart';
import '../artists/artists_screen.dart';
import '../folders/folders_screen.dart';
import '../genres/genres_screen.dart';
import '../home/playlist_detail_screen.dart';
import 'history_screen.dart';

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
  bool _onYourPhoneGrid = false;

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

  void _showOnYourPhoneMenu() {
    final tokens = VyraTheme.of(context);
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: tokens.isDark ? const Color(0xFF1E1E24) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.folder_rounded, color: tokens.textPrimary),
              title: Text(
                'Browse all folders',
                style: TextStyle(color: tokens.textPrimary),
              ),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  vyraPushRoute<void>(
                    FoldersScreen(
                      onOpenAlbum: widget.onOpenAlbum,
                      onOpenArtist: widget.onOpenArtist,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: Icon(
                _onYourPhoneGrid
                    ? Icons.format_list_bulleted_rounded
                    : Icons.grid_view_rounded,
                color: tokens.textPrimary,
              ),
              title: Text(
                _onYourPhoneGrid ? 'Switch to List view' : 'Switch to Grid view',
                style: TextStyle(color: tokens.textPrimary),
              ),
              onTap: () {
                Navigator.pop(ctx);
                setState(() => _onYourPhoneGrid = !_onYourPhoneGrid);
              },
            ),
          ],
        ),
      ),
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
    final tokens = VyraTheme.of(context);
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final hasCustom = playlist.customCoverPath != null &&
        playlist.customCoverPath!.isNotEmpty;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        margin: EdgeInsets.fromLTRB(12, 0, 12, bottomPad + 16),
        decoration: BoxDecoration(
          color: tokens.isDark ? const Color(0xFF1E1E24) : Colors.white,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: tokens.isDark
                ? Colors.white.withValues(alpha: 0.12)
                : Colors.black.withValues(alpha: 0.06),
            width: 0.75,
          ),
          boxShadow: [
            BoxShadow(
              color:
                  Colors.black.withValues(alpha: tokens.isDark ? 0.45 : 0.14),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(25),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: tokens.isDark
                      ? Colors.white.withValues(alpha: 0.24)
                      : Colors.black.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(50),
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: Icon(Icons.image_outlined, color: tokens.textPrimary),
                title: Text(
                  'Change cover photo',
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.none,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickPlaylistCover(playlist);
                },
              ),
              if (hasCustom)
                ListTile(
                  leading: Icon(
                    Icons.hide_image_outlined,
                    color: tokens.textPrimary,
                  ),
                  title: Text(
                    'Remove custom cover',
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await ref
                        .read(playlistsProvider.notifier)
                        .updateCustomCover(playlist.id, null);
                    ref
                        .read(vyraToastProvider.notifier)
                        .show('Custom cover removed');
                  },
                ),
              ListTile(
                leading: Icon(Icons.edit_outlined, color: tokens.textPrimary),
                title: Text(
                  'Rename playlist',
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.none,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _renamePlaylistDialog(playlist);
                },
              ),
              ListTile(
                leading:
                    Icon(Icons.delete_outline_rounded, color: tokens.error),
                title: Text(
                  'Delete playlist',
                  style: TextStyle(
                    color: tokens.error,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.none,
                  ),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  await ref
                      .read(playlistsProvider.notifier)
                      .delete(playlist.id);
                  ref.read(vyraToastProvider.notifier).show('Playlist deleted');
                },
              ),
              const SizedBox(height: 10),
            ],
          ),
          ),
        ),
      ),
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
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;
    final topPad = MediaQuery.paddingOf(context).top;
    final phoneFolders = aggregated.folders.take(4).toList();

    final historySubtitle = historyCount > 0
        ? '$historyCount ${historyCount == 1 ? 'song' : 'songs'} played recently'
        : 'Your listening timeline';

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
              // 1. Top Header ("Library" 30px ExtraBold) + thin hairline divider
              SliverToBoxAdapter(
                child: ColoredBox(
                  color: tokens.canvas,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(16, topPad + 54, 16, 12),
                        child: Text(
                          'Library',
                          style: TextStyle(
                            color: tokens.textPrimary,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            height: 1.12,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                      Container(height: 0.75, color: tokens.divider),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),

              // 2. Plush 2×2 Category Grid (`height: 74px`, `radius: 22px`, `12px` spacing)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _PlushCategoryCard(
                              key: const ValueKey('library_card_albums'),
                              icon: Icons.album_rounded,
                              title: 'Albums',
                              subtitle:
                                  '${aggregated.albums.length} ${aggregated.albums.length == 1 ? 'album' : 'albums'}',
                              palette: const _LibraryCardPalette(
                                lightBg: Color(0xFFEBF2FF),
                                lightBadge: Color(0xFFD8E6FF),
                                lightIcon: Color(0xFF2563EB),
                                lightBorder: Color(0xFFD3E1FC),
                                darkBg: Color(0xFF141C2B),
                                darkBadge: Color(0xFF1F2D46),
                                darkIcon: Color(0xFF60A5FA),
                                darkBorder: Color(0xFF23324D),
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
                            child: _PlushCategoryCard(
                              key: const ValueKey('library_card_artists'),
                              icon: Icons.person_rounded,
                              title: 'Artists',
                              subtitle:
                                  '${aggregated.artists.length} ${aggregated.artists.length == 1 ? 'artist' : 'artists'}',
                              palette: const _LibraryCardPalette(
                                lightBg: Color(0xFFFCEEF3),
                                lightBadge: Color(0xFFF8D8E4),
                                lightIcon: Color(0xFFDB2777),
                                lightBorder: Color(0xFFF4D6E1),
                                darkBg: Color(0xFF26151D),
                                darkBadge: Color(0xFF3A1F2D),
                                darkIcon: Color(0xFFF472B6),
                                darkBorder: Color(0xFF3E2230),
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
                            child: _PlushCategoryCard(
                              key: const ValueKey('library_card_folders'),
                              icon: Icons.folder_rounded,
                              title: 'Folders',
                              subtitle:
                                  '${aggregated.folders.length} ${aggregated.folders.length == 1 ? 'folder' : 'folders'}',
                              palette: const _LibraryCardPalette(
                                lightBg: Color(0xFFFEF3E6),
                                lightBadge: Color(0xFFFBE2C4),
                                lightIcon: Color(0xFFD97706),
                                lightBorder: Color(0xFFF7DFC3),
                                darkBg: Color(0xFF261C12),
                                darkBadge: Color(0xFF392A19),
                                darkIcon: Color(0xFFFBBF24),
                                darkBorder: Color(0xFF3D2C19),
                              ),
                              onTap: () {
                                bridge.triggerHaptic(
                                  type: 'click',
                                  enabled: haptics,
                                );
                                Navigator.push(
                                  context,
                                  vyraPushRoute<void>(
                                    FoldersScreen(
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
                            child: _PlushCategoryCard(
                              key: const ValueKey('library_card_genres'),
                              icon: Icons.graphic_eq_rounded,
                              title: 'Genres',
                              subtitle:
                                  '${aggregated.genres.length} ${aggregated.genres.length == 1 ? 'genre' : 'genres'}',
                              palette: const _LibraryCardPalette(
                                lightBg: Color(0xFFE7F7F3),
                                lightBadge: Color(0xFFCBECE4),
                                lightIcon: Color(0xFF0D9488),
                                lightBorder: Color(0xFFC8EAE2),
                                darkBg: Color(0xFF112420),
                                darkBadge: Color(0xFF1B3832),
                                darkIcon: Color(0xFF2DD4BF),
                                darkBorder: Color(0xFF1F403A),
                              ),
                              onTap: () {
                                bridge.triggerHaptic(
                                  type: 'click',
                                  enabled: haptics,
                                );
                                Navigator.push(
                                  context,
                                  vyraPushRoute<void>(
                                    GenresScreen(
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
                      const SizedBox(height: 12),

                      // 3. Full-Width Plush History Entry Card (`height: 64px`, `radius: 22px`)
                      _PlushHistoryCard(
                        key: const ValueKey('library_card_history'),
                        subtitle: historySubtitle,
                        palette: const _LibraryCardPalette(
                          lightBg: Color(0xFFF1EEFE),
                          lightBadge: Color(0xFFE1DAFC),
                          lightIcon: Color(0xFF7C3AED),
                          lightBorder: Color(0xFFDFD8FA),
                          darkBg: Color(0xFF1C172B),
                          darkBadge: Color(0xFF2B2242),
                          darkIcon: Color(0xFFA78BFA),
                          darkBorder: Color(0xFF30264A),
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
                    ],
                  ),
                ),
              ),

              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 22),
                  child: VyraDashedDivider(),
                ),
              ),

              // 4. Exact 1:1 `My Playlists` Section (Moved from Home)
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
                              'My Playlists',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.25,
                                color: tokens.textPrimary,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                          VyraPressScale(
                            pressedScale: 0.90,
                            onTap: _showPlaylistSortPopup,
                            child: Container(
                              key: _sortButtonKey,
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: tokens.softPill,
                              ),
                              child: Icon(
                                Icons.sort_rounded,
                                color: tokens.textPrimary,
                                size: 18,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          _SlidingSegmentedToggle(
                            isGrid: playlistsGrid,
                            onChanged: (v) => ref
                                .read(vyraViewPrefsProvider.notifier)
                                .setHomePlaylistsGridMode(v),
                          ),
                          const SizedBox(width: 6),
                          VyraPressScale(
                            pressedScale: 0.90,
                            onTap: () => _showCreatePlaylistDialog(context),
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: tokens.softPill,
                              ),
                              child: Icon(
                                Icons.add_rounded,
                                color: tokens.textPrimary,
                                size: 20,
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
                              ? InkWell(
                                  key: const ValueKey('lib_pl_empty'),
                                  borderRadius: BorderRadius.circular(18),
                                  onTap: () =>
                                      _showCreatePlaylistDialog(context),
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: tokens.surface,
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 44,
                                          height: 44,
                                          decoration: BoxDecoration(
                                            color: tokens.softPill,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Icon(
                                            Icons.add_rounded,
                                            color: tokens.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Create your first playlist',
                                                style: TextStyle(
                                                  color: tokens.textPrimary,
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w600,
                                                  decoration:
                                                      TextDecoration.none,
                                                ),
                                              ),
                                              Text(
                                                'Organize your favorite tracks',
                                                style: TextStyle(
                                                  color: tokens.textMuted,
                                                  fontSize: 12.5,
                                                  decoration:
                                                      TextDecoration.none,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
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
                                          children: playlists.map((pl) {
                                            return SizedBox(
                                              width: cardW,
                                              child: VyraPressScale(
                                                onTap: () => _openPlaylist(
                                                  context,
                                                  pl.id,
                                                ),
                                                onLongPress: () =>
                                                    _showPlaylistQuickMenu(pl),
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    AspectRatio(
                                                      aspectRatio: 1,
                                                      child: _PlaylistArtworkBox(
                                                        playlist: pl,
                                                        sizePx: 380,
                                                        borderRadius: 18,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 6),
                                                    VyraFadingText(
                                                      pl.title,
                                                      style: TextStyle(
                                                        color:
                                                            tokens.textPrimary,
                                                        fontSize: 14,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        decoration:
                                                            TextDecoration.none,
                                                      ),
                                                    ),
                                                    Text(
                                                      '${pl.songs.length} ${pl.songs.length == 1 ? 'song' : 'songs'}',
                                                      style: TextStyle(
                                                        color: tokens.textMuted,
                                                        fontSize: 12,
                                                        decoration:
                                                            TextDecoration.none,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          }).toList(),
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

              // 5. Exact 1:1 `On Your Phone` Section (Moved from Home)
              if (phoneFolders.isNotEmpty) ...[
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 22),
                    child: VyraDashedDivider(),
                  ),
                ),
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
                                'On Your Phone',
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.25,
                                  color: tokens.textPrimary,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ),
                            _SlidingSegmentedToggle(
                              isGrid: _onYourPhoneGrid,
                              onChanged: (v) =>
                                  setState(() => _onYourPhoneGrid = v),
                            ),
                            const SizedBox(width: 2),
                            InkWell(
                              borderRadius: BorderRadius.circular(50),
                              onTap: _showOnYourPhoneMenu,
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: Icon(
                                  Icons.more_vert_rounded,
                                  color: tokens.textPrimary,
                                  size: 20,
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
                            child: _onYourPhoneGrid
                                ? LayoutBuilder(
                                    key: const ValueKey('lib_oyp_grid'),
                                    builder: (context, constraints) {
                                      final cardW =
                                          (constraints.maxWidth - 12) / 2;
                                      return Wrap(
                                        spacing: 12,
                                        runSpacing: 14,
                                        children: phoneFolders.map((folder) {
                                          return SizedBox(
                                            width: cardW,
                                            child: VyraPressScale(
                                              pressedScale: 0.96,
                                              onTap: () => Navigator.push(
                                                context,
                                                vyraPushRoute<void>(
                                                  FolderDetailScreen(
                                                    folder: folder,
                                                    onOpenAlbum:
                                                        widget.onOpenAlbum,
                                                    onOpenArtist:
                                                        widget.onOpenArtist,
                                                  ),
                                                ),
                                              ),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  AspectRatio(
                                                    aspectRatio: 1,
                                                    child: _SongsArtworkCollage(
                                                      songs: folder.songs,
                                                      preferMosaic: true,
                                                      sizePx: 320,
                                                      borderRadius: 16,
                                                      fallbackIconSize: 42,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 6),
                                                  VyraFadingText(
                                                    folder.name,
                                                    style: TextStyle(
                                                      color: tokens.textPrimary,
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      decoration:
                                                          TextDecoration.none,
                                                    ),
                                                  ),
                                                  Text(
                                                    '${folder.songs.length} ${folder.songs.length == 1 ? 'song' : 'songs'}',
                                                    style: TextStyle(
                                                      color: tokens.textMuted,
                                                      fontSize: 12,
                                                      decoration:
                                                          TextDecoration.none,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      );
                                    },
                                  )
                                : Column(
                                    key: const ValueKey('lib_oyp_list'),
                                    children: phoneFolders.map((folder) {
                                      return InkWell(
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: () => Navigator.push(
                                          context,
                                          vyraPushRoute<void>(
                                            FolderDetailScreen(
                                              folder: folder,
                                              onOpenAlbum: widget.onOpenAlbum,
                                              onOpenArtist: widget.onOpenArtist,
                                            ),
                                          ),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                          child: Row(
                                            children: [
                                              SizedBox(
                                                width: 46,
                                                height: 46,
                                                child: _SongsArtworkCollage(
                                                  songs: folder.songs,
                                                  preferMosaic: false,
                                                  sizePx: 140,
                                                  borderRadius: 10,
                                                  fallbackIconSize: 22,
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    VyraFadingText(
                                                      folder.name,
                                                      style: TextStyle(
                                                        color:
                                                            tokens.textPrimary,
                                                        fontSize: 15,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        decoration:
                                                            TextDecoration.none,
                                                      ),
                                                    ),
                                                    Text(
                                                      '${folder.songs.length} ${folder.songs.length == 1 ? 'song' : 'songs'}',
                                                      style: TextStyle(
                                                        color: tokens.textMuted,
                                                        fontSize: 12,
                                                        decoration:
                                                            TextDecoration.none,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Icon(
                                                Icons.chevron_right_rounded,
                                                color: tokens.textDisabled,
                                                size: 20,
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
              ],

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

class _LibraryCardPalette {
  const _LibraryCardPalette({
    required this.lightBg,
    required this.lightBadge,
    required this.lightIcon,
    required this.lightBorder,
    required this.darkBg,
    required this.darkBadge,
    required this.darkIcon,
    required this.darkBorder,
  });

  final Color lightBg;
  final Color lightBadge;
  final Color lightIcon;
  final Color lightBorder;
  final Color darkBg;
  final Color darkBadge;
  final Color darkIcon;
  final Color darkBorder;
}

class _PlushCategoryCard extends StatelessWidget {
  const _PlushCategoryCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final _LibraryCardPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = VyraTheme.of(context).isDark;
    final bg = isDark ? palette.darkBg : palette.lightBg;
    final badgeBg = isDark ? palette.darkBadge : palette.lightBadge;
    final iconColor = isDark ? palette.darkIcon : palette.lightIcon;
    final borderColor = isDark ? palette.darkBorder : palette.lightBorder;
    final titleColor =
        isDark ? const Color(0xFFF4F4F6) : const Color(0xFF111114);
    final subColor =
        isDark ? const Color(0xFF9C9CA8) : const Color(0xFF5A5A66);

    return VyraPressScale(
      pressedScale: 0.96,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 74),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: borderColor,
            width: 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.045),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: titleColor,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: subColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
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

class _PlushHistoryCard extends StatelessWidget {
  const _PlushHistoryCard({
    super.key,
    required this.subtitle,
    required this.palette,
    required this.onTap,
  });

  final String subtitle;
  final _LibraryCardPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = VyraTheme.of(context).isDark;
    final bg = isDark ? palette.darkBg : palette.lightBg;
    final badgeBg = isDark ? palette.darkBadge : palette.lightBadge;
    final iconColor = isDark ? palette.darkIcon : palette.lightIcon;
    final borderColor = isDark ? palette.darkBorder : palette.lightBorder;
    final titleColor =
        isDark ? const Color(0xFFF4F4F6) : const Color(0xFF111114);
    final subColor =
        isDark ? const Color(0xFF9C9CA8) : const Color(0xFF5A5A66);

    return VyraPressScale(
      pressedScale: 0.97,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: borderColor,
            width: 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.045),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                Icons.history_rounded,
                color: iconColor,
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'History',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: titleColor,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: subColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: subColor,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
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
    final bg = isDark ? const Color(0xFF23222A) : Colors.white;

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
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.14)
                : Colors.black.withValues(alpha: 0.06),
            width: 0.75,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.16),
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
