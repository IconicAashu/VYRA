import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/add_songs_sheet.dart';
import '../../ui/components/liquid_glass_surface.dart';
import '../../ui/components/song_options_sheet.dart';
import '../../ui/components/vyra_dividers.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/components/vyra_song_row.dart';
import '../../ui/theme/vyra_theme.dart';

Widget _buildTopScrim({
  required double topPad,
  required Color canvas,
  required bool isScrolled,
}) {
  return Positioned(
    top: 0,
    left: 0,
    right: 0,
    height: topPad + 58,
    child: IgnorePointer(
      child: AnimatedOpacity(
        opacity: isScrolled ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 180),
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
  );
}

/// Minimalist open-canvas Mix Detail Screen (NO duplicate dock, crisp top scrim).
class MixDetailScreen extends ConsumerStatefulWidget {
  const MixDetailScreen({
    super.key,
    required this.title,
    required this.songs,
    required this.onOpenAlbum,
    required this.onOpenArtist,
  });

  final String title;
  final List<Song> songs;
  final void Function(String albumId) onOpenAlbum;
  final void Function(String artistName) onOpenArtist;

  @override
  ConsumerState<MixDetailScreen> createState() => _MixDetailScreenState();
}

class _MixDetailScreenState extends ConsumerState<MixDetailScreen> {
  final _scrollController = ScrollController();
  bool _isScrolled = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (!_scrollController.hasClients) return;
      final s = _scrollController.offset > 12;
      if (s != _isScrolled) setState(() => _isScrolled = s);
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final activeSongId = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.currentSong?.id),
    );
    final isPlaying = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.isPlaying ?? false),
    );
    final topPad = MediaQuery.paddingOf(context).top;

    ref.listen<int>(subScreenScrollTopProvider, (prev, next) {
      if (prev != next && _scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }
    });

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: Stack(
        children: [
          CustomScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, topPad + 60, 20, 12),
                  child: Text(
                    widget.title,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
              ),
              const SliverToBoxAdapter(
                child: VyraInsetDivider(startIndent: 20, endIndent: 20),
              ),
              if (widget.songs.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Text(
                      'No songs here yet.',
                      style: TextStyle(color: tokens.textMuted, fontSize: 15),
                    ),
                  ),
                )
              else
                SliverList.separated(
                  itemCount: widget.songs.length,
                  separatorBuilder: (_, _) =>
                      const VyraInsetDivider(startIndent: 74, endIndent: 16),
                  itemBuilder: (context, index) {
                    final song = widget.songs[index];
                    return VyraSongRow(
                      song: song,
                      isActive: activeSongId == song.id,
                      isPlaying: activeSongId == song.id && isPlaying,
                      onTap: () => ref
                          .read(vyraAudioHandlerProvider)
                          .playQueue(widget.songs, startIndex: index),
                      onMoreTap: () => showVyraSongOptionsSheet(
                        context: context,
                        song: song,
                        onShowAlbum: () => widget.onOpenAlbum(song.albumId),
                        onShowArtist: () => widget.onOpenArtist(song.artist),
                      ),
                    );
                  },
                ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: MediaQuery.paddingOf(context).bottom + 160,
                ),
              ),
            ],
          ),
          _buildTopScrim(
            topPad: topPad,
            canvas: tokens.canvas,
            isScrolled: _isScrolled,
          ),
          Positioned(
            top: topPad + 8,
            left: 16,
            child: VyraPressScale(
              pressedScale: 0.90,
              onTap: () => Navigator.pop(context),
              child: LiquidGlassSurface(
                width: 40,
                height: 40,
                borderRadius: BorderRadius.circular(50),
                child: Icon(
                  Icons.chevron_left_rounded,
                  color: tokens.textPrimary,
                  size: 26,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Quick Access detail screen with exact Favorites empty state & crisp top scrim.
class QuickAccessDetailScreen extends ConsumerStatefulWidget {
  const QuickAccessDetailScreen({
    super.key,
    required this.title,
    required this.isFavorites,
    required this.songsOverride,
    required this.onOpenAlbum,
    required this.onOpenArtist,
  });

  final String title;
  final bool isFavorites;
  final List<Song>? songsOverride;
  final void Function(String albumId) onOpenAlbum;
  final void Function(String artistName) onOpenArtist;

  @override
  ConsumerState<QuickAccessDetailScreen> createState() =>
      _QuickAccessDetailScreenState();
}

class _QuickAccessDetailScreenState
    extends ConsumerState<QuickAccessDetailScreen> {
  final _scrollController = ScrollController();
  bool _isScrolled = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (!_scrollController.hasClients) return;
      final s = _scrollController.offset > 12;
      if (s != _isScrolled) setState(() => _isScrolled = s);
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final allSongs = ref.watch(libraryProvider.select((s) => s.songs));
    final songs = widget.isFavorites
        ? ref.watch(favoriteSongsProvider)
        : (widget.songsOverride ?? const []);
    final activeSongId = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.currentSong?.id),
    );
    final isPlaying = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.isPlaying ?? false),
    );
    final topPad = MediaQuery.paddingOf(context).top;

    ref.listen<int>(subScreenScrollTopProvider, (prev, next) {
      if (prev != next && _scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }
    });

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: Stack(
        children: [
          CustomScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, topPad + 60, 20, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.title,
                          style: TextStyle(
                            color: tokens.textPrimary,
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                      if (widget.isFavorites && songs.isNotEmpty)
                        IconButton(
                          icon: Icon(
                            Icons.add_rounded,
                            color: tokens.textPrimary,
                          ),
                          onPressed: () => _addFavorites(
                            context,
                            allSongs,
                            songs.map((s) => s.id).toSet(),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SliverToBoxAdapter(
                child: VyraInsetDivider(startIndent: 20, endIndent: 20),
              ),
              if (songs.isEmpty && widget.isFavorites)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: MediaQuery.paddingOf(context).bottom + 140,
                    ),
                    child: _FavoritesEmptyState(
                      onAddSongs: () =>
                          _addFavorites(context, allSongs, const {}),
                    ),
                  ),
                )
              else if (songs.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Text(
                      'No songs here yet.',
                      style: TextStyle(color: tokens.textMuted, fontSize: 15),
                    ),
                  ),
                )
              else
                SliverList.separated(
                  itemCount: songs.length,
                  separatorBuilder: (_, _) =>
                      const VyraInsetDivider(startIndent: 74, endIndent: 16),
                  itemBuilder: (context, index) {
                    final song = songs[index];
                    return VyraSongRow(
                      song: song,
                      isActive: activeSongId == song.id,
                      isPlaying: activeSongId == song.id && isPlaying,
                      onTap: () => ref
                          .read(vyraAudioHandlerProvider)
                          .playQueue(songs, startIndex: index),
                      onMoreTap: () => showVyraSongOptionsSheet(
                        context: context,
                        song: song,
                        onShowAlbum: () => widget.onOpenAlbum(song.albumId),
                        onShowArtist: () => widget.onOpenArtist(song.artist),
                      ),
                    );
                  },
                ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: MediaQuery.paddingOf(context).bottom + 160,
                ),
              ),
            ],
          ),
          _buildTopScrim(
            topPad: topPad,
            canvas: tokens.canvas,
            isScrolled: _isScrolled,
          ),
          Positioned(
            top: topPad + 8,
            left: 16,
            child: VyraPressScale(
              pressedScale: 0.90,
              onTap: () => Navigator.pop(context),
              child: LiquidGlassSurface(
                width: 40,
                height: 40,
                borderRadius: BorderRadius.circular(50),
                child: Icon(
                  Icons.chevron_left_rounded,
                  color: tokens.textPrimary,
                  size: 26,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addFavorites(
    BuildContext context,
    List<Song> allSongs,
    Set<String> alreadyIds,
  ) async {
    final ids = await showVyraAddSongsSheet(
      context: context,
      title: 'Add to Favorites',
      allSongs: allSongs,
      alreadyIncludedIds: alreadyIds,
    );
    if (ids != null && ids.isNotEmpty) {
      await ref.read(favoriteIdsProvider.notifier).addBulk(ids);
      ref
          .read(vyraToastProvider.notifier)
          .show('Saved ${ids.length} to Favorites');
    }
  }
}

class _FavoritesEmptyState extends StatelessWidget {
  const _FavoritesEmptyState({required this.onAddSongs});

  final VoidCallback onAddSongs;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFFF3B5C)
                          .withValues(alpha: isDark ? 0.24 : 0.16),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              Transform.translate(
                offset: const Offset(-20, 4),
                child: Transform.rotate(
                  angle: -10 * math.pi / 180,
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      color: const Color(0xFFFF3B5C)
                          .withValues(alpha: isDark ? 0.18 : 0.12),
                    ),
                  ),
                ),
              ),
              Transform.translate(
                offset: const Offset(20, 4),
                child: Transform.rotate(
                  angle: 10 * math.pi / 180,
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      color: const Color(0xFFFF3B5C)
                          .withValues(alpha: isDark ? 0.24 : 0.18),
                    ),
                  ),
                ),
              ),
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: isDark ? const Color(0xFF232026) : Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFF3B5C)
                          .withValues(alpha: isDark ? 0.30 : 0.18),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.favorite_rounded,
                  color: Color(0xFFFF3B5C),
                  size: 32,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'No favorites yet',
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Tap the heart on any song to save it here.',
            style: TextStyle(color: tokens.textSecondary, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: tokens.accent,
              foregroundColor: tokens.onAccent,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              shape: const StadiumBorder(),
            ),
            onPressed: onAddSongs,
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text(
              'Add songs',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// FormatDetailScreen (e.g. M4A, MP3, FLAC) with full Songs-style Action Toolbar
/// and crisp top status-bar gradient scrim.
class FormatDetailScreen extends ConsumerStatefulWidget {
  const FormatDetailScreen({
    super.key,
    required this.formatLabel,
    required this.songs,
    required this.onOpenAlbum,
    required this.onOpenArtist,
  });

  final String formatLabel;
  final List<Song> songs;
  final void Function(String albumId) onOpenAlbum;
  final void Function(String artistName) onOpenArtist;

  @override
  ConsumerState<FormatDetailScreen> createState() => _FormatDetailScreenState();
}

class _FormatDetailScreenState extends ConsumerState<FormatDetailScreen> {
  final _scrollController = ScrollController();
  bool _isScrolled = false;
  LibrarySortOption _sort = LibrarySortOption.titleAsc;
  bool _asc = true;
  String? _highlightId;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (!_scrollController.hasClients) return;
      final s = _scrollController.offset > 12;
      if (s != _isScrolled) setState(() => _isScrolled = s);
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  List<Song> _sorted() {
    final list = List<Song>.of(widget.songs);
    list.sort((a, b) => switch (_sort) {
          LibrarySortOption.titleAsc =>
            a.title.toLowerCase().compareTo(b.title.toLowerCase()),
          LibrarySortOption.artistAsc =>
            a.artist.toLowerCase().compareTo(b.artist.toLowerCase()),
          LibrarySortOption.albumAsc =>
            a.album.toLowerCase().compareTo(b.album.toLowerCase()),
          LibrarySortOption.dateAddedDesc => b.dateAdded.compareTo(a.dateAdded),
          LibrarySortOption.dateModifiedDesc =>
            b.dateAdded.compareTo(a.dateAdded),
          LibrarySortOption.durationDesc =>
            b.durationMs.compareTo(a.durationMs),
          LibrarySortOption.mostPlayed => b.playCount.compareTo(a.playCount),
        });
    return _asc ? list : list.reversed.toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final songs = _sorted();
    final activeSongId = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.currentSong?.id),
    );
    final isPlaying = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.isPlaying ?? false),
    );
    final topPad = MediaQuery.paddingOf(context).top;

    ref.listen<int>(subScreenScrollTopProvider, (prev, next) {
      if (prev != next && _scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }
    });

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: Stack(
        children: [
          CustomScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, topPad + 60, 20, 14),
                  child: Row(
                    children: [
                      Text(
                        widget.formatLabel,
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${songs.length} ${songs.length == 1 ? 'track' : 'tracks'}',
                        style: TextStyle(
                          color: tokens.textMuted,
                          fontSize: 13.5,
                          fontFeatures: VyraTheme.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Row(
                    children: [
                      PopupMenuButton<LibrarySortOption>(
                        color: tokens.isDark
                            ? const Color(0xFF23232A)
                            : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        onSelected: (opt) {
                          setState(() {
                            if (_sort == opt) {
                              _asc = !_asc;
                            } else {
                              _sort = opt;
                              _asc = true;
                            }
                          });
                        },
                        itemBuilder: (_) => [
                          for (final opt in [
                            LibrarySortOption.titleAsc,
                            LibrarySortOption.artistAsc,
                            LibrarySortOption.dateAddedDesc,
                            LibrarySortOption.durationDesc,
                          ])
                            PopupMenuItem(
                              value: opt,
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(opt.label),
                                  if (_sort == opt)
                                    Icon(
                                      _asc
                                          ? Icons.arrow_upward_rounded
                                          : Icons.arrow_downward_rounded,
                                      size: 16,
                                    ),
                                ],
                              ),
                            ),
                        ],
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: tokens.softPill,
                          ),
                          child: Icon(
                            Icons.sort_rounded,
                            color: tokens.textPrimary,
                            size: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        borderRadius: BorderRadius.circular(50),
                        onTap: () {
                          final idx =
                              songs.indexWhere((s) => s.id == activeSongId);
                          if (idx < 0) {
                            ref
                                .read(vyraToastProvider.notifier)
                                .show('Nothing is playing');
                            return;
                          }
                          setState(() => _highlightId = songs[idx].id);
                          _scrollController.animateTo(
                            (idx * 60.0).clamp(
                              0.0,
                              _scrollController.position.maxScrollExtent,
                            ),
                            duration: const Duration(milliseconds: 350),
                            curve: Curves.easeOutCubic,
                          );
                          Future.delayed(const Duration(seconds: 2), () {
                            if (mounted) setState(() => _highlightId = null);
                          });
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: tokens.softPill,
                          ),
                          child: Icon(
                            Icons.near_me_rounded,
                            color: tokens.textPrimary,
                            size: 19,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        height: 40,
                        decoration: BoxDecoration(
                          color: tokens.softPill,
                          borderRadius: BorderRadius.circular(50),
                        ),
                        child: Row(
                          children: [
                            InkWell(
                              borderRadius: const BorderRadius.horizontal(
                                left: Radius.circular(50),
                              ),
                              onTap: () => ref
                                  .read(vyraAudioHandlerProvider)
                                  .playQueue(songs),
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.play_arrow_rounded,
                                      size: 20,
                                      color: tokens.textPrimary,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Play',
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
                            Container(
                              width: 1,
                              height: 20,
                              color: tokens.divider,
                            ),
                            InkWell(
                              borderRadius: const BorderRadius.horizontal(
                                right: Radius.circular(50),
                              ),
                              onTap: () {
                                final shuffled = List<Song>.of(songs)..shuffle();
                                ref
                                    .read(vyraAudioHandlerProvider)
                                    .playQueue(shuffled);
                              },
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                                child: Icon(
                                  Icons.shuffle_rounded,
                                  size: 18,
                                  color: tokens.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverList.separated(
                itemCount: songs.length,
                separatorBuilder: (_, _) =>
                    const VyraInsetDivider(startIndent: 74, endIndent: 16),
                itemBuilder: (context, index) {
                  final song = songs[index];
                  return VyraSongRow(
                    song: song,
                    isActive: activeSongId == song.id,
                    isPlaying: activeSongId == song.id && isPlaying,
                    isHighlighted: _highlightId == song.id,
                    onTap: () => ref
                        .read(vyraAudioHandlerProvider)
                        .playQueue(songs, startIndex: index),
                    onMoreTap: () => showVyraSongOptionsSheet(
                      context: context,
                      song: song,
                      onShowAlbum: () => widget.onOpenAlbum(song.albumId),
                      onShowArtist: () => widget.onOpenArtist(song.artist),
                    ),
                  );
                },
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: MediaQuery.paddingOf(context).bottom + 160,
                ),
              ),
            ],
          ),
          _buildTopScrim(
            topPad: topPad,
            canvas: tokens.canvas,
            isScrolled: _isScrolled,
          ),
          Positioned(
            top: topPad + 8,
            left: 16,
            child: VyraPressScale(
              pressedScale: 0.90,
              onTap: () => Navigator.pop(context),
              child: LiquidGlassSurface(
                width: 40,
                height: 40,
                borderRadius: BorderRadius.circular(50),
                child: Icon(
                  Icons.chevron_left_rounded,
                  color: tokens.textPrimary,
                  size: 26,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
