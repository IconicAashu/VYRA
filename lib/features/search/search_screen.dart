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
import '../root/pinned_settings_gear.dart';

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
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  final _scrollController = ScrollController();
  final _textController = TextEditingController();
  final _focusNode = FocusNode();
  final _dockProgress = ValueNotifier<double>(0.0);
  final _isFocused = ValueNotifier<bool>(false);

  bool _isScrolled = false;
  double _lastOffset = 0;
  bool _canScroll = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    _focusNode.addListener(_handleFocusChange);
  }

  void _handleFocusChange() {
    _isFocused.value = _focusNode.hasFocus;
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
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _textController.dispose();
    _focusNode.removeListener(_handleFocusChange);
    _focusNode.dispose();
    _dockProgress.dispose();
    _isFocused.dispose();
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
    final hasResults = results.songs.isNotEmpty ||
        results.albums.isNotEmpty ||
        results.artists.isNotEmpty ||
        results.folders.isNotEmpty;
    final canScroll = hasQuery && hasResults;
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
    final topHeaderHeight =
        topPad +
            VyraTabLayout.tabHeaderTopOffset +
            110 +
            (textScale - 1.0) * 14;
    final pressHighlight =
        isDark ? const Color(0xFF141419) : const Color(0xFFEFEFF4);

    return Stack(
      children: [
        // Scrollable body
        CustomScrollView(
          controller: _scrollController,
          scrollCacheExtent: const ScrollCacheExtent.pixels(550),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: canScroll
              ? vyraScrollPhysics
              : const NeverScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(height: topHeaderHeight),
            ),

            // Compact Scope Filter Pills: All · Songs · Albums · Artists (always clean & visible)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      _FilterChipPill(
                        label: 'All',
                        selected: filter == VyraSearchFilter.all,
                        onTap: () => ref
                            .read(searchFilterProvider.notifier)
                            .select(VyraSearchFilter.all),
                      ),
                      const SizedBox(width: 8),
                      _FilterChipPill(
                        label: hasQuery
                            ? 'Songs · ${results.songs.length}'
                            : 'Songs',
                        selected: filter == VyraSearchFilter.songs,
                        onTap: () => ref
                            .read(searchFilterProvider.notifier)
                            .select(VyraSearchFilter.songs),
                      ),
                      const SizedBox(width: 8),
                      _FilterChipPill(
                        label: hasQuery
                            ? 'Albums · ${results.albums.length}'
                            : 'Albums',
                        selected: filter == VyraSearchFilter.albums,
                        onTap: () => ref
                            .read(searchFilterProvider.notifier)
                            .select(VyraSearchFilter.albums),
                      ),
                      const SizedBox(width: 8),
                      _FilterChipPill(
                        label: hasQuery
                            ? 'Artists · ${results.artists.length}'
                            : 'Artists',
                        selected: filter == VyraSearchFilter.artists,
                        onTap: () => ref
                            .read(searchFilterProvider.notifier)
                            .select(VyraSearchFilter.artists),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            if (!hasQuery && !hasRecents)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(24, 0, 24, 150),
                  child: _FindYourSoundEmptyState(),
                ),
              )
            else if (!hasQuery && hasRecents) ...[
              if (recentQueries.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'RECENT',
                                style: TextStyle(
                                  color: tokens.textMuted,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                minimumSize: const Size(0, 28),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                              ),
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
                                  color: tokens.textSecondary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        for (final q in recentQueries.take(5))
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            highlightColor: pressHighlight,
                            splashColor: pressHighlight,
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
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.schedule_rounded,
                                    size: 17,
                                    color: tokens.textMuted,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      q,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: tokens.textPrimary,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => ref
                                        .read(recentSearchesProvider.notifier)
                                        .remove(q),
                                    child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: Icon(
                                        Icons.close_rounded,
                                        size: 16,
                                        color: tokens.textMuted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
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
                height: MediaQuery.paddingOf(context).bottom +
                    VyraTabLayout.scrollBottomClearance,
              ),
            ),
          ],
        ),

        // Continuous scroll-adaptive header scrim, fading title & docking 50px pill bar!
        ValueListenableBuilder<double>(
          valueListenable: _dockProgress,
          builder: (context, t, _) {
            final hasBack = widget.onBack != null;
            final barTop = lerpDouble(
              topPad + VyraTabLayout.tabHeaderTopOffset + 44,
              topPad + 7,
              t,
            )!;
            final barLeft = hasBack ? lerpDouble(16.0, 68.0, t)! : 16.0;
            final barRight = hasBack ? 16.0 : lerpDouble(16.0, 68.0, t)!;
            final scrimH = lerpDouble(
              topPad + VyraTabLayout.tabHeaderTopOffset + 104,
              topPad + 64,
              t,
            )!;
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
                    top: topPad + VyraTabLayout.tabHeaderTopOffset + titleShiftY,
                    left: 16,
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: titleOpacity,
                        child: Text(
                          'Search',
                          style: TextStyle(
                            color: tokens.textPrimary,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                          ),
                        ),
                      ),
                    ),
                  ),

                // Upgraded 52px Capsule Search Bar with smooth focus rim animation
                Positioned(
                  key: const ValueKey('search_docking_bar'),
                  top: barTop,
                  left: barLeft,
                  right: barRight,
                  height: 52,
                  child: ValueListenableBuilder<bool>(
                    valueListenable: _isFocused,
                    builder: (_, focused, _) => AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      decoration: BoxDecoration(
                        color: isDark
                            ? (focused
                                ? const Color(0xFF101015)
                                : const Color(0xFF0B0B0E))
                            : Colors.white,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: isDark
                              ? (focused
                                  ? const Color(0x52FFFFFF)
                                  : const Color(0x22FFFFFF))
                              : (focused
                                  ? const Color(0x38141416)
                                  : const Color(0x0E141416)),
                          width: 1.0,
                        ),
                        boxShadow: isDark
                            ? (focused
                                ? const [
                                    BoxShadow(
                                      color: Color(0x18FFFFFF),
                                      blurRadius: 16,
                                      spreadRadius: -2,
                                    ),
                                  ]
                                : null)
                            : tokens.softCardShadow,
                      ),
                      padding: const EdgeInsets.only(left: 16, right: 10),
                      child: Row(
                        children: [
                          Icon(
                            Icons.search_rounded,
                            size: 20,
                            color: focused
                                ? tokens.textPrimary
                                : tokens.textSecondary,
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
                              onSubmitted: (v) => ref
                                  .read(recentSearchesProvider.notifier)
                                  .add(v),
                              style: TextStyle(
                                color: tokens.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                decoration: TextDecoration.none,
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                contentPadding: EdgeInsets.zero,
                                hintText: 'Search songs, albums, artists',
                                hintStyle: TextStyle(
                                  color: tokens.textMuted,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                          ),
                          // Animated circular ✕ clear button
                          AnimatedScale(
                            scale: hasQuery ? 1.0 : 0.0,
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOutBack,
                            child: GestureDetector(
                              key: const ValueKey('search_clear_button'),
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
                                      ? const Color(0xFF1A1A22)
                                      : const Color(0xFFEAE9E4),
                                  border: Border.all(
                                    color: tokens.divider,
                                    width: 0.8,
                                  ),
                                ),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 14,
                                  color: tokens.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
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

class _FindYourSoundEmptyState extends StatelessWidget {
  const _FindYourSoundEmptyState();

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 78,
            height: 78,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? const Color(0xFF0C0C10) : Colors.white,
              border: Border.all(
                color: isDark
                    ? const Color(0x22FFFFFF)
                    : const Color(0x10141416),
                width: 1.0,
              ),
              boxShadow: isDark
                  ? const [
                      BoxShadow(
                        color: Color(0x22FFFFFF),
                        blurRadius: 28,
                        spreadRadius: -14,
                      ),
                    ]
                  : const [
                      BoxShadow(
                        color: Color(0x0E141416),
                        blurRadius: 24,
                        offset: Offset(0, 10),
                      ),
                    ],
            ),
            child: Icon(
              Icons.album_outlined,
              size: 32,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Find tracks in your library',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 19,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              decoration: TextDecoration.none,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Type a title, album, or artist name',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: tokens.textMuted,
              fontSize: 13.5,
              height: 1.4,
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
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
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? Colors.white : const Color(0xFF141416))
              : (isDark ? const Color(0xFF0C0C10) : const Color(0xFFEAE9E4)),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? Colors.transparent
                : (isDark
                    ? const Color(0x1CFFFFFF)
                    : const Color(0x0E141416)),
            width: 1.0,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: selected
                  ? (isDark ? Colors.black : Colors.white)
                  : tokens.textSecondary,
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              letterSpacing: 0.2,
              fontFeatures: VyraTheme.tabularFigures,
              decoration: TextDecoration.none,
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
