import 'package:flutter/foundation.dart';

import 'song.dart';

enum TimeOfDaySlot {
  morning('Morning'),
  afternoon('Afternoon'),
  evening('Evening'),
  night('Night');

  const TimeOfDaySlot(this.label);

  final String label;
}

@immutable
class ListeningDailyStat {
  const ListeningDailyStat({
    required this.dateIso,
    this.totalListenedMs = 0,
    this.songsPlayedCount = 0,
    this.morningMs = 0,
    this.afternoonMs = 0,
    this.eveningMs = 0,
    this.nightMs = 0,
  });

  final String dateIso;
  final int totalListenedMs;
  final int songsPlayedCount;
  final int morningMs;
  final int afternoonMs;
  final int eveningMs;
  final int nightMs;

  Map<String, Object?> toDbMap() => {
        'date_iso': dateIso,
        'total_listened_ms': totalListenedMs,
        'songs_played_count': songsPlayedCount,
        'morning_ms': morningMs,
        'afternoon_ms': afternoonMs,
        'evening_ms': eveningMs,
        'night_ms': nightMs,
      };

  factory ListeningDailyStat.fromDbMap(Map<String, Object?> map) =>
      ListeningDailyStat(
        dateIso: (map['date_iso'] as String?) ?? '',
        totalListenedMs: (map['total_listened_ms'] as int?) ?? 0,
        songsPlayedCount: (map['songs_played_count'] as int?) ?? 0,
        morningMs: (map['morning_ms'] as int?) ?? 0,
        afternoonMs: (map['afternoon_ms'] as int?) ?? 0,
        eveningMs: (map['evening_ms'] as int?) ?? 0,
        nightMs: (map['night_ms'] as int?) ?? 0,
      );

  Map<String, Object?> toBackupJson() => {
        'dateIso': dateIso,
        'totalListenedMs': totalListenedMs,
        'songsPlayedCount': songsPlayedCount,
        'morningMs': morningMs,
        'afternoonMs': afternoonMs,
        'eveningMs': eveningMs,
        'nightMs': nightMs,
      };

  factory ListeningDailyStat.fromBackupJson(Map<String, Object?> json) =>
      ListeningDailyStat(
        dateIso: (json['dateIso'] as String?) ?? '',
        totalListenedMs: (json['totalListenedMs'] as num?)?.toInt() ?? 0,
        songsPlayedCount: (json['songsPlayedCount'] as num?)?.toInt() ?? 0,
        morningMs: (json['morningMs'] as num?)?.toInt() ?? 0,
        afternoonMs: (json['afternoonMs'] as num?)?.toInt() ?? 0,
        eveningMs: (json['eveningMs'] as num?)?.toInt() ?? 0,
        nightMs: (json['nightMs'] as num?)?.toInt() ?? 0,
      );
}

@immutable
class SongDailyListeningStat {
  const SongDailyListeningStat({
    required this.dateIso,
    required this.songId,
    required this.title,
    required this.artist,
    this.artistId = '',
    this.album = '',
    this.albumId = '',
    this.artworkUrl,
    this.listenedMs = 0,
    this.playCount = 0,
    this.completedCount = 0,
    this.skipCount = 0,
    this.genre = '',
    this.firstPlayedAtMs = 0,
  });

  final String dateIso;
  final String songId;
  final String title;
  final String artist;
  final String artistId;
  final String album;
  final String albumId;
  final String? artworkUrl;
  final int listenedMs;
  final int playCount;
  final int completedCount;
  final int skipCount;
  final String genre;
  final int firstPlayedAtMs;

  Map<String, Object?> toDbMap() => {
        'date_iso': dateIso,
        'song_id': songId,
        'title': title,
        'artist': artist,
        'artist_id': artistId,
        'album': album,
        'album_id': albumId,
        'artwork_url': artworkUrl,
        'listened_ms': listenedMs,
        'play_count': playCount,
        'completed_count': completedCount,
        'skip_count': skipCount,
        'genre': genre,
        'first_played_at_ms': firstPlayedAtMs,
      };

  factory SongDailyListeningStat.fromDbMap(Map<String, Object?> map) =>
      SongDailyListeningStat(
        dateIso: (map['date_iso'] as String?) ?? '',
        songId: (map['song_id'] as String?) ?? '',
        title: (map['title'] as String?) ?? '',
        artist: (map['artist'] as String?) ?? '',
        artistId: (map['artist_id'] as String?) ?? '',
        album: (map['album'] as String?) ?? '',
        albumId: (map['album_id'] as String?) ?? '',
        artworkUrl: map['artwork_url'] as String?,
        listenedMs: (map['listened_ms'] as int?) ?? 0,
        playCount: (map['play_count'] as int?) ?? 0,
        completedCount: (map['completed_count'] as int?) ?? 0,
        skipCount: (map['skip_count'] as int?) ?? 0,
        genre: (map['genre'] as String?) ?? '',
        firstPlayedAtMs: (map['first_played_at_ms'] as int?) ?? 0,
      );

  Map<String, Object?> toBackupJson() => {
        'dateIso': dateIso,
        'songId': songId,
        'title': title,
        'artist': artist,
        'artistId': artistId,
        'album': album,
        'albumId': albumId,
        'artworkUrl': artworkUrl ?? '',
        'listenedMs': listenedMs,
        'playCount': playCount,
        'completedCount': completedCount,
        'skipCount': skipCount,
        'genre': genre,
        'firstPlayedAtMs': firstPlayedAtMs,
      };

  factory SongDailyListeningStat.fromBackupJson(Map<String, Object?> json) {
    final art = json['artworkUrl'] as String?;
    return SongDailyListeningStat(
      dateIso: (json['dateIso'] as String?) ?? '',
      songId: (json['songId'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      artist: (json['artist'] as String?) ?? '',
      artistId: (json['artistId'] as String?) ?? '',
      album: (json['album'] as String?) ?? '',
      albumId: (json['albumId'] as String?) ?? '',
      artworkUrl: (art != null && art.isNotEmpty) ? art : null,
      listenedMs: (json['listenedMs'] as num?)?.toInt() ?? 0,
      playCount: (json['playCount'] as num?)?.toInt() ?? 0,
      completedCount: (json['completedCount'] as num?)?.toInt() ?? 0,
      skipCount: (json['skipCount'] as num?)?.toInt() ?? 0,
      genre: (json['genre'] as String?) ?? '',
      firstPlayedAtMs: (json['firstPlayedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

@immutable
class ListeningStreakInfo {
  const ListeningStreakInfo({
    required this.currentStreakDays,
    required this.longestStreakDays,
    required this.todayCompleted,
    required this.todayListenedMs,
  });

  final int currentStreakDays;
  final int longestStreakDays;
  final bool todayCompleted;
  final int todayListenedMs;
}

class ListeningAnalyticsCalculator {
  const ListeningAnalyticsCalculator._();

  /// Exact parity with Kotlin ListeningAnalyticsCalculator: 10 minutes/day.
  static const int streakDailyThresholdMs = 10 * 60 * 1000;

  static TimeOfDaySlot timeOfDaySlotForHour(int hour24) {
    if (hour24 >= 5 && hour24 <= 11) return TimeOfDaySlot.morning;
    if (hour24 >= 12 && hour24 <= 16) return TimeOfDaySlot.afternoon;
    if (hour24 >= 17 && hour24 <= 20) return TimeOfDaySlot.evening;
    return TimeOfDaySlot.night;
  }

  static int playCountThresholdMs(int durationMs) {
    if (durationMs <= 0) return 30000;
    final half = durationMs ~/ 2;
    final clamped = half < 10000 ? 10000 : half;
    return clamped > 30000 ? 30000 : clamped;
  }

  static String toIsoDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static ListeningStreakInfo calculateStreak(
    List<ListeningDailyStat> dailyStats, {
    DateTime? today,
  }) {
    final now = today ?? DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final todayIso = toIsoDate(todayDate);

    final todayMs = dailyStats
            .where((e) => e.dateIso == todayIso)
            .fold<int>(0, (sum, e) => sum + e.totalListenedMs);
    final todayCompleted = todayMs >= streakDailyThresholdMs;

    final qualifying = <DateTime>[];
    for (final stat in dailyStats) {
      if (stat.totalListenedMs < streakDailyThresholdMs) continue;
      final parsed = DateTime.tryParse(stat.dateIso);
      if (parsed == null) continue;
      final normalized = DateTime(parsed.year, parsed.month, parsed.day);
      if (!normalized.isAfter(todayDate)) {
        qualifying.add(normalized);
      }
    }

    if (qualifying.isEmpty) {
      return ListeningStreakInfo(
        currentStreakDays: 0,
        longestStreakDays: 0,
        todayCompleted: false,
        todayListenedMs: todayMs,
      );
    }

    final uniqueSorted = qualifying.toSet().toList()..sort();

    var longest = 0;
    var run = 0;
    DateTime? prev;
    for (final d in uniqueSorted) {
      if (prev != null &&
          d.difference(prev).inDays == 1) {
        run++;
      } else {
        run = 1;
      }
      if (run > longest) longest = run;
      prev = d;
    }

    final qualifyingSet = uniqueSorted.toSet();
    var current = 0;
    var cursor = qualifyingSet.contains(todayDate)
        ? todayDate
        : todayDate.subtract(const Duration(days: 1));
    while (qualifyingSet.contains(cursor)) {
      current++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    return ListeningStreakInfo(
      currentStreakDays: current,
      longestStreakDays: longest,
      todayCompleted: todayCompleted,
      todayListenedMs: todayMs,
    );
  }
}

/// Time window selector for the Home `Pulse` Listening Intelligence Dashboard.
enum PulseRange {
  today('Today', 'Today'),
  week('7D', 'Last 7 days'),
  month('30D', 'Last 30 days'),
  all('All', 'All time');

  const PulseRange(this.shortLabel, this.longLabel);

  final String shortLabel;
  final String longLabel;
}

@immutable
class PulseBarDatum {
  const PulseBarDatum({
    required this.label,
    required this.detailLabel,
    required this.listenedMs,
    required this.plays,
    this.isCurrent = false,
  });

  final String label;
  final String detailLabel;
  final int listenedMs;
  final int plays;
  final bool isCurrent;
}

@immutable
class PulseHighlight {
  const PulseHighlight({
    required this.title,
    required this.subtitle,
    required this.valueLabel,
    required this.listenedMs,
    required this.playCount,
    this.song,
    this.albumId = '',
  });

  final String title;
  final String subtitle;
  final String valueLabel;
  final int listenedMs;
  final int playCount;
  final Song? song;
  final String albumId;
}

@immutable
class FormatBreakdownEntry {
  const FormatBreakdownEntry({
    required this.label,
    required this.count,
    required this.colorKey,
  });

  final String label;
  final int count;
  final String colorKey;
}

@immutable
class PulseSnapshot {
  const PulseSnapshot({
    required this.range,
    required this.rangeListenedMs,
    required this.rangePlays,
    required this.deltaPercent,
    required this.bars,
    required this.totalListenedMs,
    required this.totalPlays,
    required this.currentStreakDays,
    required this.bestStreakDays,
    required this.todayListenedMs,
    required this.dailyGoalMinutes,
    required this.peakHour,
    required this.peakPhaseLabel,
    required this.phaseShares,
    required this.completedCount,
    required this.skipCount,
    required this.finishRatePercent,
    required this.uniqueTracks,
    required this.uniqueArtists,
    required this.libraryCoveragePercent,
    required this.topTrack,
    required this.topArtist,
    required this.topAlbum,
    required this.totalSessions,
    required this.avgSessionMinutes,
    required this.lastSessionMinutes,
    required this.libraryTrackCount,
    required this.libraryDurationMs,
    required this.formatBreakdown,
  });

  final PulseRange range;
  final int rangeListenedMs;
  final int rangePlays;
  /// Strictly `null` when prior period has zero listening data.
  final int? deltaPercent;
  final List<PulseBarDatum> bars;

  final int totalListenedMs;
  final int totalPlays;
  final int currentStreakDays;
  final int bestStreakDays;
  final int todayListenedMs;
  final int dailyGoalMinutes;

  final int? peakHour;
  final String peakPhaseLabel;
  /// 4-element normalized split: `[morning, afternoon, evening, night]`.
  final List<double> phaseShares;

  final int completedCount;
  final int skipCount;
  final int? finishRatePercent;

  final int uniqueTracks;
  final int uniqueArtists;
  final int libraryCoveragePercent;

  final PulseHighlight? topTrack;
  final PulseHighlight? topArtist;
  final PulseHighlight? topAlbum;

  final int totalSessions;
  final int avgSessionMinutes;
  final int lastSessionMinutes;

  final int libraryTrackCount;
  final int libraryDurationMs;
  final List<FormatBreakdownEntry> formatBreakdown;
}

class PulseAnalyticsCalculator {
  const PulseAnalyticsCalculator._();

  static const int sessionGapMs = 15 * 60 * 1000;
  static const List<String> _weekdayShort = [
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
    'S',
  ];
  static const List<String> _weekdayFull = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];
  static const List<String> _monthShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String formatShortDuration(int ms) {
    final totalMin = (ms / 60000).floor();
    if (totalMin < 60) return '${totalMin}m';
    final hours = totalMin ~/ 60;
    final rem = totalMin % 60;
    if (hours < 10) {
      return rem == 0 ? '${hours}h' : '${hours}h ${rem}m';
    }
    return '${(totalMin / 60.0).toStringAsFixed(1)}h';
  }

  static String formatHour12(int hour24) {
    final h = hour24 % 24;
    if (h == 0) return '12 AM';
    if (h < 12) return '$h AM';
    if (h == 12) return '12 PM';
    return '${h - 12} PM';
  }

  static String classifyFormat(Song song) {
    final rawFmt = song.formatLabel.trim().toLowerCase();
    final path = song.filePath.trim().toLowerCase();
    final ext = path.contains('.') ? path.split('.').last : '';
    final token = rawFmt.isNotEmpty ? rawFmt : ext;

    if (token.contains('flac') ||
        token.contains('wav') ||
        token.contains('alac') ||
        token.contains('aiff') ||
        token.contains('pcm')) {
      return 'FLAC';
    }
    if (token.contains('mp3') || token.contains('mpeg')) {
      return 'MP3';
    }
    if (token.contains('m4a') ||
        token.contains('aac') ||
        token.contains('mp4')) {
      return 'AAC';
    }
    if (token.contains('ogg') || token.contains('opus')) {
      return 'OGG';
    }
    return 'Other';
  }

  static List<FormatBreakdownEntry> buildFormatBreakdown(List<Song> songs) {
    if (songs.isEmpty) return const [];
    final counts = <String, int>{};
    for (final s in songs) {
      final bucket = classifyFormat(s);
      counts[bucket] = (counts[bucket] ?? 0) + 1;
    }
    const order = ['FLAC', 'MP3', 'AAC', 'OGG', 'Other'];
    const colorKeys = {
      'FLAC': 'lossless',
      'MP3': 'mp3',
      'AAC': 'aac',
      'OGG': 'ogg',
      'Other': 'other',
    };
    return [
      for (final key in order)
        if ((counts[key] ?? 0) > 0)
          FormatBreakdownEntry(
            label: key,
            count: counts[key]!,
            colorKey: colorKeys[key]!,
          ),
    ];
  }

  /// Groups play timestamps separated by `< 15 min` into listening sessions.
  static ({int totalSessions, int avgMinutes, int lastMinutes})
      computeSessions(List<int> timestampsMs) {
    if (timestampsMs.isEmpty) {
      return (totalSessions: 0, avgMinutes: 0, lastMinutes: 0);
    }
    final sorted = List<int>.of(timestampsMs.where((t) => t > 0))..sort();
    if (sorted.isEmpty) {
      return (totalSessions: 0, avgMinutes: 0, lastMinutes: 0);
    }

    final durationsMs = <int>[];
    var start = sorted.first;
    var prev = sorted.first;
    for (var i = 1; i < sorted.length; i++) {
      final cur = sorted[i];
      if (cur - prev <= sessionGapMs) {
        prev = cur;
      } else {
        // Add ~3 min for the final track of a session (conservative floor).
        durationsMs.add((prev - start) + 180000);
        start = cur;
        prev = cur;
      }
    }
    durationsMs.add((prev - start) + 180000);

    final totalMs = durationsMs.fold<int>(0, (a, b) => a + b);
    final avgMin = (totalMs / durationsMs.length / 60000).round().clamp(1, 999);
    final lastMin = (durationsMs.last / 60000).round().clamp(1, 999);
    return (
      totalSessions: durationsMs.length,
      avgMinutes: avgMin,
      lastMinutes: lastMin,
    );
  }

  static PulseSnapshot buildSnapshot({
    required PulseRange range,
    required List<ListeningDailyStat> dailyStats,
    required List<SongDailyListeningStat> songDailyStats,
    required List<int> hourlyListenedMs,
    required List<int> sessionTimestampsMs,
    required List<Song> librarySongs,
    required int dailyGoalMinutes,
    required int persistedBestStreakDays,
    DateTime? today,
  }) {
    final now = today ?? DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final todayIso = ListeningAnalyticsCalculator.toIsoDate(todayDate);

    // Build daily map capped to 365 days for rolling Pulse metrics,
    // while keeping full totals across all rows.
    final dailyByIso = <String, ListeningDailyStat>{};
    var allTotalMs = 0;
    var allTotalPlays = 0;
    for (final d in dailyStats) {
      allTotalMs += d.totalListenedMs;
      allTotalPlays += d.songsPlayedCount;
      final prev = dailyByIso[d.dateIso];
      if (prev == null) {
        dailyByIso[d.dateIso] = d;
      } else {
        dailyByIso[d.dateIso] = ListeningDailyStat(
          dateIso: d.dateIso,
          totalListenedMs: prev.totalListenedMs + d.totalListenedMs,
          songsPlayedCount: prev.songsPlayedCount + d.songsPlayedCount,
          morningMs: prev.morningMs + d.morningMs,
          afternoonMs: prev.afternoonMs + d.afternoonMs,
          eveningMs: prev.eveningMs + d.eveningMs,
          nightMs: prev.nightMs + d.nightMs,
        );
      }
    }

    final streak = ListeningAnalyticsCalculator.calculateStreak(
      dailyStats,
      today: todayDate,
    );
    final bestStreak = streak.longestStreakDays > persistedBestStreakDays
        ? streak.longestStreakDays
        : persistedBestStreakDays;

    // Range boundaries (inclusive)
    DateTime? startDate;
    DateTime? prevStartDate;
    DateTime? prevEndDate;
    switch (range) {
      case PulseRange.today:
        startDate = todayDate;
        prevStartDate = todayDate.subtract(const Duration(days: 1));
        prevEndDate = prevStartDate;
      case PulseRange.week:
        startDate = todayDate.subtract(const Duration(days: 6));
        prevStartDate = todayDate.subtract(const Duration(days: 13));
        prevEndDate = todayDate.subtract(const Duration(days: 7));
      case PulseRange.month:
        startDate = todayDate.subtract(const Duration(days: 29));
        prevStartDate = todayDate.subtract(const Duration(days: 59));
        prevEndDate = todayDate.subtract(const Duration(days: 30));
      case PulseRange.all:
        startDate = null;
        prevStartDate = null;
        prevEndDate = null;
    }

    final startIso =
        startDate != null ? ListeningAnalyticsCalculator.toIsoDate(startDate) : null;
    final prevStartIso = prevStartDate != null
        ? ListeningAnalyticsCalculator.toIsoDate(prevStartDate)
        : null;
    final prevEndIso = prevEndDate != null
        ? ListeningAnalyticsCalculator.toIsoDate(prevEndDate)
        : null;

    var rangeMs = 0;
    var rangePlays = 0;
    var prevMs = 0;
    var mSum = 0;
    var aSum = 0;
    var eSum = 0;
    var nSum = 0;

    for (final entry in dailyByIso.entries) {
      final iso = entry.key;
      final stat = entry.value;
      final inRange = startIso == null ||
          (iso.compareTo(startIso) >= 0 && iso.compareTo(todayIso) <= 0);
      if (inRange) {
        rangeMs += stat.totalListenedMs;
        rangePlays += stat.songsPlayedCount;
        mSum += stat.morningMs;
        aSum += stat.afternoonMs;
        eSum += stat.eveningMs;
        nSum += stat.nightMs;
      }
      if (prevStartIso != null &&
          prevEndIso != null &&
          iso.compareTo(prevStartIso) >= 0 &&
          iso.compareTo(prevEndIso) <= 0) {
        prevMs += stat.totalListenedMs;
      }
    }

    final int? deltaPct = prevMs > 0
        ? (((rangeMs - prevMs) * 100) / prevMs).round().clamp(-99, 999)
        : null;

    // Interactive chart bars
    final bars = <PulseBarDatum>[];
    if (range == PulseRange.today || range == PulseRange.week) {
      for (var i = 6; i >= 0; i--) {
        final day = todayDate.subtract(Duration(days: i));
        final iso = ListeningAnalyticsCalculator.toIsoDate(day);
        final stat = dailyByIso[iso];
        bars.add(
          PulseBarDatum(
            label: _weekdayShort[day.weekday - 1],
            detailLabel:
                '${_weekdayFull[day.weekday - 1]} ${day.day} ${_monthShort[day.month - 1]}',
            listenedMs: stat?.totalListenedMs ?? 0,
            plays: stat?.songsPlayedCount ?? 0,
            isCurrent: i == 0,
          ),
        );
      }
    } else if (range == PulseRange.month) {
      // 10 crisp 3-day buckets spanning the last 30 days.
      for (var b = 9; b >= 0; b--) {
        final bucketEnd = todayDate.subtract(Duration(days: b * 3));
        final bucketStart = bucketEnd.subtract(const Duration(days: 2));
        var ms = 0;
        var plays = 0;
        for (var offset = 0; offset < 3; offset++) {
          final d = bucketStart.add(Duration(days: offset));
          final stat = dailyByIso[ListeningAnalyticsCalculator.toIsoDate(d)];
          if (stat != null) {
            ms += stat.totalListenedMs;
            plays += stat.songsPlayedCount;
          }
        }
        bars.add(
          PulseBarDatum(
            label: '${bucketEnd.day}',
            detailLabel:
                '${bucketStart.day}–${bucketEnd.day} ${_monthShort[bucketEnd.month - 1]}',
            listenedMs: ms,
            plays: plays,
            isCurrent: b == 0,
          ),
        );
      }
    } else {
      // Monthly rollups up to 12 most recent months with data (or last 7 months).
      final byMonth = <String, ({int ms, int plays})>{};
      for (final d in dailyByIso.values) {
        if (d.dateIso.length < 7) continue;
        final ym = d.dateIso.substring(0, 7);
        final prev = byMonth[ym] ?? (ms: 0, plays: 0);
        byMonth[ym] = (
          ms: prev.ms + d.totalListenedMs,
          plays: prev.plays + d.songsPlayedCount,
        );
      }
      final months = <DateTime>[];
      for (var i = 6; i >= 0; i--) {
        months.add(DateTime(todayDate.year, todayDate.month - i, 1));
      }
      for (var i = 0; i < months.length; i++) {
        final m = months[i];
        final ym = '${m.year.toString().padLeft(4, '0')}-${m.month.toString().padLeft(2, '0')}';
        final agg = byMonth[ym];
        bars.add(
          PulseBarDatum(
            label: _monthShort[m.month - 1],
            detailLabel: '${_monthShort[m.month - 1]} ${m.year}',
            listenedMs: agg?.ms ?? 0,
            plays: agg?.plays ?? 0,
            isCurrent: i == months.length - 1,
          ),
        );
      }
    }

    // Peak hour & 4-phase split (real hourly_plays.listened_ms, falling back to daily slots if hourly empty).
    int? peakHour;
    var peakVal = 0;
    for (var h = 0; h < hourlyListenedMs.length && h < 24; h++) {
      if (hourlyListenedMs[h] > peakVal) {
        peakVal = hourlyListenedMs[h];
        peakHour = h;
      }
    }

    var phaseM = mSum;
    var phaseA = aSum;
    var phaseE = eSum;
    var phaseN = nSum;
    if (phaseM + phaseA + phaseE + phaseN == 0 && peakVal > 0) {
      for (var h = 0; h < hourlyListenedMs.length && h < 24; h++) {
        final v = hourlyListenedMs[h];
        switch (ListeningAnalyticsCalculator.timeOfDaySlotForHour(h)) {
          case TimeOfDaySlot.morning:
            phaseM += v;
          case TimeOfDaySlot.afternoon:
            phaseA += v;
          case TimeOfDaySlot.evening:
            phaseE += v;
          case TimeOfDaySlot.night:
            phaseN += v;
        }
      }
    }
    final phaseTotal = phaseM + phaseA + phaseE + phaseN;
    final phaseShares = phaseTotal > 0
        ? <double>[
            phaseM / phaseTotal,
            phaseA / phaseTotal,
            phaseE / phaseTotal,
            phaseN / phaseTotal,
          ]
        : const <double>[0, 0, 0, 0];

    String peakPhaseLabel = 'No plays yet';
    if (phaseTotal > 0) {
      var bestIdx = 0;
      var bestVal = phaseM;
      if (phaseA > bestVal) {
        bestVal = phaseA;
        bestIdx = 1;
      }
      if (phaseE > bestVal) {
        bestVal = phaseE;
        bestIdx = 2;
      }
      if (phaseN > bestVal) {
        bestIdx = 3;
      }
      peakPhaseLabel = switch (bestIdx) {
        0 => 'Morning flow',
        1 => 'Afternoon groove',
        2 => 'Evening listener',
        _ => 'Night owl',
      };
    }

    // Per-window song/artist/album highlights + completion/skip rate + discovery
    final songById = {for (final s in librarySongs) s.id: s};
    var completedSum = 0;
    var skipSum = 0;
    final trackAgg = <String, ({int ms, int plays, SongDailyListeningStat sample})>{};
    final artistAgg = <String, ({int ms, int plays, SongDailyListeningStat sample})>{};
    final albumAgg = <String, ({int ms, int plays, SongDailyListeningStat sample})>{};
    final uniqueTrackIds = <String>{};
    final uniqueArtistNames = <String>{};

    for (final sds in songDailyStats) {
      final inRange = startIso == null ||
          (sds.dateIso.compareTo(startIso) >= 0 &&
              sds.dateIso.compareTo(todayIso) <= 0);
      if (!inRange) continue;
      completedSum += sds.completedCount;
      skipSum += sds.skipCount;
      if (sds.playCount > 0 || sds.listenedMs > 0) {
        uniqueTrackIds.add(sds.songId);
        final artistKey = sds.artist.trim().toLowerCase();
        if (artistKey.isNotEmpty) uniqueArtistNames.add(artistKey);

        final prevT = trackAgg[sds.songId];
        trackAgg[sds.songId] = (
          ms: (prevT?.ms ?? 0) + sds.listenedMs,
          plays: (prevT?.plays ?? 0) + sds.playCount,
          sample: prevT?.sample ?? sds,
        );

        if (artistKey.isNotEmpty) {
          final prevA = artistAgg[artistKey];
          artistAgg[artistKey] = (
            ms: (prevA?.ms ?? 0) + sds.listenedMs,
            plays: (prevA?.plays ?? 0) + sds.playCount,
            sample: prevA?.sample ?? sds,
          );
        }

        final albumKey = sds.albumId.isNotEmpty
            ? sds.albumId
            : sds.album.trim().toLowerCase();
        if (albumKey.isNotEmpty) {
          final prevAl = albumAgg[albumKey];
          albumAgg[albumKey] = (
            ms: (prevAl?.ms ?? 0) + sds.listenedMs,
            plays: (prevAl?.plays ?? 0) + sds.playCount,
            sample: prevAl?.sample ?? sds,
          );
        }
      }
    }

    final trackedEvents = completedSum + skipSum;
    final int? finishRatePct = trackedEvents > 0
        ? ((completedSum * 100) / trackedEvents).round().clamp(0, 100)
        : null;

    PulseHighlight? topTrack;
    if (trackAgg.isNotEmpty) {
      final sorted = trackAgg.values.toList()
        ..sort((a, b) {
          final p = b.plays.compareTo(a.plays);
          return p != 0 ? p : b.ms.compareTo(a.ms);
        });
      final best = sorted.first;
      final matched = songById[best.sample.songId];
      topTrack = PulseHighlight(
        title: matched?.title ?? best.sample.title,
        subtitle: matched?.artist ?? best.sample.artist,
        valueLabel: '${best.plays} ${best.plays == 1 ? 'play' : 'plays'}',
        listenedMs: best.ms,
        playCount: best.plays,
        song: matched,
        albumId: matched?.albumId ?? best.sample.albumId,
      );
    }

    PulseHighlight? topArtist;
    if (artistAgg.isNotEmpty) {
      final sorted = artistAgg.values.toList()
        ..sort((a, b) {
          final m = b.ms.compareTo(a.ms);
          return m != 0 ? m : b.plays.compareTo(a.plays);
        });
      final best = sorted.first;
      final matched = songById[best.sample.songId];
      topArtist = PulseHighlight(
        title: matched?.artist ?? best.sample.artist,
        subtitle: '${best.plays} ${best.plays == 1 ? 'play' : 'plays'}',
        valueLabel: formatShortDuration(best.ms),
        listenedMs: best.ms,
        playCount: best.plays,
        song: matched,
        albumId: matched?.albumId ?? best.sample.albumId,
      );
    }

    PulseHighlight? topAlbum;
    if (albumAgg.isNotEmpty) {
      final sorted = albumAgg.values.toList()
        ..sort((a, b) {
          final p = b.plays.compareTo(a.plays);
          return p != 0 ? p : b.ms.compareTo(a.ms);
        });
      final best = sorted.first;
      final matched = songById[best.sample.songId];
      final title = matched?.album.isNotEmpty == true
          ? matched!.album
          : (best.sample.album.isNotEmpty ? best.sample.album : best.sample.title);
      topAlbum = PulseHighlight(
        title: title,
        subtitle: matched?.artist ?? best.sample.artist,
        valueLabel: '${best.plays} ${best.plays == 1 ? 'play' : 'plays'}',
        listenedMs: best.ms,
        playCount: best.plays,
        song: matched,
        albumId: matched?.albumId ?? best.sample.albumId,
      );
    }

    final coveragePct = librarySongs.isNotEmpty
        ? ((uniqueTrackIds.length * 100) / librarySongs.length)
            .round()
            .clamp(0, 100)
        : 0;

    final sessions = computeSessions(sessionTimestampsMs);
    final libraryDurationMs = librarySongs.fold<int>(
      0,
      (sum, s) => sum + (s.durationMs > 0 ? s.durationMs : 0),
    );

    return PulseSnapshot(
      range: range,
      rangeListenedMs: rangeMs,
      rangePlays: rangePlays,
      deltaPercent: deltaPct,
      bars: bars,
      totalListenedMs: allTotalMs,
      totalPlays: allTotalPlays,
      currentStreakDays: streak.currentStreakDays,
      bestStreakDays: bestStreak,
      todayListenedMs: streak.todayListenedMs,
      dailyGoalMinutes: dailyGoalMinutes.clamp(5, 240),
      peakHour: peakHour,
      peakPhaseLabel: peakPhaseLabel,
      phaseShares: phaseShares,
      completedCount: completedSum,
      skipCount: skipSum,
      finishRatePercent: finishRatePct,
      uniqueTracks: uniqueTrackIds.length,
      uniqueArtists: uniqueArtistNames.length,
      libraryCoveragePercent: coveragePct,
      topTrack: topTrack,
      topArtist: topArtist,
      topAlbum: topAlbum,
      totalSessions: sessions.totalSessions,
      avgSessionMinutes: sessions.avgMinutes,
      lastSessionMinutes: sessions.lastMinutes,
      libraryTrackCount: librarySongs.length,
      libraryDurationMs: libraryDurationMs,
      formatBreakdown: buildFormatBreakdown(librarySongs),
    );
  }
}
