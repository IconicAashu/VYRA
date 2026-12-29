import 'package:flutter/foundation.dart';

import 'library_models.dart';
import 'listening_stats.dart';
import 'song.dart';

@immutable
class FolderGroup {
  const FolderGroup({
    required this.name,
    required this.path,
    required this.songs,
  });

  final String name;
  final String path;
  final List<Song> songs;
}

@immutable
class GenreGroup {
  const GenreGroup({
    required this.name,
    required this.songs,
  });

  final String name;
  final List<Song> songs;
}

@immutable
class FormatGroup {
  const FormatGroup({
    required this.formatLabel,
    required this.songs,
  });

  final String formatLabel;
  final List<Song> songs;
}

@immutable
class SmartMix {
  const SmartMix({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.songs,
    required this.gradientColors,
  });

  final String id;
  final String title;
  final String subtitle;
  final List<Song> songs;
  final List<int> gradientColors;
}

@immutable
class ArtistListEntry {
  const ArtistListEntry({
    required this.summary,
    required this.albumCount,
    required this.songCount,
    required this.totalPlays,
    this.representativeAlbumId = '',
    this.representativeContentUri = '',
    this.representativeFilePath = '',
  });

  final ArtistSummary summary;
  final int albumCount;
  final int songCount;
  final int totalPlays;
  final String representativeAlbumId;
  final String representativeContentUri;
  final String representativeFilePath;

  String get subtitle {
    final albumWord = albumCount == 1 ? 'album' : 'albums';
    final songWord = songCount == 1 ? 'song' : 'songs';
    return '$albumCount $albumWord · $songCount $songWord';
  }
}

@immutable
class DailyListeningPoint {
  const DailyListeningPoint({
    required this.dateIso,
    required this.weekday,
    required this.dayShortLabel,
    required this.totalMs,
    required this.isToday,
    required this.meetsStreakGoal,
  });

  final String dateIso;
  final int weekday; // DateTime.sunday=7, monday=1..saturday=6
  final String dayShortLabel;
  final int totalMs;
  final bool isToday;
  final bool meetsStreakGoal;
}

@immutable
class OnRepeatTrack {
  const OnRepeatTrack({
    required this.songId,
    required this.title,
    required this.artist,
    required this.albumId,
    required this.playCount,
    required this.listenedMs,
  });

  final String songId;
  final String title;
  final String artist;
  final String albumId;
  final int playCount;
  final int listenedMs;
}

@immutable
class ListeningDashboardData {
  const ListeningDashboardData({
    this.weeklyTotalMs = 0,
    this.previousWeekMs = 0,
    this.deltaPercent,
    this.weeklyDays = const [],
    this.streak = const ListeningStreakInfo(
      currentStreakDays: 0,
      longestStreakDays: 0,
      todayCompleted: false,
      todayListenedMs: 0,
    ),
    this.onRepeatTracks = const [],
    this.weeklyTopArtist,
    this.allTimePlays = 0,
    this.allTimeMs = 0,
    this.morningMs = 0,
    this.afternoonMs = 0,
    this.eveningMs = 0,
    this.nightMs = 0,
  });

  final int weeklyTotalMs;
  final int previousWeekMs;
  final int? deltaPercent;
  final List<DailyListeningPoint> weeklyDays;
  final ListeningStreakInfo streak;
  final List<OnRepeatTrack> onRepeatTracks;
  final String? weeklyTopArtist;
  final int allTimePlays;
  final int allTimeMs;
  final int morningMs;
  final int afternoonMs;
  final int eveningMs;
  final int nightMs;
}

@immutable
class AggregatedLibrary {
  const AggregatedLibrary({
    required this.songs,
    required this.albums,
    required this.artists,
    required this.genres,
    required this.folders,
    required this.formats,
    required this.smartMixes,
    required this.mostPlayed,
    required this.recentlyAdded,
  });

  final List<Song> songs;
  final List<Album> albums;
  final List<ArtistListEntry> artists;
  final List<GenreGroup> genres;
  final List<FolderGroup> folders;
  final List<FormatGroup> formats;
  final List<SmartMix> smartMixes;
  final List<Song> mostPlayed;
  final List<Song> recentlyAdded;

  static const empty = AggregatedLibrary(
    songs: [],
    albums: [],
    artists: [],
    genres: [],
    folders: [],
    formats: [],
    smartMixes: [],
    mostPlayed: [],
    recentlyAdded: [],
  );
}

class LibraryAggregator {
  const LibraryAggregator._();

  static String normalize(String input) =>
      input.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  static String formatArtistCounts({
    required int albumCount,
    required int songCount,
  }) {
    final albumWord = albumCount == 1 ? 'album' : 'albums';
    final songWord = songCount == 1 ? 'song' : 'songs';
    return '$albumCount $albumWord · $songCount $songWord';
  }

  static AggregatedLibrary build(List<Song> songs) {
    if (songs.isEmpty) return AggregatedLibrary.empty;

    // Albums grouped by albumId (fallback album title + artist)
    final albumMap = <String, List<Song>>{};
    for (final s in songs) {
      final key = (s.albumId.isNotEmpty && s.albumId != '0')
          ? s.albumId
          : '${normalize(s.album)}::${normalize(s.artist)}';
      albumMap.putIfAbsent(key, () => []).add(s);
    }
    final albums = albumMap.entries.map((entry) {
      final tracks = List<Song>.of(entry.value)
        ..sort((a, b) {
          final dc = a.discNumber.compareTo(b.discNumber);
          if (dc != 0) return dc;
          final tc = a.trackNumber.compareTo(b.trackNumber);
          if (tc != 0) return tc;
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        });
      final first = tracks.first;
      final yearVal = tracks
          .map((t) => t.year)
          .firstWhere((y) => y > 0, orElse: () => 0);
      return Album(
        id: entry.key,
        title: first.album.isNotEmpty ? first.album : 'Unknown Album',
        artist: first.albumArtist.isNotEmpty ? first.albumArtist : first.artist,
        artistId: first.artistId,
        releaseYear: yearVal > 0 ? yearVal.toString() : '',
        genre: first.genre,
        artworkUri: first.artworkUri,
        tracks: tracks,
      );
    }).toList()
      ..sort((a, b) => normalize(a.title).compareTo(normalize(b.title)));

    // Artists grouped by artistId/name
    final artistMap = <String, List<Song>>{};
    for (final s in songs) {
      final name = s.artist.trim().isNotEmpty ? s.artist.trim() : 'Unknown Artist';
      final key = normalize(name);
      artistMap.putIfAbsent(key, () => []).add(s);
    }
    final artists = artistMap.entries.map((entry) {
      final tracks = entry.value;
      final first = tracks.first;
      final displayName =
          first.artist.trim().isNotEmpty ? first.artist.trim() : 'Unknown Artist';
      final artistAlbums = tracks
          .map((t) => (t.albumId.isNotEmpty && t.albumId != '0')
              ? t.albumId
              : normalize(t.album))
          .toSet();
      final totalPlays = tracks.fold<int>(0, (sum, s) => sum + s.playCount);
      final rep = tracks.firstWhere(
        (t) => t.albumId.isNotEmpty && t.albumId != '0',
        orElse: () => first,
      );
      return ArtistListEntry(
        summary: ArtistSummary(
          id: first.artistId.isNotEmpty ? first.artistId : entry.key,
          name: displayName,
          artworkUri: rep.artworkUri,
        ),
        albumCount: artistAlbums.length,
        songCount: tracks.length,
        totalPlays: totalPlays,
        representativeAlbumId: rep.albumId,
        representativeContentUri: rep.contentUri,
        representativeFilePath: rep.filePath,
      );
    }).toList()
      ..sort(
        (a, b) =>
            normalize(a.summary.name).compareTo(normalize(b.summary.name)),
      );

    // Genres
    final genreMap = <String, List<Song>>{};
    for (final s in songs) {
      final g = s.genre.trim();
      if (g.isEmpty) continue;
      genreMap.putIfAbsent(g, () => []).add(s);
    }
    final genres = genreMap.entries
        .map((e) => GenreGroup(name: e.key, songs: e.value))
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    // Folders
    final folderMap = <String, List<Song>>{};
    for (final s in songs) {
      final fp = s.folderPath.isNotEmpty ? s.folderPath : 'Device Storage';
      folderMap.putIfAbsent(fp, () => []).add(s);
    }
    final folders = folderMap.entries.map((e) {
      final name = e.value.first.folderName.isNotEmpty
          ? e.value.first.folderName
          : e.key.split('/').last;
      return FolderGroup(name: name, path: e.key, songs: e.value);
    }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    // Codec Format Groups (M4A, MP3, FLAC, AAC, OGG, etc.)
    final formatMap = <String, List<Song>>{};
    for (final s in songs) {
      final label = s.formatLabel.trim().isNotEmpty
          ? s.formatLabel.trim().toUpperCase()
          : 'AUDIO';
      formatMap.putIfAbsent(label, () => []).add(s);
    }
    final formats = formatMap.entries
        .map((e) => FormatGroup(formatLabel: e.key, songs: e.value))
        .toList()
      ..sort((a, b) => b.songs.length.compareTo(a.songs.length));

    final mostPlayed = List<Song>.of(songs)
      ..sort((a, b) {
        final pc = b.playCount.compareTo(a.playCount);
        if (pc != 0) return pc;
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      });

    final recentlyAdded = List<Song>.of(songs)
      ..sort((a, b) => b.dateAdded.compareTo(a.dateAdded));

    final neverPlayed = songs.where((s) => s.playCount == 0).toList();
    final rediscover = List<Song>.of(songs.reversed);
    final onRepeat = mostPlayed.where((s) => s.playCount > 0).take(25).toList();

    final smartMixes = <SmartMix>[
      SmartMix(
        id: 'mix_today',
        title: "Today's Mix",
        subtitle: '${songs.length.clamp(0, 25)} tracks picked for now',
        songs: songs.take(25).toList(),
        gradientColors: const [0xFF5B45E0, 0xFF281F63],
      ),
      SmartMix(
        id: 'mix_never',
        title: 'Never Played',
        subtitle: '${neverPlayed.length} fresh tracks waiting',
        songs: neverPlayed.isNotEmpty ? neverPlayed : songs.take(20).toList(),
        gradientColors: const [0xFF0D9488, 0xFF0B4F4A],
      ),
      SmartMix(
        id: 'mix_rediscover',
        title: 'Rediscover',
        subtitle: 'Gems from your offline vault',
        songs: rediscover.take(25).toList(),
        gradientColors: const [0xFFE54A0D, 0xFF7D2407],
      ),
      SmartMix(
        id: 'mix_repeat',
        title: 'On Repeat',
        subtitle: onRepeat.isNotEmpty
            ? 'Your ${onRepeat.length} most replayed songs'
            : 'Play tracks to build your repeat mix',
        songs: onRepeat.isNotEmpty ? onRepeat : mostPlayed.take(20).toList(),
        gradientColors: const [0xFFD93678, 0xFF5A1638],
      ),
    ];

    return AggregatedLibrary(
      songs: songs,
      albums: albums,
      artists: artists,
      genres: genres,
      folders: folders,
      formats: formats,
      smartMixes: smartMixes,
      mostPlayed: mostPlayed,
      recentlyAdded: recentlyAdded,
    );
  }

  static ListeningDashboardData buildDashboard({
    required List<ListeningDailyStat> dailyStats,
    required List<SongDailyListeningStat> songDailyStats,
    DateTime? today,
  }) {
    final now = today ?? DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final daysFromSunday = todayDate.weekday % 7;
    final weekStart = todayDate.subtract(Duration(days: daysFromSunday));
    final prevWeekStart = weekStart.subtract(const Duration(days: 7));
    final prevWeekEnd = weekStart.subtract(const Duration(days: 1));

    final byDate = {for (final d in dailyStats) d.dateIso: d};

    const labels = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    final weeklyDays = <DailyListeningPoint>[];
    var weeklyTotalMs = 0;

    for (var i = 0; i < 7; i++) {
      final date = weekStart.add(Duration(days: i));
      final iso = ListeningAnalyticsCalculator.toIsoDate(date);
      final ms = byDate[iso]?.totalListenedMs ?? 0;
      weeklyTotalMs += ms;
      weeklyDays.add(
        DailyListeningPoint(
          dateIso: iso,
          weekday: date.weekday,
          dayShortLabel: labels[i],
          totalMs: ms,
          isToday: date == todayDate,
          meetsStreakGoal:
              ms >= ListeningAnalyticsCalculator.streakDailyThresholdMs,
        ),
      );
    }

    var previousWeekMs = 0;
    for (final stat in dailyStats) {
      final parsed = DateTime.tryParse(stat.dateIso);
      if (parsed == null) continue;
      final norm = DateTime(parsed.year, parsed.month, parsed.day);
      if (!norm.isBefore(prevWeekStart) && !norm.isAfter(prevWeekEnd)) {
        previousWeekMs += stat.totalListenedMs;
      }
    }
    final deltaPercent = previousWeekMs > 0
        ? (((weeklyTotalMs - previousWeekMs) / previousWeekMs) * 100).round()
        : null;

    final startIso = ListeningAnalyticsCalculator.toIsoDate(weekStart);
    final endIso =
        ListeningAnalyticsCalculator.toIsoDate(weekStart.add(const Duration(days: 6)));
    final weekSongs = songDailyStats
        .where((s) => s.dateIso.compareTo(startIso) >= 0 && s.dateIso.compareTo(endIso) <= 0)
        .toList();

    final repeatMap = <String, OnRepeatTrack>{};
    final artistMs = <String, int>{};
    for (final row in weekSongs) {
      final prev = repeatMap[row.songId];
      repeatMap[row.songId] = OnRepeatTrack(
        songId: row.songId,
        title: row.title,
        artist: row.artist,
        albumId: row.albumId,
        playCount: (prev?.playCount ?? 0) + row.playCount,
        listenedMs: (prev?.listenedMs ?? 0) + row.listenedMs,
      );
      if (row.artist.isNotEmpty && row.artist != 'Unknown Artist') {
        artistMs[row.artist] = (artistMs[row.artist] ?? 0) + row.listenedMs;
      }
    }
    final onRepeat = repeatMap.values
        .where((t) => t.playCount > 0)
        .toList()
      ..sort((a, b) {
        final pc = b.playCount.compareTo(a.playCount);
        if (pc != 0) return pc;
        return b.listenedMs.compareTo(a.listenedMs);
      });

    String? topArtist;
    var bestArtistMs = 0;
    artistMs.forEach((name, ms) {
      if (ms > bestArtistMs) {
        bestArtistMs = ms;
        topArtist = name;
      }
    });

    final streak = ListeningAnalyticsCalculator.calculateStreak(
      dailyStats,
      today: todayDate,
    );

    return ListeningDashboardData(
      weeklyTotalMs: weeklyTotalMs,
      previousWeekMs: previousWeekMs,
      deltaPercent: deltaPercent,
      weeklyDays: weeklyDays,
      streak: streak,
      onRepeatTracks: onRepeat.take(5).toList(),
      weeklyTopArtist: topArtist,
      allTimePlays: songDailyStats.fold<int>(0, (sum, s) => sum + s.playCount),
      allTimeMs: dailyStats.fold<int>(0, (sum, d) => sum + d.totalListenedMs),
      morningMs: dailyStats.fold<int>(0, (sum, d) => sum + d.morningMs),
      afternoonMs: dailyStats.fold<int>(0, (sum, d) => sum + d.afternoonMs),
      eveningMs: dailyStats.fold<int>(0, (sum, d) => sum + d.eveningMs),
      nightMs: dailyStats.fold<int>(0, (sum, d) => sum + d.nightMs),
    );
  }
}
