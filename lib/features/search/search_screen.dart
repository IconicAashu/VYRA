import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/vyra_artist_avatar.dart';
import '../../ui/components/vyra_artwork_image.dart';
import '../../ui/components/vyra_dividers.dart';
import '../../ui/components/vyra_fading_text.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/theme/vyra_theme.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({
    super.key,
    required this.scrollToTopTrigger,
    required this.onScrolledChanged,
    required this.onCompactChanged,
    required this.onOpenAlbum,
    required this.onOpenArtist,
    this.onOpenFolder,
    this.onBack,
  });

  final int scrollToTopTrigger;
  final ValueChanged<bool> onScrolledChanged;
  final ValueChanged<bool> onCompactChanged;
  final void Function(String albumId) onOpenAlbum;
  final void Function(String artistName) onOpenArtist;
  final void Function(String folderPath)? onOpenFolder;
  final VoidCallback? onBack;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen>
    with
        SingleTickerProviderStateMixin,
        WidgetsBindingObserver,
        AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  final _scrollController = ScrollController();
  final _textController = TextEditingController();
  final _focusNode = FocusNode();
  final _dockProgress = ValueNotifier<double>(0.0);
  late final AnimationController _ringController;

  bool _isScrolled = false;
  double _lastOffset = 0;
  bool _canScroll = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_handleScroll);
    _ringController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_ringController.isAnimating) unawaited(_ringController.repeat());
    } else {
      _ringController.stop();
    }
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    if (!_canScroll) {
      if (_dockProgress.value != 0.0) _dockProgress.value = 0.0;
      if (_isScrolled) {
        _isScrolled = false;
        widget.onScrolledChanged(false);
      }
      return;
    }
    final pos = _scrollController.position;
    final offset = pos.pixels;
    final t = (offset / 56.0).clamp(0.0, 1.0);
    if ((t - _dockProgress.value).abs() > 0.002) {
      _dockProgress.value = t;
    }
    final scrolled = offset > 24;
    if (scrolled != _isScrolled) {
      _isScrolled = scrolled;
      widget.onScrolledChanged(scrolled);
    }
    if (_focusNode.hasFocus && (offset - _lastOffset).abs() > 4) {
      _focusNode.unfocus();
    }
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
  void didUpdateWidget(covariant SearchScreen oldWidget) {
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
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _textController.dispose();
    _focusNode.dispose();
    _dockProgress.dispose();
    _ringController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final query = ref.watch(searchQueryProvider);
    final filter = ref.watch(searchFilterProvider);
    final results = ref.watch(searchResultsProvider);
    final recentQueries = ref.watch(recentSearchesProvider);
    final recentArtistNames = ref.watch(recentArtistsProvider);
    final allArtists =
        ref.watch(aggregatedLibraryProvider.select((l) => l.artists));
    final recentArtistEntries = recentArtistNames
        .map(
          (name) => allArtists
              .where((a) => a.summary.name.toLowerCase() == name.toLowerCase())
              .firstOrNull,
        )
        .whereType<dynamic>()
        .toList();
    final hasRecents =
        recentQueries.isNotEmpty || recentArtistEntries.isNotEmpty;
    final topPad = MediaQuery.paddingOf(context).top;
    final hasQuery = query.trim().isNotEmpty;
    final canScroll = hasQuery || hasRecents;
    if (_canScroll != canScroll) {
      _canScroll = canScroll;
      if (!canScroll) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (_scrollController.hasClients && _scrollController.offset != 0.0) {
            _scrollController.jumpTo(0.0);
          }
          _dockProgress.value = 0.0;
          _isScrolled = false;
          _lastOffset = 0.0;
          widget.onScrolledChanged(false);
          widget.onCompactChanged(false);
          ref.read(compactDockProvider.notifier).setCompact(false);
        });
      }
    }

    final showSongs =
        filter == VyraSearchFilter.all || filter == VyraSearchFilter.songs;
    final showAlbums =
        filter == VyraSearchFilter.all || filter == VyraSearchFilter.albums;
    final showArtists =
        filter == VyraSearchFilter.all || filter == VyraSearchFilter.artists;
    final showFolders =
        filter == VyraSearchFilter.all || filter == VyraSearchFilter.folders;

    final textScale =
        MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.4);
    final topHeaderHeight = topPad + 156 + (textScale - 1.0) * 16;
    final pressHighlight =
        isDark ? const Color(0xFF222228) : const Color(0xFFEFEFF4);

    return Stack(
      children: [
        // Scrollable body
        CustomScrollView(
          controller: _scrollController,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: canScroll
              ? const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                )
              : const NeverScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(height: topHeaderHeight),
            ),

            // Exact 5 Horizontal Filter Chips: ALL, SONGS · X, ALBUMS · X, ARTISTS · X, FOLDERS · X
            if (hasQuery)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: SizedBox(
                    height: 40,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        _FilterChipPill(
                          label: 'ALL',
                          selected: filter == VyraSearchFilter.all,
                          onTap: () => ref
                              .read(searchFilterProvider.notifier)
                              .select(VyraSearchFilter.all),
                        ),
                        const SizedBox(width: 8),
                        _FilterChipPill(
                          label: 'SONGS · ${results.songs.length}',
                          selected: filter == VyraSearchFilter.songs,
                          onTap: () => ref
                              .read(searchFilterProvider.notifier)
                              .select(VyraSearchFilter.songs),
                        ),
                        const SizedBox(width: 8),
                        _FilterChipPill(
                          label: 'ALBUMS · ${results.albums.length}',
                          selected: filter == VyraSearchFilter.albums,
                          onTap: () => ref
                              .read(searchFilterProvider.notifier)
                              .select(VyraSearchFilter.albums),
                        ),
                        const SizedBox(width: 8),
                        _FilterChipPill(
                          label: 'ARTISTS · ${results.artists.length}',
                          selected: filter == VyraSearchFilter.artists,
                          onTap: () => ref
                              .read(searchFilterProvider.notifier)
                              .select(VyraSearchFilter.artists),
                        ),
                        const SizedBox(width: 8),
                        _FilterChipPill(
                          label: 'FOLDERS · ${results.folders.length}',
                          selected: filter == VyraSearchFilter.folders,
                          onTap: () => ref
                              .read(searchFilterProvider.notifier)
                              .select(VyraSearchFilter.folders),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            if (!hasQuery && !hasRecents)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: _FindYourSoundEmptyState(),
              )
            else if (!hasQuery && hasRecents) ...[
              if (recentQueries.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Recent searches',
                                style: TextStyle(
                                  color: tokens.textPrimary,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                ref
                                    .read(recentSearchesProvider.notifier)
                                    .clear();
                                ref
                                    .read(recentArtistsProvider.notifier)
                                    .clear();
                              },
                              child: Text(
                                'Clear',
                                style: TextStyle(
                                  color: tokens.accent,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: recentQueries.map((q) {
                            return GestureDetector(
                              onTap: () {
                                _textController.text = q;
                                _textController.selection =
                                    TextSelection.fromPosition(
                                  TextPosition(offset: q.length),
                                );
                                ref
                                    .read(searchQueryProvider.notifier)
                                    .setQuery(q);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF252236)
                                      : const Color(0xFFEEEAFA),
                                  borderRadius: BorderRadius.circular(50),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.schedule_rounded,
                                      size: 14,
                                      color: tokens.textMuted,
                                    ),
                                    const SizedBox(width: 6),
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 180,
                                      ),
                                      child: Text(
                                        q,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: tokens.textPrimary,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ),
              if (recentArtistEntries.isNotEmpty) ...[
                if (recentQueries.isNotEmpty)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: VyraDashedDivider(),
                    ),
                  ),
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(18, 4, 18, 8),
                    child: _SectionLabel(text: 'Recent artists'),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  sliver: SliverList.builder(
                    itemCount: recentArtistEntries.length,
                    itemBuilder: (context, index) {
                      final entry = recentArtistEntries[index];
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        highlightColor: pressHighlight,
                        splashColor: pressHighlight,
                        onTap: () => widget.onOpenArtist(
                          entry.summary.name as String,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 7,
                          ),
                          child: Row(
                            children: [
                              VyraArtistAvatar(
                                size: 44,
                                albumId: entry.representativeAlbumId as String,
                                contentUri:
                                    entry.representativeContentUri as String,
                                filePath: entry.representativeFilePath as String,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    VyraFadingText(
                                      entry.summary.name as String,
                                      style: TextStyle(
                                        color: tokens.textPrimary,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      '${entry.songCount} ${entry.songCount == 1 ? 'track' : 'tracks'}',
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
                      );
                    },
                  ),
                ),
              ],
            ] else if (results.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 100),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.search_off_rounded,
                          size: 42,
                          color: tokens.textDisabled,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'No results for "$query"',
                          style: TextStyle(
                            color: tokens.textSecondary,
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else ...[
              // SONGS (44px rounded 10px cover, right-edge fade, NO ⋮, NO duration)
              if (showSongs && results.songs.isNotEmpty) ...[
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(18, 12, 18, 8),
                    child: _SectionLabel(text: 'Songs'),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  sliver: SliverList.builder(
                    itemCount: results.songs.length,
                    itemBuilder: (context, index) {
                      final song = results.songs[index];
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        highlightColor: pressHighlight,
                        splashColor: pressHighlight,
                        onTap: () {
                          _focusNode.unfocus();
                          ref.read(recentSearchesProvider.notifier).add(query);
                          ref
                              .read(vyraAudioHandlerProvider)
                              .playQueue(results.songs, startIndex: index);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 7,
                          ),
                          child: Row(
                            children: [
                              VyraArtworkImage.fromSong(
                                song,
                                sizePx: 160,
                                width: 44,
                                height: 44,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    VyraFadingText(
                                      song.title,
                                      style: TextStyle(
                                        color: tokens.textPrimary,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    VyraFadingText(
                                      song.artist,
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
                      );
                    },
                  ),
                ),
              ],

              // ALBUMS (2-col square grid, radius 14px, subtle hairline rim)
              if (showAlbums && results.albums.isNotEmpty) ...[
                if (showSongs && results.songs.isNotEmpty)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: VyraDashedDivider(),
                    ),
                  ),
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(18, 4, 18, 12),
                    child: _SectionLabel(text: 'Albums'),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverLayoutBuilder(
                    builder: (context, constraints) {
                      final tileW = (constraints.crossAxisExtent - 12) / 2;
                      final extent = tileW + 54.0 * textScale;
                      return SliverGrid.builder(
                        itemCount: results.albums.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 14,
                          mainAxisExtent: extent,
                        ),
                        itemBuilder: (context, index) {
                          final album = results.albums[index];
                          final first = album.tracks.firstOrNull;
                          return VyraPressScale(
                            onTap: () {
                              _focusNode.unfocus();
                              widget.onOpenAlbum(album.id);
                            },
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AspectRatio(
                                  aspectRatio: 1,
                                  child: VyraArtworkImage(
                                    songId: first?.id ?? '',
                                    albumId: album.id,
                                    albumName: album.title,
                                    contentUri: first?.contentUri ?? '',
                                    filePath: first?.filePath ?? '',
                                    fileSize: first?.sizeBytes ?? 0,
                                    dateModified: first?.dateModified ?? 0,
                                    isAlbumEntity: true,
                                    sizePx: 380,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                VyraFadingText(
                                  album.title,
                                  style: TextStyle(
                                    color: tokens.textPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                VyraFadingText(
                                  album.artist,
                                  style: TextStyle(
                                    color: tokens.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],

              // ARTISTS (44px circle avatar + hairline rim + "X track(s)", NO ⋮)
              if (showArtists && results.artists.isNotEmpty) ...[
                if ((showSongs && results.songs.isNotEmpty) ||
                    (showAlbums && results.albums.isNotEmpty))
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: VyraDashedDivider(),
                    ),
                  ),
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(18, 4, 18, 8),
                    child: _SectionLabel(text: 'Artists'),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  sliver: SliverList.builder(
                    itemCount: results.artists.length,
                    itemBuilder: (context, index) {
                      final entry = results.artists[index];
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        highlightColor: pressHighlight,
                        splashColor: pressHighlight,
                        onTap: () {
                          _focusNode.unfocus();
                          ref.read(recentSearchesProvider.notifier).add(query);
                          ref
                              .read(recentArtistsProvider.notifier)
                              .add(entry.summary.name);
                          widget.onOpenArtist(entry.summary.name);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 7,
                          ),
                          child: Row(
                            children: [
                              VyraArtistAvatar(
                                size: 44,
                                albumId: entry.representativeAlbumId,
                                contentUri: entry.representativeContentUri,
                                filePath: entry.representativeFilePath,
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
                                      '${entry.songCount} ${entry.songCount == 1 ? 'track' : 'tracks'}',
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
                      );
                    },
                  ),
                ),
              ],

              // FOLDERS (3D mini folder icon box + name + "X song(s)")
              if (showFolders && results.folders.isNotEmpty) ...[
                if ((showSongs && results.songs.isNotEmpty) ||
                    (showAlbums && results.albums.isNotEmpty) ||
                    (showArtists && results.artists.isNotEmpty))
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: VyraDashedDivider(),
                    ),
                  ),
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(18, 4, 18, 8),
                    child: _SectionLabel(text: 'Folders'),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  sliver: SliverList.builder(
                    itemCount: results.folders.length,
                    itemBuilder: (context, index) {
                      final folder = results.folders[index];
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        highlightColor: pressHighlight,
                        splashColor: pressHighlight,
                        onTap: () {
                          _focusNode.unfocus();
                          ref.read(recentSearchesProvider.notifier).add(query);
                          widget.onOpenFolder?.call(folder.path);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 7,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: isDark
                                        ? const [
                                            Color(0xFF393652),
                                            Color(0xFF232234),
                                          ]
                                        : const [
                                            Color(0xFFE7E8FA),
                                            Color(0xFFD0D4F5),
                                          ],
                                  ),
                                  border: Border.all(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.12)
                                        : Colors.black.withValues(alpha: 0.06),
                                    width: 0.7,
                                  ),
                                ),
                                child: Icon(
                                  Icons.folder_rounded,
                                  size: 24,
                                  color: isDark
                                      ? const Color(0xFFBAC4FF)
                                      : const Color(0xFF4F5FD5),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    VyraFadingText(
                                      folder.name,
                                      style: TextStyle(
                                        color: tokens.textPrimary,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      '${folder.songs.length} ${folder.songs.length == 1 ? 'song' : 'songs'}',
                                      style: TextStyle(
                                        color: tokens.textMuted,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                                color: tokens.textMuted,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],

            SliverToBoxAdapter(
              child: SizedBox(
                height: MediaQuery.paddingOf(context).bottom + 176,
              ),
            ),
          ],
        ),

        // Continuous scroll-adaptive header scrim, fading title & docking 50px pill bar!
        ValueListenableBuilder<double>(
          valueListenable: _dockProgress,
          builder: (context, t, _) {
            final hasBack = widget.onBack != null;
            final barTop = lerpDouble(topPad + 98, topPad + 7, t)!;
            final barLeft = hasBack ? lerpDouble(16.0, 68.0, t)! : 16.0;
            final barRight = hasBack ? 16.0 : lerpDouble(16.0, 68.0, t)!;
            final scrimH = lerpDouble(topPad + 162, topPad + 68, t)!;
            final titleOpacity = (1.0 - t * 1.4).clamp(0.0, 1.0);
            final titleShiftY = -16.0 * t;

            return Stack(
              children: [
                // Top gradient scrim
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: scrimH,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.0, 0.72, 1.0],
                          colors: [
                            tokens.canvas.withValues(alpha: 0.96),
                            tokens.canvas.withValues(alpha: 0.88),
                            tokens.canvas.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Scroll-adaptive circular < Back pill when pushed from Songs or 3-Island Search
                if (hasBack)
                  Positioned(
                    top: topPad + 10,
                    left: 16,
                    child: VyraPressScale(
                      pressedScale: 0.90,
                      onTap: widget.onBack,
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: t > 0.25
                              ? (isDark
                                  ? const Color(0xFF1E1E24)
                                      .withValues(alpha: 0.94)
                                  : Colors.white.withValues(alpha: 0.94))
                              : Colors.transparent,
                          border: t > 0.25
                              ? Border.all(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.14)
                                      : Colors.black.withValues(alpha: 0.08),
                                  width: 0.7,
                                )
                              : null,
                          boxShadow: t > 0.25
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

                // "Search" title gliding up & fading out
                if (titleOpacity > 0.01)
                  Positioned(
                    top: topPad + 54 + titleShiftY,
                    left: 16,
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: titleOpacity,
                        child: Text(
                          'Search',
                          style: TextStyle(
                            color: tokens.textPrimary,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                    ),
                  ),

                // Elevated 50px Pill Search Bar interpolating cleanly beside back/settings pill
                Positioned(
                  key: const ValueKey('search_docking_bar'),
                  top: barTop,
                  left: barLeft,
                  right: barRight,
                  height: 50,
                  child: Container(
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1C1C22) : Colors.white,
                      borderRadius: BorderRadius.circular(25),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : Colors.black.withValues(alpha: 0.08),
                        width: 0.7,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.34 : 0.08,
                          ),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.only(left: 8, right: 9),
                    child: Row(
                      children: [
                        // Leading 34×34 rotating iridescent rainbow sweep-gradient ring
                        SizedBox(
                          width: 34,
                          height: 34,
                          child: AnimatedBuilder(
                            animation: _ringController,
                            builder: (context, child) {
                              return CustomPaint(
                                painter: _IridescentRingPainter(
                                  angle: _ringController.value * 2 * math.pi,
                                  innerColor: isDark
                                      ? const Color(0xFF1C1C22)
                                      : Colors.white,
                                ),
                                child: child,
                              );
                            },
                            child: Center(
                              child: Icon(
                                Icons.search_rounded,
                                size: 18,
                                color: tokens.textPrimary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _textController,
                            focusNode: _focusNode,
                            textInputAction: TextInputAction.search,
                            onChanged: (v) => ref
                                .read(searchQueryProvider.notifier)
                                .setQuery(v),
                            onSubmitted: (v) =>
                                ref.read(recentSearchesProvider.notifier).add(v),
                            style: TextStyle(
                              color: tokens.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              hintText: 'SONGS, ALBUMS AND ARTISTS',
                              hintStyle: TextStyle(
                                color: isDark
                                    ? tokens.textMuted
                                    : const Color(0xFF7A7A84),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                        ),
                        // Animated 26×26 circular ✕ clear button
                        AnimatedScale(
                          scale: hasQuery ? 1.0 : 0.0,
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutBack,
                          child: GestureDetector(
                            onTap: () {
                              _textController.clear();
                              ref.read(searchQueryProvider.notifier).clear();
                            },
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isDark
                                    ? const Color(0xFF32323A)
                                    : const Color(0xFFD8D8E0),
                              ),
                              child: Icon(
                                Icons.close_rounded,
                                size: 15,
                                color: tokens.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _IridescentRingPainter extends CustomPainter {
  const _IridescentRingPainter({
    required this.angle,
    required this.innerColor,
  });

  final double angle;
  final Color innerColor;

  static const _colors = [
    Color(0xFF22D3EE), // Cyan
    Color(0xFF3B82F6), // Blue
    Color(0xFF8B5CF6), // Violet
    Color(0xFFEC4899), // Pink
    Color(0xFFF43F5E), // Magenta
    Color(0xFF22D3EE), // Back to Cyan
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = size.center(Offset.zero);
    final ringPaint = Paint()
      ..shader = SweepGradient(
        colors: _colors,
        transform: GradientRotation(angle),
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6;

    canvas.drawCircle(center, size.shortestSide / 2 - 1.6, ringPaint);
    canvas.drawCircle(
      center,
      size.shortestSide / 2 - 3.0,
      Paint()..color = innerColor,
    );
  }

  @override
  bool shouldRepaint(covariant _IridescentRingPainter oldDelegate) =>
      oldDelegate.angle != angle || oldDelegate.innerColor != innerColor;
}

/// Wide horizontal diffused cool-silver radial aura fading smoothly into pure
/// `#FFFFFF` (or `#0A0A0D` in Dark Mode) with centered `84×84` floating circle.
class _FindYourSoundEmptyState extends StatelessWidget {
  const _FindYourSoundEmptyState();

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;

    return Stack(
      alignment: Alignment.center,
      children: [
        // Wide soft horizontal cool-silver ambient radial aura
        Positioned.fill(
          child: IgnorePointer(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 100),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.center,
                    radius: 0.72,
                    colors: [
                      isDark
                          ? const Color(0xFF3E4454).withValues(alpha: 0.36)
                          : const Color(0xFFD9DCDF).withValues(alpha: 0.62),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 100),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 84×84 elevated floating white circle
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark ? const Color(0xFF1F1F26) : Colors.white,
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.12)
                        : Colors.black.withValues(alpha: 0.05),
                    width: 0.7,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.48 : 0.10,
                      ),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.search_rounded,
                  size: 36,
                  color: tokens.textPrimary,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Find your sound',
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Songs, albums and artists,\nall on your phone.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isDark ? tokens.textMuted : const Color(0xFF7A7A84),
                  fontSize: 14.5,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? const Color(0xFF2C2C34) : const Color(0xFFE5E5EB))
              : (isDark ? const Color(0xFF16161B) : Colors.white),
          borderRadius: BorderRadius.circular(50),
          border: Border.all(
            color: selected
                ? Colors.transparent
                : (isDark ? const Color(0xFF2A2A32) : const Color(0xFFDEDEE4)),
            width: 1.0,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: selected ? tokens.textPrimary : tokens.textMuted,
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              letterSpacing: 0.4,
              fontFeatures: VyraTheme.tabularFigures,
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: VyraTheme.of(context).textPrimary,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
    );
  }
}
