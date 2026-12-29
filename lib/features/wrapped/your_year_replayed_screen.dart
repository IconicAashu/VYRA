import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/vyra_artwork_image.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/theme/vyra_theme.dart';
import 'wrapped_analytics_calculator.dart';

/// Strict 1:1 Flutter port of original Kotlin `YourYearReplayedScreen.kt`.
///
/// Includes ALL 7 cards, exact Light & Dark Mode tokens, rolling 900ms animated
/// count-up stats, glowing orbs & 4-point sparkles, scroll-adaptive floating
/// circular top bar buttons with soft gradient scrim, and the 3-page exportable
/// Story-Card Carousel with PNG export via `RepaintBoundary`.
class YourYearReplayedScreen extends ConsumerStatefulWidget {
  const YourYearReplayedScreen({super.key});

  @override
  ConsumerState<YourYearReplayedScreen> createState() =>
      _YourYearReplayedScreenState();
}

class _YourYearReplayedScreenState
    extends ConsumerState<YourYearReplayedScreen>
    with SingleTickerProviderStateMixin {
  final _scrollController = ScrollController();
  final _pageController = PageController(viewportFraction: 0.80);
  final _posterKeys = List<GlobalKey>.generate(3, (_) => GlobalKey());

  late final AnimationController _countController;
  late final Animation<double> _countAnim;

  int? _requestedYear;
  int _activePosterPage = 0;
  bool _isScrolled = false;
  bool _didStartCount = false;

  @override
  void initState() {
    super.initState();
    _countController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    );
    _countAnim = CurvedAnimation(
      parent: _countController,
      curve: Curves.easeOutCubic,
    );
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final scrolled = _scrollController.offset > 12;
    if (scrolled != _isScrolled) {
      setState(() => _isScrolled = scrolled);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _pageController.dispose();
    _countController.dispose();
    super.dispose();
  }

  static String _formatInt(int value) {
    final s = value.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final posFromEnd = s.length - i;
      buf.write(s[i]);
      if (posFromEnd > 1 && posFromEnd % 3 == 1) {
        buf.write(',');
      }
    }
    return buf.toString();
  }

  static int _dayOfYear(DateTime dt) {
    final start = DateTime(dt.year, 1, 1);
    return dt.difference(start).inDays + 1;
  }

  Future<void> _shareCurrentPoster(VyraWrappedReport report) async {
    try {
      final page = _activePosterPage.clamp(0, 2);
      final boundary = _posterKeys[page].currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        ref.read(vyraToastProvider.notifier).show('Could not prepare share image');
        return;
      }
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        ref.read(vyraToastProvider.notifier).show('Could not prepare share image');
        return;
      }
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/vyra_replayed_${report.year}_$page.png',
      );
      await file.writeAsBytes(byteData.buffer.asUint8List());
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: 'Share your ${report.year} replay · VYRA by Aashu',
        ),
      );
    } catch (_) {
      ref.read(vyraToastProvider.notifier).show('Could not prepare share image');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? const Color(0xFF0A0A0E) : const Color(0xFFF3F3F7);
    final cardBg = isDark ? const Color(0xFF17171D) : const Color(0xFFFFFFFF);
    final primaryText = isDark ? Colors.white : const Color(0xFF141418);
    final secondaryText =
        isDark ? const Color(0xFF9A9AA6) : const Color(0xFF6E6E78);

    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final reportAsync = ref.watch(wrappedReportProvider(_requestedYear));

    reportAsync.whenData((r) {
      if (!_didStartCount) {
        _didStartCount = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _countController.forward(from: 0.0);
        });
      }
    });

    final activeReport = reportAsync.value;

    ref.listen<int>(subScreenScrollTopProvider, (prev, next) {
      if (prev != next && _scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }
    });

    return Scaffold(
      backgroundColor: canvasBg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (activeReport == null)
            const Center(
              child: CircularProgressIndicator(color: Color(0xFF8B6CFF)),
            )
          else
            AnimatedBuilder(
              animation: _countAnim,
              builder: (context, _) {
                final progress = _countAnim.value;
                final rawHours = activeReport.totalListeningMs / 3600000.0;
                final totalHours =
                    (activeReport.totalListeningMs > 0 && rawHours < 0.1)
                        ? 0.1
                        : rawHours;
                final animHours = totalHours * progress;
                final animPlays = (activeReport.totalSongsPlayed * progress).round();
                final animUnique = (activeReport.uniqueSongsCount * progress).round();
                final animDays = (activeReport.daysListened * progress).round();
                final animStreak =
                    (activeReport.longestStreakDays * progress).round();
                final topSong = activeReport.topSongs.firstOrNull;
                final animTopSongPlays =
                    ((topSong?.playCount ?? 0) * progress).round();
                final topArtist = activeReport.topArtists.firstOrNull;
                final busiestMonthShort =
                    activeReport.peakMonth?.monthLabel ?? '—';
                final busiestMonthFull =
                    activeReport.peakMonth?.monthFullLabel ?? busiestMonthShort;
                final dayOfYear = _dayOfYear(DateTime.now()).clamp(1, 366);
                final pctOfYear =
                    ((activeReport.daysListened * 100.0) / dayOfYear)
                        .round()
                        .clamp(0, 100);
                final avgSongsPerDay = activeReport.daysListened > 0
                    ? (activeReport.totalSongsPlayed ~/
                            activeReport.daysListened)
                        .clamp(1, 1 << 30)
                    : 0;
                final avgSessionHours = activeReport.daysListened > 0
                    ? totalHours / activeReport.daysListened
                    : totalHours;

                final ms = _countController.value * 1050.0;
                final song1T = Curves.easeOutCubic.transform(
                  ((ms - 140.0) / 420.0).clamp(0.0, 1.0),
                );
                final topSongsT = Curves.easeOutCubic.transform(
                  ((ms - 260.0) / 460.0).clamp(0.0, 1.0),
                );

                return ListView(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: EdgeInsets.fromLTRB(
                    16,
                    topPad + 58,
                    16,
                    bottomPad + 160,
                  ),
                  children: [
                    // Title
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Your Year, Replayed',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.4,
                                color: primaryText,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Optional year selector pills when multiple years exist
                    if (activeReport.availableYears.length > 1) ...[
                      const SizedBox(height: 6),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: activeReport.availableYears.map((yr) {
                            final selected = yr == activeReport.year;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _requestedYear = yr;
                                    _didStartCount = false;
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(50),
                                    color: selected
                                        ? const Color(0xFF7B5CF6)
                                        : cardBg,
                                  ),
                                  child: Text(
                                    '$yr',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: selected
                                          ? Colors.white
                                          : primaryText,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],

                    const SizedBox(height: 10),

                    // Card 1 — Hero Summary Card (#5B6CF9 -> #A259FF -> #F254B3)
                    _ReplayHeroSummaryCard(
                      year: activeReport.year,
                      animHours: animHours,
                      animPlaysText: _formatInt(animPlays),
                      animUniqueText: _formatInt(animUnique),
                    ),
                    const SizedBox(height: 14),

                    // Card 2 — 3 Mini Stat Cards Row
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _ReplayMiniStatCard(
                            icon: Icons.calendar_month_rounded,
                            iconTint: const Color(0xFF6D55F8),
                            value: '$animDays',
                            label: 'days listened',
                            cardBg: cardBg,
                            primaryText: primaryText,
                            secondaryText: secondaryText,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _ReplayMiniStatCard(
                            icon: Icons.local_fire_department_rounded,
                            iconTint: const Color(0xFFEB6824),
                            value: '$animStreak',
                            label: 'day streak',
                            cardBg: cardBg,
                            primaryText: primaryText,
                            secondaryText: secondaryText,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _ReplayMiniStatCard(
                            icon: Icons.music_note_rounded,
                            iconTint: const Color(0xFFEE4B9B),
                            value: busiestMonthShort,
                            label: 'busiest month',
                            cardBg: cardBg,
                            primaryText: primaryText,
                            secondaryText: secondaryText,
                          ),
                        ),
                      ],
                    ),

                    // Card 3 — "#1 song" Spotlight Card (staggered delay 140ms, translateY 22 -> 0)
                    if (topSong != null) ...[
                      const SizedBox(height: 14),
                      Opacity(
                        opacity: song1T,
                        child: Transform.translate(
                          offset: Offset(0, 22.0 * (1.0 - song1T)),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1F1816)
                                  : const Color(0xFFFFF8F5),
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Row(
                              children: [
                                VyraArtworkImage(
                                  songId: topSong.songId,
                                  albumId: topSong.albumId,
                                  albumName: topSong.album,
                                  contentUri: topSong.contentUri,
                                  filePath: topSong.filePath,
                                  sizePx: 380,
                                  width: 104,
                                  height: 104,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(50),
                                          color: const Color(0xFFEA6423)
                                              .withValues(
                                            alpha: isDark ? 0.24 : 0.14,
                                          ),
                                        ),
                                        child: Text(
                                          '#1 song',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: isDark
                                                ? const Color(0xFFFF8E53)
                                                : const Color(0xFFEA6423),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        topSong.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 17,
                                          height: 1.24,
                                          fontWeight: FontWeight.w700,
                                          color: primaryText,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        topSong.artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          color: secondaryText,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '$animTopSongPlays ${animTopSongPlays == 1 ? 'play' : 'plays'}',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          fontFeatures:
                                              VyraTheme.tabularFigures,
                                          color: isDark
                                              ? const Color(0xFFFF8E53)
                                              : const Color(0xFFEA6423),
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
                    ],

                    // Card 4 — "Top songs" Card (ranked 1..5, staggered delay 260ms, translateY 26 -> 0)
                    if (activeReport.topSongs.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Opacity(
                        opacity: topSongsT,
                        child: Transform.translate(
                          offset: Offset(0, 26.0 * (1.0 - topSongsT)),
                          child: Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Top songs',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: primaryText,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                for (var idx = 0;
                                    idx < activeReport.topSongs.take(5).length;
                                    idx++) ...[
                                  if (idx > 0) const SizedBox(height: 12),
                                  _TopSongRow(
                                    rank: idx + 1,
                                    song: activeReport.topSongs[idx],
                                    primaryText: primaryText,
                                    secondaryText: secondaryText,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],

                    // Card 5 — "Your top artist" Card
                    if (topArtist != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: isDark
                                ? const [Color(0xFF231926), Color(0xFF1A1624)]
                                : const [Color(0xFFFBF3F9), Color(0xFFF3EFFB)],
                          ),
                        ),
                        child: Column(
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Your top artist',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: primaryText,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: 124,
                              height: 124,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Container(
                                    width: 118,
                                    height: 118,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: const SweepGradient(
                                        colors: [
                                          Color(0xFFFF4D8D),
                                          Color(0xFFF59E0B),
                                          Color(0xFFFF4D8D),
                                        ],
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFFFF4D8D)
                                              .withValues(alpha: 0.34),
                                          blurRadius: 18,
                                          spreadRadius: 1,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    width: 110,
                                    height: 110,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isDark
                                          ? const Color(0xFF1A1624)
                                          : const Color(0xFFFBF3F9),
                                    ),
                                  ),
                                  if (topArtist.albumId.isNotEmpty ||
                                      topArtist.contentUri.isNotEmpty ||
                                      topArtist.filePath.isNotEmpty)
                                    VyraArtworkImage(
                                      albumId: topArtist.albumId,
                                      contentUri: topArtist.contentUri,
                                      filePath: topArtist.filePath,
                                      sizePx: 380,
                                      width: 104,
                                      height: 104,
                                      borderRadius: BorderRadius.circular(52),
                                    )
                                  else
                                    Container(
                                      width: 104,
                                      height: 104,
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: LinearGradient(
                                          colors: [
                                            Color(0xFFFF4D8D),
                                            Color(0xFFF59E0B),
                                          ],
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.person_rounded,
                                        color: Colors.white,
                                        size: 48,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              topArtist.artistName,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: primaryText,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(50),
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.12)
                                    : Colors.white,
                              ),
                              child: Text(
                                '${topArtist.playCount} ${topArtist.playCount == 1 ? 'play' : 'plays'}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: primaryText,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: _ReplayMiniInfoTile(
                                    icon: Icons.calendar_month_rounded,
                                    label: 'Busiest month',
                                    value: busiestMonthFull,
                                    tileBg: isDark
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : Colors.white,
                                    primaryText: primaryText,
                                    secondaryText: secondaryText,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _ReplayMiniInfoTile(
                                    icon: Icons.calendar_today_rounded,
                                    label: 'Most on',
                                    value: 'Weekdays',
                                    tileBg: isDark
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : Colors.white,
                                    primaryText: primaryText,
                                    secondaryText: secondaryText,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Card 6 — "Fun facts" Card
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Fun facts',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: primaryText,
                            ),
                          ),
                          const SizedBox(height: 14),
                          _ReplayFunFactRow(
                            icon: Icons.all_inclusive_rounded,
                            label: 'Listening non-stop',
                            value: '${avgSessionHours.toStringAsFixed(1)} hours',
                            isDark: isDark,
                            primaryText: primaryText,
                            secondaryText: secondaryText,
                          ),
                          const SizedBox(height: 14),
                          _ReplayFunFactRow(
                            icon: Icons.music_note_rounded,
                            label: 'Songs on a listening day',
                            value: '$avgSongsPerDay',
                            isDark: isDark,
                            primaryText: primaryText,
                            secondaryText: secondaryText,
                          ),
                          const SizedBox(height: 14),
                          _ReplayFunFactRow(
                            icon: Icons.calendar_month_rounded,
                            label: 'Of the year with music',
                            value: '$pctOfYear%',
                            isDark: isDark,
                            primaryText: primaryText,
                            secondaryText: secondaryText,
                          ),
                        ],
                      ),
                    ),

                    // Empty-year gentle hint card when no listening history yet
                    if (!activeReport.hasData) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          activeReport.summaryText,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.45,
                            color: secondaryText,
                          ),
                        ),
                      ),
                    ],

                    // Card 7 — "Share your year" Exportable Story-Card Carousel
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            child: Text(
                              'Share your year',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: primaryText,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final cardW = constraints.maxWidth * 0.78;
                              final cardH = (cardW * 14.5 / 9.0).clamp(320.0, 500.0);
                              return SizedBox(
                                height: cardH,
                                child: PageView.builder(
                                  controller: _pageController,
                                  itemCount: 3,
                                  onPageChanged: (i) =>
                                      setState(() => _activePosterPage = i),
                                  itemBuilder: (context, page) {
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                      ),
                                      child: RepaintBoundary(
                                        key: _posterKeys[page],
                                        child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(24),
                                          child: switch (page) {
                                            0 => _SharePosterYearInMusic(
                                                report: activeReport,
                                                totalHours: totalHours,
                                                formatInt: _formatInt,
                                              ),
                                            1 => _SharePosterTopSongs(
                                                report: activeReport,
                                              ),
                                            _ => _SharePosterTopArtist(
                                                report: activeReport,
                                                busiestMonthFull:
                                                    busiestMonthFull,
                                              ),
                                          },
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 14),

                          // Indicator dots
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(3, (idx) {
                              final selected = _activePosterPage == idx;
                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                width: selected ? 16 : 5,
                                height: 5,
                                margin: const EdgeInsets.symmetric(horizontal: 3),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(50),
                                  color: selected
                                      ? (isDark
                                          ? Colors.white
                                          : const Color(0xFF141418))
                                      : (isDark
                                          ? Colors.white.withValues(alpha: 0.25)
                                          : const Color(0xFFD0D0D6)),
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 14),

                          // "Share this picture" row
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            child: VyraPressScale(
                              pressedScale: 0.975,
                              onTap: () => _shareCurrentPoster(activeReport),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF22222A)
                                      : const Color(0xFFF3F3F7),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: isDark
                                            ? Colors.white
                                            : const Color(0xFF141418),
                                      ),
                                      child: Icon(
                                        Icons.share_rounded,
                                        size: 18,
                                        color: isDark
                                            ? const Color(0xFF141418)
                                            : Colors.white,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Share this picture',
                                            style: TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w600,
                                              color: primaryText,
                                            ),
                                          ),
                                          Text(
                                            'Send it as an image',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: secondaryText,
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
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),

          // Soft top status-bar gradient scrim fading in past 12px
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
                        canvasBg.withValues(alpha: 0.96),
                        canvasBg.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Scroll-adaptive Top Bar (bare icons at top -> 42px circular frosted pills when scrolled)
          Positioned(
            top: topPad + 8,
            left: 14,
            right: 14,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _ReplayTopIconButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Back',
                  isScrolled: _isScrolled,
                  isDark: isDark,
                  iconTint: primaryText,
                  onTap: () => Navigator.pop(context),
                ),
                _ReplayTopIconButton(
                  icon: Icons.ios_share_rounded,
                  tooltip: 'Share',
                  isScrolled: _isScrolled,
                  isDark: isDark,
                  iconTint: primaryText,
                  onTap: () {
                    final r = activeReport;
                    if (r != null) _shareCurrentPoster(r);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReplayTopIconButton extends StatelessWidget {
  const _ReplayTopIconButton({
    required this.icon,
    required this.tooltip,
    required this.isScrolled,
    required this.isDark,
    required this.iconTint,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool isScrolled;
  final bool isDark;
  final Color iconTint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pillBg = isDark
        ? const Color(0xFF1E1E24).withValues(alpha: 0.90)
        : Colors.white.withValues(alpha: 0.90);
    final rim = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.black.withValues(alpha: 0.08);
    final shadow = isDark
        ? Colors.black.withValues(alpha: 0.45)
        : Colors.black.withValues(alpha: 0.14);

    return VyraPressScale(
      pressedScale: 0.90,
      onTap: onTap,
      child: Semantics(
        button: true,
        label: tooltip,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedOpacity(
                opacity: isScrolled ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: AnimatedScale(
                  scale: isScrolled ? 1.0 : 0.78,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutBack,
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: pillBg,
                      border: Border.all(color: rim, width: 0.75),
                      boxShadow: [
                        BoxShadow(
                          color: shadow,
                          blurRadius: 12,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Icon(icon, color: iconTint, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReplayHeroSummaryCard extends StatelessWidget {
  const _ReplayHeroSummaryCard({
    required this.year,
    required this.animHours,
    required this.animPlaysText,
    required this.animUniqueText,
  });

  final int year;
  final double animHours;
  final String animPlaysText;
  final String animUniqueText;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 228),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF6B7BFF),
            Color(0xFFA65BF7),
            Color(0xFFEA5BB8),
          ],
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _HeroOrbsAndSparklesPainter()),
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(50),
                      color: Colors.white.withValues(alpha: 0.22),
                    ),
                    child: Text(
                      '$year',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          animHours.toStringAsFixed(1),
                          style: const TextStyle(
                            fontSize: 56,
                            height: 1.04,
                            fontWeight: FontWeight.w800,
                            fontFeatures: VyraTheme.tabularFigures,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Text(
                        'hours of music',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withValues(alpha: 0.90),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 28,
                    runSpacing: 8,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            animPlaysText,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              fontFeatures: VyraTheme.tabularFigures,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'plays',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.80),
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            animUniqueText,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              fontFeatures: VyraTheme.tabularFigures,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'different songs',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.80),
                            ),
                          ),
                        ],
                      ),
                    ],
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

class _ReplayMiniStatCard extends StatelessWidget {
  const _ReplayMiniStatCard({
    required this.icon,
    required this.iconTint,
    required this.value,
    required this.label,
    required this.cardBg,
    required this.primaryText,
    required this.secondaryText,
  });

  final IconData icon;
  final Color iconTint;
  final String value;
  final String label;
  final Color cardBg;
  final Color primaryText;
  final Color secondaryText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconTint, size: 20),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                fontFeatures: VyraTheme.tabularFigures,
                color: primaryText,
              ),
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: secondaryText),
          ),
        ],
      ),
    );
  }
}

class _TopSongRow extends StatelessWidget {
  const _TopSongRow({
    required this.rank,
    required this.song,
    required this.primaryText,
    required this.secondaryText,
  });

  final int rank;
  final WrappedTopSong song;
  final Color primaryText;
  final Color secondaryText;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 18,
          child: Text(
            '$rank',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              fontFeatures: VyraTheme.tabularFigures,
              color: rank == 1 ? const Color(0xFFEA6423) : secondaryText,
            ),
          ),
        ),
        const SizedBox(width: 12),
        VyraArtworkImage(
          songId: song.songId,
          albumId: song.albumId,
          albumName: song.album,
          contentUri: song.contentUri,
          filePath: song.filePath,
          sizePx: 160,
          width: 44,
          height: 44,
          borderRadius: BorderRadius.circular(10),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                song.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: primaryText,
                ),
              ),
              Text(
                song.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: secondaryText),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${song.playCount}×',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            fontFeatures: VyraTheme.tabularFigures,
            color: rank == 1 ? const Color(0xFFEA6423) : primaryText,
          ),
        ),
      ],
    );
  }
}

class _ReplayMiniInfoTile extends StatelessWidget {
  const _ReplayMiniInfoTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.tileBg,
    required this.primaryText,
    required this.secondaryText,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color tileBg;
  final Color primaryText;
  final Color secondaryText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tileBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF9B51E0), size: 16),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: secondaryText),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: primaryText,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReplayFunFactRow extends StatelessWidget {
  const _ReplayFunFactRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.isDark,
    required this.primaryText,
    required this.secondaryText,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool isDark;
  final Color primaryText;
  final Color secondaryText;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isDark ? const Color(0xFF24242C) : const Color(0xFFEFEFF3),
          ),
          child: Icon(icon, color: secondaryText, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 13.5, color: secondaryText),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            fontFeatures: VyraTheme.tabularFigures,
            color: primaryText,
          ),
        ),
      ],
    );
  }
}

class _SharePosterYearInMusic extends StatelessWidget {
  const _SharePosterYearInMusic({
    required this.report,
    required this.totalHours,
    required this.formatInt,
  });

  final VyraWrappedReport report;
  final double totalHours;
  final String Function(int) formatInt;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF5D5FEF), Color(0xFF9B51E0)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _Poster0SparklesPainter()),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _YearPill(year: report.year),
                    const SizedBox(height: 10),
                    const Text(
                      'Your year\nin music',
                      style: TextStyle(
                        fontSize: 24,
                        height: 1.16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ],
                ),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomLeft,
                    child: SizedBox(
                      width: 240,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              totalHours.toStringAsFixed(1),
                              style: const TextStyle(
                                fontSize: 54,
                                height: 1.04,
                                fontWeight: FontWeight.w800,
                                fontFeatures: VyraTheme.tabularFigures,
                                color: Color(0xFFFFE14D),
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                          Text(
                            'hours of music',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.90),
                              decoration: TextDecoration.none,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _PosterStatTile(
                                  value: formatInt(report.totalSongsPlayed),
                                  label: 'plays',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _PosterStatTile(
                                  value: '${report.daysListened}',
                                  label: 'days',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _PosterStatTile(
                                  value: '${report.longestStreakDays}',
                                  label: 'streak',
                                ),
                              ),
                            ],
                          ),
                          const _PosterWatermarkFooter(),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SharePosterTopSongs extends StatelessWidget {
  const _SharePosterTopSongs({required this.report});

  final VyraWrappedReport report;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF17B890), Color(0xFF1B9AAA), Color(0xFF2B82A6)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _Poster1SparklesPainter()),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _YearPill(year: report.year),
                    const SizedBox(height: 8),
                    const Text(
                      'Your top songs',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ],
                ),
                Flexible(
                  child: SingleChildScrollView(
                    physics: const NeverScrollableScrollPhysics(),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (report.topSongs.isEmpty)
                          Text(
                            'Play songs in ${report.year} to fill your top list.',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.white.withValues(alpha: 0.85),
                              decoration: TextDecoration.none,
                            ),
                          )
                        else
                          for (var i = 0;
                              i < report.topSongs.take(5).length;
                              i++) ...[
                            if (i > 0) const SizedBox(height: 8),
                            Row(
                              children: [
                                VyraArtworkImage(
                                  songId: report.topSongs[i].songId,
                                  albumId: report.topSongs[i].albumId,
                                  albumName: report.topSongs[i].album,
                                  contentUri: report.topSongs[i].contentUri,
                                  filePath: report.topSongs[i].filePath,
                                  sizePx: 160,
                                  width: 34,
                                  height: 34,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        report.topSongs[i].title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                      Text(
                                        report.topSongs[i].artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: Colors.white
                                              .withValues(alpha: 0.78),
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${report.topSongs[i].playCount}×',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ],
                            ),
                          ],
                      ],
                    ),
                  ),
                ),
                const _PosterWatermarkFooter(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SharePosterTopArtist extends StatelessWidget {
  const _SharePosterTopArtist({
    required this.report,
    required this.busiestMonthFull,
  });

  final VyraWrappedReport report;
  final String busiestMonthFull;

  @override
  Widget build(BuildContext context) {
    final artist = report.topArtists.firstOrNull;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE85D3F), Color(0xFFF48C36), Color(0xFFDF6A49)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _Poster2SparklesPainter()),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _YearPill(year: report.year),
                    const SizedBox(height: 8),
                    const Text(
                      'Your top artist',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ],
                ),
                Flexible(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (artist != null &&
                              (artist.albumId.isNotEmpty ||
                                  artist.contentUri.isNotEmpty ||
                                  artist.filePath.isNotEmpty))
                            VyraArtworkImage(
                              albumId: artist.albumId,
                              contentUri: artist.contentUri,
                              filePath: artist.filePath,
                              sizePx: 380,
                              width: 88,
                              height: 88,
                              borderRadius: BorderRadius.circular(22),
                            )
                          else
                            Container(
                              width: 88,
                              height: 88,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(22),
                                color: Colors.white.withValues(alpha: 0.22),
                              ),
                              child: const Icon(
                                Icons.person_rounded,
                                color: Colors.white,
                                size: 42,
                              ),
                            ),
                          const SizedBox(height: 8),
                          Text(
                            artist?.artistName ?? '—',
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              decoration: TextDecoration.none,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${artist?.playCount ?? 0} plays',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Colors.white.withValues(alpha: 0.88),
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Column(
                  children: [
                    _PosterInfoRow(label: 'Busiest month', value: busiestMonthFull),
                    const SizedBox(height: 6),
                    const _PosterInfoRow(label: 'Most on', value: 'Weekdays'),
                    const SizedBox(height: 6),
                    _PosterInfoRow(
                      label: 'Different songs',
                      value: '${report.uniqueSongsCount}',
                    ),
                    const SizedBox(height: 4),
                    const _PosterWatermarkFooter(),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _YearPill extends StatelessWidget {
  const _YearPill({required this.year});
  final int year;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(50),
        color: Colors.white.withValues(alpha: 0.22),
      ),
      child: Text(
        '$year',
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          decoration: TextDecoration.none,
        ),
      ),
    );
  }
}

class _PosterStatTile extends StatelessWidget {
  const _PosterStatTile({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Colors.white.withValues(alpha: 0.18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                decoration: TextDecoration.none,
              ),
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9.5,
              color: Colors.white.withValues(alpha: 0.82),
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    );
  }
}

class _PosterInfoRow extends StatelessWidget {
  const _PosterInfoRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: Colors.white.withValues(alpha: 0.18),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: Colors.white.withValues(alpha: 0.85),
                decoration: TextDecoration.none,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    );
  }
}

class _PosterWatermarkFooter extends StatelessWidget {
  const _PosterWatermarkFooter();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        type: MaterialType.transparency,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(3.5),
                  child: Image.asset(
                    'assets/images/vyra_logo_default.png',
                    width: 13,
                    height: 13,
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                  ),
                ),
                const SizedBox(width: 5),
                Transform(
                  alignment: Alignment.centerLeft,
                  transform: Matrix4.skewX(-0.15),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        'VYRA',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.25,
                          color: Colors.white.withValues(alpha: 0.96),
                          decoration: TextDecoration.none,
                        ),
                      ),
                      const SizedBox(width: 3.5),
                      Text(
                        'by Aashu',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.15,
                          color: Colors.white.withValues(alpha: 0.78),
                          decoration: TextDecoration.none,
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
    );
  }
}

void _drawFourPointSparkle(
  Canvas canvas,
  Offset center,
  double radius,
  Color color,
) {
  final inner = radius * 0.28;
  final path = Path()
    ..moveTo(center.dx, center.dy - radius)
    ..quadraticBezierTo(
      center.dx + inner,
      center.dy - inner,
      center.dx + radius,
      center.dy,
    )
    ..quadraticBezierTo(
      center.dx + inner,
      center.dy + inner,
      center.dx,
      center.dy + radius,
    )
    ..quadraticBezierTo(
      center.dx - inner,
      center.dy + inner,
      center.dx - radius,
      center.dy,
    )
    ..quadraticBezierTo(
      center.dx - inner,
      center.dy - inner,
      center.dx,
      center.dy - radius,
    )
    ..close();
  canvas.drawPath(path, Paint()..color = color);
}

class _HeroOrbsAndSparklesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      Offset(size.width * 0.90, size.height * 0.15),
      size.shortestSide * 0.42,
      Paint()..color = Colors.white.withValues(alpha: 0.14),
    );
    canvas.drawCircle(
      Offset(size.width * 0.12, size.height * 0.88),
      size.shortestSide * 0.34,
      Paint()..color = Colors.white.withValues(alpha: 0.08),
    );
    _drawFourPointSparkle(
      canvas,
      Offset(size.width * 0.82, size.height * 0.32),
      9,
      Colors.white.withValues(alpha: 0.65),
    );
    _drawFourPointSparkle(
      canvas,
      Offset(size.width * 0.72, size.height * 0.18),
      5,
      Colors.white.withValues(alpha: 0.50),
    );
    _drawFourPointSparkle(
      canvas,
      Offset(size.width * 0.88, size.height * 0.54),
      6,
      Colors.white.withValues(alpha: 0.42),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Poster0SparklesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    _drawFourPointSparkle(
      canvas,
      Offset(size.width * 0.85, size.height * 0.14),
      8,
      Colors.white.withValues(alpha: 0.60),
    );
    _drawFourPointSparkle(
      canvas,
      Offset(size.width * 0.16, size.height * 0.30),
      6,
      Colors.white.withValues(alpha: 0.45),
    );
    _drawFourPointSparkle(
      canvas,
      Offset(size.width * 0.78, size.height * 0.56),
      5,
      Colors.white.withValues(alpha: 0.40),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Poster1SparklesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    _drawFourPointSparkle(
      canvas,
      Offset(size.width * 0.88, size.height * 0.12),
      7,
      Colors.white.withValues(alpha: 0.55),
    );
    _drawFourPointSparkle(
      canvas,
      Offset(size.width * 0.14, size.height * 0.80),
      5,
      Colors.white.withValues(alpha: 0.40),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Poster2SparklesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    _drawFourPointSparkle(
      canvas,
      Offset(size.width * 0.86, size.height * 0.14),
      8,
      Colors.white.withValues(alpha: 0.60),
    );
    _drawFourPointSparkle(
      canvas,
      Offset(size.width * 0.18, size.height * 0.24),
      5,
      Colors.white.withValues(alpha: 0.45),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
