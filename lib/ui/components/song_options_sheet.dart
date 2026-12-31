import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../widgets/vyra_ios_menu.dart';
import '../theme/vyra_theme.dart';
import 'vyra_pill_toast.dart';

/// Unified Apple iOS 17/18 frosted Song Context / Action Menu used across
/// **Songs**, **Home Details**, **Search**, **Genres**, **History**,
/// **Albums**, **Artists**, **Folders**, and **Playlists**:
/// - Compact song preview header (`42×42` cover + bold title + muted artist)
/// - 3-button quick-action pill row: `Play next`, `Playlist`, `Share`
/// - Secondary compact rows (`Show album`, `Show artist`, `Set as`,
///   `Edit tags on this song`, `Change genre`, `About song`)
/// - Isolated destructive `Delete` action in Apple red
Future<void> showVyraSongOptionsSheet({
  required BuildContext context,
  required Song song,
  Offset? anchorPosition,
  VoidCallback? onShowAlbum,
  VoidCallback? onShowArtist,
}) {
  final container = ProviderScope.containerOf(context);
  final bridge = container.read(vyraPlatformBridgeProvider);
  final haptics = container.read(vyraSettingsProvider).hapticFeedbackEnabled;
  final audio = container.read(vyraAudioHandlerProvider);
  final toast = container.read(vyraToastProvider.notifier);
  bridge.triggerHaptic(type: 'click', enabled: haptics);

  return showVyraIosMenuSheet<void>(
    context: context,
    header: VyraIosMenuHeader(
      song: song,
      title: song.title,
      subtitle: song.artist,
    ),
    quickActions: [
      VyraIosQuickAction(
        icon: Icons.playlist_play_rounded,
        label: 'Play next',
        onTap: () {
          audio.playNext(song);
          toast.show('Playing next');
        },
      ),
      VyraIosQuickAction(
        icon: Icons.playlist_add_rounded,
        label: 'Playlist',
        onTap: () => showVyraIosCustomMenuSheet<void>(
          context: context,
          builder: (_) => _InlinePlaylistPickerCard(song: song),
        ),
      ),
      VyraIosQuickAction(
        icon: Icons.ios_share_rounded,
        label: 'Share',
        onTap: () async {
          final fp = song.filePath;
          if (fp.isNotEmpty) {
            await SharePlus.instance.share(
              ShareParams(
                files: [XFile(fp)],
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
      VyraIosMenuItem(
        label: 'Show album',
        icon: Icons.album_outlined,
        enabled: onShowAlbum != null,
        onTap: () => onShowAlbum?.call(),
      ),
      VyraIosMenuItem(
        label: 'Show artist',
        icon: Icons.account_circle_outlined,
        enabled: onShowArtist != null,
        onTap: () => onShowArtist?.call(),
      ),
      VyraIosMenuItem(
        label: 'Set as',
        icon: Icons.music_note_outlined,
        onTap: () => _showSetAsDialog(context, container, song),
      ),
      VyraIosMenuItem(
        label: 'Edit tags on this song',
        icon: Icons.edit_outlined,
        onTap: () => _showEditTagsDialog(context, container, song),
      ),
      VyraIosMenuItem(
        label: 'Change genre',
        icon: Icons.tune_rounded,
        onTap: () => _showChangeGenreDialog(context, container, song),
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
          final result =
              await container.read(libraryProvider.notifier).deleteSong(song);
          if (result.shouldCleanLibrary) {
            await container.read(playlistsProvider.notifier).refresh();
            toast.show('Song deleted');
          } else if (result.status == DeleteSongStatus.failed) {
            toast.show(result.errorMessage ?? 'Unable to delete');
          }
        },
      ),
    ],
  );
}

Future<void> _showSetAsDialog(
  BuildContext hostContext,
  ProviderContainer container,
  Song song,
) async {
  final tokens = VyraTheme.of(hostContext);
  final bridge = container.read(vyraPlatformBridgeProvider);
  final toast = container.read(vyraToastProvider.notifier);

  final kind = await showDialog<String>(
    context: hostContext,
    useRootNavigator: true,
    builder: (ctx) => AlertDialog(
      backgroundColor: tokens.isDark ? const Color(0xFF1C1C1E) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: const Text('Set as'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (id, label, icon) in const [
            ('ringtone', 'Phone ringtone', Icons.call_outlined),
            (
              'notification',
              'Notification sound',
              Icons.notifications_none_rounded,
            ),
            ('alarm', 'Alarm sound', Icons.alarm_outlined),
          ])
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              leading: Icon(icon, color: tokens.textPrimary),
              title: Text(label),
              onTap: () => Navigator.pop(ctx, id),
            ),
        ],
      ),
    ),
  );
  if (kind == null) return;
  final res = await bridge.setAsRingtone(song: song, kind: kind);
  if (res == 'ok') {
    toast.show('Set as $kind');
  } else if (res == 'permission_required') {
    toast.show('Allow Modify System Settings and try again');
  } else {
    toast.show('Could not set as $kind on this device');
  }
}

Future<void> _showEditTagsDialog(
  BuildContext hostContext,
  ProviderContainer container,
  Song song,
) async {
  final tokens = VyraTheme.of(hostContext);
  final titleCtrl = TextEditingController(text: song.title);
  final artistCtrl = TextEditingController(text: song.artist);
  final albumCtrl = TextEditingController(text: song.album);
  final genreCtrl = TextEditingController(text: song.genre);

  final save = await showDialog<bool>(
    context: hostContext,
    useRootNavigator: true,
    builder: (ctx) => AlertDialog(
      backgroundColor: tokens.isDark ? const Color(0xFF1C1C1E) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: const Text('Edit tags'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: artistCtrl,
              decoration: const InputDecoration(labelText: 'Artist'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: albumCtrl,
              decoration: const InputDecoration(labelText: 'Album'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: genreCtrl,
              decoration: const InputDecoration(labelText: 'Genre'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  final t = titleCtrl.text;
  final ar = artistCtrl.text;
  final al = albumCtrl.text;
  final g = genreCtrl.text;
  titleCtrl.dispose();
  artistCtrl.dispose();
  albumCtrl.dispose();
  genreCtrl.dispose();

  if (save == true) {
    await container.read(libraryProvider.notifier).updateSongTags(
          songId: song.id,
          title: t,
          artist: ar,
          album: al,
          genre: g,
        );
    container.read(vyraToastProvider.notifier).show('Tags updated');
  }
}

Future<void> _showChangeGenreDialog(
  BuildContext hostContext,
  ProviderContainer container,
  Song song,
) async {
  final tokens = VyraTheme.of(hostContext);
  final existing = container
      .read(aggregatedLibraryProvider)
      .genres
      .map((g) => g.name)
      .toList();
  final defaults = [
    ...existing,
    for (final d in const [
      'Pop',
      'Hip-Hop',
      'Rock',
      'Electronic',
      'Indie',
      'Jazz',
    ])
      if (!existing.contains(d)) d,
  ];
  final customCtrl = TextEditingController(text: song.genre);

  final picked = await showDialog<String>(
    context: hostContext,
    useRootNavigator: true,
    builder: (ctx) => AlertDialog(
      backgroundColor: tokens.isDark ? const Color(0xFF1C1C1E) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: const Text('Change genre'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: customCtrl,
              decoration: const InputDecoration(hintText: 'Custom genre...'),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: defaults
                  .take(10)
                  .map(
                    (g) => ActionChip(
                      label: Text(g),
                      onPressed: () => Navigator.pop(ctx, g),
                    ),
                  )
                  .toList(),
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
          onPressed: () => Navigator.pop(ctx, customCtrl.text.trim()),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  customCtrl.dispose();

  if (picked != null && picked.isNotEmpty) {
    await container.read(libraryProvider.notifier).updateSongTags(
          songId: song.id,
          genre: picked,
        );
    container.read(vyraToastProvider.notifier).show('Genre set to $picked');
  }
}

Future<void> _showAboutSongDialog(BuildContext hostContext, Song s) async {
  final tokens = VyraTheme.of(hostContext);
  final mb = s.sizeBytes > 0
      ? '${(s.sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB'
      : '—';
  final rows = <(String, String)>[
    ('Title', s.title),
    ('Artist', s.artist),
    ('Album', s.album),
    ('Genre', s.genre.isNotEmpty ? s.genre : 'Unknown'),
    ('Format', s.formatLabel),
    ('Bitrate', s.bitrateKbps > 0 ? '${s.bitrateKbps} kbps' : '—'),
    ('Sample Rate', s.sampleRate > 0 ? '${s.sampleRate} Hz' : '—'),
    ('Duration', s.formattedDuration),
    ('File Size', mb),
    ('Play Count', '${s.playCount}'),
    ('Path', s.filePath.isNotEmpty ? s.filePath : s.contentUri),
  ];

  await showDialog<void>(
    context: hostContext,
    useRootNavigator: true,
    builder: (ctx) => AlertDialog(
      backgroundColor: tokens.isDark ? const Color(0xFF1C1C1E) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: const Text('About song'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (k, v) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 84,
                      child: Text(
                        k,
                        style: TextStyle(
                          color: tokens.textMuted,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        v,
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

class _InlinePlaylistPickerCard extends ConsumerStatefulWidget {
  const _InlinePlaylistPickerCard({required this.song});

  final Song song;

  @override
  ConsumerState<_InlinePlaylistPickerCard> createState() =>
      _InlinePlaylistPickerCardState();
}

class _InlinePlaylistPickerCardState
    extends ConsumerState<_InlinePlaylistPickerCard> {
  final _newPlaylistController = TextEditingController();

  @override
  void dispose() {
    _newPlaylistController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryInk =
        isDark ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
    final secondaryInk =
        isDark ? const Color(0xB8FFFFFF) : const Color(0x99000000);
    final divider =
        isDark ? const Color(0x24FFFFFF) : const Color(0x1F000000);
    final appleRed =
        isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
    final tileBg =
        isDark ? const Color(0x22FFFFFF) : const Color(0x52FFFFFF);
    final playlists = ref.watch(playlistsProvider);
    final toast = ref.read(vyraToastProvider.notifier);

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Add to playlist',
                  style: TextStyle(
                    color: primaryInk,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: tileBg,
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: secondaryInk,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _newPlaylistController,
                  style: TextStyle(color: primaryInk, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'New playlist...',
                    hintStyle: TextStyle(color: secondaryInk),
                    filled: true,
                    fillColor: tileBg,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: appleRed,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () async {
                  final title = _newPlaylistController.text.trim();
                  if (title.isEmpty) return;
                  final created = await ref
                      .read(playlistsProvider.notifier)
                      .createPlaylist(title: title);
                  await ref
                      .read(playlistsProvider.notifier)
                      .addSongs(created.id, [widget.song.id]);
                  if (!context.mounted) return;
                  Navigator.of(context).pop();
                  toast.show('Added to "$title"');
                },
                child: const Text('Create', style: TextStyle(fontSize: 13)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < playlists.length; i++) ...[
            if (i > 0)
              Container(height: 0.5, color: divider.withValues(alpha: 0.65)),
            InkWell(
              onTap: () async {
                await ref
                    .read(playlistsProvider.notifier)
                    .addSongs(playlists[i].id, [widget.song.id]);
                if (!context.mounted) return;
                Navigator.of(context).pop();
                toast.show('Added to "${playlists[i].title}"');
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 46),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                  child: Row(
                    children: [
                      Icon(
                        Icons.queue_music_rounded,
                        size: 19,
                        color: secondaryInk,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          playlists[i].title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: primaryInk,
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                      Text(
                        '${playlists[i].songs.length}',
                        style: TextStyle(
                          color: secondaryInk,
                          fontSize: 13,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          if (playlists.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No playlists yet. Create one above.',
                style: TextStyle(
                  color: secondaryInk,
                  fontSize: 13,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
