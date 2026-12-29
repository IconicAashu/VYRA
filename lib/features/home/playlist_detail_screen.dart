import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/add_songs_sheet.dart';
import '../../ui/components/liquid_glass_surface.dart';
import '../../ui/components/song_options_sheet.dart';
import '../../ui/components/vyra_artwork_image.dart';
import '../../ui/components/vyra_dividers.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/components/vyra_song_row.dart';
import '../../ui/components/vyra_stretchy_hero_scaffold.dart';
import '../../ui/theme/vyra_theme.dart';

/// Full PlaylistDetailScreen (hosted inside the tab's nested Navigator — NO duplicate dock!):
/// - When **empty**: clean compact header (`topPad + 108px`) so the 3-layer fanned
///   badge, title, subtitle, and **`+ Add songs`** pill sit cleanly in the visible middle
///   WELL ABOVE the floating Mini-Player & Nav Dock with ZERO scrolling required!
/// - When **non-empty**: dynamic artwork-tinted canvas + guaranteed rubber-band
///   stretchy pull-down hero artwork (`1.0 -> 1.26x`) with 6-stop `dstIn` dissolve.
/// - Clean top status-bar gradient scrim fading in past `scrollOffset > 12px`.
class PlaylistDetailScreen extends ConsumerStatefulWidget {
  const PlaylistDetailScreen({
    super.key,
    required this.playlistId,
    required this.onOpenAlbum,
    required this.onOpenArtist,
  });

  final String playlistId;
  final void Function(String albumId) onOpenAlbum;
  final void Function(String artistName) onOpenArtist;

  @override
  ConsumerState<PlaylistDetailScreen> createState() =>
      _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends ConsumerState<PlaylistDetailScreen> {
  String? _tintedCoverPath;
  Color? _customCoverSeed;

  void _syncCustomCoverSeed(String? path) {
    if (path == _tintedCoverPath) return;
    _tintedCoverPath = path;
    if (path == null || path.isEmpty) {
      _customCoverSeed = null;
      return;
    }
    final file = File(path);
    if (!file.existsSync()) {
      _customCoverSeed = null;
      return;
    }
    ColorScheme.fromImageProvider(
      provider: ResizeImage(FileImage(file), width: 64),
    ).then((scheme) {
      if (!mounted || _tintedCoverPath != path) return;
      setState(() => _customCoverSeed = scheme.primary);
    }).catchError((_) {});
  }

  File? _validCustomCoverFile(Playlist playlist) {
    final p = playlist.customCoverPath;
    if (p == null || p.isEmpty) return null;
    final f = File(p);
    return f.existsSync() ? f : null;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final playlists = ref.watch(playlistsProvider);
    final playlist =
        playlists.where((p) => p.id == widget.playlistId).firstOrNull;
    final allSongs = ref.watch(libraryProvider.select((s) => s.songs));
    final activeSongId = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.currentSong?.id),
    );
    final isPlaying = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.isPlaying ?? false),
    );

    if (playlist == null) {
      return Scaffold(
        backgroundColor: tokens.canvas,
        appBar: AppBar(backgroundColor: tokens.canvas),
        body: const Center(child: Text('Playlist not found')),
      );
    }

    final customCoverFile = _validCustomCoverFile(playlist);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncCustomCoverSeed(customCoverFile?.path);
    });

    final firstSong = playlist.songs.firstOrNull;
    final paletteAsync = (customCoverFile == null && firstSong != null)
        ? ref.watch(
            vyraPaletteProvider(
              ArtworkRequest.fromSong(firstSong, sizePx: 64),
            ),
          )
        : const AsyncValue<ArtworkPalette?>.data(null);

    final seedColor = customCoverFile != null
        ? _customCoverSeed
        : (paletteAsync.value != null
            ? Color(paletteAsync.value!.primaryArgb)
            : null);
    final screenBg = VyraTheme.detailCanvasFromSeed(
      seed: seedColor,
      isDark: tokens.isDark,
      fallbackLight: const Color(0xFFE6ECE2),
      fallbackDark: const Color(0xFF101311),
    );
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final isEmpty = playlist.songs.isEmpty;

    if (isEmpty && customCoverFile == null) {
      // Empty playlist: compact header (topPad + 108px) so "+ Add songs"
      // is centered clearly ABOVE the floating Mini-Player & Nav Dock!
      return ColoredBox(
        color: tokens.canvas,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: topPad + 60),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                    child: _PlaylistHeaderRow(
                      playlist: playlist,
                      isEmpty: true,
                      onPlay: () {},
                      onMore: () => _showPlaylistMenu(
                        context,
                        ref,
                        playlist,
                        allSongs,
                      ),
                    ),
                  ),
                  const VyraInsetDivider(startIndent: 20, endIndent: 20),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: bottomPad + 148),
                      child: Center(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(
                            parent: AlwaysScrollableScrollPhysics(),
                          ),
                          child: _EmptyPlaylistBadge(
                            onAddSongs: () => _openAddSongs(
                              context,
                              ref,
                              playlist,
                              allSongs,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Positioned(
                top: topPad + 8,
                left: 16,
                child: VyraPressScale(
                  pressedScale: 0.90,
                  onTap: () => Navigator.pop(context),
                  child: LiquidGlassSurface(
                    width: 42,
                    height: 42,
                    borderRadius: BorderRadius.circular(50),
                    tintColor: tokens.isDark
                        ? const Color(0xFF1E1E24).withValues(alpha: 0.86)
                        : Colors.white.withValues(alpha: 0.88),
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
        ),
      );
    }

    // Populated OR custom-cover playlist: unified zero-setState VyraStretchyHeroScaffold!
    return VyraStretchyHeroScaffold(
      canvasColor: screenBg,
      heroFraction: 0.45,
      heroAlignment: Alignment.center,
      heroChild: customCoverFile != null
          ? Image.file(
              customCoverFile,
              key: ValueKey('pl_hero_custom_${customCoverFile.path}'),
              fit: BoxFit.cover,
              gaplessPlayback: true,
              cacheWidth: 900,
              errorBuilder: (_, _, _) => firstSong != null
                  ? VyraArtworkImage.fromSong(
                      firstSong,
                      sizePx: 900,
                      borderRadius: BorderRadius.zero,
                      showBorder: false,
                    )
                  : const SizedBox.shrink(),
            )
          : VyraArtworkImage.fromSong(
              firstSong!,
              sizePx: 900,
              borderRadius: BorderRadius.zero,
              showBorder: false,
            ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
            child: _PlaylistHeaderRow(
              playlist: playlist,
              isEmpty: isEmpty,
              onPlay: () => ref
                  .read(vyraAudioHandlerProvider)
                  .playQueue(playlist.songs),
              onMore: () => _showPlaylistMenu(
                context,
                ref,
                playlist,
                allSongs,
              ),
            ),
          ),
        ),
        if (isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 32),
              child: _EmptyPlaylistBadge(
                onAddSongs: () => _openAddSongs(
                  context,
                  ref,
                  playlist,
                  allSongs,
                ),
              ),
            ),
          )
        else
          SliverList.separated(
            itemCount: playlist.songs.length,
            separatorBuilder: (_, _) =>
                const VyraInsetDivider(startIndent: 74, endIndent: 16),
            itemBuilder: (context, index) {
              final song = playlist.songs[index];
              return VyraSongRow(
                song: song,
                isActive: activeSongId == song.id,
                isPlaying: activeSongId == song.id && isPlaying,
                fadeColor: screenBg,
                onTap: () => ref
                    .read(vyraAudioHandlerProvider)
                    .playQueue(playlist.songs, startIndex: index),
                onMoreTapAt: (pos) => showVyraSongOptionsSheet(
                  context: context,
                  song: song,
                  anchorPosition: pos,
                  onShowAlbum: () => widget.onOpenAlbum(song.albumId),
                  onShowArtist: () => widget.onOpenArtist(song.artist),
                ),
              );
            },
          ),
      ],
    );
  }

  Future<void> _openAddSongs(
    BuildContext context,
    WidgetRef ref,
    Playlist playlist,
    List<Song> allSongs,
  ) async {
    final ids = await showVyraAddSongsSheet(
      context: context,
      title: 'Add to ${playlist.title}',
      allSongs: allSongs,
      alreadyIncludedIds: playlist.songs.map((s) => s.id).toSet(),
    );
    if (ids != null && ids.isNotEmpty) {
      await ref.read(playlistsProvider.notifier).addSongs(playlist.id, ids);
      ref
          .read(vyraToastProvider.notifier)
          .show('Added ${ids.length} ${ids.length == 1 ? 'song' : 'songs'}');
    }
  }

  Future<void> _pickCustomCover(
    BuildContext context,
    WidgetRef ref,
    Playlist playlist,
  ) async {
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

  Future<void> _renamePlaylistDialog(
    BuildContext context,
    WidgetRef ref,
    Playlist playlist,
  ) async {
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

  Future<void> _showPlaylistMenu(
    BuildContext context,
    WidgetRef ref,
    Playlist playlist,
    List<Song> allSongs,
  ) async {
    final tokens = VyraTheme.of(context);
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final hasCustomCover = playlist.customCoverPath != null &&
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
                  _pickCustomCover(context, ref, playlist);
                },
              ),
              if (hasCustomCover)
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
                  _renamePlaylistDialog(context, ref, playlist);
                },
              ),
              ListTile(
                leading: Icon(Icons.add_rounded, color: tokens.textPrimary),
                title: Text(
                  'Add songs',
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.none,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _openAddSongs(context, ref, playlist, allSongs);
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
                  if (context.mounted) Navigator.pop(context);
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
}

class _PlaylistHeaderRow extends StatelessWidget {
  const _PlaylistHeaderRow({
    required this.playlist,
    required this.isEmpty,
    required this.onPlay,
    required this.onMore,
  });

  final Playlist playlist;
  final bool isEmpty;
  final VoidCallback onPlay;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                playlist.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                playlist.subtitle.isNotEmpty
                    ? playlist.subtitle
                    : '${playlist.songs.length} ${playlist.songs.length == 1 ? 'song' : 'songs'}',
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Opacity(
          opacity: isEmpty ? 0.42 : 1.0,
          child: VyraPressScale(
            pressedScale: 0.90,
            onTap: isEmpty ? null : onPlay,
            child: LiquidGlassSurface(
              width: 42,
              height: 42,
              borderRadius: BorderRadius.circular(50),
              tintColor: tokens.isDark
                  ? Colors.white.withValues(alpha: 0.16)
                  : Colors.white.withValues(alpha: 0.90),
              child: Icon(
                Icons.play_arrow_rounded,
                color: tokens.textPrimary,
                size: 24,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        VyraPressScale(
          pressedScale: 0.90,
          onTap: onMore,
          child: LiquidGlassSurface(
            width: 42,
            height: 42,
            borderRadius: BorderRadius.circular(50),
            tintColor: tokens.isDark
                ? Colors.white.withValues(alpha: 0.16)
                : Colors.white.withValues(alpha: 0.90),
            child: Icon(
              Icons.more_vert_rounded,
              color: tokens.textPrimary,
              size: 20,
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyPlaylistBadge extends StatelessWidget {
  const _EmptyPlaylistBadge({required this.onAddSongs});

  final VoidCallback onAddSongs;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 3-layer fanned overlapping rounded-square badge
          SizedBox(
            width: 120,
            height: 88,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Transform.translate(
                  offset: const Offset(-20, 4),
                  child: Transform.rotate(
                    angle: -10 * math.pi / 180,
                    child: Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.06),
                      ),
                    ),
                  ),
                ),
                Transform.translate(
                  offset: const Offset(20, 4),
                  child: Transform.rotate(
                    angle: 10 * math.pi / 180,
                    child: Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.11)
                            : Colors.black.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                ),
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    color: isDark ? const Color(0xFF232329) : Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color:
                            Colors.black.withValues(alpha: isDark ? 0.45 : 0.10),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.queue_music_rounded,
                    color: tokens.textPrimary,
                    size: 30,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'This playlist is empty',
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Long-press a song in Songs and choose Add to playlist.',
            style: TextStyle(color: tokens.textSecondary, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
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
