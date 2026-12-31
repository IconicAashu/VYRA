import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db/vyra_database.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/song_options_sheet.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/components/vyra_song_row.dart';
import '../../ui/theme/vyra_theme.dart';
import '../root/pinned_settings_gear.dart';

/// Dedicated chronological listening history screen pushed from Library tab.
///
/// Mirrors the **Apple Music / iOS `Songs` list** 1:1 via `VyraSongRow` +
/// `SliverFixedExtentList(itemExtent: 62.0)`:
/// - `46×46` (`9px` radius) cover artwork, `TextOverflow.ellipsis` (no edge fade)
/// - Crisp bold title (`w600`, `#000000`/`#FFFFFF`) + muted artist (`w400`, `#6E6E73`/`#8E8E93`)
/// - Right-aligned muted `tabular-nums` relative timestamp beside horizontal `⋯`
/// - `0.5px` left-indented hairline dividers hidden after last & around active row
/// - Subtle Apple-red active highlight + animated `RepaintBoundary` 3-bar equalizer
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({
    super.key,
    required this.onOpenAlbum,
    required this.onOpenArtist,
  });

  final void Function(String albumId) onOpenAlbum;
  final void Function(String artistName) onOpenArtist;

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final _scrollController = ScrollController();
  final _isScrolledNotifier = ValueNotifier<bool>(false);
  bool _isScrolled = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final scrolled = _scrollController.offset > 12;
    if (scrolled != _isScrolled) {
      _isScrolled = scrolled;
      _isScrolledNotifier.value = scrolled;
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _isScrolledNotifier.dispose();
    super.dispose();
  }

  static String _formatHistoryTime(int playedAtMs, DateTime now) {
    if (playedAtMs <= 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(playedAtMs);
    final diff = now.difference(dt);
    if (diff.inSeconds >= 0 && diff.inSeconds < 60) {
      return 'Just now';
    }
    if (diff.inMinutes >= 1 && diff.inMinutes < 60) {
      return '${diff.inMinutes}m ago';
    }
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$minute $period';
  }

  static ({
    List<ListeningHistoryEntry> today,
    List<ListeningHistoryEntry> yesterday,
    List<ListeningHistoryEntry> earlier,
  }) _groupEntries(List<ListeningHistoryEntry> entries, DateTime now) {
    final todayStart = DateTime(now.year, now.month, now.day);
    final yesterdayStart = todayStart.subtract(const Duration(days: 1));
    final today = <ListeningHistoryEntry>[];
    final yesterday = <ListeningHistoryEntry>[];
    final earlier = <ListeningHistoryEntry>[];

    for (final entry in entries) {
      final dt = DateTime.fromMillisecondsSinceEpoch(entry.playedAtMs);
      if (!dt.isBefore(todayStart)) {
        today.add(entry);
      } else if (!dt.isBefore(yesterdayStart)) {
        yesterday.add(entry);
      } else {
        earlier.add(entry);
      }
    }
    return (today: today, yesterday: yesterday, earlier: earlier);
  }

  Future<void> _confirmClearHistory(BuildContext context) async {
    final tokens = VyraTheme.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.isDark ? const Color(0xFF1C1C1E) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Clear listening history?'),
        content: const Text(
          'This removes your chronological timeline. Your listening stats and 2026 Wrapped stay intact.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref.read(vyraDatabaseProvider).clearListeningHistory();
    ref.read(listeningStatsVersionProvider.notifier).bump();
    if (!mounted) return;
    ref.read(vyraToastProvider.notifier).show('Listening history cleared');
  }

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final historyAsync = ref.watch(listeningHistoryProvider);
    final activeSongId = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.currentSong?.id),
    );
    final isPlaying = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.isPlaying ?? false),
    );
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    final canvasBg = isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7);
    final primaryInk =
        isDark ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
    final secondaryInk =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73);
    final hairline =
        isDark ? const Color(0xFF2C2C2E) : const Color(0xFFC6C6C8);
    final appleRed =
        isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
    final activeTint =
        isDark ? const Color(0x1FFF453A) : const Color(0x12FF3B30);

    ref.listen<int>(subScreenScrollTopProvider, (prev, next) {
      if (prev != next && _scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }
    });

    final entries = historyAsync.value ?? const <ListeningHistoryEntry>[];
    final queue = entries.map((e) => e.song).toList(growable: false);
    final now = DateTime.now();
    final grouped = _groupEntries(entries, now);

    List<Widget> buildGroup(
      String label,
      List<ListeningHistoryEntry> items,
      int baseIndex,
    ) {
      if (items.isEmpty) return const [];
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
            child: Text(
              label,
              style: TextStyle(
                color: secondaryInk,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ),
        SliverFixedExtentList(
          itemExtent: 62.0,
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final entry = items[index];
              final song = entry.song;
              final isLast = index == items.length - 1;
              final isActive = activeSongId == song.id;
              final isNextActive = index + 1 < items.length &&
                  activeSongId == items[index + 1].song.id;
              final showDivider = !isLast && !isActive && !isNextActive;
              final timeLabel = _formatHistoryTime(entry.playedAtMs, now);

              return RepaintBoundary(
                child: VyraSongRow(
                  song: song,
                  rowHeight: 60,
                  artworkSize: 46,
                  artworkRadius: 9,
                  trailingMeta: timeLabel,
                  isActive: isActive,
                  isPlaying: isActive && isPlaying,
                  showBottomDivider: showDivider,
                  useHorizontalMoreIcon: true,
                  dividerColor: hairline,
                  accentColor: appleRed,
                  activeRowColor: activeTint,
                  activeBorderRadius: 11,
                  showMoreOnActive: true,
                  animateEqualizer: true,
                  onTap: () {
                    bridge.triggerHaptic(type: 'click', enabled: haptics);
                    ref.read(vyraAudioHandlerProvider).playQueue(
                          queue,
                          startIndex: baseIndex + index,
                        );
                  },
                  onMoreTapAt: (pos) => showVyraSongOptionsSheet(
                    context: context,
                    song: song,
                    anchorPosition: pos,
                    onShowAlbum: () => widget.onOpenAlbum(song.albumId),
                    onShowArtist: () => widget.onOpenArtist(song.artist),
                  ),
                ),
              );
            },
            childCount: items.length,
          ),
        ),
      ];
    }

    return Scaffold(
      backgroundColor: canvasBg,
      body: Stack(
        children: [
          Scrollbar(
            controller: _scrollController,
            thickness: 3.5,
            radius: const Radius.circular(2),
            child: CustomScrollView(
              controller: _scrollController,
              scrollCacheExtent: const ScrollCacheExtent.pixels(600),
              physics: vyraScrollPhysics,
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16, topPad + 58, 16, 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            'History',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: primaryInk,
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                        if (entries.isNotEmpty)
                          VyraPressScale(
                            pressedScale: 0.92,
                            onTap: () {
                              bridge.triggerHaptic(
                                type: 'click',
                                enabled: haptics,
                              );
                              _confirmClearHistory(context);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF1C1C1E)
                                    : const Color(0xFFFFFFFF),
                                borderRadius: BorderRadius.circular(50),
                                border: Border.all(
                                  color: hairline.withValues(alpha: 0.6),
                                  width: 0.6,
                                ),
                              ),
                              child: Text(
                                'Clear',
                                style: TextStyle(
                                  color: appleRed,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                SliverToBoxAdapter(
                  child: Container(height: 0.5, color: hairline),
                ),

                if (historyAsync.isLoading && entries.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      ),
                    ),
                  )
                else if (entries.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.only(bottom: bottomPad + 120),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isDark
                                    ? const Color(0xFF1C1C1E)
                                    : const Color(0xFFFFFFFF),
                              ),
                              child: Icon(
                                Icons.history_rounded,
                                size: 32,
                                color: secondaryInk,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No listening history yet',
                              style: TextStyle(
                                color: primaryInk,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                decoration: TextDecoration.none,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Songs you play will appear here in order.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: secondaryInk,
                                fontSize: 13.5,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else ...[
                  ...buildGroup('TODAY', grouped.today, 0),
                  ...buildGroup(
                    'YESTERDAY',
                    grouped.yesterday,
                    grouped.today.length,
                  ),
                  ...buildGroup(
                    'EARLIER',
                    grouped.earlier,
                    grouped.today.length + grouped.yesterday.length,
                  ),
                ],

                SliverToBoxAdapter(
                  child: SizedBox(
                    height: bottomPad + VyraTabLayout.scrollBottomClearance,
                  ),
                ),
              ],
            ),
          ),

          // Soft top gradient scrim
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: topPad + 58,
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
                        canvasBg.withValues(alpha: 0.96),
                        canvasBg.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Scroll-adaptive 42×42 frosted circular < Back pill
          Positioned(
            top: topPad + 10,
            left: 16,
            child: ValueListenableBuilder<bool>(
              valueListenable: _isScrolledNotifier,
              builder: (_, scrolled, _) => VyraPressScale(
                pressedScale: 0.90,
                onTap: () {
                  bridge.triggerHaptic(type: 'click', enabled: haptics);
                  Navigator.maybePop(context);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: scrolled
                        ? (isDark
                            ? const Color(0xFF1C1C1E).withValues(alpha: 0.94)
                            : Colors.white.withValues(alpha: 0.94))
                        : Colors.transparent,
                    border: scrolled
                        ? Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.14)
                                : Colors.black.withValues(alpha: 0.08),
                            width: 0.7,
                          )
                        : null,
                    boxShadow: scrolled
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
                    color: primaryInk,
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
