import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../theme/vyra_motion.dart';
import '../theme/vyra_theme.dart';
import 'vyra_artwork_image.dart';
import 'vyra_fading_text.dart';
import 'vyra_pill_toast.dart';

/// EXACT Floating Anchored 10-Option Song Options Context Menu:
/// - Width `268`, radius `22`, `#FFFFFF` light / `#1E1E24` dark, soft diffused shadow
/// - Anchored near `right: 16` aligned vertically with [anchorPosition] (clamped safely)
/// - `34%` dark dim scrim + `SpringSimulation(0.82, 420)` from `Alignment.topRight`
///   (`scale: 0.72 -> 1.0`) with crisp native `click` haptic
/// - Top song preview header (`42×42` rounded cover + bold `VyraFadingText` + muted artist)
/// - EXACT 10 rows (`height: 46` each, label left `14.5px`, `20px` outlined icon right):
///   1. Add to playlist
///   2. Show album
///   3. Show artist
///   4. Play next
///   5. Set as
///   6. Edit tags on this song
///   7. Change genre
///   8. About song
///   9. Share
///   10. Delete (red `#E53935`)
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
  bridge.triggerHaptic(type: 'click', enabled: haptics);

  return showGeneralDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: 'Dismiss song options',
    barrierColor: const Color.fromRGBO(0, 0, 0, 0.34),
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (ctx, _, _) => _FloatingSongOptionsOverlay(
      song: song,
      anchorPosition: anchorPosition,
      onShowAlbum: onShowAlbum,
      onShowArtist: onShowArtist,
    ),
    transitionBuilder: (ctx, anim, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
      child: child,
    ),
  );
}

class _FloatingSongOptionsOverlay extends StatefulWidget {
  const _FloatingSongOptionsOverlay({
    required this.song,
    this.anchorPosition,
    this.onShowAlbum,
    this.onShowArtist,
  });

  final Song song;
  final Offset? anchorPosition;
  final VoidCallback? onShowAlbum;
  final VoidCallback? onShowArtist;

  @override
  State<_FloatingSongOptionsOverlay> createState() =>
      _FloatingSongOptionsOverlayState();
}

class _FloatingSongOptionsOverlayState extends State<_FloatingSongOptionsOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spring;

  @override
  void initState() {
    super.initState();
    _spring = AnimationController.unbounded(vsync: this, value: 0.0);
    _spring.animateWith(
      SpringSimulation(
        VyraMotion.springSpec(dampingRatio: 0.82, stiffness: 420.0),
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
    final media = MediaQuery.of(context);
    const menuW = 268.0;
    // Header (67) + 10 rows (460) + dividers (~6) = ~533 max height
    const estimatedMenuH = 534.0;
    final minTop = media.padding.top + 12.0;
    final maxTop =
        (media.size.height - media.padding.bottom - estimatedMenuH - 12.0)
            .clamp(minTop, media.size.height);
    final desiredTop =
        widget.anchorPosition != null && widget.anchorPosition != Offset.zero
            ? widget.anchorPosition!.dy - 10
            : (media.size.height - estimatedMenuH) * 0.45;
    final top = desiredTop.clamp(minTop, maxTop);
    final availableH = (media.size.height - media.padding.bottom - top - 12.0)
        .clamp(220.0, media.size.height);

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).pop(),
          ),
        ),
        Positioned(
          right: 16,
          top: top,
          width: menuW,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: availableH),
            child: AnimatedBuilder(
              animation: _spring,
              builder: (_, child) {
                final t = _spring.value;
                final scale = 0.72 + 0.28 * t;
                final opacity = t.clamp(0.0, 1.0);
                return Opacity(
                  opacity: opacity,
                  child: Transform.scale(
                    scale: scale,
                    alignment: Alignment.topRight,
                    child: child,
                  ),
                );
              },
              child: _FloatingSongOptionsCard(
                song: widget.song,
                onShowAlbum: widget.onShowAlbum,
                onShowArtist: widget.onShowArtist,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FloatingSongOptionsCard extends ConsumerStatefulWidget {
  const _FloatingSongOptionsCard({
    required this.song,
    this.onShowAlbum,
    this.onShowArtist,
  });

  final Song song;
  final VoidCallback? onShowAlbum;
  final VoidCallback? onShowArtist;

  @override
  ConsumerState<_FloatingSongOptionsCard> createState() =>
      _FloatingSongOptionsCardState();
}

class _FloatingSongOptionsCardState
    extends ConsumerState<_FloatingSongOptionsCard> {
  bool _playlistMode = false;
  final _newPlaylistController = TextEditingController();

  @override
  void dispose() {
    _newPlaylistController.dispose();
    super.dispose();
  }

  void _popAndRun(VoidCallback fn) {
    Navigator.of(context).pop();
    fn();
  }

  Future<void> _showSetAsDialog(BuildContext hostContext) async {
    final tokens = VyraTheme.of(hostContext);
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final toast = ref.read(vyraToastProvider.notifier);

    final kind = await showDialog<String>(
      context: hostContext,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.isDark ? const Color(0xFF1E1E24) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('Set as'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (id, label, icon) in const [
              ('ringtone', 'Phone ringtone', Icons.call_outlined),
              ('notification', 'Notification sound', Icons.notifications_none_rounded),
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
    final res = await bridge.setAsRingtone(song: widget.song, kind: kind);
    if (res == 'ok') {
      toast.show('Set as $kind');
    } else if (res == 'permission_required') {
      toast.show('Allow Modify System Settings and try again');
    } else {
      toast.show('Could not set as $kind on this device');
    }
  }

  Future<void> _showEditTagsDialog(BuildContext hostContext) async {
    final tokens = VyraTheme.of(hostContext);
    final titleCtrl = TextEditingController(text: widget.song.title);
    final artistCtrl = TextEditingController(text: widget.song.artist);
    final albumCtrl = TextEditingController(text: widget.song.album);
    final genreCtrl = TextEditingController(text: widget.song.genre);

    final save = await showDialog<bool>(
      context: hostContext,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.isDark ? const Color(0xFF1E1E24) : Colors.white,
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
      await ref.read(libraryProvider.notifier).updateSongTags(
            songId: widget.song.id,
            title: t,
            artist: ar,
            album: al,
            genre: g,
          );
      ref.read(vyraToastProvider.notifier).show('Tags updated');
    }
  }

  Future<void> _showChangeGenreDialog(BuildContext hostContext) async {
    final tokens = VyraTheme.of(hostContext);
    final existing = ref
        .read(aggregatedLibraryProvider)
        .genres
        .map((g) => g.name)
        .toList();
    final defaults = [
      ...existing,
      for (final d in const ['Pop', 'Hip-Hop', 'Rock', 'Electronic', 'Indie', 'Jazz'])
        if (!existing.contains(d)) d,
    ];
    final customCtrl = TextEditingController(text: widget.song.genre);

    final picked = await showDialog<String>(
      context: hostContext,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.isDark ? const Color(0xFF1E1E24) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('Change genre'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: customCtrl,
                decoration: const InputDecoration(
                  hintText: 'Custom genre...',
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: defaults.take(10).map((g) {
                  return ActionChip(
                    label: Text(g),
                    onPressed: () => Navigator.pop(ctx, g),
                  );
                }).toList(),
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
      await ref.read(libraryProvider.notifier).updateSongTags(
            songId: widget.song.id,
            genre: picked,
          );
      ref.read(vyraToastProvider.notifier).show('Genre set to $picked');
    }
  }

  Future<void> _showAboutSongDialog(BuildContext hostContext) async {
    final tokens = VyraTheme.of(hostContext);
    final s = widget.song;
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
        backgroundColor: tokens.isDark ? const Color(0xFF1E1E24) : Colors.white,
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

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final bg = isDark ? const Color(0xFF1E1E24) : Colors.white;
    final hairline = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.07);
    final audio = ref.read(vyraAudioHandlerProvider);
    final toast = ref.read(vyraToastProvider.notifier);
    final playlists = ref.watch(playlistsProvider);

    return Material(
      type: MaterialType.transparency,
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.14)
                : Colors.black.withValues(alpha: 0.06),
            width: 0.75,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.52 : 0.18),
              blurRadius: 32,
              offset: const Offset(0, 14),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.06),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top song preview header (padding: 14x12, 42x42 rounded cover)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      VyraArtworkImage.fromSong(
                        widget.song,
                        sizePx: 140,
                        width: 42,
                        height: 42,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            VyraFadingText(
                              widget.song.title,
                              fadeColor: bg,
                              style: TextStyle(
                                color: tokens.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                decoration: TextDecoration.none,
                              ),
                            ),
                            VyraFadingText(
                              widget.song.artist,
                              fadeColor: bg,
                              style: TextStyle(
                                color: tokens.textMuted,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w400,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(height: 0.6, color: hairline),

                if (_playlistMode)
                  _buildInlinePlaylistPicker(tokens, playlists, hairline)
                else ...[
                  // 1. Add to playlist
                  _MenuRow(
                    label: 'Add to playlist',
                    icon: Icons.playlist_add_rounded,
                    onTap: () => setState(() => _playlistMode = true),
                  ),
                  Container(height: 0.5, color: hairline),
                  // 2. Show album
                  _MenuRow(
                    label: 'Show album',
                    icon: Icons.album_outlined,
                    enabled: widget.onShowAlbum != null,
                    onTap: () => _popAndRun(() => widget.onShowAlbum?.call()),
                  ),
                  Container(height: 0.5, color: hairline),
                  // 3. Show artist
                  _MenuRow(
                    label: 'Show artist',
                    icon: Icons.account_circle_outlined,
                    enabled: widget.onShowArtist != null,
                    onTap: () => _popAndRun(() => widget.onShowArtist?.call()),
                  ),
                  Container(height: 0.5, color: hairline),
                  // 4. Play next
                  _MenuRow(
                    label: 'Play next',
                    icon: Icons.playlist_play_rounded,
                    onTap: () => _popAndRun(() {
                      audio.playNext(widget.song);
                      toast.show('Playing next');
                    }),
                  ),
                  Container(height: 0.5, color: hairline),
                  // 5. Set as
                  _MenuRow(
                    label: 'Set as',
                    icon: Icons.music_note_outlined,
                    onTap: () {
                      final rootCtx = Navigator.of(context, rootNavigator: true).context;
                      Navigator.of(context).pop();
                      _showSetAsDialog(rootCtx);
                    },
                  ),
                  Container(height: 0.5, color: hairline),
                  // 6. Edit tags on this song
                  _MenuRow(
                    label: 'Edit tags on this song',
                    icon: Icons.edit_outlined,
                    onTap: () {
                      final rootCtx = Navigator.of(context, rootNavigator: true).context;
                      Navigator.of(context).pop();
                      _showEditTagsDialog(rootCtx);
                    },
                  ),
                  Container(height: 0.5, color: hairline),
                  // 7. Change genre
                  _MenuRow(
                    label: 'Change genre',
                    icon: Icons.tune_rounded,
                    onTap: () {
                      final rootCtx = Navigator.of(context, rootNavigator: true).context;
                      Navigator.of(context).pop();
                      _showChangeGenreDialog(rootCtx);
                    },
                  ),
                  Container(height: 0.5, color: hairline),
                  // 8. About song
                  _MenuRow(
                    label: 'About song',
                    icon: Icons.info_outline_rounded,
                    onTap: () {
                      final rootCtx = Navigator.of(context, rootNavigator: true).context;
                      Navigator.of(context).pop();
                      _showAboutSongDialog(rootCtx);
                    },
                  ),
                  Container(height: 0.5, color: hairline),
                  // 9. Share
                  _MenuRow(
                    label: 'Share',
                    icon: Icons.ios_share_rounded,
                    onTap: () async {
                      Navigator.of(context).pop();
                      final fp = widget.song.filePath;
                      if (fp.isNotEmpty) {
                        await SharePlus.instance.share(
                          ShareParams(
                            files: [XFile(fp)],
                            text:
                                '${widget.song.title} — ${widget.song.artist}',
                          ),
                        );
                      } else {
                        await SharePlus.instance.share(
                          ShareParams(
                            text:
                                '${widget.song.title} — ${widget.song.artist}',
                          ),
                        );
                      }
                    },
                  ),
                  Container(height: 0.5, color: hairline),
                  // 10. Delete (crisp red #E53935)
                  _MenuRow(
                    label: 'Delete',
                    icon: Icons.delete_outline_rounded,
                    color: const Color(0xFFE53935),
                    onTap: () async {
                      Navigator.of(context).pop();
                      final result = await ref
                          .read(libraryProvider.notifier)
                          .deleteSong(widget.song);
                      if (result.shouldCleanLibrary) {
                        await ref.read(playlistsProvider.notifier).refresh();
                        toast.show('Song deleted');
                      } else if (result.status == DeleteSongStatus.failed) {
                        toast.show(
                          result.errorMessage ?? 'Unable to delete',
                        );
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInlinePlaylistPicker(
    VyraColors tokens,
    List<Playlist> playlists,
    Color hairline,
  ) {
    final toast = ref.read(vyraToastProvider.notifier);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.chevron_left_rounded,
                  color: tokens.textPrimary,
                ),
                onPressed: () => setState(() => _playlistMode = false),
              ),
              Text(
                'Add to playlist',
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _newPlaylistController,
                  style: TextStyle(color: tokens.textPrimary, fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: 'New playlist...',
                    hintStyle: TextStyle(color: tokens.textMuted),
                    filled: true,
                    fillColor: tokens.softPill,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: tokens.accent,
                  foregroundColor: tokens.onAccent,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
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
                  if (!mounted) return;
                  Navigator.of(context).pop();
                  toast.show('Added to "$title"');
                },
                child: const Text('Create', style: TextStyle(fontSize: 12.5)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final pl in playlists) ...[
            Container(height: 0.5, color: hairline),
            InkWell(
              onTap: () async {
                await ref
                    .read(playlistsProvider.notifier)
                    .addSongs(pl.id, [widget.song.id]);
                if (!mounted) return;
                Navigator.of(context).pop();
                toast.show('Added to "${pl.title}"');
              },
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                child: Row(
                  children: [
                    Icon(
                      Icons.queue_music_rounded,
                      size: 18,
                      color: tokens.textSecondary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        pl.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                    Text(
                      '${pl.songs.length}',
                      style: TextStyle(
                        color: tokens.textMuted,
                        fontSize: 12.5,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.label,
    required this.icon,
    required this.onTap,
    this.color,
    this.enabled = true,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color? color;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final fg = (color ?? tokens.textPrimary)
        .withValues(alpha: enabled ? 1.0 : 0.38);

    return InkWell(
      onTap: enabled ? onTap : null,
      child: SizedBox(
        height: 46,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Icon(icon, color: fg, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
