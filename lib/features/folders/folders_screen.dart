import 'dart:math' as math;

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
import '../../ui/components/vyra_fading_text.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/components/vyra_song_row.dart';
import '../../ui/components/vyra_stretchy_hero_scaffold.dart';
import '../../ui/components/vyra_view_mode_switcher.dart';
import '../../ui/theme/vyra_motion.dart';
import '../../ui/theme/vyra_theme.dart';

enum _FolderSort {
  name('Name'),
  songCount('Track Count'),
  recent('Recently Added');

  const _FolderSort(this.label);
  final String label;
}

class _FolderTheme {
  const _FolderTheme({
    required this.back,
    required this.flapStart,
    required this.flapEnd,
    required this.badgeBgLight,
    required this.badgeBgDark,
  });

  final Color back;
  final Color flapStart;
  final Color flapEnd;
  final Color badgeBgLight;
  final Color badgeBgDark;
}

const List<_FolderTheme> _kFolderThemes = [
  // Signature Pink
  _FolderTheme(
    back: Color(0xFFC83E74),
    flapStart: Color(0xFFFF6B9E),
    flapEnd: Color(0xFFEC407A),
    badgeBgLight: Color(0xFFFCE7F0),
    badgeBgDark: Color(0xFF3A1D2B),
  ),
  // Signature Sky Blue
  _FolderTheme(
    back: Color(0xFF2B6CE6),
    flapStart: Color(0xFF60A5FA),
    flapEnd: Color(0xFF3B82F6),
    badgeBgLight: Color(0xFFE6F0FF),
    badgeBgDark: Color(0xFF1A2942),
  ),
  // Violet
  _FolderTheme(
    back: Color(0xFF6D28D9),
    flapStart: Color(0xFFA78BFA),
    flapEnd: Color(0xFF7C3AED),
    badgeBgLight: Color(0xFFF0E9FF),
    badgeBgDark: Color(0xFF2B1F42),
  ),
  // Emerald
  _FolderTheme(
    back: Color(0xFF047857),
    flapStart: Color(0xFF34D399),
    flapEnd: Color(0xFF10B981),
    badgeBgLight: Color(0xFFE6FAF2),
    badgeBgDark: Color(0xFF143328),
  ),
  // Amber
  _FolderTheme(
    back: Color(0xFFB45309),
    flapStart: Color(0xFFFBBF24),
    flapEnd: Color(0xFFF59E0B),
    badgeBgLight: Color(0xFFFFF4E0),
    badgeBgDark: Color(0xFF3B2810),
  ),
];

const List<int> _kFolderAccentPalette = [
  0xFFEC407A,
  0xFF3B82F6,
  0xFF7C3AED,
  0xFF10B981,
  0xFFF59E0B,
  0xFF0EA5E9,
  0xFFEF4444,
  0xFF14B8A6,
];

/// Exact 3D Colorful `Folders` Screen (`01:06–01:08`):
/// - Scroll-adaptive `<` frosted pill + `"Folders"` (`30px` Bold)
/// - `TOP FOLDER` pastel-gradient horizontal banner (`height: 80`, radius `22`,
///   `56x56` cover left, top-right translucent white `▷ X plays` pill)
/// - Action row: circular `Sort` (`≡`), circular `Locate` (`➢`), 3-mode switcher
/// - Grouped by Parent Folder (`Music · X`, `Downloads · Y`, `Telegram · Z`)
///   with pastel-tinted pill header badge + circular `🎨` palette button
/// - Signature 3D Folder Pocket Cards with 1–3 peeking covers + bold white track
///   count anchored bottom-left of the front flap!
class FoldersScreen extends ConsumerStatefulWidget {
  const FoldersScreen({
    super.key,
    required this.onOpenAlbum,
    required this.onOpenArtist,
  });

  final void Function(String albumId) onOpenAlbum;
  final void Function(String artistName) onOpenArtist;

  @override
  ConsumerState<FoldersScreen> createState() => _FoldersScreenState();
}

class _FoldersScreenState extends ConsumerState<FoldersScreen> {
  final _scrollController = ScrollController();
  bool _isScrolled = false;
  bool _sortMenuOpen = false;
  _FolderSort _sort = _FolderSort.name;
  bool _asc = true;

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

  static String _parentBucket(FolderGroup folder) {
    final normalized = folder.path.replaceAll('\\', '/');
    final parts = normalized.split('/').where((p) => p.isNotEmpty).toList();
    String raw = '';
    if (parts.length >= 2) {
      final parent = parts[parts.length - 2];
      if (parent != '0' && parent != 'emulated' && parent != 'storage') {
        raw = parent;
      }
    }
    if (raw.isEmpty) {
      final lower = normalized.toLowerCase();
      if (lower.contains('download')) return 'Downloads';
      if (lower.contains('telegram')) return 'Telegram';
      if (lower.contains('music')) return 'Music';
      return 'Storage';
    }
    final lower = raw.toLowerCase();
    if (lower == 'download' || lower == 'downloads') return 'Downloads';
    if (lower == 'music') return 'Music';
    if (lower == 'telegram') return 'Telegram';
    if (lower == 'snaptube') return 'SnapTube';
    return raw[0].toUpperCase() + raw.substring(1);
  }

  static String _formatDurationSummary(List<Song> songs) {
    final totalMin = songs.fold<int>(0, (s, t) => s + t.durationMs) ~/ 60000;
    if (totalMin >= 60) {
      final h = totalMin ~/ 60;
      final m = totalMin % 60;
      return '$h h $m m';
    }
    return '$totalMin min';
  }

  static int _totalPlays(List<Song> songs) =>
      songs.fold<int>(0, (s, t) => s + t.playCount);

  _FolderTheme _themeForFolder(
    FolderGroup folder,
    Map<String, int> overrides,
    int fallbackIdx,
  ) {
    final custom = overrides[folder.path];
    if (custom != null) {
      final base = Color(custom);
      final hsl = HSLColor.fromColor(base);
      final back = hsl
          .withLightness((hsl.lightness - 0.14).clamp(0.16, 0.68))
          .toColor();
      final flapStart = hsl
          .withLightness((hsl.lightness + 0.10).clamp(0.32, 0.80))
          .toColor();
      return _FolderTheme(
        back: back,
        flapStart: flapStart,
        flapEnd: base,
        badgeBgLight: base.withValues(alpha: 0.14),
        badgeBgDark: base.withValues(alpha: 0.24),
      );
    }
    final bucket = _parentBucket(folder).toLowerCase();
    if (bucket.contains('music')) return _kFolderThemes[0];
    if (bucket.contains('download')) return _kFolderThemes[1];
    if (bucket.contains('telegram')) return _kFolderThemes[2];
    return _kFolderThemes[fallbackIdx % _kFolderThemes.length];
  }

  List<FolderGroup> _sortFolders(List<FolderGroup> list) {
    final copy = List<FolderGroup>.of(list);
    copy.sort((a, b) => switch (_sort) {
          _FolderSort.name =>
            a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          _FolderSort.songCount => b.songs.length.compareTo(a.songs.length),
          _FolderSort.recent => (b.songs.isEmpty
                  ? 0
                  : b.songs.map((s) => s.dateAdded).reduce(math.max))
              .compareTo(a.songs.isEmpty
                  ? 0
                  : a.songs.map((s) => s.dateAdded).reduce(math.max)),
        });
    return _asc ? copy : copy.reversed.toList(growable: false);
  }

  void _openFolderColorPicker(FolderGroup folder, Color current) {
    final tokens = VyraTheme.of(context);
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Material(
        type: MaterialType.transparency,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: LiquidGlassSurface(
              borderRadius: BorderRadius.circular(24),
              tintColor: tokens.isDark
                  ? const Color(0xFF1F1F26).withValues(alpha: 0.96)
                  : Colors.white.withValues(alpha: 0.97),
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Folder Color · ${folder.name}',
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: _kFolderAccentPalette.map((argb) {
                      final col = Color(argb);
                      final selected = current.toARGB32() == argb;
                      return GestureDetector(
                        onTap: () {
                          ref
                              .read(vyraViewPrefsProvider.notifier)
                              .setFolderColor(folder.path, argb);
                          Navigator.pop(ctx);
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: col,
                            border: selected
                                ? Border.all(
                                    color: tokens.textPrimary,
                                    width: 2.5,
                                  )
                                : null,
                          ),
                          child: selected
                              ? const Icon(
                                  Icons.check_rounded,
                                  color: Colors.white,
                                  size: 20,
                                )
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        ref
                            .read(vyraViewPrefsProvider.notifier)
                            .toggleHiddenFolder(folder.path);
                        Navigator.pop(ctx);
                        ref
                            .read(vyraToastProvider.notifier)
                            .show('Updated folder visibility');
                      },
                      icon: const Icon(Icons.visibility_off_outlined, size: 18),
                      label: const Text('Toggle hide folder'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final allFolders =
        ref.watch(aggregatedLibraryProvider.select((l) => l.folders));
    final prefs = ref.watch(vyraViewPrefsProvider);
    final viewMode = prefs.foldersViewMode;
    final activeSong = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.currentSong),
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

    final visible = allFolders
        .where((f) => !prefs.hiddenFolders.contains(f.path))
        .toList();
    final sorted = _sortFolders(visible);

    // Group visible folders by Parent Bucket (`Music`, `Downloads`, `Telegram`, ...)
    final grouped = <String, List<FolderGroup>>{};
    for (final f in sorted) {
      final bucket = _parentBucket(f);
      grouped.putIfAbsent(bucket, () => []).add(f);
    }

    final topFolder = allFolders.isNotEmpty
        ? (List<FolderGroup>.of(allFolders)
              ..sort((a, b) => _totalPlays(b.songs).compareTo(_totalPlays(a.songs))))
            .first
        : null;
    final topTheme = topFolder != null
        ? _themeForFolder(topFolder, prefs.folderColors, 0)
        : _kFolderThemes[0];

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
              // Header ("Folders" 30px Bold)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, topPad + 58, 20, 12),
                  child: Text(
                    'Folders',
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
              ),

              // TOP FOLDER pastel-gradient horizontal banner (`height: 80`, radius `22`)
              if (topFolder != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: VyraPressScale(
                      pressedScale: 0.97,
                      onTap: () => _openFolderDetail(context, topFolder),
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
                            colors: isDark
                                ? [
                                    topTheme.flapEnd.withValues(alpha: 0.42),
                                    const Color(0xFF1A1A22),
                                  ]
                                : [
                                    topTheme.badgeBgLight,
                                    topTheme.flapStart.withValues(alpha: 0.24),
                                  ],
                          ),
                        ),
                        child: Row(
                          children: [
                            if (topFolder.songs.firstOrNull != null)
                              VyraArtworkImage.fromSong(
                                topFolder.songs.first,
                                sizePx: 180,
                                width: 56,
                                height: 56,
                                borderRadius: BorderRadius.circular(14),
                              )
                            else
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: topTheme.flapEnd,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(
                                  Icons.folder_rounded,
                                  color: Colors.white,
                                ),
                              ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'TOP FOLDER',
                                    style: TextStyle(
                                      color: isDark
                                          ? Colors.white.withValues(alpha: 0.72)
                                          : topTheme.back,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                  VyraFadingText(
                                    topFolder.name,
                                    fadeColor: Colors.transparent,
                                    style: TextStyle(
                                      color: tokens.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${topFolder.songs.length} ${topFolder.songs.length == 1 ? 'song' : 'songs'}',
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
                                color: isDark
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
                                    '${_totalPlays(topFolder.songs)} plays',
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

              // Action Row: circular Sort | circular Locate | 3-Mode View Switcher
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Row(
                    children: [
                      VyraPressScale(
                        pressedScale: 0.90,
                        onTap: () =>
                            setState(() => _sortMenuOpen = !_sortMenuOpen),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: tokens.softPill,
                          ),
                          child: Icon(
                            Icons.sort_rounded,
                            size: 19,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      VyraPressScale(
                        pressedScale: 0.90,
                        onTap: () {
                          if (activeSong == null) {
                            ref
                                .read(vyraToastProvider.notifier)
                                .show('Nothing is playing');
                            return;
                          }
                          final match = sorted
                              .where((f) =>
                                  f.path == activeSong.folderPath ||
                                  f.songs.any((s) => s.id == activeSong.id))
                              .firstOrNull;
                          if (match == null) {
                            ref
                                .read(vyraToastProvider.notifier)
                                .show('Folder not visible');
                            return;
                          }
                          _openFolderDetail(context, match);
                        },
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: tokens.softPill,
                          ),
                          child: Icon(
                            Icons.near_me_rounded,
                            size: 18,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                      const Spacer(),
                      VyraViewModeSwitcher(
                        mode: viewMode,
                        onChanged: (m) => ref
                            .read(vyraViewPrefsProvider.notifier)
                            .setFoldersViewMode(m),
                      ),
                    ],
                  ),
                ),
              ),

              if (sorted.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Text(
                      'No folders to display.',
                      style: TextStyle(color: tokens.textMuted, fontSize: 15),
                    ),
                  ),
                )
              else
                for (final entry in grouped.entries) ...[
                  // Group header: pastel-tinted pill badge left + circular palette button right
                  SliverToBoxAdapter(
                    child: Builder(
                      builder: (context) {
                        final firstFolder = entry.value.first;
                        final gIdx = grouped.keys.toList().indexOf(entry.key);
                        final gTheme = _themeForFolder(
                          firstFolder,
                          prefs.folderColors,
                          gIdx,
                        );
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? gTheme.badgeBgDark
                                          : gTheme.badgeBgLight,
                                      borderRadius: BorderRadius.circular(50),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.folder_rounded,
                                          size: 15,
                                          color: gTheme.flapEnd,
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            '${entry.key} · ${entry.value.length}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: isDark
                                                  ? Colors.white
                                                  : gTheme.back,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              VyraPressScale(
                                pressedScale: 0.90,
                                onTap: () async {
                                  for (final f in entry.value) {
                                    await ref
                                        .read(vyraViewPrefsProvider.notifier)
                                        .toggleHiddenFolder(f.path);
                                  }
                                  ref.read(vyraToastProvider.notifier).show(
                                        'Hid ${entry.key}',
                                      );
                                },
                                child: Container(
                                  height: 30,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                  ),
                                  decoration: BoxDecoration(
                                    color: tokens.softPill,
                                    borderRadius: BorderRadius.circular(50),
                                  ),
                                  child: Center(
                                    child: Text(
                                      'Hide',
                                      style: TextStyle(
                                        color: tokens.textSecondary,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              VyraPressScale(
                                pressedScale: 0.88,
                                onTap: () => _openFolderColorPicker(
                                  firstFolder,
                                  gTheme.flapEnd,
                                ),
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: tokens.softPill,
                                  ),
                                  child: Icon(
                                    Icons.palette_outlined,
                                    size: 16,
                                    color: tokens.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),

                  if (viewMode == VyraViewMode.list)
                    SliverList.separated(
                      itemCount: entry.value.length,
                      separatorBuilder: (_, _) =>
                          const VyraInsetDivider(startIndent: 76, endIndent: 16),
                      itemBuilder: (context, idx) {
                        final folder = entry.value[idx];
                        final fTheme = _themeForFolder(
                          folder,
                          prefs.folderColors,
                          idx,
                        );
                        return InkWell(
                          onTap: () => _openFolderDetail(context, folder),
                          onLongPress: () =>
                              _openFolderColorPicker(folder, fTheme.flapEnd),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 9,
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 52,
                                  height: 44,
                                  child: _Colorful3DFolderCard(
                                    theme: fTheme,
                                    songs: folder.songs,
                                    compact: true,
                                    showCount: false,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      VyraFadingText(
                                        folder.name,
                                        style: TextStyle(
                                          color: tokens.textPrimary,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        '${folder.songs.length} ${folder.songs.length == 1 ? 'song' : 'songs'} · ${_formatDurationSummary(folder.songs)}',
                                        style: TextStyle(
                                          color: tokens.textMuted,
                                          fontSize: 12,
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
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      sliver: SliverLayoutBuilder(
                        builder: (context, constraints) {
                          final cols = viewMode == VyraViewMode.grid3 ? 3 : 2;
                          final gap = cols == 3 ? 10.0 : 14.0;
                          final tileW =
                              (constraints.crossAxisExtent - gap * (cols - 1)) /
                                  cols;
                          final textScale = MediaQuery.textScalerOf(context)
                              .scale(1.0)
                              .clamp(1.0, 1.5);
                          final folderH = tileW * (cols == 3 ? 0.86 : 0.82);
                          final extent =
                              folderH + (cols == 3 ? 52 : 58) * textScale;

                          return SliverGrid.builder(
                            itemCount: entry.value.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: cols,
                              crossAxisSpacing: gap,
                              mainAxisSpacing: cols == 3 ? 14 : 18,
                              mainAxisExtent: extent,
                            ),
                            itemBuilder: (context, idx) {
                              final folder = entry.value[idx];
                              final fTheme = _themeForFolder(
                                folder,
                                prefs.folderColors,
                                idx,
                              );
                              return VyraPressScale(
                                pressedScale: 0.95,
                                onTap: () => _openFolderDetail(context, folder),
                                onLongPress: () => _openFolderColorPicker(
                                  folder,
                                  fTheme.flapEnd,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      height: folderH,
                                      width: double.infinity,
                                      child: _Colorful3DFolderCard(
                                        theme: fTheme,
                                        songs: folder.songs,
                                        compact: cols == 3,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Flexible(
                                      child: Text(
                                        folder.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: tokens.textPrimary,
                                          fontSize: cols == 3 ? 12.5 : 14.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Flexible(
                                      child: Text(
                                        '${folder.songs.length} ${folder.songs.length == 1 ? 'song' : 'songs'} · ${_formatDurationSummary(folder.songs)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: tokens.textMuted,
                                          fontSize: cols == 3 ? 10 : 12,
                                        ),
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

              SliverToBoxAdapter(child: SizedBox(height: bottomPad + 160)),
            ],
          ),

          // Scroll-adaptive top scrim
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

          // Pinned `<` back pill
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

          // Sort popup
          if (_sortMenuOpen) ...[
            Positioned.fill(
              child: GestureDetector(
                onTap: () => setState(() => _sortMenuOpen = false),
                child: ColoredBox(color: Colors.black.withValues(alpha: 0.34)),
              ),
            ),
            Positioned(
              left: 16,
              top: topPad + (topFolder != null ? 210 : 120),
              child: Material(
                type: MaterialType.transparency,
                child: LiquidGlassSurface(
                  width: 200,
                  borderRadius: BorderRadius.circular(20),
                  tintColor: tokens.isDark
                      ? const Color(0xFF232227).withValues(alpha: 0.96)
                      : Colors.white.withValues(alpha: 0.97),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: _FolderSort.values.map((opt) {
                      final sel = _sort == opt;
                      return InkWell(
                        onTap: () => setState(() {
                          if (_sort == opt) {
                            _asc = !_asc;
                          } else {
                            _sort = opt;
                            _asc = opt == _FolderSort.name;
                          }
                          _sortMenuOpen = false;
                        }),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 11,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  opt.label,
                                  style: TextStyle(
                                    color: sel
                                        ? tokens.accent
                                        : tokens.textPrimary,
                                    fontSize: 14,
                                    fontWeight: sel
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ),
                              if (sel)
                                Icon(
                                  _asc
                                      ? Icons.arrow_upward_rounded
                                      : Icons.arrow_downward_rounded,
                                  size: 16,
                                  color: tokens.accent,
                                ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _openFolderDetail(BuildContext context, FolderGroup folder) {
    Navigator.push(
      context,
      vyraPushRoute<void>(
        FolderDetailScreen(
          folder: folder,
          onOpenAlbum: widget.onOpenAlbum,
          onOpenArtist: widget.onOpenArtist,
        ),
      ),
    );
  }
}

/// EXACT 3D Folder Pocket Card:
/// - Back folder plate with rounded top-left tab in deeper accent shade
/// - 1–3 real square album covers tucked INSIDE the pocket, peeking above flap
/// - Bright gradient front flap (`radius: 18`) covering lower ~56% with bold
///   white track count anchored bottom-left!
class _Colorful3DFolderCard extends StatelessWidget {
  const _Colorful3DFolderCard({
    required this.theme,
    required this.songs,
    this.compact = false,
    this.showCount = true,
  });

  final _FolderTheme theme;
  final List<Song> songs;
  final bool compact;
  final bool showCount;

  @override
  Widget build(BuildContext context) {
    // Strictly deduplicate by albumId/id so 1-cover folders NEVER show ghost side blocks!
    final seen = <String>{};
    final unique = <Song>[];
    for (final s in songs) {
      final key = s.albumId.isNotEmpty ? s.albumId : s.id;
      if (seen.add(key)) unique.add(s);
      if (unique.length >= 3) break;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final singleSize = (w * 0.56).clamp(26.0, 88.0);
        final multiSize = (w * 0.40).clamp(22.0, 68.0);

        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            // Back folder plate with top-left tab
            Positioned.fill(
              child: CustomPaint(
                painter: _FolderBackPainter(color: theme.back),
              ),
            ),

            // Covers tucked cleanly inside the folder pocket!
            if (unique.length == 1)
              Positioned(
                bottom: h * 0.30,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(compact ? 7 : 12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.22),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: VyraArtworkImage.fromSong(
                    unique[0],
                    sizePx: 180,
                    width: singleSize,
                    height: singleSize,
                    borderRadius: BorderRadius.circular(compact ? 7 : 12),
                    showBorder: false,
                  ),
                ),
              )
            else if (unique.length == 2) ...[
              Positioned(
                bottom: h * 0.28,
                right: 12,
                child: Transform.rotate(
                  angle: 7 * math.pi / 180,
                  child: VyraArtworkImage.fromSong(
                    unique[1],
                    sizePx: 140,
                    width: multiSize,
                    height: multiSize,
                    borderRadius: BorderRadius.circular(compact ? 6 : 10),
                    showBorder: false,
                  ),
                ),
              ),
              Positioned(
                bottom: h * 0.31,
                left: 12,
                child: Transform.rotate(
                  angle: -7 * math.pi / 180,
                  child: VyraArtworkImage.fromSong(
                    unique[0],
                    sizePx: 160,
                    width: multiSize,
                    height: multiSize,
                    borderRadius: BorderRadius.circular(compact ? 6 : 10),
                    showBorder: false,
                  ),
                ),
              ),
            ] else if (unique.length >= 3) ...[
              Positioned(
                bottom: h * 0.28,
                right: 12,
                child: Transform.rotate(
                  angle: 7 * math.pi / 180,
                  child: VyraArtworkImage.fromSong(
                    unique[2],
                    sizePx: 140,
                    width: multiSize * 0.92,
                    height: multiSize * 0.92,
                    borderRadius: BorderRadius.circular(compact ? 6 : 9),
                    showBorder: false,
                  ),
                ),
              ),
              Positioned(
                bottom: h * 0.29,
                left: 12,
                child: Transform.rotate(
                  angle: -7 * math.pi / 180,
                  child: VyraArtworkImage.fromSong(
                    unique[1],
                    sizePx: 140,
                    width: multiSize * 0.92,
                    height: multiSize * 0.92,
                    borderRadius: BorderRadius.circular(compact ? 6 : 9),
                    showBorder: false,
                  ),
                ),
              ),
              Positioned(
                bottom: h * 0.32,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(compact ? 6 : 10),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.24),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: VyraArtworkImage.fromSong(
                    unique[0],
                    sizePx: 160,
                    width: multiSize,
                    height: multiSize,
                    borderRadius: BorderRadius.circular(compact ? 6 : 10),
                    showBorder: false,
                  ),
                ),
              ),
            ],

            // Bright gradient front folder flap covering lower ~56%
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: h * 0.56,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(compact ? 12 : 18),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [theme.flapStart, theme.flapEnd],
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.26),
                    width: 0.75,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: theme.back.withValues(alpha: 0.32),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: showCount
                    ? Align(
                        alignment: Alignment.bottomLeft,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            compact ? 8 : 14,
                            0,
                            0,
                            compact ? 5 : 10,
                          ),
                          child: Text(
                            '${songs.length}',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: compact ? 16 : 24,
                              height: 1.0,
                              fontWeight: FontWeight.w800,
                              fontFeatures: VyraTheme.tabularFigures,
                            ),
                          ),
                        ),
                      )
                    : null,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _FolderBackPainter extends CustomPainter {
  const _FolderBackPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = math.min(w, h) * 0.14;
    final tabW = w * 0.42;
    final tabH = h * 0.18;

    final path = Path()
      ..moveTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(tabW - r * 0.5, 0)
      ..quadraticBezierTo(tabW, 0, tabW + r * 0.6, tabH * 0.7)
      ..lineTo(tabW + r * 1.1, tabH)
      ..lineTo(w - r, tabH)
      ..quadraticBezierTo(w, tabH, w, tabH + r)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..close();

    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _FolderBackPainter old) => old.color != color;
}

/// EXACT `FolderDetailScreen` (`01:03–01:11`):
/// - Elastic stretchy pull-down `SliverAppBar` (`expandedHeight: 0.45 * h`,
///   `StretchMode.zoomBackground`)
/// - Smart Full-Bleed Hero Artwork:
///   - 1 unique artwork -> full-bleed single cover
///   - 2–4+ unique artworks -> edge-to-edge 2×2 mosaic collage
///   - Seamless 6-stop `ShaderMask(BlendMode.dstIn)` dissolve into artwork-tinted pastel canvas
/// - Pinned 40×40 circular white frosted `<` pill top-left
/// - Header row: Bold `24px` folder title + accented breadcrumb path (`Phone › ...`)
///   left; TWO `42×42` circular white frosted buttons (`▶` Play and `⋮` More) right
/// - Centered frosted metadata chips row: `↓₁ FILE NAME ⌄`, `X SONGS`, `X MIN`,
///   plus circular frosted `🔍` in-folder search chip
/// - Scroll-driven 3-Island Compact Mode at bottom!
enum _FolderTrackSort {
  fileName('FILE NAME'),
  title('TITLE'),
  artist('ARTIST'),
  duration('DURATION');

  const _FolderTrackSort(this.label);
  final String label;
}

class FolderDetailScreen extends ConsumerStatefulWidget {
  const FolderDetailScreen({
    super.key,
    required this.folder,
    required this.onOpenAlbum,
    required this.onOpenArtist,
  });

  final FolderGroup folder;
  final void Function(String albumId) onOpenAlbum;
  final void Function(String artistName) onOpenArtist;

  @override
  ConsumerState<FolderDetailScreen> createState() => _FolderDetailScreenState();
}

class _FolderDetailScreenState extends ConsumerState<FolderDetailScreen> {
  final _searchController = TextEditingController();
  bool _searchOpen = false;
  String _query = '';
  _FolderTrackSort _sort = _FolderTrackSort.fileName;
  bool _asc = true;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  static String _breadcrumbPath(String rawPath) {
    final normalized = rawPath.replaceAll('\\', '/');
    final parts = normalized
        .split('/')
        .where((p) =>
            p.isNotEmpty &&
            p != 'storage' &&
            p != 'emulated' &&
            p != '0')
        .toList();
    if (parts.isEmpty) return 'Phone';
    return 'Phone › ${parts.join(' › ')}';
  }

  static List<Song> _uniqueArtworkSongs(List<Song> songs) {
    final seen = <String>{};
    final out = <Song>[];
    for (final s in songs) {
      final key = ArtworkRequest.dedupKeyForSong(s);
      if (seen.add(key)) out.add(s);
      if (out.length >= 4) break;
    }
    return out;
  }

  List<Song> _filteredAndSorted() {
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? List<Song>.of(widget.folder.songs)
        : widget.folder.songs
            .where((s) =>
                s.title.toLowerCase().contains(q) ||
                s.artist.toLowerCase().contains(q) ||
                s.filePath.toLowerCase().contains(q))
            .toList();
    filtered.sort((a, b) => switch (_sort) {
          _FolderTrackSort.fileName => a.filePath
              .split(RegExp(r'[/\\]'))
              .last
              .toLowerCase()
              .compareTo(b.filePath.split(RegExp(r'[/\\]')).last.toLowerCase()),
          _FolderTrackSort.title =>
            a.title.toLowerCase().compareTo(b.title.toLowerCase()),
          _FolderTrackSort.artist =>
            a.artist.toLowerCase().compareTo(b.artist.toLowerCase()),
          _FolderTrackSort.duration => a.durationMs.compareTo(b.durationMs),
        });
    return _asc ? filtered : filtered.reversed.toList(growable: false);
  }

  void _showFolderMoreMenu(List<Song> songs) {
    final tokens = VyraTheme.of(context);
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: tokens.isDark ? const Color(0xFF1E1E24) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.shuffle_rounded, color: tokens.textPrimary),
              title: Text(
                'Shuffle folder',
                style: TextStyle(color: tokens.textPrimary),
              ),
              onTap: () {
                Navigator.pop(ctx);
                if (songs.isEmpty) return;
                final shuffled = List<Song>.of(songs)..shuffle();
                ref.read(vyraAudioHandlerProvider).playQueue(shuffled);
              },
            ),
            ListTile(
              leading: Icon(
                Icons.visibility_off_outlined,
                color: tokens.textPrimary,
              ),
              title: Text(
                'Toggle hide folder',
                style: TextStyle(color: tokens.textPrimary),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                await ref
                    .read(vyraViewPrefsProvider.notifier)
                    .toggleHiddenFolder(widget.folder.path);
                if (mounted) Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final songs = _filteredAndSorted();
    final uniqueCovers = _uniqueArtworkSongs(widget.folder.songs);
    final primarySong = uniqueCovers.firstOrNull;
    final paletteAsync = primarySong != null
        ? ref.watch(
            vyraPaletteProvider(
              ArtworkRequest.fromSong(primarySong, sizePx: 64),
            ),
          )
        : const AsyncValue<ArtworkPalette?>.data(null);
    final seedColor = paletteAsync.value != null
        ? Color(paletteAsync.value!.primaryArgb)
        : null;
    final screenBg = VyraTheme.detailCanvasFromSeed(
      seed: seedColor,
      isDark: isDark,
      fallbackLight: const Color(0xFFF6ECF2),
      fallbackDark: const Color(0xFF131116),
    );
    final accentColor = seedColor ??
        (isDark ? const Color(0xFFE0B4FF) : const Color(0xFF9C3A6B));

    final activeSongId = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.currentSong?.id),
    );
    final isPlaying = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.isPlaying ?? false),
    );
    final totalMinutes =
        (widget.folder.songs.fold<int>(0, (s, t) => s + t.durationMs) / 60000)
            .round();
    final chipBg = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.white.withValues(alpha: 0.78);
    final chipFg = isDark ? Colors.white : const Color(0xFF27272E);

    return VyraStretchyHeroScaffold(
      canvasColor: screenBg,
      heroFraction: 0.45,
      heroAlignment: Alignment.center,
      heroChild: _FolderHeroArtwork(songs: uniqueCovers),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.folder.name,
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
                        _breadcrumbPath(widget.folder.path),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: accentColor,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                VyraPressScale(
                  pressedScale: 0.90,
                  onTap: songs.isEmpty
                      ? null
                      : () => ref
                          .read(vyraAudioHandlerProvider)
                          .playQueue(songs),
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
                const SizedBox(width: 8),
                VyraPressScale(
                  pressedScale: 0.90,
                  onTap: () => _showFolderMoreMenu(songs),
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
              ],
            ),
          ),
        ),

        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Center(
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  PopupMenuButton<_FolderTrackSort>(
                    color: isDark ? const Color(0xFF23222A) : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    onSelected: (opt) => setState(() {
                      if (_sort == opt) {
                        _asc = !_asc;
                      } else {
                        _sort = opt;
                        _asc = true;
                      }
                    }),
                    itemBuilder: (_) => _FolderTrackSort.values
                        .map(
                          (opt) => PopupMenuItem(
                            value: opt,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(opt.label),
                                if (_sort == opt)
                                  Icon(
                                    _asc
                                        ? Icons.arrow_upward_rounded
                                        : Icons.arrow_downward_rounded,
                                    size: 16,
                                  ),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                    child: Container(
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 11),
                      decoration: BoxDecoration(
                        color: chipBg,
                        borderRadius: BorderRadius.circular(50),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.45),
                          width: 0.6,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _asc ? Icons.south_rounded : Icons.north_rounded,
                            size: 13,
                            color: chipFg,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _sort.label,
                            style: TextStyle(
                              color: chipFg,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 15,
                            color: chipFg,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    decoration: BoxDecoration(
                      color: chipBg,
                      borderRadius: BorderRadius.circular(50),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.45),
                        width: 0.6,
                      ),
                    ),
                    child: Center(
                      widthFactor: 1.0,
                      child: Text(
                        '${widget.folder.songs.length} ${widget.folder.songs.length == 1 ? 'SONG' : 'SONGS'}',
                        style: TextStyle(
                          color: chipFg,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          fontFeatures: VyraTheme.tabularFigures,
                        ),
                      ),
                    ),
                  ),
                  Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    decoration: BoxDecoration(
                      color: chipBg,
                      borderRadius: BorderRadius.circular(50),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.45),
                        width: 0.6,
                      ),
                    ),
                    child: Center(
                      widthFactor: 1.0,
                      child: Text(
                        '$totalMinutes MIN',
                        style: TextStyle(
                          color: chipFg,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          fontFeatures: VyraTheme.tabularFigures,
                        ),
                      ),
                    ),
                  ),
                  VyraPressScale(
                    pressedScale: 0.90,
                    onTap: () {
                      setState(() {
                        _searchOpen = !_searchOpen;
                        if (!_searchOpen) {
                          _searchController.clear();
                          _query = '';
                        }
                      });
                    },
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _searchOpen ? tokens.accent : chipBg,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.45),
                          width: 0.6,
                        ),
                      ),
                      child: Icon(
                        _searchOpen ? Icons.close_rounded : Icons.search_rounded,
                        size: 16,
                        color: _searchOpen ? tokens.onAccent : chipFg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        if (_searchOpen)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: chipBg,
                  borderRadius: BorderRadius.circular(50),
                ),
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  onChanged: (v) => setState(() => _query = v),
                  style: TextStyle(color: tokens.textPrimary, fontSize: 14),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: 'Filter songs in ${widget.folder.name}...',
                    hintStyle: TextStyle(
                      color: tokens.textMuted,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ),
            ),
          ),

        SliverList.separated(
          itemCount: songs.length,
          separatorBuilder: (_, _) =>
              const VyraInsetDivider(startIndent: 74, endIndent: 16),
          itemBuilder: (context, index) {
            final song = songs[index];
            return VyraSongRow(
              song: song,
              isActive: activeSongId == song.id,
              isPlaying: activeSongId == song.id && isPlaying,
              fadeColor: screenBg,
              onTap: () => ref
                  .read(vyraAudioHandlerProvider)
                  .playQueue(songs, startIndex: index),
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
}

class _FolderHeroArtwork extends StatelessWidget {
  const _FolderHeroArtwork({required this.songs});

  final List<Song> songs;

  Widget _tile(Song song, int sizePx) => ClipRect(
        child: VyraArtworkImage.fromSong(
          song,
          sizePx: sizePx,
          borderRadius: BorderRadius.zero,
          showBorder: false,
          fit: BoxFit.cover,
          alignment: Alignment.center,
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (songs.isEmpty) {
      return const ColoredBox(color: Color(0xFF2B2436));
    }
    if (songs.length == 1) {
      return _tile(songs.first, 900);
    }

    final s0 = songs[0];
    final s1 = songs[1];
    final s2 = songs.length > 2 ? songs[2] : s1;
    final s3 = songs.length > 3 ? songs[3] : s0;

    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              Expanded(child: _tile(s0, 500)),
              Expanded(child: _tile(s1, 500)),
            ],
          ),
        ),
        Expanded(
          child: Row(
            children: [
              Expanded(child: _tile(s2, 500)),
              Expanded(child: _tile(s3, 500)),
            ],
          ),
        ),
      ],
    );
  }
}
