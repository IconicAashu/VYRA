import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/library_aggregator.dart';
import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/vyra_artist_avatar.dart';
import '../../ui/components/vyra_artwork_image.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/theme/vyra_motion.dart';
import '../../ui/theme/vyra_theme.dart';
import '../artists/artists_screen.dart';
import '../root/pinned_settings_gear.dart';
import '../wrapped/your_year_replayed_screen.dart';
import 'home_detail_screens.dart';
import 'playlist_detail_screen.dart';
import 'vyra_animated_streak_flame.dart';

/// Apple iOS style **4-Section Home Screen** (`PULSE`, `Quick Songs`,
/// `Top Artists`, `Playlists & Mixes`) on flat `#F2F2F7` Light & pure
/// `#000000` AMOLED Dark canvases with Apple Red (`#FF3B30` / `#FF453A`).
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({
    super.key,
    required this.scrollToTopTrigger,
    required this.onScrolledChanged,
    required this.onCompactChanged,
    required this.onOpenAlbum,
    required this.onOpenArtist,
    this.onOpenSongs,
  });

  final int scrollToTopTrigger;
  final ValueChanged<bool> onScrolledChanged;
  final ValueChanged<bool> onCompactChanged;
  final void Function(String albumId) onOpenAlbum;
  final void Function(String artistName) onOpenArtist;
  final VoidCallback? onOpenSongs;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with AutomaticKeepAliveClientMixin {
  final _scrollController = ScrollController();
  final _isScrolledNotifier = ValueNotifier<bool>(false);
  double _lastScrollOffset = 0;
  bool _isScrolled = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final offset = _scrollController.offset;
    final scrolled = offset > 8;
    if (scrolled != _isScrolled) {
      _isScrolled = scrolled;
      _isScrolledNotifier.value = scrolled;
    }
    widget.onScrolledChanged(offset > 24);
    final delta = offset - _lastScrollOffset;
    if (offset > 120 && delta > 8) {
      widget.onCompactChanged(true);
    } else if (delta < -8 || offset < 60) {
      widget.onCompactChanged(false);
    }
    _lastScrollOffset = offset;
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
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
    _isScrolledNotifier.dispose();
    super.dispose();
  }

  void _openSoundprint() {
    Navigator.push(
      context,
      vyraPushRoute<void>(const YourYearReplayedScreen()),
    );
  }

  void _openArtistsDirectory() {
    Navigator.push(
      context,
      vyraPushRoute<void>(
        ArtistsScreen(
          scrollToTopTrigger: 0,
          onScrolledChanged: (_) {},
          onCompactChanged: (_) {},
          onOpenArtist: widget.onOpenArtist,
        ),
      ),
    );
  }

  void _openFavorites() {
    Navigator.push(
      context,
      vyraPushRoute<void>(
        QuickAccessDetailScreen(
          title: 'Favorites',
          isFavorites: true,
          songsOverride: null,
          onOpenAlbum: widget.onOpenAlbum,
          onOpenArtist: widget.onOpenArtist,
        ),
      ),
    );
  }

  void _openPlaylist(String playlistId) {
    Navigator.push(
      context,
      vyraPushRoute<void>(
        PlaylistDetailScreen(
          playlistId: playlistId,
          onOpenAlbum: widget.onOpenAlbum,
          onOpenArtist: widget.onOpenArtist,
        ),
      ),
    );
  }

  Future<void> _showCreatePlaylistDialog() async {
    final controller = TextEditingController();
    final tokens = VyraTheme.of(context);
    final createdName = await showDialog<String>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.isDark ? const Color(0xFF0C0C10) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('New Playlist'),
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
            child: const Text('Create'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (createdName != null && createdName.isNotEmpty) {
      await ref.read(playlistsProvider.notifier).createPlaylist(
            title: createdName,
          );
    }
  }

  Future<void> _showDailyGoalSheet(int currentMinutes) async {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    const presets = [15, 30, 45, 60, 90, 120];
    var draft = currentMinutes.clamp(15, 180);

    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final sheetBg = isDark ? const Color(0xFF0C0C10) : Colors.white;
          final coral =
              isDark ? const Color(0xFFFF5C6C) : const Color(0xFFE04B5A);
          return Container(
            margin: EdgeInsets.fromLTRB(12, 0, 12, bottomPad + 14),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            decoration: BoxDecoration(
              color: sheetBg,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.50 : 0.14),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: tokens.textDisabled,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Daily Listening Goal',
                          style: TextStyle(
                            color: tokens.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                      Text(
                        '${draft}m / day',
                        style: TextStyle(
                          color: coral,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          fontFeatures: VyraTheme.tabularFigures,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final p in presets)
                        GestureDetector(
                          onTap: () => setSheetState(() => draft = p),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: draft == p
                                  ? tokens.accent
                                  : (isDark
                                      ? const Color(0xFF141419)
                                      : const Color(0xFFEAE9E4)),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${p}m',
                              style: TextStyle(
                                color: draft == p
                                    ? tokens.onAccent
                                    : tokens.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                fontFeatures: VyraTheme.tabularFigures,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SliderTheme(
                    data: SliderTheme.of(ctx).copyWith(
                      activeTrackColor: coral,
                      thumbColor: coral,
                      inactiveTrackColor: isDark
                          ? const Color(0xFF141419)
                          : const Color(0xFFEAE9E4),
                    ),
                    child: Slider(
                      value: draft.toDouble(),
                      min: 10,
                      max: 180,
                      divisions: 34,
                      onChanged: (v) =>
                          setSheetState(() => draft = (v / 5).round() * 5),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: tokens.accent,
                        foregroundColor: tokens.onAccent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      onPressed: () async {
                        final cur = ref.read(vyraSettingsProvider);
                        await ref
                            .read(vyraSettingsProvider.notifier)
                            .update(cur.copyWith(dailyGoalMinutes: draft));
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: const Text(
                        'Save Goal',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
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
    );
  }

  List<Song> _buildQuickSongs(AggregatedLibrary aggregated) {
    final out = <Song>[];
    final seen = <String>{};
    for (final s in aggregated.mostPlayed) {
      if (seen.add(s.id)) out.add(s);
      if (out.length >= 9) return out;
    }
    for (final s in aggregated.recentlyAdded) {
      if (seen.add(s.id)) out.add(s);
      if (out.length >= 9) return out;
    }
    for (final s in aggregated.songs) {
      if (seen.add(s.id)) out.add(s);
      if (out.length >= 9) return out;
    }
    return out;
  }

  List<ArtistListEntry> _buildTopArtists(AggregatedLibrary aggregated) {
    final sorted = List<ArtistListEntry>.of(aggregated.artists)
      ..sort((a, b) {
        final p = b.totalPlays.compareTo(a.totalPlays);
        if (p != 0) return p;
        final c = b.songCount.compareTo(a.songCount);
        if (c != 0) return c;
        return a.summary.name.toLowerCase().compareTo(
              b.summary.name.toLowerCase(),
            );
      });
    return sorted.take(9).toList(growable: false);
  }

  // `_cardDecoration` kept unused? Removed in favor of `_GlassCardShell`.

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final aggregated = ref.watch(aggregatedLibraryProvider);
    final pulseAsync = ref.watch(pulseSnapshotProvider(PulseRange.week));
    final playlists = ref.watch(playlistsProvider);
    final dailyGoalMin = ref.watch(
      vyraSettingsProvider.select((s) => s.dailyGoalMinutes),
    );
    final bestStreak = ref.watch(
      vyraSettingsProvider.select((s) => s.bestStreakDays),
    );
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;

    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    final canvas = isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7);
    final cardSurface =
        isDark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);
    final appleRed =
        isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
    final redTint =
        isDark ? const Color(0x24FF453A) : const Color(0x16FF3B30);
    final hairline =
        isDark ? const Color(0xFF2C2C2E) : const Color(0xFFC6C6C8);
    final trackColor =
        isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA);
    final tonalBg =
        isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA);
    final textPrimary =
        isDark ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
    final textSecondary =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73);
    final textMuted =
        isDark ? const Color(0xFF636366) : const Color(0xFF8E8E93);

    final pulse = pulseAsync.value ??
        PulseAnalyticsCalculator.buildSnapshot(
          range: PulseRange.week,
          dailyStats: const [],
          songDailyStats: const [],
          hourlyListenedMs: const [],
          sessionTimestampsMs: const [],
          librarySongs: aggregated.songs,
          dailyGoalMinutes: dailyGoalMin,
          persistedBestStreakDays: bestStreak,
        );

    final quickSongs = _buildQuickSongs(aggregated);
    final topArtists = _buildTopArtists(aggregated);

    return ColoredBox(
      color: canvas,
      child: Stack(
        children: [
          CustomScrollView(
            controller: _scrollController,
            scrollCacheExtent: const ScrollCacheExtent.pixels(550),
            physics: vyraScrollPhysics,
            slivers: [
              // Scrollable VYRA wordmark cleanly below the pinned Settings gear lane
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    topPad + VyraTabLayout.tabHeaderTopOffset,
                    16,
                    14,
                  ),
                  child: SizedBox(
                    height: 38,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'VYRA',
                        style: TextStyle(
                          color: textPrimary,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          height: 1.0,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // 1. Flat Apple iOS PULSE card + 3 open card-free sections with 0.5px hairlines
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Container(
                        key: const ValueKey('home_pulse_ios_card'),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: isDark
                              ? null
                              : const [
                                  BoxShadow(
                                    color: Color(0x1F000000),
                                    blurRadius: 18,
                                    offset: Offset(0, 6),
                                  ),
                                ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: Stack(
                            children: [
                              // Scenic twilight comet sky backdrop (zero baked-in text)
                              Positioned.fill(
                                child: RepaintBoundary(
                                  child: Image.asset(
                                    'assets/images/pulse_comet_sky.jpg',
                                    key: const ValueKey('pulse_comet_sky_bg'),
                                    fit: BoxFit.cover,
                                    alignment: Alignment.center,
                                    cacheWidth: 960,
                                    filterQuality: FilterQuality.medium,
                                    gaplessPlayback: true,
                                  ),
                                ),
                              ),
                              // Subtle bottom readability scrim preserving twilight glow
                              const Positioned.fill(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      stops: [0.0, 0.48, 1.0],
                                      colors: [
                                        Color(0x1E080A14),
                                        Color(0x4A090B14),
                                        Color(0xAD0A0C12),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              // Foreground Apple iOS layout
                              _PulseEditorialCard(
                                key: const ValueKey('home_card_pulse_activity'),
                                pulse: pulse,
                                isDark: isDark,
                                redTint: redTint,
                                trackColor: trackColor,
                                hairline: hairline,
                                textPrimary: textPrimary,
                                textSecondary: textSecondary,
                                textMuted: textMuted,
                                appleRed: appleRed,
                                onOpenSoundprint: () {
                                  bridge.triggerHaptic(
                                    type: 'click',
                                    enabled: haptics,
                                  );
                                  _openSoundprint();
                                },
                                onEditGoal: () {
                                  bridge.triggerHaptic(
                                    type: 'click',
                                    enabled: haptics,
                                  );
                                  _showDailyGoalSheet(pulse.dailyGoalMinutes);
                                },
                              ),
                              // Crisp specular inner rim
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(22),
                                      border: Border.all(
                                        color: const Color(0x28FFFFFF),
                                        width: 0.7,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    _IosHomeDivider(
                      key: const ValueKey('home_divider_after_pulse'),
                      color: hairline,
                    ),

                    // Section 2 (Open Canvas): Quick Songs ›
                    if (quickSongs.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: _QuickSongsCard(
                          key: const ValueKey('home_card_quick_songs'),
                          songs: quickSongs,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                          appleRed: appleRed,
                          onOpenAll: () {
                            bridge.triggerHaptic(
                              type: 'click',
                              enabled: haptics,
                            );
                            widget.onOpenSongs?.call();
                          },
                          onTapSong: (index) {
                            final song = quickSongs[index];
                            bridge.triggerHaptic(
                              type: 'click',
                              enabled: haptics,
                            );
                            final audio = ref.read(vyraAudioHandlerProvider);
                            final snap =
                                ref.read(playbackSnapshotProvider).value;
                            if (snap?.currentSong?.id == song.id &&
                                (snap?.isPlaying ?? false)) {
                              audio.pause();
                            } else if (snap?.currentSong?.id == song.id) {
                              audio.play();
                            } else {
                              audio.playQueue(quickSongs, startIndex: index);
                            }
                          },
                        ),
                      ),

                    _IosHomeDivider(
                      key: const ValueKey('home_divider_after_quick_songs'),
                      color: hairline,
                    ),

                    // Section 3 (Open Canvas): Top Artists ›
                    if (topArtists.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: _TopArtistsCard(
                          key: const ValueKey('home_card_top_artists'),
                          artists: topArtists,
                          isDark: isDark,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                          appleRed: appleRed,
                          ringColor: hairline,
                          badgeBg: cardSurface,
                          onOpenAll: () {
                            bridge.triggerHaptic(
                              type: 'click',
                              enabled: haptics,
                            );
                            _openArtistsDirectory();
                          },
                          onTapArtist: (name) {
                            bridge.triggerHaptic(
                              type: 'click',
                              enabled: haptics,
                            );
                            widget.onOpenArtist(name);
                          },
                        ),
                      ),

                    _IosHomeDivider(
                      key: const ValueKey('home_divider_after_top_artists'),
                      color: hairline,
                    ),

                    // Section 4 (Open Canvas): Playlists & Mixes
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _PlaylistsMixesCard(
                        key: const ValueKey('home_card_playlists_mixes'),
                        playlists: playlists,
                        isDark: isDark,
                        appleRed: appleRed,
                        redTint: redTint,
                        hairline: hairline,
                        tonalBg: tonalBg,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                        textMuted: textMuted,
                        onOpenPlaylist: (id) {
                          bridge.triggerHaptic(
                            type: 'click',
                            enabled: haptics,
                          );
                          _openPlaylist(id);
                        },
                        onOpenFavorites: () {
                          bridge.triggerHaptic(
                            type: 'click',
                            enabled: haptics,
                          );
                          _openFavorites();
                        },
                        onCreatePlaylist: () {
                          bridge.triggerHaptic(
                            type: 'click',
                            enabled: haptics,
                          );
                          _showCreatePlaylistDialog();
                        },
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                      child: Container(
                        key: const ValueKey('home_divider_after_playlists'),
                        height: 0.5,
                        color: hairline,
                      ),
                    ),
                  ],
                ),
              ),

              SliverToBoxAdapter(
                child: SizedBox(
                  height: bottomPad + VyraTabLayout.scrollBottomClearance,
                ),
              ),
            ],
          ),

          // Slim bottom-edge transparent-to-canvas fade gradient clearing merged dock
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: bottomPad + VyraTabLayout.bottomFadeHeight,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      canvas.withValues(alpha: 0.0),
                      canvas.withValues(alpha: 0.85),
                      canvas,
                    ],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),
          ),

          // Soft top status-bar scrim fading in past 8px so scrolling text stays tidy
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: topPad + 28,
            child: IgnorePointer(
              child: ValueListenableBuilder<bool>(
                valueListenable: _isScrolledNotifier,
                builder: (_, scrolled, child) => AnimatedOpacity(
                  opacity: scrolled ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 180),
                  child: child,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        canvas.withValues(alpha: 0.88),
                        canvas.withValues(alpha: 0.0),
                      ],
                    ),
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

class _IosHomeDivider extends StatelessWidget {
  const _IosHomeDivider({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Container(height: 0.5, color: color),
    );
  }
}

// -----------------------------------------------------------------------------
// BOX 1: Flat Apple iOS PULSE Card
// -----------------------------------------------------------------------------

class _PulseEditorialCard extends StatelessWidget {
  const _PulseEditorialCard({
    super.key,
    required this.pulse,
    required this.isDark,
    required this.redTint,
    required this.trackColor,
    required this.hairline,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.appleRed,
    required this.onOpenSoundprint,
    required this.onEditGoal,
  });

  final PulseSnapshot pulse;
  final bool isDark;
  final Color redTint;
  final Color trackColor;
  final Color hairline;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color appleRed;
  final VoidCallback onOpenSoundprint;
  final VoidCallback onEditGoal;

  @override
  Widget build(BuildContext context) {
    final todayMin = pulse.todayListenedMs ~/ 60000;
    final goalMin = math.max(5, pulse.dailyGoalMinutes);
    final goalRatio = (todayMin / goalMin).clamp(0.0, 1.0);
    final trackCount =
        pulse.totalPlays > 0 ? pulse.totalPlays : pulse.rangePlays;
    const accentRed = Color(0xFFFF453A);
    const whiteMuted = Color(0xB8FFFFFF);
    const whiteSub = Color(0xD9FFFFFF);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Top Header Row: glowing Apple-red live dot + PULSE | frosted Soundprint 2026 ›
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: accentRed,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x99FF453A),
                      blurRadius: 6,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'PULSE',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    shadows: [
                      Shadow(
                        color: Color(0x55000000),
                        blurRadius: 6,
                        offset: Offset(0, 1),
                      ),
                    ],
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              VyraPressScale(
                pressedScale: 0.94,
                onTap: onOpenSoundprint,
                child: Container(
                  key: const ValueKey('home_soundprint_pill'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x26FFFFFF),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: const Color(0x38FFFFFF),
                      width: 0.6,
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Soundprint 2026',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.none,
                        ),
                      ),
                      SizedBox(width: 2),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 14,
                        color: Colors.white,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // 2. Middle Split Row: Today + / goal + progress bar | Frosted Streak Badge
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: GestureDetector(
                  key: const ValueKey('pulse_goal_tap_area'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onEditGoal,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              PulseAnalyticsCalculator.formatShortDuration(
                                pulse.todayListenedMs,
                              ),
                              maxLines: 1,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 34,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -1.0,
                                height: 1.0,
                                fontFeatures: VyraTheme.tabularFigures,
                                shadows: [
                                  Shadow(
                                    color: Color(0x50000000),
                                    blurRadius: 8,
                                    offset: Offset(0, 1),
                                  ),
                                ],
                                decoration: TextDecoration.none,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              '/ ${goalMin}m goal',
                              maxLines: 1,
                              style: const TextStyle(
                                color: whiteMuted,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                fontFeatures: VyraTheme.tabularFigures,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'LISTENED TODAY',
                        maxLines: 1,
                        style: TextStyle(
                          color: whiteMuted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.0,
                          decoration: TextDecoration.none,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          key: const ValueKey('pulse_goal_progress_bar'),
                          height: 4.5,
                          width: double.infinity,
                          color: const Color(0x2EFFFFFF),
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: goalRatio,
                            child: Container(
                              decoration: const BoxDecoration(
                                color: accentRed,
                                boxShadow: [
                                  BoxShadow(
                                    color: Color(0x99FF453A),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),
              // Compact frosted translucent rounded-square streak badge
              Container(
                key: const ValueKey('pulse_streak_squircle'),
                padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: const Color(0x26FFFFFF),
                  border: Border.all(
                    color: const Color(0x36FFFFFF),
                    width: 0.6,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    VyraAnimatedStreakFlame(
                      key: const ValueKey('home_streak_flame'),
                      streakDays: pulse.currentStreakDays,
                      width: 32,
                      height: 36,
                      textSize: 12,
                      isDark: true,
                      showLabel: false,
                    ),
                    const SizedBox(width: 6),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${pulse.currentStreakDays}d',
                          maxLines: 1,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            height: 1.0,
                            fontFeatures: VyraTheme.tabularFigures,
                            decoration: TextDecoration.none,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'STREAK',
                          maxLines: 1,
                          style: TextStyle(
                            color: Color(0xCCFFFFFF),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // 3. 7-Day Connected Dot-and-Line Timeline
          Column(
            key: const ValueKey('pulse_week_bar_strip'),
            children: [
              SizedBox(
                height: 22,
                width: double.infinity,
                child: CustomPaint(
                  key: const ValueKey('pulse_connected_timeline'),
                  painter: _PulseConnectedTimelinePainter(
                    bars: pulse.bars,
                    accentColor: accentRed,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  for (var i = 0; i < pulse.bars.length; i++)
                    Expanded(
                      child: Text(
                        pulse.bars[i].label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: TextStyle(
                          color: pulse.bars[i].isCurrent
                              ? const Color(0xFFFF6961)
                              : const Color(0xA6FFFFFF),
                          fontSize: 11,
                          fontWeight: pulse.bars[i].isCurrent
                              ? FontWeight.w700
                              : FontWeight.w600,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 13),
          Container(height: 0.5, color: const Color(0x28FFFFFF)),
          const SizedBox(height: 10),

          // 4. Bottom inline real-data summary (`X plays · Y total`)
          Text(
            '$trackCount ${trackCount == 1 ? 'play' : 'plays'} · ${PulseAnalyticsCalculator.formatShortDuration(pulse.totalListenedMs)} total',
            key: const ValueKey('pulse_bottom_summary'),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: whiteSub,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              fontFeatures: VyraTheme.tabularFigures,
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    );
  }
}

class _PulseConnectedTimelinePainter extends CustomPainter {
  const _PulseConnectedTimelinePainter({
    required this.bars,
    required this.accentColor,
  });

  final List<PulseBarDatum> bars;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (bars.isEmpty) return;
    final n = bars.length;
    final cy = size.height * 0.5;
    final step = size.width / n;
    final xs = List<double>.generate(n, (i) => step * (i + 0.5));

    // Base subtle horizontal track across all 7 days
    final trackPaint = Paint()
      ..color = const Color(0x2EFFFFFF)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(xs.first, cy), Offset(xs.last, cy), trackPaint);

    // Solid Apple-red connecting segments between consecutive active days
    final activeLinePaint = Paint()
      ..color = accentColor
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < n - 1; i++) {
      if (bars[i].listenedMs > 0 && bars[i + 1].listenedMs > 0) {
        canvas.drawLine(
          Offset(xs[i], cy),
          Offset(xs[i + 1], cy),
          activeLinePaint,
        );
      }
    }

    // 7 Circular day nodes
    final inactivePaint = Paint()..color = const Color(0xB8FFFFFF);
    final activePaint = Paint()..color = accentColor;
    final glowPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.34)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5);

    for (var i = 0; i < n; i++) {
      final center = Offset(xs[i], cy);
      final isActive = bars[i].listenedMs > 0;
      final isToday = bars[i].isCurrent;
      if (isActive && isToday) {
        canvas.drawCircle(center, 7.5, glowPaint);
        canvas.drawCircle(center, 5.5, activePaint);
        canvas.drawCircle(
          center,
          5.5,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );
      } else if (isActive) {
        canvas.drawCircle(center, 5.5, glowPaint);
        canvas.drawCircle(center, 4.5, activePaint);
      } else if (isToday) {
        canvas.drawCircle(center, 4.0, inactivePaint);
      } else {
        canvas.drawCircle(center, 3.0, inactivePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PulseConnectedTimelinePainter oldDelegate) {
    if (oldDelegate.accentColor != accentColor) return true;
    if (oldDelegate.bars.length != bars.length) return true;
    for (var i = 0; i < bars.length; i++) {
      if (oldDelegate.bars[i].listenedMs != bars[i].listenedMs ||
          oldDelegate.bars[i].isCurrent != bars[i].isCurrent) {
        return true;
      }
    }
    return false;
  }
}

// -----------------------------------------------------------------------------
// Section 2: Quick Songs › (3×3 artwork-only square grid with overlay badge)
// -----------------------------------------------------------------------------

class _QuickSongsCard extends StatelessWidget {
  const _QuickSongsCard({
    super.key,
    required this.songs,
    required this.textPrimary,
    required this.textSecondary,
    required this.appleRed,
    required this.onOpenAll,
    required this.onTapSong,
  });

  final List<Song> songs;
  final Color textPrimary;
  final Color textSecondary;
  final Color appleRed;
  final VoidCallback onOpenAll;
  final ValueChanged<int> onTapSong;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          key: const ValueKey('home_quick_songs_header'),
          behavior: HitTestBehavior.opaque,
          onTap: onOpenAll,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                'Quick Songs',
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.35,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: appleRed,
              ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Tap cover artwork to play instantly',
          style: TextStyle(
            color: textSecondary,
            fontSize: 12.5,
            decoration: TextDecoration.none,
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (_, constraints) {
            final tileSize = (constraints.maxWidth - 20) / 3;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (var i = 0; i < songs.length; i++)
                  SizedBox(
                    width: tileSize,
                    height: tileSize,
                    child: VyraPressScale(
                      pressedScale: 0.94,
                      onTap: () => onTapSong(i),
                      child: Stack(
                        key: ValueKey('quick_song_tile_$i'),
                        fit: StackFit.expand,
                        children: [
                          VyraArtworkImage.fromSong(
                            songs[i],
                            sizePx: 200,
                            width: tileSize,
                            height: tileSize,
                            borderRadius: BorderRadius.circular(11),
                            showBorder: false,
                            fit: BoxFit.cover,
                            alignment: Alignment.center,
                          ),
                          Positioned(
                            right: 6,
                            bottom: 6,
                            child: _QuickSongPlayBadge(
                              songId: songs[i].id,
                              appleRed: appleRed,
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

/// Narrow `ConsumerWidget` so play/pause/skip only repaints affected `24×24`
/// tile badges — never the entire `Quick Songs` grid or `HomeScreen`.
class _QuickSongPlayBadge extends ConsumerWidget {
  const _QuickSongPlayBadge({
    required this.songId,
    required this.appleRed,
  });

  final String songId;
  final Color appleRed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isActivePlaying = ref.watch(
      playbackSnapshotProvider.select(
        (s) =>
            s.value?.currentSong?.id == songId && (s.value?.isPlaying ?? false),
      ),
    );
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isActivePlaying ? appleRed : const Color(0xB8000000),
      ),
      child: Icon(
        isActivePlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
        size: 14,
        color: Colors.white,
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Section 3: Top Artists › (3×3 circular grid with #1–#9 rank pill badges)
// -----------------------------------------------------------------------------

class _TopArtistsCard extends StatelessWidget {
  const _TopArtistsCard({
    super.key,
    required this.artists,
    required this.isDark,
    required this.textPrimary,
    required this.textSecondary,
    required this.appleRed,
    required this.ringColor,
    required this.badgeBg,
    required this.onOpenAll,
    required this.onTapArtist,
  });

  final List<ArtistListEntry> artists;
  final bool isDark;
  final Color textPrimary;
  final Color textSecondary;
  final Color appleRed;
  final Color ringColor;
  final Color badgeBg;
  final VoidCallback onOpenAll;
  final ValueChanged<String> onTapArtist;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          key: const ValueKey('home_top_artists_header'),
          behavior: HitTestBehavior.opaque,
          onTap: onOpenAll,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                'Top Artists',
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.35,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: appleRed,
              ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Your most listened creators',
          style: TextStyle(
            color: textSecondary,
            fontSize: 12.5,
            decoration: TextDecoration.none,
          ),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (_, constraints) {
            final cellW = (constraints.maxWidth - 20) / 3;
            final avatarSize = (cellW - 8).clamp(56.0, 92.0);
            return Wrap(
              spacing: 10,
              runSpacing: 14,
              children: [
                for (var i = 0; i < artists.length; i++)
                  SizedBox(
                    width: cellW,
                    child: VyraPressScale(
                      pressedScale: 0.94,
                      onTap: () => onTapArtist(artists[i].summary.name),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: avatarSize,
                            height: avatarSize + 7,
                            child: Stack(
                              alignment: Alignment.topCenter,
                              children: [
                                Container(
                                  width: avatarSize,
                                  height: avatarSize,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: ringColor,
                                      width: 0.5,
                                    ),
                                  ),
                                  child: ClipOval(
                                    child: VyraArtistAvatar(
                                      size: avatarSize - 1,
                                      albumId:
                                          artists[i].representativeAlbumId,
                                      contentUri:
                                          artists[i].representativeContentUri,
                                      filePath:
                                          artists[i].representativeFilePath,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  bottom: 0,
                                  child: Container(
                                    key: ValueKey('top_artist_rank_${i + 1}'),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: badgeBg,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: ringColor,
                                        width: 0.5,
                                      ),
                                    ),
                                    child: Text(
                                      '#${i + 1}',
                                      style: TextStyle(
                                        color: textPrimary,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        height: 1.1,
                                        fontFeatures: VyraTheme.tabularFigures,
                                        decoration: TextDecoration.none,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            artists[i].summary.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              decoration: TextDecoration.none,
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

// -----------------------------------------------------------------------------
// Section 4: Playlists & Mixes (3-col row/grid: Playlists + Favorites + Create)
// -----------------------------------------------------------------------------

class _PlaylistsMixesCard extends StatelessWidget {
  const _PlaylistsMixesCard({
    super.key,
    required this.playlists,
    required this.isDark,
    required this.appleRed,
    required this.redTint,
    required this.hairline,
    required this.tonalBg,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.onOpenPlaylist,
    required this.onOpenFavorites,
    required this.onCreatePlaylist,
  });

  final List<Playlist> playlists;
  final bool isDark;
  final Color appleRed;
  final Color redTint;
  final Color hairline;
  final Color tonalBg;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final ValueChanged<String> onOpenPlaylist;
  final VoidCallback onOpenFavorites;
  final VoidCallback onCreatePlaylist;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Playlists & Mixes',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.35,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
            const SizedBox(width: 8),
            VyraPressScale(
              pressedScale: 0.94,
              onTap: onCreatePlaylist,
              child: Container(
                key: const ValueKey('home_playlists_new_btn'),
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 11),
                decoration: BoxDecoration(
                  color: redTint,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, size: 15, color: appleRed),
                    const SizedBox(width: 2),
                    Text(
                      'New',
                      style: TextStyle(
                        color: appleRed,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (_, constraints) {
            final tileSize = (constraints.maxWidth - 20) / 3;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final pl in playlists)
                  SizedBox(
                    width: tileSize,
                    height: tileSize,
                    child: _PlaylistSquareTile(
                      playlist: pl,
                      isDark: isDark,
                      tonalBg: tonalBg,
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                      onTap: () => onOpenPlaylist(pl.id),
                    ),
                  ),
                // Refined Apple-red / deep-rose Favorites tile
                SizedBox(
                  width: tileSize,
                  height: tileSize,
                  child: VyraPressScale(
                    pressedScale: 0.95,
                    onTap: onOpenFavorites,
                    child: Container(
                      key: const ValueKey('home_mix_favorites'),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(13),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isDark
                              ? const [Color(0xFF5C1E26), Color(0xFF2B0E12)]
                              : const [Color(0xFFFF453A), Color(0xFFC82822)],
                        ),
                      ),
                      padding: const EdgeInsets.all(10),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Center(
                              child: Icon(
                                Icons.favorite_rounded,
                                size: 28,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          Text(
                            'Favorites',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                // Crisp + Create Playlist tile with subtle 1px border
                SizedBox(
                  width: tileSize,
                  height: tileSize,
                  child: VyraPressScale(
                    pressedScale: 0.95,
                    onTap: onCreatePlaylist,
                    child: Container(
                      key: const ValueKey('home_pl_create_slot'),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(13),
                        color: isDark
                            ? const Color(0xFF1C1C1E)
                            : const Color(0xFFFFFFFF),
                        border: Border.all(
                          color: hairline,
                          width: 1.0,
                        ),
                      ),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.add_rounded,
                                size: 22,
                                color: appleRed,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Create\nPlaylist',
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                style: TextStyle(
                                  color: textSecondary,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  height: 1.15,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        Text(
          'Quick access to your curated collections',
          style: TextStyle(
            color: textMuted,
            fontSize: 12,
            decoration: TextDecoration.none,
          ),
        ),
      ],
    );
  }
}

class _PlaylistSquareTile extends StatelessWidget {
  const _PlaylistSquareTile({
    required this.playlist,
    required this.isDark,
    required this.tonalBg,
    required this.textPrimary,
    required this.textMuted,
    required this.onTap,
  });

  final Playlist playlist;
  final bool isDark;
  final Color tonalBg;
  final Color textPrimary;
  final Color textMuted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final customPath = playlist.customCoverPath;
    final hasCustom = customPath != null &&
        customPath.isNotEmpty &&
        File(customPath).existsSync();
    final artSong = playlist.songs.where((s) =>
        s.albumId.isNotEmpty ||
        s.contentUri.isNotEmpty ||
        s.filePath.isNotEmpty).firstOrNull;
    final hasArt = hasCustom || artSong != null;

    return VyraPressScale(
      pressedScale: 0.95,
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasCustom)
              Image.file(
                File(customPath),
                fit: BoxFit.cover,
                gaplessPlayback: true,
                cacheWidth: 260,
              )
            else if (artSong != null)
              VyraArtworkImage.fromSong(
                artSong,
                sizePx: 260,
                borderRadius: BorderRadius.zero,
                showBorder: false,
                fit: BoxFit.cover,
                alignment: Alignment.center,
              )
            else
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? const [Color(0xFF2B2B37), Color(0xFF1D1D26)]
                        : const [Color(0xFFECEAE5), Color(0xFFDCD9D2)],
                  ),
                ),
                child: Align(
                  alignment: const Alignment(0, -0.25),
                  child: Icon(
                    Icons.album_outlined,
                    size: 28,
                    color: (isDark ? Colors.white : const Color(0xFF141416))
                        .withValues(alpha: 0.42),
                  ),
                ),
              ),
            if (hasArt)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Color(0xBF0A0A0E),
                    ],
                    stops: [0.35, 1.0],
                  ),
                ),
              ),
            Positioned(
              left: 9,
              right: 8,
              bottom: 8,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    playlist.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: hasArt ? Colors.white : textPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  Text(
                    '${playlist.songs.length} ${playlist.songs.length == 1 ? 'song' : 'songs'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: hasArt
                          ? Colors.white.withValues(alpha: 0.78)
                          : textMuted,
                      fontSize: 9.8,
                      fontFeatures: VyraTheme.tabularFigures,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Zero-lag layered specular frosted glass card (`24px` radius).
/// Uses pure GPU-cheap composited gradients + diagonal sheen + gradient
/// specular rim border (`CustomPaint`) — NO heavy `BackdropFilter` per card!
class VyraFastGlassCard extends StatelessWidget {
  const VyraFastGlassCard({
    super.key,
    required this.isDark,
    required this.child,
  });

  final bool isDark;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(24);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: isDark
                ? const Color(0x36000000)
                : const Color(0x0E141416),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: CustomPaint(
          foregroundPainter: _GradientSpecularBorderPainter(
            radius: 24,
            isDark: isDark,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? const [
                        Color(0x7A16171F),
                        Color(0x5C0C0D12),
                        Color(0x4A08090C),
                      ]
                    : const [
                        Color(0xB8FFFFFF),
                        Color(0x88FFFFFF),
                        Color(0x6EFFFFFF),
                      ],
                stops: const [0.0, 0.52, 1.0],
              ),
            ),
            child: Stack(
              children: [
                // Subtle diagonal specular corner sheen
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: const Alignment(0.15, 0.45),
                          colors: isDark
                              ? const [Color(0x16FFFFFF), Color(0x00FFFFFF)]
                              : const [Color(0x4DFFFFFF), Color(0x00FFFFFF)],
                        ),
                      ),
                    ),
                  ),
                ),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GradientSpecularBorderPainter extends CustomPainter {
  const _GradientSpecularBorderPainter({
    required this.radius,
    required this.isDark,
  });

  final double radius;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    ).deflate(0.5);
    final rect = Offset.zero & size;

    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0x4DFFFFFF), Color(0x1EFFFFFF), Color(0x12FFFFFF)]
              : const [Color(0xE6FFFFFF), Color(0x88FFFFFF), Color(0x4DFFFFFF)],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant _GradientSpecularBorderPainter old) =>
      old.radius != radius || old.isDark != isDark;
}
