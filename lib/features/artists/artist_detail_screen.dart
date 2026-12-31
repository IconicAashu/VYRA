import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/library_aggregator.dart';
import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/liquid_glass_surface.dart';
import '../../ui/components/song_options_sheet.dart';
import '../../ui/components/vyra_artwork_image.dart';
import '../../ui/components/vyra_dividers.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/components/vyra_song_row.dart';
import '../../ui/components/vyra_stretchy_hero_scaffold.dart';
import '../../ui/theme/vyra_theme.dart';
import '../../widgets/vyra_ios_menu.dart';
import '../media_photos/custom_photo_picker_sheet.dart';
import '../media_photos/online_photo_search_service.dart';

enum _ArtistTrackSort {
  fileName('FILE NAME'),
  title('TITLE'),
  mostPlayed('MOST PLAYED'),
  album('ALBUM'),
  dateAdded('DATE ADDED');

  const _ArtistTrackSort(this.label);
  final String label;
}

/// 1:1 `ArtistDetailScreen` built on `VyraStretchyHeroScaffold`:
/// - Glitch-free rubber-band pull-down stretch (`heroFraction: 0.49`,
///   `Alignment(0.0, -0.45)` keeps faces/heads cleanly framed below status bar!)
/// - Persistent custom `Artist picture` hero & transparent `Artist logo` PNG
/// - Header row: Logo/Name + accented `"X album(s) · Y song(s)"` + `▶` & `⋮`
/// - `Albums` section (`112×112` `radius: 14`, `32×32` `↓` toggle ONLY when >= 2)
/// - Centered 3 frosted metadata chips (`↓₁ FILE NAME ⌄` | `X SONG(S)` | `X MIN`)
/// - Open tracklist (`44×44` `radius: 10` covers + `VyraFadingText` + `⋮`)
/// - Exact 6-option floating Artist `More (⋮)` popup (`SpringSimulation(0.82, 420)`)
class ArtistDetailScreen extends ConsumerStatefulWidget {
  const ArtistDetailScreen({
    super.key,
    required this.artistName,
    required this.onOpenAlbum,
  });

  final String artistName;
  final void Function(String albumId) onOpenAlbum;

  @override
  ConsumerState<ArtistDetailScreen> createState() => _ArtistDetailScreenState();
}

class _ArtistDetailScreenState extends ConsumerState<ArtistDetailScreen> {
  final _moreBtnKey = GlobalKey();
  _ArtistTrackSort _trackSort = _ArtistTrackSort.fileName;
  bool _albumsExpanded = false;

  List<Song> _sortTracks(List<Song> tracks) {
    final list = List<Song>.of(tracks);
    list.sort((a, b) => switch (_trackSort) {
          _ArtistTrackSort.fileName => a.filePath
              .split(RegExp(r'[/\\]'))
              .last
              .toLowerCase()
              .compareTo(b.filePath.split(RegExp(r'[/\\]')).last.toLowerCase()),
          _ArtistTrackSort.title =>
            a.title.toLowerCase().compareTo(b.title.toLowerCase()),
          _ArtistTrackSort.mostPlayed => b.playCount.compareTo(a.playCount),
          _ArtistTrackSort.album =>
            a.album.toLowerCase().compareTo(b.album.toLowerCase()),
          _ArtistTrackSort.dateAdded => b.dateAdded.compareTo(a.dateAdded),
        });
    return list;
  }

  Future<void> _handlePickArtistLogo(String? currentLogoPath) async {
    if (currentLogoPath != null && currentLogoPath.isNotEmpty) {
      final choice = await _showReplaceOrResetDialog(
        title: 'Artist logo',
        resetLabel: 'Reset to text',
      );
      if (choice == 'reset') {
        await ref
            .read(artistCustomizationsProvider.notifier)
            .setLogoPath(widget.artistName, null);
        ref.read(vyraToastProvider.notifier).show('Artist logo reset');
        return;
      } else if (choice != 'pick') {
        return;
      }
    }
    final picked = await ref
        .read(vyraPlatformBridgeProvider)
        .pickImageFile(prefix: 'artist_logo');
    if (picked != null && picked.isNotEmpty) {
      await ref
          .read(artistCustomizationsProvider.notifier)
          .setLogoPath(widget.artistName, picked);
      ref.read(vyraToastProvider.notifier).show('Artist logo updated');
    }
  }

  Future<void> _handlePickArtistPicture(String? currentPicPath) async {
    final hasCustom = currentPicPath != null && currentPicPath.isNotEmpty;
    await showVyraCustomPhotoSourceSheet(
      context: context,
      ref: ref,
      kind: OnlinePhotoTargetKind.artist,
      entityKey: LibraryAggregator.normalize(widget.artistName),
      title: widget.artistName,
      initialSearchQuery: widget.artistName,
      hasCustomPhoto: hasCustom,
      onPathSelected: (picked) => ref
          .read(artistCustomizationsProvider.notifier)
          .setPicturePath(widget.artistName, picked),
    );
  }

  Future<String?> _showReplaceOrResetDialog({
    required String title,
    required String resetLabel,
  }) {
    final tokens = VyraTheme.of(context);
    return showDialog<String>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.isDark ? const Color(0xFF1E1E24) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          title,
          style: TextStyle(
            color: tokens.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'reset'),
            child: Text(resetLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'pick'),
            child: const Text('Choose image'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddAllToPlaylistDialog(List<Song> tracks) async {
    final tokens = VyraTheme.of(context);
    final playlists = ref.read(playlistsProvider);
    final songIds = tracks.map((t) => t.id).toList(growable: false);
    if (songIds.isEmpty) return;

    await showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.isDark ? const Color(0xFF1E1E24) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Add all to playlist',
          style: TextStyle(
            color: tokens.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: playlists.isEmpty
            ? Text(
                'Create a playlist on Home first to add artist tracks.',
                style: TextStyle(color: tokens.textSecondary, fontSize: 14),
              )
            : SizedBox(
                width: 280,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: playlists
                      .map(
                        (pl) => ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          leading: Icon(
                            Icons.queue_music_rounded,
                            color: tokens.textPrimary,
                          ),
                          title: Text(
                            pl.title,
                            style: TextStyle(
                              color: tokens.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onTap: () async {
                            Navigator.pop(ctx);
                            await ref
                                .read(playlistsProvider.notifier)
                                .addSongs(pl.id, songIds);
                            ref
                                .read(vyraToastProvider.notifier)
                                .show('Added to ${pl.title}');
                          },
                        ),
                      )
                      .toList(),
                ),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _openMorePopup({
    required BuildContext context,
    required List<Song> tracks,
    required String? logoPath,
    required String? picPath,
  }) async {
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;
    bridge.triggerHaptic(type: 'click', enabled: haptics);

    await showVyraIosMenuSheet<void>(
      context: context,
      header: VyraIosMenuHeader(
        artworkPath: picPath,
        song: picPath == null ? tracks.firstOrNull : null,
        title: widget.artistName,
        subtitle:
            '${tracks.length} ${tracks.length == 1 ? 'song' : 'songs'}',
        leadingIcon: Icons.person_rounded,
        circularArtwork: true,
      ),
      quickActions: [
        VyraIosQuickAction(
          icon: Icons.shuffle_rounded,
          label: 'Shuffle',
          onTap: () {
            if (tracks.isEmpty) return;
            final shuffled = List<Song>.of(tracks)..shuffle();
            ref.read(vyraAudioHandlerProvider).playQueue(shuffled);
          },
        ),
        VyraIosQuickAction(
          icon: Icons.playlist_play_rounded,
          label: 'Play next',
          onTap: () {
            final audio = ref.read(vyraAudioHandlerProvider);
            for (final t in tracks.reversed) {
              audio.playNext(t);
            }
            ref.read(vyraToastProvider.notifier).show('Playing next');
          },
        ),
        VyraIosQuickAction(
          icon: Icons.playlist_add_rounded,
          label: 'Playlist',
          onTap: () => _showAddAllToPlaylistDialog(tracks),
        ),
      ],
      items: [
        VyraIosMenuItem(
          label: 'Add to queue',
          icon: Icons.queue_music_rounded,
          onTap: () {
            final audio = ref.read(vyraAudioHandlerProvider);
            for (final t in tracks) {
              audio.addToQueue(t);
            }
            ref.read(vyraToastProvider.notifier).show('Added to queue');
          },
        ),
        VyraIosMenuItem(
          label: 'Artist logo',
          icon: Icons.edit_outlined,
          onTap: () => _handlePickArtistLogo(logoPath),
        ),
        VyraIosMenuItem(
          label: picPath != null && picPath.isNotEmpty
              ? 'Change artist photo'
              : 'Add artist photo',
          icon: Icons.image_outlined,
          onTap: () => _handlePickArtistPicture(picPath),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final lib = ref.watch(aggregatedLibraryProvider);
    final key = LibraryAggregator.normalize(widget.artistName);
    final custom = ref.watch(artistCustomizationsProvider)[key];

    final tracks = lib.songs
        .where((s) => LibraryAggregator.normalize(s.artist) == key)
        .toList(growable: false);
    final albums = lib.albums
        .where((a) =>
            LibraryAggregator.normalize(a.artist) == key ||
            a.tracks.any((t) => LibraryAggregator.normalize(t.artist) == key))
        .toList(growable: false);
    final sortedTracks = _sortTracks(tracks);
    final activeSongId = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.currentSong?.id),
    );
    final isPlaying = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.isPlaying ?? false),
    );

    final heroSong = tracks.firstOrNull;
    final paletteAsync = heroSong != null
        ? ref.watch(
            vyraPaletteProvider(
              ArtworkRequest.fromSong(heroSong, sizePx: 64),
            ),
          )
        : const AsyncValue<ArtworkPalette?>.data(null);
    final seedColor = paletteAsync.value != null
        ? Color(paletteAsync.value!.primaryArgb)
        : null;

    final screenBg = VyraTheme.detailCanvasFromSeed(
      seed: seedColor,
      isDark: isDark,
      fallbackLight: const Color(0xFFF1E4D8),
      fallbackDark: const Color(0xFF141114),
    );
    final accentColor = seedColor != null
        ? Color.lerp(
            isDark ? Colors.white : Colors.black,
            seedColor,
            0.78,
          )!
        : tokens.accent;

    final totalMinutes =
        tracks.fold<int>(0, (sum, t) => sum + t.durationMs) ~/ 60000;
    final countSubtitle = LibraryAggregator.formatArtistCounts(
      albumCount: albums.length,
      songCount: tracks.length,
    );

    final hasCustomPic = custom?.picturePath != null &&
        custom!.picturePath!.isNotEmpty &&
        File(custom.picturePath!).existsSync();
    final hasCustomLogo = custom?.logoPath != null &&
        custom!.logoPath!.isNotEmpty &&
        File(custom.logoPath!).existsSync();

    final heroChild = hasCustomPic
        ? Image.file(
            File(custom.picturePath!),
            fit: BoxFit.cover,
            alignment: const Alignment(0.0, -0.45),
            errorBuilder: (_, _, _) => heroSong != null
                ? VyraArtworkImage.fromSong(
                    heroSong,
                    sizePx: 900,
                    borderRadius: BorderRadius.zero,
                    showBorder: false,
                    alignment: const Alignment(0.0, -0.45),
                  )
                : ColoredBox(color: tokens.artistPlaceholderBg),
          )
        : (heroSong != null
            ? VyraArtworkImage.fromSong(
                heroSong,
                sizePx: 900,
                borderRadius: BorderRadius.zero,
                showBorder: false,
                alignment: const Alignment(0.0, -0.45),
              )
            : ColoredBox(color: tokens.artistPlaceholderBg));

    return VyraStretchyHeroScaffold(
      canvasColor: screenBg,
      heroFraction: 0.49,
      heroAlignment: const Alignment(0.0, -0.45),
      heroChild: heroChild,
      slivers: [
        // Artist header row: Custom transparent Logo PNG (or bold 26px Name) + subtitle + ▶ & ⋮
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (hasCustomLogo)
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 46),
                          child: Image.file(
                            File(custom.logoPath!),
                            fit: BoxFit.contain,
                            alignment: Alignment.centerLeft,
                            errorBuilder: (_, _, _) => Text(
                              widget.artistName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: tokens.textPrimary,
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                        )
                      else
                        Text(
                          widget.artistName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tokens.textPrimary,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                      const SizedBox(height: 3),
                      Text(
                        countSubtitle,
                        style: TextStyle(
                          color: accentColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                VyraPressScale(
                  pressedScale: 0.90,
                  onTap: () {
                    if (sortedTracks.isNotEmpty) {
                      ref
                          .read(vyraAudioHandlerProvider)
                          .playQueue(sortedTracks);
                    }
                  },
                  child: LiquidGlassSurface(
                    width: 42,
                    height: 42,
                    borderRadius: BorderRadius.circular(50),
                    tintColor: isDark
                        ? Colors.white.withValues(alpha: 0.16)
                        : Colors.white.withValues(alpha: 0.88),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      color: tokens.textPrimary,
                      size: 24,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                VyraPressScale(
                  pressedScale: 0.90,
                  onTap: () => _openMorePopup(
                    context: context,
                    tracks: sortedTracks,
                    logoPath: custom?.logoPath,
                    picPath: custom?.picturePath,
                  ),
                  child: Container(
                    key: _moreBtnKey,
                    child: LiquidGlassSurface(
                      width: 42,
                      height: 42,
                      borderRadius: BorderRadius.circular(50),
                      tintColor: isDark
                          ? Colors.white.withValues(alpha: 0.16)
                          : Colors.white.withValues(alpha: 0.88),
                      child: Icon(
                        Icons.more_vert_rounded,
                        color: tokens.textPrimary,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Albums section (`112×112` `radius: 14`, `32×32` `↓` toggle ONLY when >= 2!)
        if (albums.isNotEmpty)
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 2, 16, 10),
                  child: Row(
                    children: [
                      Text(
                        'Albums',
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      if (albums.length >= 2)
                        GestureDetector(
                          onTap: () => setState(
                            () => _albumsExpanded = !_albumsExpanded,
                          ),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.14)
                                  : Colors.white.withValues(alpha: 0.72),
                            ),
                            child: AnimatedRotation(
                              turns: _albumsExpanded ? 0.5 : 0.0,
                              duration: const Duration(milliseconds: 220),
                              child: Icon(
                                Icons.arrow_downward_rounded,
                                size: 16,
                                color: tokens.textPrimary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (_albumsExpanded)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 14,
                      children: albums.map((album) {
                        final w =
                            (MediaQuery.sizeOf(context).width - 44) / 2;
                        final f = album.tracks.firstOrNull;
                        return SizedBox(
                          width: w,
                          child: VyraPressScale(
                            onTap: () => widget.onOpenAlbum(album.id),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AspectRatio(
                                  aspectRatio: 1,
                                  child: VyraArtworkImage(
                                    albumId: album.id,
                                    contentUri: f?.contentUri ?? '',
                                    filePath: f?.filePath ?? '',
                                    sizePx: 380,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  album.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: tokens.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  )
                else
                  SizedBox(
                    height: 144,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: albums.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final album = albums[index];
                        final f = album.tracks.firstOrNull;
                        return VyraPressScale(
                          onTap: () => widget.onOpenAlbum(album.id),
                          child: SizedBox(
                            width: 112,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                VyraArtworkImage(
                                  albumId: album.id,
                                  contentUri: f?.contentUri ?? '',
                                  filePath: f?.filePath ?? '',
                                  sizePx: 380,
                                  width: 112,
                                  height: 112,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  album.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: tokens.textPrimary,
                                    fontSize: 12.5,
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
                const SizedBox(height: 18),
              ],
            ),
          ),

        // Centered 3 frosted metadata chips (↓₁ FILE NAME ⌄ | X SONGS | X MIN)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                GestureDetector(
                  onTap: () => showVyraIosMenuSheet<void>(
                    context: context,
                    header: const VyraIosMenuHeader(
                      title: 'Sort Tracks',
                      leadingIcon: Icons.sort_rounded,
                    ),
                    items: [
                      for (final o in _ArtistTrackSort.values)
                        VyraIosMenuItem(
                          label: o.label,
                          icon: Icons.sort_rounded,
                          isSelected: _trackSort == o,
                          onTap: () => setState(() => _trackSort = o),
                        ),
                    ],
                  ),
                  child: _ArtistMetaPill(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.sort_rounded,
                          size: 13,
                          color: isDark ? Colors.white70 : accentColor,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _trackSort.label,
                          style: TextStyle(
                            color: isDark ? Colors.white70 : accentColor,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(width: 3),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 14,
                          color: isDark ? Colors.white70 : accentColor,
                        ),
                      ],
                    ),
                  ),
                ),
                _ArtistMetaPill(
                  child: Text(
                    '${tracks.length} ${tracks.length == 1 ? 'SONG' : 'SONGS'}',
                    style: TextStyle(
                      color: isDark ? Colors.white70 : accentColor,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      fontFeatures: VyraTheme.tabularFigures,
                    ),
                  ),
                ),
                _ArtistMetaPill(
                  child: Text(
                    '$totalMinutes MIN',
                    style: TextStyle(
                      color: isDark ? Colors.white70 : accentColor,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      fontFeatures: VyraTheme.tabularFigures,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Open tracklist rows (`44×44` `radius: 10` covers + `VyraFadingText` + `⋮`)
        SliverList.separated(
          itemCount: sortedTracks.length,
          separatorBuilder: (_, _) =>
              const VyraInsetDivider(startIndent: 72, endIndent: 16),
          itemBuilder: (context, index) {
            final song = sortedTracks[index];
            return VyraSongRow(
              song: song,
              rowHeight: 60,
              artworkSize: 44,
              artworkRadius: 10,
              isActive: activeSongId == song.id,
              isPlaying: activeSongId == song.id && isPlaying,
              fadeColor: screenBg,
              onTap: () => ref
                  .read(vyraAudioHandlerProvider)
                  .playQueue(sortedTracks, startIndex: index),
              onMoreTapAt: (pos) => showVyraSongOptionsSheet(
                context: context,
                song: song,
                anchorPosition: pos,
                onShowAlbum: () => widget.onOpenAlbum(song.albumId),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _ArtistMetaPill extends StatelessWidget {
  const _ArtistMetaPill({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = VyraTheme.of(context).isDark;
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.12)
            : Colors.white.withValues(alpha: 0.64),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : Colors.white.withValues(alpha: 0.65),
          width: 0.6,
        ),
      ),
      child: Center(widthFactor: 1.0, child: child),
    );
  }
}
