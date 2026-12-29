import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/library_aggregator.dart';
import '../../core/models/models.dart';
import '../../data/album_bio_service.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/liquid_glass_surface.dart';
import '../../ui/components/song_options_sheet.dart';
import '../../ui/components/vyra_artwork_image.dart';
import '../../ui/components/vyra_dividers.dart';
import '../../ui/components/vyra_fading_text.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/components/vyra_stretchy_hero_scaffold.dart';
import '../../ui/theme/vyra_theme.dart';

/// 1:1 `AlbumDetailScreen` built on `VyraStretchyHeroScaffold`:
/// - Glitch-free rubber-band pull-down stretch (`heroFraction: 0.46`, `Alignment.center`)
/// - Optional subtle breathing motion when `Animated cover` is toggled on
/// - Header row: Bold `24px` title + clickable accent Artist subtitle + `▶` / `⋮`
/// - Centered 3 frosted metadata pills: `SINGLE`/`EP`/`ALBUM`, `X SONG(S)`, `X MIN`
/// - Open tracklist (`minHeight: 56`, tabular track number, `VyraFadingText`, duration, `⋮`)
/// - Collapsible `About` card (vertical `ShaderMask` fade -> bio + tags + stats/offline summary)
/// - `More from [Artist]` horizontal section when artist has >= 1 other album
/// - Exact 8-option floating Album `More (⋮)` popup (`SpringSimulation(0.82, 420)`)
class AlbumDetailScreen extends ConsumerStatefulWidget {
  const AlbumDetailScreen({
    super.key,
    required this.albumId,
    required this.onOpenArtist,
    this.onOpenAlbum,
  });

  final String albumId;
  final void Function(String artistName) onOpenArtist;
  final void Function(String albumId)? onOpenAlbum;

  @override
  ConsumerState<AlbumDetailScreen> createState() => _AlbumDetailScreenState();
}

class _AlbumDetailScreenState extends ConsumerState<AlbumDetailScreen> {
  final _moreBtnKey = GlobalKey();

  static String _formatDuration(int ms) {
    final totalSec = (ms / 1000).floor();
    final min = totalSec ~/ 60;
    final sec = totalSec % 60;
    return '$min:${sec.toString().padLeft(2, '0')}';
  }

  static String _releaseTypeForCount(int count) {
    if (count <= 1) return 'SINGLE';
    if (count <= 6) return 'EP';
    return 'ALBUM';
  }

  Future<void> _openMorePopup(BuildContext context, Album album) async {
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;
    bridge.triggerHaptic(type: 'click', enabled: haptics);

    final box = _moreBtnKey.currentContext?.findRenderObject() as RenderBox?;
    final anchor = box != null
        ? box.localToGlobal(Offset(box.size.width, box.size.height))
        : Offset(MediaQuery.sizeOf(context).width - 16, 400);

    await showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Dismiss album options',
      barrierColor: const Color.fromRGBO(0, 0, 0, 0.34),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (ctx, _, _) => _AlbumMorePopup(
        anchor: anchor,
        onShuffle: () {
          if (album.tracks.isEmpty) return;
          final shuffled = List<Song>.of(album.tracks)..shuffle();
          ref.read(vyraAudioHandlerProvider).playQueue(shuffled);
        },
        onPlayNext: () {
          final audio = ref.read(vyraAudioHandlerProvider);
          for (final t in album.tracks.reversed) {
            audio.playNext(t);
          }
          ref.read(vyraToastProvider.notifier).show('Playing next');
        },
        onAddToQueue: () {
          final audio = ref.read(vyraAudioHandlerProvider);
          for (final t in album.tracks) {
            audio.addToQueue(t);
          }
          ref.read(vyraToastProvider.notifier).show('Added album to queue');
        },
        onAddAllToPlaylist: () => _showAddAllToPlaylistDialog(context, album),
        onAlbumColor: () => _showAlbumColorPicker(context, album),
        onEditTags: () => _showEditAlbumTagsDialog(context, album),
        onAnimatedCover: () => _showAnimatedCoverDialog(context, album),
        onGoToArtist: () => widget.onOpenArtist(album.artist),
      ),
      transitionBuilder: (ctx, anim, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
        child: child,
      ),
    );
  }

  Future<void> _showAddAllToPlaylistDialog(
    BuildContext context,
    Album album,
  ) async {
    final tokens = VyraTheme.of(context);
    final playlists = ref.read(playlistsProvider);
    final songIds = album.tracks.map((t) => t.id).toList(growable: false);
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
                'Create a playlist on Home first to add album tracks.',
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
                          subtitle: Text(
                            '${pl.songs.length} songs',
                            style: TextStyle(
                              color: tokens.textMuted,
                              fontSize: 12,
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

  Future<void> _showAlbumColorPicker(BuildContext context, Album album) async {
    final tokens = VyraTheme.of(context);
    final current = ref.read(albumColorOverridesProvider)[album.id];
    const swatches = <int>[
      0xFF3B82F6,
      0xFF8B5CF6,
      0xFFEC4899,
      0xFFEF4444,
      0xFFF97316,
      0xFFEAB308,
      0xFF10B981,
      0xFF06B6D4,
    ];

    await showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.isDark ? const Color(0xFF1E1E24) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Album color',
          style: TextStyle(
            color: tokens.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: [
            // Auto reset swatch
            GestureDetector(
              onTap: () {
                ref
                    .read(albumColorOverridesProvider.notifier)
                    .setColor(album.id, null);
                Navigator.pop(ctx);
              },
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: tokens.softPill,
                  border: Border.all(
                    color: current == null ? tokens.accent : Colors.transparent,
                    width: 2.2,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  'Auto',
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            for (final argb in swatches)
              GestureDetector(
                onTap: () {
                  ref
                      .read(albumColorOverridesProvider.notifier)
                      .setColor(album.id, argb);
                  Navigator.pop(ctx);
                },
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(argb),
                    border: Border.all(
                      color: current == argb
                          ? (tokens.isDark ? Colors.white : Colors.black)
                          : Colors.transparent,
                      width: 2.5,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditAlbumTagsDialog(
    BuildContext context,
    Album album,
  ) async {
    final tokens = VyraTheme.of(context);
    final albumCtrl = TextEditingController(text: album.title);
    final artistCtrl = TextEditingController(text: album.artist);
    final yearCtrl = TextEditingController(text: album.releaseYear);
    final genreCtrl =
        TextEditingController(text: album.tracks.firstOrNull?.genre ?? '');

    await showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.isDark ? const Color(0xFF1E1E24) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Edit tags on this album',
          style: TextStyle(
            color: tokens.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: albumCtrl,
                decoration: const InputDecoration(labelText: 'Album title'),
              ),
              TextField(
                controller: artistCtrl,
                decoration: const InputDecoration(labelText: 'Artist'),
              ),
              TextField(
                controller: yearCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Year'),
              ),
              TextField(
                controller: genreCtrl,
                decoration: const InputDecoration(labelText: 'Genre'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final ids = album.tracks.map((t) => t.id).toList(growable: false);
              await ref.read(libraryProvider.notifier).updateAlbumTags(
                    songIds: ids,
                    album: albumCtrl.text,
                    artist: artistCtrl.text,
                    genre: genreCtrl.text,
                    year: int.tryParse(yearCtrl.text.trim()),
                  );
              if (ctx.mounted) Navigator.pop(ctx);
              ref.read(vyraToastProvider.notifier).show('Album tags saved');
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    albumCtrl.dispose();
    artistCtrl.dispose();
    yearCtrl.dispose();
    genreCtrl.dispose();
  }

  Future<void> _showAnimatedCoverDialog(
    BuildContext context,
    Album album,
  ) async {
    final tokens = VyraTheme.of(context);
    final initial = ref.read(animatedCoverAlbumsProvider).contains(album.id);
    await showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final enabled =
              ref.watch(animatedCoverAlbumsProvider).contains(album.id);
          return AlertDialog(
            backgroundColor:
                tokens.isDark ? const Color(0xFF1E1E24) : Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: Text(
              'Animated cover',
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            content: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: enabled,
              title: Text(
                'Gentle breathing motion',
                style: TextStyle(color: tokens.textPrimary, fontSize: 14.5),
              ),
              subtitle: Text(
                'Applies a calm subtle scale pulse to this album hero.',
                style: TextStyle(color: tokens.textMuted, fontSize: 12.5),
              ),
              onChanged: (v) => ref
                  .read(animatedCoverAlbumsProvider.notifier)
                  .setEnabled(album.id, v),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(initial == enabled ? 'Close' : 'Done'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final lib = ref.watch(aggregatedLibraryProvider);
    final album = lib.albums.where((a) => a.id == widget.albumId).firstOrNull;
    final activeSongId = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.currentSong?.id),
    );
    final isPlaying = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.isPlaying ?? false),
    );

    if (album == null) {
      return Scaffold(
        backgroundColor: tokens.canvas,
        appBar: AppBar(backgroundColor: tokens.canvas),
        body: const Center(child: Text('Album not found')),
      );
    }

    final firstSong = album.tracks.firstOrNull;
    final paletteAsync = firstSong != null
        ? ref.watch(
            vyraPaletteProvider(
              ArtworkRequest(
                songId: firstSong.id,
                albumId: album.id,
                albumName: album.title,
                sizePx: 64,
                contentUri: firstSong.contentUri,
                filePath: firstSong.filePath,
                fileSize: firstSong.sizeBytes,
                dateModified: firstSong.dateModified,
                isAlbumEntity: true,
              ),
            ),
          )
        : const AsyncValue<ArtworkPalette?>.data(null);

    final customArgb = ref.watch(albumColorOverridesProvider)[album.id];
    final animatedEnabled =
        ref.watch(animatedCoverAlbumsProvider).contains(album.id);
    final seedColor = customArgb != null
        ? Color(customArgb)
        : (paletteAsync.value != null
            ? Color(paletteAsync.value!.primaryArgb)
            : null);

    final screenBg = VyraTheme.detailCanvasFromSeed(
      seed: seedColor,
      isDark: tokens.isDark,
      fallbackLight: const Color(0xFFDCE1F0),
      fallbackDark: const Color(0xFF12141B),
    );
    final accentColor = seedColor != null
        ? Color.lerp(
            seedColor,
            tokens.isDark ? Colors.white : const Color(0xFF0A1A3A),
            tokens.isDark ? 0.28 : 0.24,
          )!
        : tokens.accent;

    final totalMinutes =
        album.tracks.fold<int>(0, (s, t) => s + t.durationMs) ~/ 60000;
    final releaseType = _releaseTypeForCount(album.tracks.length);

    final normArtist = LibraryAggregator.normalize(album.artist);
    final moreFromArtist = lib.albums
        .where((a) =>
            a.id != album.id &&
            LibraryAggregator.normalize(a.artist) == normArtist)
        .toList(growable: false);

    return VyraStretchyHeroScaffold(
      canvasColor: screenBg,
      heroFraction: 0.46,
      heroAlignment: Alignment.center,
      heroChild: _AlbumHeroCover(
        album: album,
        firstSong: firstSong,
        breathing: animatedEnabled,
      ),
      slivers: [
        // Header block: Title + clickable accent Artist + Play & More circles
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            album.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: tokens.textPrimary,
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 3),
                          GestureDetector(
                            onTap: () => widget.onOpenArtist(album.artist),
                            child: Text(
                              album.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: accentColor,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    VyraPressScale(
                      pressedScale: 0.90,
                      onTap: () {
                        if (album.tracks.isNotEmpty) {
                          ref
                              .read(vyraAudioHandlerProvider)
                              .playQueue(album.tracks);
                        }
                      },
                      child: LiquidGlassSurface(
                        width: 42,
                        height: 42,
                        borderRadius: BorderRadius.circular(50),
                        enableBlur: false,
                        tintColor: tokens.isDark
                            ? Colors.white.withValues(alpha: 0.16)
                            : Colors.white.withValues(alpha: 0.90),
                        borderColor: tokens.isDark
                            ? Colors.white.withValues(alpha: 0.18)
                            : Colors.black.withValues(alpha: 0.06),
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
                      onTap: () => _openMorePopup(context, album),
                      child: Container(
                        key: _moreBtnKey,
                        child: LiquidGlassSurface(
                          width: 42,
                          height: 42,
                          borderRadius: BorderRadius.circular(50),
                          enableBlur: false,
                          tintColor: tokens.isDark
                              ? Colors.white.withValues(alpha: 0.16)
                              : Colors.white.withValues(alpha: 0.90),
                          borderColor: tokens.isDark
                              ? Colors.white.withValues(alpha: 0.18)
                              : Colors.black.withValues(alpha: 0.06),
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
                const SizedBox(height: 16),
                // Centered 3 compact frosted white metadata pills on ONE horizontal line
                Center(
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _AlbumMetaPill(
                        label: releaseType,
                        accentInk: accentColor,
                      ),
                      _AlbumMetaPill(
                        label:
                            '${album.tracks.length} ${album.tracks.length == 1 ? 'SONG' : 'SONGS'}',
                        accentInk: accentColor,
                      ),
                      _AlbumMetaPill(
                        label: '$totalMinutes MIN',
                        accentInk: accentColor,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Open tracklist rows (`minHeight: 56`, tabular track number, title, duration, `⋮`)
        SliverList.separated(
          itemCount: album.tracks.length,
          separatorBuilder: (_, _) =>
              const VyraInsetDivider(startIndent: 52, endIndent: 16),
          itemBuilder: (context, index) {
            final song = album.tracks[index];
            final active = activeSongId == song.id;
            final numLabel = song.trackNumber > 0
                ? '${song.trackNumber}'
                : '${index + 1}';
            return InkWell(
              onTap: () => ref
                  .read(vyraAudioHandlerProvider)
                  .playQueue(album.tracks, startIndex: index),
              child: Container(
                constraints: const BoxConstraints(minHeight: 56),
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 24,
                      child: Text(
                        numLabel,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: active ? accentColor : tokens.textMuted,
                          fontSize: 13.5,
                          fontWeight:
                              active ? FontWeight.w800 : FontWeight.w500,
                          fontFeatures: VyraTheme.tabularFigures,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: VyraFadingText(
                        song.title,
                        fadeColor: screenBg,
                        style: TextStyle(
                          color: active ? accentColor : tokens.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (active && isPlaying) ...[
                      Icon(
                        Icons.equalizer_rounded,
                        size: 16,
                        color: accentColor,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      _formatDuration(song.durationMs),
                      style: TextStyle(
                        color: tokens.textMuted,
                        fontSize: 12.5,
                        fontFeatures: VyraTheme.tabularFigures,
                      ),
                    ),
                    Builder(
                      builder: (btnCtx) => GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          final rb =
                              btnCtx.findRenderObject() as RenderBox?;
                          final pos = rb?.localToGlobal(
                            Offset(rb.size.width, rb.size.height * 0.5),
                          );
                          showVyraSongOptionsSheet(
                            context: context,
                            song: song,
                            anchorPosition: pos,
                            onShowArtist: () =>
                                widget.onOpenArtist(song.artist),
                          );
                        },
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: Icon(
                            Icons.more_vert_rounded,
                            size: 20,
                            color: tokens.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),

        // Dashed divider -> Collapsible About card -> Dashed divider
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: VyraDashedDivider(),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _CollapsibleAboutCard(
              album: album,
              totalMinutes: totalMinutes,
              firstSong: firstSong,
              accentColor: accentColor,
            ),
          ),
        ),
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: VyraDashedDivider(),
          ),
        ),

        // More from [Artist] horizontal section
        if (moreFromArtist.isNotEmpty)
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Text(
                    'More from ${album.artist}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SizedBox(
                  height: 152,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: moreFromArtist.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final other = moreFromArtist[index];
                      final f = other.tracks.firstOrNull;
                      return VyraPressScale(
                        pressedScale: 0.95,
                        onTap: () {
                          if (widget.onOpenAlbum != null) {
                            widget.onOpenAlbum!(other.id);
                          } else {
                            Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => AlbumDetailScreen(
                                  albumId: other.id,
                                  onOpenArtist: widget.onOpenArtist,
                                ),
                              ),
                            );
                          }
                        },
                        child: SizedBox(
                          width: 120,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              VyraArtworkImage(
                                albumId: other.id,
                                contentUri: f?.contentUri ?? '',
                                filePath: f?.filePath ?? '',
                                sizePx: 360,
                                width: 120,
                                height: 120,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              const SizedBox(height: 6),
                              VyraFadingText(
                                other.title,
                                fadeColor: screenBg,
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
                    },
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _AlbumHeroCover extends StatefulWidget {
  const _AlbumHeroCover({
    required this.album,
    required this.firstSong,
    required this.breathing,
  });

  final Album album;
  final Song? firstSong;
  final bool breathing;

  @override
  State<_AlbumHeroCover> createState() => _AlbumHeroCoverState();
}

class _AlbumHeroCoverState extends State<_AlbumHeroCover>
    with SingleTickerProviderStateMixin {
  AnimationController? _ctrl;

  @override
  void initState() {
    super.initState();
    if (widget.breathing) _startBreathing();
  }

  @override
  void didUpdateWidget(covariant _AlbumHeroCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.breathing && !oldWidget.breathing) {
      _startBreathing();
    } else if (!widget.breathing && oldWidget.breathing) {
      _ctrl?.dispose();
      _ctrl = null;
    }
  }

  void _startBreathing() {
    _ctrl ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final art = VyraArtworkImage(
      albumId: widget.album.id,
      contentUri: widget.firstSong?.contentUri ?? '',
      filePath: widget.firstSong?.filePath ?? '',
      sizePx: 900,
      borderRadius: BorderRadius.zero,
      showBorder: false,
    );
    final ctrl = _ctrl;
    if (ctrl == null) return art;
    return AnimatedBuilder(
      animation: ctrl,
      builder: (_, child) {
        final s = 1.0 + 0.045 * Curves.easeInOutSine.transform(ctrl.value);
        return Transform.scale(scale: s, child: child);
      },
      child: art,
    );
  }
}

class _AlbumMetaPill extends StatelessWidget {
  const _AlbumMetaPill({required this.label, required this.accentInk});

  final String label;
  final Color accentInk;

  @override
  Widget build(BuildContext context) {
    final isDark = VyraTheme.of(context).isDark;
    return Container(
      height: 25,
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.14)
            : Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.14)
              : Colors.white.withValues(alpha: 0.85),
          width: 0.6,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            style: TextStyle(
              color: isDark ? Colors.white.withValues(alpha: 0.92) : accentInk,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              height: 1.0,
              fontFeatures: VyraTheme.tabularFigures,
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    );
  }
}

class _CollapsibleAboutCard extends ConsumerStatefulWidget {
  const _CollapsibleAboutCard({
    required this.album,
    required this.totalMinutes,
    required this.firstSong,
    required this.accentColor,
  });

  final Album album;
  final int totalMinutes;
  final Song? firstSong;
  final Color accentColor;

  @override
  ConsumerState<_CollapsibleAboutCard> createState() =>
      _CollapsibleAboutCardState();
}

class _CollapsibleAboutCardState extends ConsumerState<_CollapsibleAboutCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final bioAsync = ref.watch(albumBioProvider(widget.album));
    final AlbumBioMetadata? meta = bioAsync.value;
    final formatLabel = widget.firstSong?.formatLabel ?? 'AUDIO';
    final bitrate = (widget.firstSong?.bitrate ?? 0) > 0
        ? '${((widget.firstSong!.bitrate) / 1000).round()} kbps'
        : null;

    final fallbackText =
        '${widget.album.title} by ${widget.album.artist}. ${widget.album.tracks.length} ${widget.album.tracks.length == 1 ? 'track' : 'tracks'} · ${widget.totalMinutes} min · $formatLabel'
        '${widget.album.releaseYear.isNotEmpty ? ' · ${widget.album.releaseYear}' : ''}.';
    final bodyText =
        (meta != null && meta.hasOnlineBio) ? meta.bio : fallbackText;

    final tags = (meta != null && meta.tags.isNotEmpty)
        ? meta.tags
        : {
            if (widget.album.releaseYear.isNotEmpty) widget.album.releaseYear,
            for (final t in widget.album.tracks)
              if (t.genre.trim().isNotEmpty) t.genre.trim().toUpperCase(),
            formatLabel.toUpperCase(),
          }.take(6).toList(growable: false);

    final statsParts = <String>[
      if (meta != null && meta.listenersText.isNotEmpty)
        '${meta.listenersText} listeners',
      if (meta != null && meta.playsText.isNotEmpty) '${meta.playsText} plays',
      if (meta != null && meta.source.isNotEmpty) 'Source: ${meta.source}',
      if (meta == null || !meta.hasOnlineBio) ...[
        formatLabel,
        ?bitrate,
        if (widget.album.releaseYear.isNotEmpty) widget.album.releaseYear,
        '${widget.totalMinutes} min',
      ],
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'About',
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : Colors.white.withValues(alpha: 0.72),
                    ),
                    child: AnimatedRotation(
                      turns: _expanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: tokens.textPrimary,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          bodyText,
                          style: TextStyle(
                            color: tokens.textSecondary,
                            fontSize: 14,
                            height: 1.48,
                          ),
                        ),
                        if (tags.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final tag in tags)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.10)
                                        : Colors.white.withValues(alpha: 0.62),
                                    borderRadius: BorderRadius.circular(50),
                                  ),
                                  child: Text(
                                    tag.toUpperCase(),
                                    style: TextStyle(
                                      color: isDark
                                          ? Colors.white70
                                          : widget.accentColor,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                        if (statsParts.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            statsParts.join(' · '),
                            style: TextStyle(
                              color: tokens.textMuted,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                : ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (rect) => const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.0, 0.55, 1.0],
                      colors: [
                        Colors.white,
                        Colors.white,
                        Colors.transparent,
                      ],
                    ).createShader(rect),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        bodyText,
                        maxLines: 3,
                        overflow: TextOverflow.clip,
                        style: TextStyle(
                          color: tokens.textSecondary,
                          fontSize: 14,
                          height: 1.44,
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

class _AlbumMorePopup extends StatefulWidget {
  const _AlbumMorePopup({
    required this.anchor,
    required this.onShuffle,
    required this.onPlayNext,
    required this.onAddToQueue,
    required this.onAddAllToPlaylist,
    required this.onAlbumColor,
    required this.onEditTags,
    required this.onAnimatedCover,
    required this.onGoToArtist,
  });

  final Offset anchor;
  final VoidCallback onShuffle;
  final VoidCallback onPlayNext;
  final VoidCallback onAddToQueue;
  final VoidCallback onAddAllToPlaylist;
  final VoidCallback onAlbumColor;
  final VoidCallback onEditTags;
  final VoidCallback onAnimatedCover;
  final VoidCallback onGoToArtist;

  @override
  State<_AlbumMorePopup> createState() => _AlbumMorePopupState();
}

class _AlbumMorePopupState extends State<_AlbumMorePopup>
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

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final media = MediaQuery.of(context);
    const menuW = 262.0;
    const estH = 8 * 46.0 + 16.0;
    final top = (widget.anchor.dy + 8)
        .clamp(media.padding.top + 12, media.size.height - media.padding.bottom - estH - 12);

    final rows = <(String, IconData, VoidCallback)>[
      ('Shuffle', Icons.shuffle_rounded, widget.onShuffle),
      ('Play next', Icons.playlist_play_rounded, widget.onPlayNext),
      ('Add to queue', Icons.queue_music_rounded, widget.onAddToQueue),
      (
        'Add all to playlist',
        Icons.playlist_add_rounded,
        widget.onAddAllToPlaylist,
      ),
      ('Album color', Icons.palette_outlined, widget.onAlbumColor),
      ('Edit tags on this album', Icons.edit_outlined, widget.onEditTags),
      (
        'Animated cover',
        Icons.motion_photos_on_outlined,
        widget.onAnimatedCover,
      ),
      ('Go to artist', Icons.account_circle_outlined, widget.onGoToArtist),
    ];

    return Stack(
      children: [
        Positioned(
          right: 16,
          top: top,
          child: AnimatedBuilder(
            animation: _spring,
            builder: (_, child) {
              final t = _spring.value;
              final scale = 0.72 + 0.28 * t;
              return Opacity(
                opacity: t.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: scale.clamp(0.65, 1.06),
                  alignment: Alignment.topRight,
                  child: child,
                ),
              );
            },
            child: Material(
              type: MaterialType.transparency,
              child: Container(
                width: menuW,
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
                    for (var i = 0; i < rows.length; i++) ...[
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
                      InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          Navigator.pop(context);
                          rows[i].$3();
                        },
                        child: SizedBox(
                          height: 46,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    rows[i].$1,
                                    style: TextStyle(
                                      color: tokens.textPrimary,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w500,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                ),
                                Icon(
                                  rows[i].$2,
                                  size: 20,
                                  color: tokens.textMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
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
