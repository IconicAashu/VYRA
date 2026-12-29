import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/vyra_artwork_image.dart';
import '../../ui/components/vyra_fading_text.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/theme/vyra_theme.dart';

/// Exact 9-row anchored Floating Context Menu for Classic & Immersive Players:
/// 1. Shuffle: off / on
/// 2. Add to playlist
/// 3. Show album
/// 4. Show artist
/// 5. Edit tags on this song
/// 6. Change genre
/// 7. About song
/// 8. Share
/// 9. Delete (red `#E53935`)
Future<void> showPlayerMoreMenu({
  required BuildContext context,
  required WidgetRef ref,
  required Song song,
  required VoidCallback onShowAlbum,
  required VoidCallback onShowArtist,
  Offset? anchorPosition,
}) {
  final bridge = ref.read(vyraPlatformBridgeProvider);
  final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;
  bridge.triggerHaptic(type: 'click', enabled: haptics);

  final anchor = anchorPosition ??
      Offset(
        MediaQuery.sizeOf(context).width - 16,
        MediaQuery.paddingOf(context).top + 52,
      );

  return showGeneralDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: 'Dismiss player menu',
    barrierColor: const Color.fromRGBO(0, 0, 0, 0.30),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (ctx, _, _) => _PlayerMorePopupOverlay(
      song: song,
      anchor: anchor,
      onShowAlbum: onShowAlbum,
      onShowArtist: onShowArtist,
    ),
    transitionBuilder: (ctx, anim, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
      child: child,
    ),
  );
}

class _PlayerMorePopupOverlay extends ConsumerStatefulWidget {
  const _PlayerMorePopupOverlay({
    required this.song,
    required this.anchor,
    required this.onShowAlbum,
    required this.onShowArtist,
  });

  final Song song;
  final Offset anchor;
  final VoidCallback onShowAlbum;
  final VoidCallback onShowArtist;

  @override
  ConsumerState<_PlayerMorePopupOverlay> createState() =>
      _PlayerMorePopupOverlayState();
}

class _PlayerMorePopupOverlayState
    extends ConsumerState<_PlayerMorePopupOverlay>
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

  Future<void> _showAddToPlaylistDialog(BuildContext rootCtx) async {
    final tokens = VyraTheme.of(rootCtx);
    final playlists = ref.read(playlistsProvider);
    await showDialog<void>(
      context: rootCtx,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.isDark ? const Color(0xFF1E1E24) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Add to playlist',
          style: TextStyle(color: tokens.textPrimary, fontWeight: FontWeight.w700),
        ),
        content: playlists.isEmpty
            ? Text(
                'Create a playlist on Home first.',
                style: TextStyle(color: tokens.textSecondary),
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
                                .addSongs(pl.id, [widget.song.id]);
                            ref
                                .read(vyraToastProvider.notifier)
                                .show('Added to ${pl.title}');
                          },
                        ),
                      )
                      .toList(),
                ),
              ),
      ),
    );
  }

  Future<void> _showEditTagsDialog(BuildContext rootCtx) async {
    final tokens = VyraTheme.of(rootCtx);
    final titleCtrl = TextEditingController(text: widget.song.title);
    final artistCtrl = TextEditingController(text: widget.song.artist);
    final albumCtrl = TextEditingController(text: widget.song.album);
    final genreCtrl = TextEditingController(text: widget.song.genre);
    await showDialog<void>(
      context: rootCtx,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.isDark ? const Color(0xFF1E1E24) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Edit tags on this song',
          style: TextStyle(color: tokens.textPrimary, fontWeight: FontWeight.w700),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              TextField(
                controller: artistCtrl,
                decoration: const InputDecoration(labelText: 'Artist'),
              ),
              TextField(
                controller: albumCtrl,
                decoration: const InputDecoration(labelText: 'Album'),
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
              await ref.read(libraryProvider.notifier).updateSongTags(
                    songId: widget.song.id,
                    title: titleCtrl.text,
                    artist: artistCtrl.text,
                    album: albumCtrl.text,
                    genre: genreCtrl.text,
                  );
              if (ctx.mounted) Navigator.pop(ctx);
              ref.read(vyraToastProvider.notifier).show('Tags updated');
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    titleCtrl.dispose();
    artistCtrl.dispose();
    albumCtrl.dispose();
    genreCtrl.dispose();
  }

  Future<void> _showChangeGenreDialog(BuildContext rootCtx) async {
    final tokens = VyraTheme.of(rootCtx);
    final genres = ref
        .read(aggregatedLibraryProvider)
        .genres
        .map((g) => g.name)
        .where((g) => g.isNotEmpty)
        .toList();
    final ctrl = TextEditingController(text: widget.song.genre);
    await showDialog<void>(
      context: rootCtx,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.isDark ? const Color(0xFF1E1E24) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Change genre',
          style: TextStyle(color: tokens.textPrimary, fontWeight: FontWeight.w700),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: ctrl,
                decoration: const InputDecoration(labelText: 'Genre'),
              ),
              if (genres.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: genres
                      .take(12)
                      .map(
                        (g) => ActionChip(
                          label: Text(g),
                          onPressed: () => ctrl.text = g,
                        ),
                      )
                      .toList(),
                ),
              ],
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
              await ref.read(libraryProvider.notifier).updateSongTags(
                    songId: widget.song.id,
                    genre: ctrl.text,
                  );
              if (ctx.mounted) Navigator.pop(ctx);
              ref.read(vyraToastProvider.notifier).show('Genre updated');
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }

  Future<void> _showAboutSongDialog(BuildContext rootCtx) async {
    final tokens = VyraTheme.of(rootCtx);
    final s = widget.song;
    final sizeMb = (s.sizeBytes / (1024 * 1024)).toStringAsFixed(2);
    final kbps = s.bitrate > 0 ? '${(s.bitrate / 1000).round()} kbps' : '—';
    final khz =
        s.sampleRate > 0 ? '${(s.sampleRate / 1000).toStringAsFixed(1)} kHz' : '—';
    await showDialog<void>(
      context: rootCtx,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.isDark ? const Color(0xFF1E1E24) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'About song',
          style: TextStyle(color: tokens.textPrimary, fontWeight: FontWeight.w700),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _InfoLine('Title', s.title),
              _InfoLine('Artist', s.artist),
              _InfoLine('Album', s.album),
              _InfoLine('Genre', s.genre.isEmpty ? 'Unknown' : s.genre),
              _InfoLine('Format', s.formatLabel),
              _InfoLine('Bitrate', kbps),
              _InfoLine('Sample rate', khz),
              _InfoLine('Duration', s.formattedDuration),
              _InfoLine('Size', '$sizeMb MB'),
              _InfoLine('Plays', '${s.playCount}'),
              _InfoLine('Path', s.filePath.isEmpty ? '—' : s.filePath),
            ],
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

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final song = widget.song;
    final isShuffle = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.isShuffleEnabled ?? false),
    );
    final audio = ref.read(vyraAudioHandlerProvider);
    final toast = ref.read(vyraToastProvider.notifier);
    final media = MediaQuery.of(context);
    const menuW = 264.0;
    const estH = 66.0 + 9 * 46.0 + 12.0;
    final top = (widget.anchor.dy + 8).clamp(
      media.padding.top + 12.0,
      (media.size.height - media.padding.bottom - estH - 12.0)
          .clamp(media.padding.top + 12.0, media.size.height),
    );

    final rows = <(String, IconData, Color?, VoidCallback)>[
      (
        isShuffle ? 'Shuffle: on' : 'Shuffle: off',
        Icons.shuffle_rounded,
        null,
        () {
          audio.toggleShuffle();
          toast.show(isShuffle ? 'Shuffle off' : 'Shuffle on');
        },
      ),
      (
        'Add to playlist',
        Icons.playlist_add_rounded,
        null,
        () => _showAddToPlaylistDialog(context),
      ),
      ('Show album', Icons.album_outlined, null, widget.onShowAlbum),
      (
        'Show artist',
        Icons.account_circle_outlined,
        null,
        widget.onShowArtist,
      ),
      (
        'Edit tags on this song',
        Icons.edit_outlined,
        null,
        () => _showEditTagsDialog(context),
      ),
      (
        'Change genre',
        Icons.tune_rounded,
        null,
        () => _showChangeGenreDialog(context),
      ),
      (
        'About song',
        Icons.info_outline_rounded,
        null,
        () => _showAboutSongDialog(context),
      ),
      (
        'Share',
        Icons.ios_share_rounded,
        null,
        () async {
          if (song.filePath.isNotEmpty) {
            await SharePlus.instance.share(
              ShareParams(
                files: [XFile(song.filePath)],
                text: '${song.title} — ${song.artist}',
              ),
            );
          } else {
            await SharePlus.instance.share(
              ShareParams(text: '${song.title} — ${song.artist}'),
            );
          }
        },
      ),
      (
        'Delete',
        Icons.delete_outline_rounded,
        const Color(0xFFE53935),
        () async {
          final res =
              await ref.read(libraryProvider.notifier).deleteSong(song);
          if (res.shouldCleanLibrary) {
            await ref.read(playlistsProvider.notifier).refresh();
            toast.show('Song deleted');
          } else if (res.status == DeleteSongStatus.failed) {
            toast.show(res.errorMessage ?? 'Unable to delete');
          }
        },
      ),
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
                  scale: scale.clamp(0.66, 1.06),
                  alignment: Alignment.topRight,
                  child: child,
                ),
              );
            },
            child: Material(
              type: MaterialType.transparency,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight:
                      media.size.height - media.padding.top - media.padding.bottom - 24,
                ),
                child: Container(
                  width: menuW,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E1E24) : Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : Colors.black.withValues(alpha: 0.06),
                      width: 0.6,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.54 : 0.18,
                        ),
                        blurRadius: 30,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Song Preview Header (`42×42` rounded cover + bold title + muted artist)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                            child: Row(
                              children: [
                                VyraArtworkImage.fromSong(
                                  song,
                                  sizePx: 140,
                                  width: 42,
                                  height: 42,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      VyraFadingText(
                                        song.title,
                                        fadeColor: isDark
                                            ? const Color(0xFF1E1E24)
                                            : Colors.white,
                                        style: TextStyle(
                                          color: tokens.textPrimary,
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                      VyraFadingText(
                                        song.artist,
                                        fadeColor: isDark
                                            ? const Color(0xFF1E1E24)
                                            : Colors.white,
                                        style: TextStyle(
                                          color: tokens.textMuted,
                                          fontSize: 12.5,
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Divider(
                            height: 0.6,
                            thickness: 0.6,
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.10)
                                : Colors.black.withValues(alpha: 0.08),
                          ),
                          for (var i = 0; i < rows.length; i++) ...[
                            if (i > 0)
                              Divider(
                                height: 0.5,
                                thickness: 0.5,
                                indent: 14,
                                endIndent: 14,
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : Colors.black.withValues(alpha: 0.06),
                              ),
                            InkWell(
                              onTap: () {
                                Navigator.pop(context);
                                rows[i].$4();
                              },
                              child: SizedBox(
                                height: 46,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          rows[i].$1,
                                          style: TextStyle(
                                            color: rows[i].$3 ??
                                                tokens.textPrimary,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w500,
                                            decoration: TextDecoration.none,
                                          ),
                                        ),
                                      ),
                                      Icon(
                                        rows[i].$2,
                                        size: 20,
                                        color: rows[i].$3 ?? tokens.textMuted,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 4),
                        ],
                      ),
                    ),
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

class _InfoLine extends StatelessWidget {
  const _InfoLine(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 84,
            child: Text(
              label,
              style: TextStyle(
                color: tokens.textMuted,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.none,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 12.5,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
