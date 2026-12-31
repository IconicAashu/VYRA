import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/theme/vyra_theme.dart';
import '../../widgets/vyra_ios_menu.dart';

/// Unified Apple iOS 17/18 frosted Context/Action Menu for **Classic** and
/// **Immersive** Players:
/// - Compact song preview header (`42×42` cover + title + artist)
/// - 3-button quick-action pill row: `Shuffle`, `Add to playlist`, `Share`
/// - Secondary rows (`Equalizer`, `Show album`, `Show artist`,
///   `Edit tags on this song`, `Change genre`, `About song`)
/// - Isolated destructive `Delete` action at bottom in Apple red
Future<void> showPlayerMoreMenu({
  required BuildContext context,
  required WidgetRef ref,
  required Song song,
  required VoidCallback onShowAlbum,
  required VoidCallback onShowArtist,
  VoidCallback? onOpenEqualizer,
  Offset? anchorPosition,
  bool? forceDark,
  Color? tintColor,
}) {
  final bridge = ref.read(vyraPlatformBridgeProvider);
  final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;
  bridge.triggerHaptic(type: 'click', enabled: haptics);

  final audio = ref.read(vyraAudioHandlerProvider);
  final toast = ref.read(vyraToastProvider.notifier);
  final isShuffle =
      ref.read(playbackSnapshotProvider).value?.isShuffleEnabled ?? false;

  return showVyraIosMenuSheet<void>(
    context: context,
    forceDark: forceDark,
    tintColor: tintColor,
    header: VyraIosMenuHeader(
      song: song,
      title: song.title,
      subtitle: song.artist,
    ),
    quickActions: [
      VyraIosQuickAction(
        icon: Icons.shuffle_rounded,
        label: isShuffle ? 'Shuffle: On' : 'Shuffle',
        active: isShuffle,
        onTap: () {
          audio.toggleShuffle();
          toast.show(isShuffle ? 'Shuffle off' : 'Shuffle on');
        },
      ),
      VyraIosQuickAction(
        icon: Icons.playlist_add_rounded,
        label: 'Playlist',
        onTap: () => _showAddToPlaylistDialog(context, ref, song),
      ),
      VyraIosQuickAction(
        icon: Icons.ios_share_rounded,
        label: 'Share',
        onTap: () async {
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
    ],
    items: [
      if (onOpenEqualizer != null)
        VyraIosMenuItem(
          label: 'Equalizer',
          icon: Icons.equalizer_rounded,
          onTap: onOpenEqualizer,
        ),
      VyraIosMenuItem(
        label: 'Show album',
        icon: Icons.album_outlined,
        onTap: onShowAlbum,
      ),
      VyraIosMenuItem(
        label: 'Show artist',
        icon: Icons.account_circle_outlined,
        onTap: onShowArtist,
      ),
      VyraIosMenuItem(
        label: 'Edit tags on this song',
        icon: Icons.edit_outlined,
        onTap: () => _showEditTagsDialog(context, ref, song),
      ),
      VyraIosMenuItem(
        label: 'Change genre',
        icon: Icons.tune_rounded,
        onTap: () => _showChangeGenreDialog(context, ref, song),
      ),
      VyraIosMenuItem(
        label: 'About song',
        icon: Icons.info_outline_rounded,
        onTap: () => _showAboutSongDialog(context, song),
      ),
    ],
    destructiveItems: [
      VyraIosMenuItem(
        label: 'Delete',
        icon: Icons.delete_outline_rounded,
        isDestructive: true,
        onTap: () async {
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
    ],
  );
}

Future<void> _showAddToPlaylistDialog(
  BuildContext rootCtx,
  WidgetRef ref,
  Song song,
) async {
  final tokens = VyraTheme.of(rootCtx);
  final playlists = ref.read(playlistsProvider);
  await showDialog<void>(
    context: rootCtx,
    useRootNavigator: true,
    builder: (ctx) => AlertDialog(
      backgroundColor: tokens.isDark ? const Color(0xFF1C1C1E) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(
        'Add to playlist',
        style: TextStyle(color: tokens.textPrimary, fontWeight: FontWeight.w700),
      ),
      content: playlists.isEmpty
          ? Text(
              'Create a playlist on Library first.',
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
                              .addSongs(pl.id, [song.id]);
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

Future<void> _showEditTagsDialog(
  BuildContext rootCtx,
  WidgetRef ref,
  Song song,
) async {
  final tokens = VyraTheme.of(rootCtx);
  final titleCtrl = TextEditingController(text: song.title);
  final artistCtrl = TextEditingController(text: song.artist);
  final albumCtrl = TextEditingController(text: song.album);
  final genreCtrl = TextEditingController(text: song.genre);
  await showDialog<void>(
    context: rootCtx,
    useRootNavigator: true,
    builder: (ctx) => AlertDialog(
      backgroundColor: tokens.isDark ? const Color(0xFF1C1C1E) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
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
                  songId: song.id,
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

Future<void> _showChangeGenreDialog(
  BuildContext rootCtx,
  WidgetRef ref,
  Song song,
) async {
  final tokens = VyraTheme.of(rootCtx);
  final genres = ref
      .read(aggregatedLibraryProvider)
      .genres
      .map((g) => g.name)
      .where((g) => g.isNotEmpty)
      .toList();
  final ctrl = TextEditingController(text: song.genre);
  await showDialog<void>(
    context: rootCtx,
    useRootNavigator: true,
    builder: (ctx) => AlertDialog(
      backgroundColor: tokens.isDark ? const Color(0xFF1C1C1E) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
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
                  songId: song.id,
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

Future<void> _showAboutSongDialog(BuildContext rootCtx, Song s) async {
  final tokens = VyraTheme.of(rootCtx);
  final sizeMb = (s.sizeBytes / (1024 * 1024)).toStringAsFixed(2);
  final kbps = s.bitrate > 0 ? '${(s.bitrate / 1000).round()} kbps' : '—';
  final khz =
      s.sampleRate > 0 ? '${(s.sampleRate / 1000).toStringAsFixed(1)} kHz' : '—';
  await showDialog<void>(
    context: rootCtx,
    useRootNavigator: true,
    builder: (ctx) => AlertDialog(
      backgroundColor: tokens.isDark ? const Color(0xFF1C1C1E) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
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
