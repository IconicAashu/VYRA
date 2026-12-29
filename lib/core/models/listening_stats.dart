import 'package:flutter/foundation.dart';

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
