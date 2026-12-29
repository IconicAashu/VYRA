import 'package:flutter/foundation.dart';

import '../../core/models/models.dart';

@immutable
class WrappedTopSong {
  const WrappedTopSong({
    required this.songId,
    required this.title,
    required this.artist,
    required this.album,
    required this.albumId,
    required this.listenedMs,
    required this.playCount,
    required this.completedCount,
    this.contentUri = '',
    this.filePath = '',
    this.artworkUrl,
  });

  final String songId;
  final String title;
  final String artist;
  final String album;
  final String albumId;
  final int listenedMs;
  final int playCount;
  final int completedCount;
  final String contentUri;
  final String filePath;
  final String? artworkUrl;
}

@immutable
class WrappedTopArtist {
  const WrappedTopArtist({
    required this.artistId,
    required this.artistName,
    required this.albumId,
    required this.listenedMs,
    required this.playCount,
    this.contentUri = '',
    this.filePath = '',
    this.artworkUrl,
  });

  final String artistId;
  final String artistName;
  final String albumId;
  final int listenedMs;
  final int playCount;
  final String contentUri;
  final String filePath;
  final String? artworkUrl;
}

@immutable
class WrappedTopAlbum {
  const WrappedTopAlbum({
    required this.albumId,
    required this.albumTitle,
    required this.artistName,
    required this.listenedMs,
    required this.playCount,
    this.contentUri = '',
    this.filePath = '',
    this.artworkUrl,
  });

  final String albumId;
  final String albumTitle;
  final String artistName;
  final int listenedMs;
  final int playCount;
  final String contentUri;
  final String filePath;
  final String? artworkUrl;
}

@immutable
class WrappedTopGenre {
  const WrappedTopGenre({
    required this.genre,
    required this.listenedMs,
    required this.playCount,
  });

  final String genre;
  final int listenedMs;
  final int playCount;
}

@immutable
class WrappedMonthStat {
  const WrappedMonthStat({
    required this.monthNumber,
    required this.monthLabel,
    required this.monthFullLabel,
    required this.listenedMs,
    required this.songsPlayed,
  });

  final int monthNumber;
  final String monthLabel;
  final String monthFullLabel;
  final int listenedMs;
  final int songsPlayed;
}

@immutable
class VyraWrappedReport {
  const VyraWrappedReport({
    required this.year,
    required this.availableYears,
    required this.hasData,
    required this.totalListeningMs,
    required this.totalSongsPlayed,
    required this.totalCompleted,
    required this.totalSkipped,
    required this.uniqueSongsCount,
    required this.newlyDiscoveredCount,
    required this.daysListened,
    required this.longestStreakDays,
    required this.topSongs,
    required this.topArtists,
    required this.topAlbums,
    required this.topGenres,
    required this.monthlyHighlights,
    required this.peakMonth,
    required this.mostRepeatedSong,
    required this.summaryText,
  });

  final int year;
  final List<int> availableYears;
  final bool hasData;
  final int totalListeningMs;
  final int totalSongsPlayed;
  final int totalCompleted;
  final int totalSkipped;
  final int uniqueSongsCount;
  final int newlyDiscoveredCount;
  final int daysListened;
  final int longestStreakDays;
  final List<WrappedTopSong> topSongs;
  final List<WrappedTopArtist> topArtists;
  final List<WrappedTopAlbum> topAlbums;
  final List<WrappedTopGenre> topGenres;
  final List<WrappedMonthStat> monthlyHighlights;
  final WrappedMonthStat? peakMonth;
  final WrappedTopSong? mostRepeatedSong;
  final String summaryText;
}

/// 1:1 Dart port of Kotlin `WrappedAnalyticsCalculator.kt`.
class WrappedAnalyticsCalculator {
  const WrappedAnalyticsCalculator._();

  static const _shortMonths = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static const _fullMonths = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  static VyraWrappedReport buildReport({
    required List<ListeningDailyStat> dailyStats,
    required List<SongDailyListeningStat> songDailyStats,
    List<Song> librarySongs = const [],
    int? requestedYear,
    int? currentYear,
  }) {
    final nowYear = currentYear ?? DateTime.now().year;
    final songsById = {for (final s in librarySongs) s.id: s};

    final yearSet = <int>{nowYear};
    for (final d in dailyStats) {
      if (d.dateIso.length >= 4) {
        final y = int.tryParse(d.dateIso.substring(0, 4));
        if (y != null) yearSet.add(y);
      }
    }
    for (final s in songDailyStats) {
      if (s.dateIso.length >= 4) {
        final y = int.tryParse(s.dateIso.substring(0, 4));
        if (y != null) yearSet.add(y);
      }
    }
    final availableYears = yearSet.toList()..sort((a, b) => b.compareTo(a));
    final year =
        (requestedYear != null && availableYears.contains(requestedYear))
            ? requestedYear
            : nowYear;
    final yearPrefix = '$year-';

    final yearDaily =
        dailyStats.where((d) => d.dateIso.startsWith(yearPrefix)).toList();
    final yearSongs =
        songDailyStats.where((s) => s.dateIso.startsWith(yearPrefix)).toList();

    final sumDailyMs =
        yearDaily.fold<int>(0, (sum, e) => sum + e.totalListenedMs);
    final sumSongMs = yearSongs.fold<int>(0, (sum, e) => sum + e.listenedMs);
    final totalListeningMs = sumDailyMs > sumSongMs ? sumDailyMs : sumSongMs;

    final sumDailyPlays =
        yearDaily.fold<int>(0, (sum, e) => sum + e.songsPlayedCount);
    final sumSongPlays = yearSongs.fold<int>(0, (sum, e) => sum + e.playCount);
    final totalSongsPlayed =
        sumDailyPlays > sumSongPlays ? sumDailyPlays : sumSongPlays;

    final totalCompleted =
        yearSongs.fold<int>(0, (sum, e) => sum + e.completedCount);
    final totalSkipped = yearSongs.fold<int>(0, (sum, e) => sum + e.skipCount);

    // Earliest recorded year per song across all history
    final earliestYearBySongId = <String, int>{};
    for (final row in songDailyStats) {
      if (row.dateIso.length < 4) continue;
      final y = int.tryParse(row.dateIso.substring(0, 4));
      if (y == null) continue;
      final prev = earliestYearBySongId[row.songId];
      if (prev == null || y < prev) {
        earliestYearBySongId[row.songId] = y;
      }
    }

    // Group songs
    final songGroups = <String, List<SongDailyListeningStat>>{};
    for (final row in yearSongs) {
      songGroups.putIfAbsent(row.songId, () => []).add(row);
    }

    final songAgg = songGroups.entries.map((entry) {
      final rows = entry.value;
      final sample = rows.last;
      final libSong = songsById[entry.key];
      final nonEmptyArt = rows
          .map((r) => r.artworkUrl)
          .lastWhere((u) => u != null && u.isNotEmpty, orElse: () => null);
      return WrappedTopSong(
        songId: entry.key,
        title: sample.title.isNotEmpty ? sample.title : (libSong?.title ?? ''),
        artist:
            sample.artist.isNotEmpty ? sample.artist : (libSong?.artist ?? ''),
        album: sample.album.isNotEmpty ? sample.album : (libSong?.album ?? ''),
        albumId: sample.albumId.isNotEmpty
            ? sample.albumId
            : (libSong?.albumId ?? ''),
        contentUri: libSong?.contentUri ?? '',
        filePath: libSong?.filePath ?? '',
        artworkUrl: nonEmptyArt,
        listenedMs: rows.fold<int>(0, (s, r) => s + r.listenedMs),
        playCount: rows.fold<int>(0, (s, r) => s + r.playCount),
        completedCount: rows.fold<int>(0, (s, r) => s + r.completedCount),
      );
    }).toList();

    final topSongs = List<WrappedTopSong>.of(songAgg)
      ..sort((a, b) {
        final c = b.listenedMs.compareTo(a.listenedMs);
        return c != 0 ? c : b.playCount.compareTo(a.playCount);
      });
    final top5Songs = topSongs.take(5).toList(growable: false);

    WrappedTopSong? mostRepeatedSong;
    for (final s in songAgg) {
      if (s.playCount <= 0 && s.listenedMs <= 0) continue;
      if (mostRepeatedSong == null) {
        mostRepeatedSong = s;
      } else if (s.playCount > mostRepeatedSong.playCount ||
          (s.playCount == mostRepeatedSong.playCount &&
              s.listenedMs > mostRepeatedSong.listenedMs)) {
        mostRepeatedSong = s;
      }
    }

    // Group artists
    final artistGroups = <String, List<SongDailyListeningStat>>{};
    for (final row in yearSongs) {
      final name =
          row.artist.trim().isNotEmpty ? row.artist.trim() : 'Unknown Artist';
      artistGroups.putIfAbsent(name, () => []).add(row);
    }
    final topArtists = artistGroups.entries.map((entry) {
      final rows = entry.value;
      final first = rows.first;
      final libSong = rows
          .map((r) => songsById[r.songId])
          .whereType<Song>()
          .firstOrNull;
      final nonEmptyArt = rows
          .map((r) => r.artworkUrl)
          .lastWhere((u) => u != null && u.isNotEmpty, orElse: () => null);
      return WrappedTopArtist(
        artistId: first.artistId,
        artistName: entry.key,
        albumId: first.albumId.isNotEmpty
            ? first.albumId
            : (libSong?.albumId ?? ''),
        contentUri: libSong?.contentUri ?? '',
        filePath: libSong?.filePath ?? '',
        artworkUrl: nonEmptyArt,
        listenedMs: rows.fold<int>(0, (s, r) => s + r.listenedMs),
        playCount: rows.fold<int>(0, (s, r) => s + r.playCount),
      );
    }).toList()
      ..sort((a, b) {
        final c = b.listenedMs.compareTo(a.listenedMs);
        return c != 0 ? c : b.playCount.compareTo(a.playCount);
      });
    final top5Artists = topArtists.take(5).toList(growable: false);

    // Group albums
    final albumGroups = <String, List<SongDailyListeningStat>>{};
    for (final row in yearSongs) {
      if (row.album.trim().isEmpty) continue;
      final key = row.albumId.isNotEmpty ? row.albumId : row.album;
      albumGroups.putIfAbsent(key, () => []).add(row);
    }
    final topAlbums = albumGroups.entries.map((entry) {
      final rows = entry.value;
      final sample = rows.last;
      final libSong = songsById[sample.songId];
      final nonEmptyArt = rows
          .map((r) => r.artworkUrl)
          .lastWhere((u) => u != null && u.isNotEmpty, orElse: () => null);
      return WrappedTopAlbum(
        albumId: entry.key,
        albumTitle: sample.album,
        artistName: sample.artist,
        contentUri: libSong?.contentUri ?? '',
        filePath: libSong?.filePath ?? '',
        artworkUrl: nonEmptyArt,
        listenedMs: rows.fold<int>(0, (s, r) => s + r.listenedMs),
        playCount: rows.fold<int>(0, (s, r) => s + r.playCount),
      );
    }).toList()
      ..sort((a, b) {
        final c = b.listenedMs.compareTo(a.listenedMs);
        return c != 0 ? c : b.playCount.compareTo(a.playCount);
      });
    final top5Albums = topAlbums.take(5).toList(growable: false);

    // Group genres
    final genreGroups = <String, List<SongDailyListeningStat>>{};
    for (final row in yearSongs) {
      final g = row.genre.trim();
      if (g.isEmpty) continue;
      genreGroups.putIfAbsent(g, () => []).add(row);
    }
    final topGenres = genreGroups.entries
        .map(
          (e) => WrappedTopGenre(
            genre: e.key,
            listenedMs: e.value.fold<int>(0, (s, r) => s + r.listenedMs),
            playCount: e.value.fold<int>(0, (s, r) => s + r.playCount),
          ),
        )
        .toList()
      ..sort((a, b) => b.listenedMs.compareTo(a.listenedMs));
    final top3Genres = topGenres.take(3).toList(growable: false);

    // Monthly highlights
    final monthlyHighlights = List<WrappedMonthStat>.generate(12, (idx) {
      final month = idx + 1;
      final prefix = '$year-${month.toString().padLeft(2, '0')}-';
      final mDaily =
          yearDaily.where((d) => d.dateIso.startsWith(prefix)).toList();
      final mSongs =
          yearSongs.where((s) => s.dateIso.startsWith(prefix)).toList();
      final dMs = mDaily.fold<int>(0, (s, e) => s + e.totalListenedMs);
      final sMs = mSongs.fold<int>(0, (s, e) => s + e.listenedMs);
      final dPlays = mDaily.fold<int>(0, (s, e) => s + e.songsPlayedCount);
      final sPlays = mSongs.fold<int>(0, (s, e) => s + e.playCount);
      return WrappedMonthStat(
        monthNumber: month,
        monthLabel: _shortMonths[idx],
        monthFullLabel: _fullMonths[idx],
        listenedMs: dMs > sMs ? dMs : sMs,
        songsPlayed: dPlays > sPlays ? dPlays : sPlays,
      );
    });

    WrappedMonthStat? peakMonth;
    for (final m in monthlyHighlights) {
      if (m.listenedMs <= 0) continue;
      if (peakMonth == null || m.listenedMs > peakMonth.listenedMs) {
        peakMonth = m;
      }
    }

    final newlyDiscoveredCount =
        songAgg.where((s) => (earliestYearBySongId[s.songId] ?? nowYear) == year).length;

    final activeDateSet = <DateTime>{};
    for (final d in yearDaily) {
      if (d.totalListenedMs > 0 || d.songsPlayedCount > 0) {
        final parsed = DateTime.tryParse(d.dateIso);
        if (parsed != null) {
          activeDateSet.add(DateTime(parsed.year, parsed.month, parsed.day));
        }
      }
    }
    for (final s in yearSongs) {
      if (s.listenedMs > 0 || s.playCount > 0) {
        final parsed = DateTime.tryParse(s.dateIso);
        if (parsed != null) {
          activeDateSet.add(DateTime(parsed.year, parsed.month, parsed.day));
        }
      }
    }
    final activeDates = activeDateSet.toList()..sort();
    final daysListened = activeDates.length;
    var longestStreakDays = 0;
    if (activeDates.isNotEmpty) {
      var best = 1;
      var current = 1;
      for (var i = 1; i < activeDates.length; i++) {
        if (activeDates[i].difference(activeDates[i - 1]).inDays == 1) {
          current += 1;
          if (current > best) best = current;
        } else {
          current = 1;
        }
      }
      longestStreakDays = best;
    }

    final hasData = totalListeningMs > 0 || totalSongsPlayed > 0;
    final summaryText = !hasData
        ? 'No listening sessions recorded for $year yet. Play your local music in VYRA to build your real $year Wrapped.'
        : 'You listened for ${(totalListeningMs ~/ 60000).clamp(1, 1 << 30)} minutes across ${songAgg.length} tracks in $year'
            '${top5Artists.isNotEmpty ? ' with ${top5Artists.first.artistName} leading your rotation' : ''}.'
            '${peakMonth != null ? ' Your peak month was ${peakMonth.monthLabel}.' : ''}';

    return VyraWrappedReport(
      year: year,
      availableYears: availableYears,
      hasData: hasData,
      totalListeningMs: totalListeningMs,
      totalSongsPlayed: totalSongsPlayed,
      totalCompleted: totalCompleted,
      totalSkipped: totalSkipped,
      uniqueSongsCount: songAgg.length,
      newlyDiscoveredCount: newlyDiscoveredCount,
      daysListened: daysListened,
      longestStreakDays: longestStreakDays,
      topSongs: top5Songs,
      topArtists: top5Artists,
      topAlbums: top5Albums,
      topGenres: top3Genres,
      monthlyHighlights: monthlyHighlights,
      peakMonth: peakMonth,
      mostRepeatedSong: mostRepeatedSong,
      summaryText: summaryText,
    );
  }
}
