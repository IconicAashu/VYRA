import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/models/library_aggregator.dart';
import '../../core/models/models.dart';
import '../../ui/components/vyra_artwork_image.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/theme/vyra_theme.dart';

class YourListeningSection extends StatelessWidget {
  const YourListeningSection({
    super.key,
    required this.dashboard,
    required this.allSongs,
    required this.onSongTap,
    required this.onOpenAlbum,
    required this.onOpenYearReplayed,
    this.hourlyPlays = const [],
  });

  final ListeningDashboardData dashboard;
  final List<Song> allSongs;
  final void Function(Song song, List<Song> queue) onSongTap;
  final void Function(String albumId) onOpenAlbum;
  final VoidCallback onOpenYearReplayed;
  final List<int> hourlyPlays;

  static String _formatInt(int value) {
    final s = value.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final posFromEnd = s.length - i;
      buf.write(s[i]);
      if (posFromEnd > 1 && posFromEnd % 3 == 1) buf.write(',');
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final year = DateTime.now().year;
    final weeklyMinutes = dashboard.weeklyTotalMs ~/ 60000;
    final hasSubMinuteWeek = dashboard.weeklyTotalMs > 0 && weeklyMinutes == 0;
    final hasSubMinuteAll =
        dashboard.allTimeMs > 0 && dashboard.allTimeMs < 60000;
    final topArtist = dashboard.weeklyTopArtist;
    final delta = dashboard.deltaPercent;
    final byId = {for (final s in allSongs) s.id: s};

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your Listening',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.2,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 14),

          // 1. Two Hero Cards Side-by-Side (`minHeight: 156`, radius `22`, `12px` gap)
          Row(
            children: [
              Expanded(
                child: _ThisWeekHeroCard(
                  minutes: weeklyMinutes,
                  subMinute: hasSubMinuteWeek,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StreakHeroCard(
                  streakDays: dashboard.streak.currentStreakDays,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 2. 7-Day Weekday Circle Row (S M T W T F S)
          _WeeklyFlameCirclesRow(weeklyDays: dashboard.weeklyDays),
          const SizedBox(height: 14),

          // 3. Natural-Language Summary Sentence (`14px`, height `1.35`)
          Text.rich(
            TextSpan(
              style: TextStyle(
                fontSize: 14,
                height: 1.35,
                color: tokens.textSecondary,
              ),
              children: dashboard.weeklyTotalMs > 0
                  ? [
                      TextSpan(
                        text: hasSubMinuteWeek
                            ? '< 1 minute'
                            : '$weeklyMinutes ${weeklyMinutes == 1 ? 'minute' : 'minutes'}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: tokens.textPrimary,
                        ),
                      ),
                      const TextSpan(text: ' this week'),
                      if (topArtist != null) ...[
                        const TextSpan(text: ', with '),
                        TextSpan(
                          text: topArtist,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: tokens.textPrimary,
                          ),
                        ),
                        const TextSpan(text: ' on repeat.'),
                      ] else
                        const TextSpan(text: '.'),
                      if (delta != null && delta != 0)
                        TextSpan(
                          text: delta > 0
                              ? ' $delta% more than last week.'
                              : ' ${delta.abs()}% less than last week.',
                        ),
                    ]
                  : const [
                      TextSpan(
                        text:
                            'Start playing your offline library to build your weekly listening recap.',
                      ),
                    ],
            ),
          ),
          const SizedBox(height: 18),

          // 4. "When you listen" 24-Hour Spline Area Chart
          _WhenYouListenSection(hourlyPlays: hourlyPlays),
          const SizedBox(height: 18),

          // 5. "On repeat this week" Top 3 Ranked Cards
          if (dashboard.onRepeatTracks.isNotEmpty) ...[
            Text(
              'On repeat this week',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: tokens.textMuted,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: List.generate(
                3,
                (idx) {
                  if (idx >= dashboard.onRepeatTracks.length) {
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: idx < 2 ? 10 : 0),
                        child: const SizedBox.shrink(),
                      ),
                    );
                  }
                  final track = dashboard.onRepeatTracks[idx];
                  final song = byId[track.songId];
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: idx < 2 ? 10 : 0),
                      child: VyraPressScale(
                        pressedScale: 0.96,
                        onTap: () {
                          if (song != null) onSongTap(song, allSongs);
                        },
                        child: Column(
                          children: [
                            AspectRatio(
                              aspectRatio: 1,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  VyraArtworkImage(
                                    songId: track.songId,
                                    albumId: track.albumId,
                                    albumName: song?.album ?? '',
                                    contentUri: song?.contentUri ?? '',
                                    filePath: song?.filePath ?? '',
                                    fileSize: song?.sizeBytes ?? 0,
                                    dateModified: song?.dateModified ?? 0,
                                    isAlbumEntity: false,
                                    sizePx: 380,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  Positioned(
                                    top: 7,
                                    left: 7,
                                    child: Container(
                                      width: 22,
                                      height: 22,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: idx == 0
                                            ? const Color(0xFFE56E25)
                                            : const Color(0xFF141418),
                                      ),
                                      child: Text(
                                        '${idx + 1}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              track.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: tokens.textPrimary,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${track.playCount} ${track.playCount == 1 ? 'play' : 'plays'}',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: tokens.textMuted,
                                fontFeatures: VyraTheme.tabularFigures,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 18),
          ],

          // 6. All-Time Stat Pair (`12px` gap, `minHeight: 118`, radius `22`)
          Row(
            children: [
              Expanded(
                child: _AllTimePlaysCard(
                  value: _formatInt(dashboard.allTimePlays),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _AllTimeMinutesCard(
                  value: hasSubMinuteAll
                      ? '< 1'
                      : _formatInt(dashboard.allTimeMs ~/ 60000),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 7. "Replay your 2026!" Banner (`minHeight: 66`, radius `24`)
          VyraPressScale(
            pressedScale: 0.97,
            onTap: onOpenYearReplayed,
            child: Container(
              constraints: const BoxConstraints(minHeight: 66),
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: isDark
                      ? const [Color(0xFF23203A), Color(0xFF341E2E)]
                      : const [Color(0xFFEBEBFF), Color(0xFFFCEAF4)],
                ),
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _SparklesPainter(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.14)
                            : const Color(0xFF9B78FF).withValues(alpha: 0.22),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0xFF9B78FF),
                          ),
                          child: const Center(
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CustomPaint(
                                painter: _FourPointSparklePainter(
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Replay your $year!',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? const Color(0xFFEDE9FE)
                                  : const Color(0xFF4E4770),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          width: 34,
                          height: 34,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0xFFF05897),
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 8. 3×2 Album Cover Mini-Grid with centered single-line album titles
          if (allSongs.isNotEmpty) ...[
            const SizedBox(height: 16),
            _TopCoversMiniGrid(
              songs: allSongs,
              onOpenAlbum: onOpenAlbum,
              onSongTap: onSongTap,
            ),
          ],
        ],
      ),
    );
  }
}

class _ThisWeekHeroCard extends StatelessWidget {
  const _ThisWeekHeroCard({
    required this.minutes,
    this.subMinute = false,
  });

  final int minutes;
  final bool subMinute;

  @override
  Widget build(BuildContext context) {
    final valueText = subMinute ? '< 1' : '$minutes';
    final fontSize = valueText.length <= 2
        ? 48.0
        : valueText.length <= 4
            ? 38.0
            : 32.0;

    return Container(
      constraints: const BoxConstraints(minHeight: 156),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF141418), Color(0xFF08080A)],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 8),
            spreadRadius: -4,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            // Hollow Outlined Sun Watermark bottom-right (White 16%)
            Positioned(
              right: -18,
              bottom: -20,
              child: SizedBox(
                width: 96,
                height: 96,
                child: CustomPaint(
                  painter: _HollowSunPainter(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'This week',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: Colors.white.withValues(alpha: 0.74),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          valueText,
                          style: TextStyle(
                            fontSize: fontSize,
                            height: 1.0,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            fontFeatures: VyraTheme.tabularFigures,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subMinute
                            ? 'minute'
                            : (minutes == 1 ? 'minute' : 'minutes'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withValues(alpha: 0.78),
                        ),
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

class _StreakHeroCard extends StatelessWidget {
  const _StreakHeroCard({required this.streakDays});

  final int streakDays;

  @override
  Widget build(BuildContext context) {
    final safe = streakDays < 0 ? 0 : streakDays;
    final label = safe == 0
        ? 'No streak yet'
        : (safe == 1 ? '1 day in a row' : '$safe days in a row');

    return Container(
      constraints: const BoxConstraints(minHeight: 156),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFA7825), Color(0xFFDF430A)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFDF430A).withValues(alpha: 0.36),
            blurRadius: 16,
            offset: const Offset(0, 8),
            spreadRadius: -4,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            // Hollow Outlined Flame Watermark bottom-right (White 22%)
            Positioned(
              right: -18,
              bottom: -20,
              child: SizedBox(
                width: 98,
                height: 98,
                child: CustomPaint(
                  painter: _OutlinedFlamePainter(
                    color: Colors.white.withValues(alpha: 0.22),
                    strokeWidth: 6.2,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CustomPaint(
                          painter: _OutlinedFlamePainter(
                            color: Colors.white.withValues(alpha: 0.92),
                            strokeWidth: 1.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'Streak',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: Colors.white.withValues(alpha: 0.88),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '$safe',
                          style: const TextStyle(
                            fontSize: 48,
                            height: 1.0,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            fontFeatures: VyraTheme.tabularFigures,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withValues(alpha: 0.86),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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

class _AllTimePlaysCard extends StatelessWidget {
  const _AllTimePlaysCard({required this.value});
  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final bg = isDark ? const Color(0xFF1A1A20) : const Color(0xFFEFEFF2);
    final wmColor = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.black.withValues(alpha: 0.06);

    return Container(
      constraints: const BoxConstraints(minHeight: 118),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(22),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            Positioned(
              right: -16,
              bottom: -18,
              child: Icon(
                Icons.play_circle_filled_rounded,
                size: 86,
                color: wmColor,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDark ? Colors.white : const Color(0xFF18181C),
                    ),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      size: 17,
                      color: isDark ? const Color(0xFF111114) : Colors.white,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      style: TextStyle(
                        fontSize: 28,
                        height: 1.0,
                        fontWeight: FontWeight.w800,
                        color: tokens.textPrimary,
                        fontFeatures: VyraTheme.tabularFigures,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'all-time plays',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: tokens.textMuted,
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

class _AllTimeMinutesCard extends StatelessWidget {
  const _AllTimeMinutesCard({required this.value});
  final String value;

  static const _orange = Color(0xFFE85A1B);
  static const _countColor = Color(0xFFC8430C);

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final bg = isDark ? const Color(0xFF271913) : const Color(0xFFFCEFE8);

    return Container(
      constraints: const BoxConstraints(minHeight: 118),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(22),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            Positioned(
              right: -14,
              bottom: -16,
              child: Icon(
                Icons.headphones_rounded,
                size: 86,
                color: _orange.withValues(alpha: 0.09),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: _orange,
                    ),
                    child: const Icon(
                      Icons.headphones_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      style: TextStyle(
                        fontSize: 28,
                        height: 1.0,
                        fontWeight: FontWeight.w800,
                        color: isDark ? const Color(0xFFFF864D) : _countColor,
                        fontFeatures: VyraTheme.tabularFigures,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'all-time minutes',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: isDark
                          ? const Color(0xFFD6A896)
                          : const Color(0xFF9C6D58),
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

class _WeekdayPalette {
  const _WeekdayPalette(this.start, this.end, this.accent);
  final Color start;
  final Color end;
  final Color accent;
}

_WeekdayPalette _paletteForWeekday(int weekday) {
  return switch (weekday) {
    DateTime.sunday => const _WeekdayPalette(
        Color(0xFFFF802B),
        Color(0xFFEE4F10),
        Color(0xFFF26D1F),
      ),
    DateTime.monday => const _WeekdayPalette(
        Color(0xFFFF5C77),
        Color(0xFFE63956),
        Color(0xFFEC4462),
      ),
    DateTime.tuesday => const _WeekdayPalette(
        Color(0xFF9B7BFF),
        Color(0xFF6E4EF5),
        Color(0xFF7E5EF8),
      ),
    DateTime.wednesday => const _WeekdayPalette(
        Color(0xFF1EC8BC),
        Color(0xFF0D9D9B),
        Color(0xFF13A8A1),
      ),
    DateTime.thursday => const _WeekdayPalette(
        Color(0xFF389BFF),
        Color(0xFF246BFD),
        Color(0xFF2B7FFF),
      ),
    DateTime.friday => const _WeekdayPalette(
        Color(0xFF2AD487),
        Color(0xFF14A867),
        Color(0xFF1DBB74),
      ),
    _ => const _WeekdayPalette(
        Color(0xFFFFB62E),
        Color(0xFFF2870D),
        Color(0xFFF59A18),
      ),
  };
}

class _WeeklyFlameCirclesRow extends StatelessWidget {
  const _WeeklyFlameCirclesRow({required this.weeklyDays});

  final List<DailyListeningPoint> weeklyDays;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final items = weeklyDays.length == 7
        ? weeklyDays
        : [
            DateTime.sunday,
            DateTime.monday,
            DateTime.tuesday,
            DateTime.wednesday,
            DateTime.thursday,
            DateTime.friday,
            DateTime.saturday,
          ].asMap().entries.map((e) {
            const lbls = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
            return DailyListeningPoint(
              dateIso: '',
              weekday: e.value,
              dayShortLabel: lbls[e.key],
              totalMs: 0,
              isToday: DateTime.now().weekday == e.value,
              meetsStreakGoal: false,
            );
          }).toList();

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: items.map((day) {
        final palette = _paletteForWeekday(day.weekday);
        final isToday = day.isToday;
        final isActive = day.meetsStreakGoal || day.totalMs > 0;

        Widget circle;
        if (isToday && isActive) {
          // Active today: 40px colored outer ring + 32px signature gradient inner circle + white flame
          circle = Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: palette.accent, width: 1.8),
            ),
            child: Center(
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [palette.start, palette.end],
                  ),
                ),
                child: const Center(
                  child: SizedBox(
                    width: 15,
                    height: 15,
                    child: CustomPaint(
                      painter: _FilledFlamePainter(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
          );
        } else if (isToday && !isActive) {
          // Inactive today: crisp 38x38 hollow circle with #F26D1F 1.8px orange outline stroke
          circle = Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.transparent,
              border: Border.all(color: const Color(0xFFF26D1F), width: 1.8),
            ),
            child: const Center(
              child: SizedBox(
                width: 14,
                height: 14,
                child: CustomPaint(
                  painter: _OutlinedFlamePainter(
                    color: Color(0xFFF26D1F),
                    strokeWidth: 1.4,
                  ),
                ),
              ),
            ),
          );
        } else if (isActive) {
          // Other active days: signature per-day gradient circle + crisp white flame
          circle = Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [palette.start, palette.end],
              ),
            ),
            child: const Center(
              child: SizedBox(
                width: 15,
                height: 15,
                child: CustomPaint(
                  painter: _FilledFlamePainter(color: Colors.white),
                ),
              ),
            ),
          );
        } else {
          // Other inactive days: soft solid #F0F0F4 / #1C1C22 38x38 circles (NO harsh stroke)
          circle = Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? const Color(0xFF1C1C22) : const Color(0xFFF0F0F4),
            ),
          );
        }

        return Expanded(
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: Center(child: circle),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                day.dayShortLabel,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                  color: isToday
                      ? (isActive ? palette.accent : const Color(0xFFF26D1F))
                      : tokens.textMuted,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _HollowSunPainter extends CustomPainter {
  const _HollowSunPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final ringRadius = size.shortestSide * 0.21;
    final strokeW = size.shortestSide * 0.082;

    canvas.drawCircle(
      center,
      ringRadius,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round,
    );

    final rayPaint = Paint()..color = color;
    final rayW = strokeW;
    final rayH = size.shortestSide * 0.14;
    final rayOffset = ringRadius + strokeW * 0.5 + size.shortestSide * 0.075;

    for (var i = 0; i < 8; i++) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(i * math.pi / 4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-rayW / 2, -rayOffset - rayH, rayW, rayH),
          Radius.circular(rayW / 2),
        ),
        rayPaint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _HollowSunPainter oldDelegate) =>
      oldDelegate.color != color;
}

Path _buildOuterFlamePath(Size size) {
  final w = size.width;
  final h = size.height;
  return Path()
    ..moveTo(w * 0.52, h * 0.08)
    ..cubicTo(w * 0.62, h * 0.28, w * 0.84, h * 0.40, w * 0.84, h * 0.64)
    ..cubicTo(w * 0.84, h * 0.84, w * 0.68, h * 0.96, w * 0.50, h * 0.96)
    ..cubicTo(w * 0.31, h * 0.96, w * 0.16, h * 0.84, w * 0.16, h * 0.64)
    ..cubicTo(w * 0.16, h * 0.50, w * 0.23, h * 0.40, w * 0.30, h * 0.34)
    ..cubicTo(w * 0.30, h * 0.44, w * 0.34, h * 0.50, w * 0.38, h * 0.49)
    ..cubicTo(w * 0.34, h * 0.34, w * 0.40, h * 0.19, w * 0.52, h * 0.08)
    ..close();
}

class _OutlinedFlamePainter extends CustomPainter {
  const _OutlinedFlamePainter({
    required this.color,
    required this.strokeWidth,
  });

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      _buildOuterFlamePath(size),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _OutlinedFlamePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

class _FilledFlamePainter extends CustomPainter {
  const _FilledFlamePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(_buildOuterFlamePath(size), Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _FilledFlamePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _FourPointSparklePainter extends CustomPainter {
  const _FourPointSparklePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide * 0.48;
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _FourPointSparklePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _SparklesPainter extends CustomPainter {
  const _SparklesPainter({required this.color});
  final Color color;

  void _drawStar(Canvas canvas, Offset center, double r, Paint paint) {
    final path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - r)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    _drawStar(canvas, Offset(size.width * 0.24, size.height * 0.26), 6, paint);
    _drawStar(canvas, Offset(size.width * 0.68, size.height * 0.72), 5, paint);
    _drawStar(canvas, Offset(size.width * 0.80, size.height * 0.24), 7, paint);
  }

  @override
  bool shouldRepaint(covariant _SparklesPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Full-width 24-hour cubic-Bezier spline area chart ("When you listen").
/// Light: `#121215` line with `Black 22% -> Transparent` gradient fill.
/// Dark: `#FFFFFF` line with `White 24% -> Transparent` gradient fill.
class _WhenYouListenSection extends StatelessWidget {
  const _WhenYouListenSection({required this.hourlyPlays});

  final List<int> hourlyPlays;

  static String _formatHour(int h) {
    if (h == 0) return '12 AM';
    if (h == 12) return '12 PM';
    if (h < 12) return '$h AM';
    return '${h - 12} PM';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final data =
        hourlyPlays.length == 24 ? hourlyPlays : List<int>.filled(24, 0);
    final maxVal = data.fold<int>(0, math.max);
    final totalPlays = data.fold<int>(0, (s, v) => s + v);
    var peakHour = 0;
    for (var i = 1; i < 24; i++) {
      if (data[i] > data[peakHour]) peakHour = i;
    }

    final subtitle = totalPlays < 3
        ? 'Fills in as you listen'
        : 'Peak around ${_formatHour(peakHour)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'When you listen',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: tokens.textMuted,
                ),
              ),
            ),
            Flexible(
              child: Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  color: tokens.textMuted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 76,
          width: double.infinity,
          child: CustomPaint(
            painter: _HourlySplineAreaPainter(
              values: data,
              maxValue: maxVal,
              isDark: isDark,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final lbl in const ['12 AM', '6 AM', '12 PM', '6 PM', '11 PM'])
              Text(
                lbl,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: tokens.textMuted,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _HourlySplineAreaPainter extends CustomPainter {
  const _HourlySplineAreaPainter({
    required this.values,
    required this.maxValue,
    required this.isDark,
  });

  final List<int> values;
  final int maxValue;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final baselineY = h - 2;
    final lineColor = isDark ? Colors.white : const Color(0xFF111114);

    // Zero-state: clean subtle flat baseline (ZERO fake bumpy waves!)
    if (maxValue <= 0) {
      canvas.drawLine(
        Offset(0, baselineY),
        Offset(w, baselineY),
        Paint()
          ..color = lineColor.withValues(alpha: 0.18)
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round,
      );
      return;
    }

    // Crisp baseline hairline under active graph
    canvas.drawLine(
      Offset(0, baselineY),
      Offset(w, baselineY),
      Paint()
        ..color = lineColor.withValues(alpha: 0.14)
        ..strokeWidth = 0.8,
    );

    final pts = <Offset>[];
    final safeMax = maxValue.toDouble();
    for (var i = 0; i < 24; i++) {
      final x = (i / 23.0) * w;
      final norm = (values[i] / safeMax).clamp(0.0, 1.0);
      final y = baselineY - norm * (h - 10);
      pts.add(Offset(x, y));
    }

    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      final cx = (p0.dx + p1.dx) * 0.5;
      line.cubicTo(cx, p0.dy, cx, p1.dy, p1.dx, p1.dy);
    }

    final area = Path.from(line)
      ..lineTo(w, baselineY)
      ..lineTo(0, baselineY)
      ..close();

    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withValues(alpha: 0.24),
            lineColor.withValues(alpha: 0.0),
          ],
        ).createShader(Offset.zero & size),
    );

    canvas.drawPath(
      line,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _HourlySplineAreaPainter old) =>
      old.values != values || old.maxValue != maxValue || old.isDark != isDark;
}

/// 3×2 album cover mini-grid with centered single-line album titles below.
class _TopCoversMiniGrid extends StatelessWidget {
  const _TopCoversMiniGrid({
    required this.songs,
    required this.onOpenAlbum,
    required this.onSongTap,
  });

  final List<Song> songs;
  final void Function(String albumId) onOpenAlbum;
  final void Function(Song song, List<Song> queue) onSongTap;

  @override
  Widget build(BuildContext context) {
    final seenAlbums = <String>{};
    final picks = <Song>[];
    final sorted = List<Song>.of(songs)
      ..sort((a, b) => b.playCount.compareTo(a.playCount));
    for (final s in sorted) {
      final key = ArtworkRequest.dedupKeyForSong(s);
      if (seenAlbums.add(key)) picks.add(s);
      if (picks.length >= 6) break;
    }
    if (picks.isEmpty) return const SizedBox.shrink();

    final topRow = picks.take(3).toList();
    final bottomRow = picks.skip(3).take(3).toList();

    Widget buildTile(Song song) {
      final tokens = VyraTheme.of(context);
      return VyraPressScale(
        pressedScale: 0.95,
        onTap: () {
          if (song.albumId.isNotEmpty) {
            onOpenAlbum(song.albumId);
          } else {
            onSongTap(song, sorted);
          }
        },
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: VyraArtworkImage.fromSong(
                song,
                sizePx: 260,
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              song.album.isNotEmpty ? song.album : song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: tokens.textPrimary,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: i < topRow.length
                    ? buildTile(topRow[i])
                    : const SizedBox.shrink(),
              ),
            ],
          ],
        ),
        if (bottomRow.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: i < bottomRow.length
                      ? buildTile(bottomRow[i])
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}
