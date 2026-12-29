import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/library_aggregator.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/liquid_glass_surface.dart';
import '../../ui/components/song_options_sheet.dart';
import '../../ui/components/vyra_artwork_image.dart';
import '../../ui/components/vyra_dividers.dart';
import '../../ui/components/vyra_fading_text.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/components/vyra_song_row.dart';
import '../../ui/theme/vyra_motion.dart';
import '../../ui/theme/vyra_theme.dart';

const List<(Color, Color)> _kGenreGradients = [
  (Color(0xFF5B45E0), Color(0xFF8B5CF6)),
  (Color(0xFFE54A0D), Color(0xFFF59E0B)),
  (Color(0xFF0D9488), Color(0xFF14B8A6)),
  (Color(0xFFD93678), Color(0xFFEC4899)),
  (Color(0xFF2563EB), Color(0xFF38BDF8)),
  (Color(0xFF16A34A), Color(0xFF4ADE80)),
  (Color(0xFF9333EA), Color(0xFFC084FC)),
  (Color(0xFFDC2626), Color(0xFFFB7185)),
];

/// Exact `Genres` Screen (`01:10`):
/// - Scroll-adaptive `<` frosted pill + `"Genres"` (`30px` Bold)
/// - `TOP GENRE` horizontal gradient card (`height: 80`, radius `22`, `▷ X plays` pill)
/// - Wide rich artwork-tinted gradient genre cards (`height: 78`, radius `20`):
///   bold white Genre Name + `"X songs"` left, `52x52` rounded cover + `40x40` solid
///   white circular `▶` button right!
class GenresScreen extends ConsumerStatefulWidget {
  const GenresScreen({
    super.key,
    required this.onOpenAlbum,
    required this.onOpenArtist,
  });

  final void Function(String albumId) onOpenAlbum;
  final void Function(String artistName) onOpenArtist;

  @override
  ConsumerState<GenresScreen> createState() => _GenresScreenState();
}

class _GenresScreenState extends ConsumerState<GenresScreen> {
  final _scrollController = ScrollController();
  bool _isScrolled = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (!_scrollController.hasClients) return;
      final s = _scrollController.offset > 12;
      if (s != _isScrolled) {
        setState(() => _isScrolled = s);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  static int _totalPlays(GenreGroup g) =>
      g.songs.fold<int>(0, (s, t) => s + t.playCount);

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final rawGenres =
        ref.watch(aggregatedLibraryProvider.select((l) => l.genres));
    final allSongs =
        ref.watch(aggregatedLibraryProvider.select((l) => l.songs));
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    final genres = rawGenres.isNotEmpty
        ? (List<GenreGroup>.of(rawGenres)
          ..sort((a, b) => _totalPlays(b).compareTo(_totalPlays(a))))
        : (allSongs.isNotEmpty
            ? [GenreGroup(name: 'Unknown Genre', songs: allSongs)]
            : const <GenreGroup>[]);

    final topGenre = genres.firstOrNull;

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
                  padding: EdgeInsets.fromLTRB(20, topPad + 58, 20, 12),
                  child: Text(
                    'Genres',
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
              ),

              if (topGenre != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: VyraPressScale(
                      pressedScale: 0.97,
                      onTap: () => _openGenre(context, topGenre),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 80),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: tokens.isDark
                                ? const [Color(0xFF2B2444), Color(0xFF1A1826)]
                                : const [Color(0xFFEDE9FE), Color(0xFFFCE7F3)],
                          ),
                        ),
                        child: Row(
                          children: [
                            if (topGenre.songs.firstOrNull != null)
                              VyraArtworkImage.fromSong(
                                topGenre.songs.first,
                                sizePx: 180,
                                width: 56,
                                height: 56,
                                borderRadius: BorderRadius.circular(14),
                              ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'TOP GENRE',
                                    style: TextStyle(
                                      color: tokens.isDark
                                          ? Colors.white70
                                          : const Color(0xFF5B45E0),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                  VyraFadingText(
                                    topGenre.name,
                                    fadeColor: Colors.transparent,
                                    style: TextStyle(
                                      color: tokens.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${topGenre.songs.length} ${topGenre.songs.length == 1 ? 'song' : 'songs'}',
                                    style: TextStyle(
                                      color: tokens.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: tokens.isDark
                                    ? Colors.white.withValues(alpha: 0.16)
                                    : Colors.white.withValues(alpha: 0.78),
                                borderRadius: BorderRadius.circular(50),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.play_arrow_outlined,
                                    size: 14,
                                    color: tokens.textPrimary,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    '${_totalPlays(topGenre)} plays',
                                    style: TextStyle(
                                      color: tokens.textPrimary,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: VyraTheme.tabularFigures,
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

              if (genres.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Text(
                      'No genres found yet.',
                      style: TextStyle(color: tokens.textMuted, fontSize: 15),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList.separated(
                    itemCount: genres.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final g = genres[index];
                      final grad =
                          _kGenreGradients[index % _kGenreGradients.length];
                      return _WideGenreCard(
                        genre: g,
                        gradient: grad,
                        onTap: () => _openGenre(context, g),
                        onPlay: () => ref
                            .read(vyraAudioHandlerProvider)
                            .playQueue(g.songs),
                      );
                    },
                  ),
                ),

              SliverToBoxAdapter(child: SizedBox(height: bottomPad + 160)),
            ],
          ),

          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: topPad + 58,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _isScrolled ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 180),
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

          Positioned(
            top: topPad + 8,
            left: 14,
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

  void _openGenre(BuildContext context, GenreGroup genre) {
    Navigator.push(
      context,
      vyraPushRoute<void>(
        GenreDetailScreen(
          genre: genre,
          onOpenAlbum: widget.onOpenAlbum,
          onOpenArtist: widget.onOpenArtist,
        ),
      ),
    );
  }
}

class _WideGenreCard extends StatelessWidget {
  const _WideGenreCard({
    required this.genre,
    required this.gradient,
    required this.onTap,
    required this.onPlay,
  });

  final GenreGroup genre;
  final (Color, Color) gradient;
  final VoidCallback onTap;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final coverSong = genre.songs.firstOrNull;
    return VyraPressScale(
      pressedScale: 0.97,
      onTap: onTap,
      child: Container(
        height: 78,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [gradient.$1, gradient.$2],
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  VyraFadingText(
                    genre.name,
                    fadeColor: Colors.transparent,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  Text(
                    '${genre.songs.length} ${genre.songs.length == 1 ? 'song' : 'songs'}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.86),
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (coverSong != null) ...[
              VyraArtworkImage.fromSong(
                coverSong,
                sizePx: 180,
                width: 52,
                height: 52,
                borderRadius: BorderRadius.circular(12),
              ),
              const SizedBox(width: 10),
            ],
            VyraPressScale(
              pressedScale: 0.88,
              onTap: onPlay,
              child: Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                ),
                child: Icon(
                  Icons.play_arrow_rounded,
                  color: gradient.$1,
                  size: 24,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Detail screen listing all songs for a selected Genre.
class GenreDetailScreen extends ConsumerStatefulWidget {
  const GenreDetailScreen({
    super.key,
    required this.genre,
    required this.onOpenAlbum,
    required this.onOpenArtist,
  });

  final GenreGroup genre;
  final void Function(String albumId) onOpenAlbum;
  final void Function(String artistName) onOpenArtist;

  @override
  ConsumerState<GenreDetailScreen> createState() => _GenreDetailScreenState();
}

class _GenreDetailScreenState extends ConsumerState<GenreDetailScreen> {
  final _scrollController = ScrollController();
  bool _isScrolled = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (!_scrollController.hasClients) return;
      final s = _scrollController.offset > 12;
      if (s != _isScrolled) {
        setState(() => _isScrolled = s);
      }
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
    final bottomPad = MediaQuery.paddingOf(context).bottom;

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
                  padding: EdgeInsets.fromLTRB(20, topPad + 58, 20, 12),
                  child: Text(
                    widget.genre.name,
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
              SliverList.separated(
                itemCount: widget.genre.songs.length,
                separatorBuilder: (_, _) =>
                    const VyraInsetDivider(startIndent: 74, endIndent: 16),
                itemBuilder: (context, index) {
                  final song = widget.genre.songs[index];
                  return VyraSongRow(
                    song: song,
                    isActive: activeSongId == song.id,
                    isPlaying: activeSongId == song.id && isPlaying,
                    onTap: () => ref
                        .read(vyraAudioHandlerProvider)
                        .playQueue(widget.genre.songs, startIndex: index),
                    onMoreTap: () => showVyraSongOptionsSheet(
                      context: context,
                      song: song,
                      onShowAlbum: () => widget.onOpenAlbum(song.albumId),
                      onShowArtist: () => widget.onOpenArtist(song.artist),
                    ),
                  );
                },
              ),
              SliverToBoxAdapter(child: SizedBox(height: bottomPad + 160)),
            ],
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: topPad + 58,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _isScrolled ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 180),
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
          Positioned(
            top: topPad + 8,
            left: 14,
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
