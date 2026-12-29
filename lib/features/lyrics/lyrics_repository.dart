import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/models/models.dart';
import '../../core/platform/vyra_platform_bridge.dart';
import '../../data/db/vyra_database.dart';
import '../../providers/vyra_providers.dart';
import 'lrc_parser.dart';

@immutable
class OnlineLyricsResult {
  const OnlineLyricsResult({
    required this.id,
    required this.trackName,
    required this.artistName,
    this.albumName,
    this.durationSec,
    this.syncedLyrics,
    this.plainLyrics,
    this.isInstrumental = false,
    this.provider = 'LRCLIB',
  });

  final String id;
  final String trackName;
  final String artistName;
  final String? albumName;
  final int? durationSec;
  final String? syncedLyrics;
  final String? plainLyrics;
  final bool isInstrumental;
  final String provider;

  bool get hasSynced => syncedLyrics != null && syncedLyrics!.trim().isNotEmpty;
  bool get hasPlain => plainLyrics != null && plainLyrics!.trim().isNotEmpty;
}

/// Pure duration-aware scoring & query-cleaning helpers for 3-Tier Smart Lyrics.
/// Exported for deterministic unit testing.
class LyricsMatcher {
  const LyricsMatcher._();

  static final RegExp _noisePattern = RegExp(
    r'\s*[\(\[]\s*(official\s*(music\s*)?(video|audio|lyric\s*video|visualizer|hd|4k)?|lyric\s*video|lyrics?|full\s*(song|video|audio)|320\s*kbps|hd|hq|remastered(\s*\d{4})?|slowed\s*\+?\s*reverb|sped\s*up|bass\s*boosted|audio|video)\s*[\)\]]',
    caseSensitive: false,
  );

  /// Strips common filename/YouTube tags so fallback LRCLIB lookups succeed cleanly.
  static String cleanQueryTitle(String raw) {
    final stripped = raw.replaceAll(_noisePattern, '').replaceAll(RegExp(r'\s+'), ' ').trim();
    return stripped.isEmpty ? raw.trim() : stripped;
  }

  /// Absolute difference in seconds between candidate duration and song duration.
  static int? durationDiffSec(int? candidateSec, int songDurationMs) {
    if (candidateSec == null || candidateSec <= 0 || songDurationMs <= 0) {
      return null;
    }
    final songSec = (songDurationMs / 1000).round();
    return (candidateSec - songSec).abs();
  }

  /// Formats seconds as `m:ss`.
  static String formatDurationSec(int? sec) {
    if (sec == null || sec <= 0) return '—';
    final m = sec ~/ 60;
    final s = sec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  /// Ranking priority (lower tier = better match):
  /// 0: Synced LRC within <= 5s
  /// 1: Synced LRC within <= 15s
  /// 2: Plain lyrics within <= 5s
  /// 3: Remaining Synced LRC
  /// 4: Remaining Plain lyrics
  static int scoreTier(OnlineLyricsResult c, int songDurationMs) {
    final diff = durationDiffSec(c.durationSec, songDurationMs);
    if (c.hasSynced) {
      if (diff != null && diff <= 5) return 0;
      if (diff != null && diff <= 15) return 1;
      return 3;
    }
    if (diff != null && diff <= 5) return 2;
    return 4;
  }

  /// Sorts candidates with closest duration + Synced LRC right at the top.
  static List<OnlineLyricsResult> sortCandidates(
    List<OnlineLyricsResult> input,
    int songDurationMs,
  ) {
    final copy = List<OnlineLyricsResult>.of(input);
    copy.sort((a, b) {
      final ta = scoreTier(a, songDurationMs);
      final tb = scoreTier(b, songDurationMs);
      if (ta != tb) return ta.compareTo(tb);
      final da = durationDiffSec(a.durationSec, songDurationMs) ?? 99999;
      final db = durationDiffSec(b.durationSec, songDurationMs) ?? 99999;
      if (da != db) return da.compareTo(db);
      if (a.hasSynced != b.hasSynced) return a.hasSynced ? -1 : 1;
      return 0;
    });
    return copy;
  }

  /// Picks the single best automatic match for Tier 2 background auto-fetch.
  static OnlineLyricsResult? pickBestAutoMatch(
    List<OnlineLyricsResult> candidates,
    int songDurationMs,
  ) {
    if (candidates.isEmpty) return null;
    final sorted = sortCandidates(candidates, songDurationMs);
    final best = sorted.first;
    if (!best.hasSynced && !best.hasPlain) return null;
    final diff = durationDiffSec(best.durationSec, songDurationMs);
    // Reject wildly mismatched durations when auto-picking silently.
    if (songDurationMs > 0 && diff != null && diff > 25) return null;
    return best;
  }
}

class LyricsRepository {
  LyricsRepository({
    required this.database,
    required this.platformBridge,
    http.Client? httpClient,
  }) : _client = httpClient ?? http.Client();

  final VyraDatabase database;
  final VyraPlatformBridge platformBridge;
  final http.Client _client;

  static const _headers = {
    'User-Agent': 'VYRA/5.0.0 (https://github.com/IconicAashu)',
    'Accept': 'application/json',
  };

  /// Tier 1 (Offline First — Instant, Zero Network):
  /// 1a. SQLite `lyrics_cache`
  /// 1b. Embedded tags (ID3v2 SYLT/USLT, MP4 ©lyr, FLAC Vorbis) + sidecar `.lrc`
  Future<LyricsData?> loadOfflineLyrics(Song song) async {
    final cached = await database.getCachedLyrics(song.id);
    if (cached != null && (cached.hasSynced || cached.hasPlain)) {
      final parsed = LrcParser.parse(
        songId: song.id,
        syncedLyrics: cached.syncedLrc,
        plainLyrics: cached.plainText,
        provider: cached.provider,
      );
      if (parsed != null) return parsed;
    }

    if (song.filePath.isNotEmpty) {
      final embedded = await platformBridge.extractEmbeddedLyrics(song.filePath);
      if (embedded != null && (embedded.hasSynced || embedded.hasPlain)) {
        final parsed = LrcParser.parse(
          songId: song.id,
          syncedLyrics: embedded.syncedLrc ?? embedded.plainText,
          plainLyrics: embedded.plainText,
          provider: embedded.provider,
        );
        if (parsed != null) return parsed;
      }
    }

    return null;
  }

  /// Tier 2 (Automatic Online Fetch With Smart Duration Matching):
  /// 2a. Exact LRCLIB `/api/get` with track_name, artist_name, album_name, duration
  /// 2b. Duration-scored `/api/search` fallback (raw + cleaned title + `q` fallback)
  Future<LyricsData?> autoFetchOnlineLyrics(Song song) async {
    final rawTitle = song.title.trim();
    if (rawTitle.isEmpty) return null;
    final cleanTitle = LyricsMatcher.cleanQueryTitle(rawTitle);
    final artist =
        song.artist.trim().toLowerCase() == 'unknown artist' ? '' : song.artist.trim();
    final album =
        song.album.trim().toLowerCase() == 'unknown album' ? '' : song.album.trim();
    final durSec = (song.durationMs / 1000).round();

    // 2a. Exact duration `/api/get`
    for (final candidateTitle in {rawTitle, cleanTitle}) {
      try {
        final exact = await _getExactOnline(
          title: candidateTitle,
          artist: artist,
          album: album,
          durationSec: durSec,
        );
        if (exact != null && exact.hasSynced) {
          return await saveSelectedResult(song, exact);
        }
      } catch (_) {
        // Continue cleanly to search fallback.
      }
    }

    // 2b. Smart duration-scored search fallback
    try {
      final list = await searchOnline(
        title: cleanTitle,
        artist: artist,
        songDurationMs: song.durationMs,
      );
      final best = LyricsMatcher.pickBestAutoMatch(list, song.durationMs);
      if (best != null) {
        return await saveSelectedResult(song, best);
      }
    } catch (_) {
      // Safe offline failure.
    }
    return null;
  }

  Future<OnlineLyricsResult?> _getExactOnline({
    required String title,
    required String artist,
    required String album,
    required int durationSec,
  }) async {
    if (title.isEmpty || artist.isEmpty || durationSec <= 0) return null;
    final uri = Uri.https('lrclib.net', '/api/get', {
      'track_name': title,
      'artist_name': artist,
      if (album.isNotEmpty) 'album_name': album,
      'duration': '$durationSec',
    });
    final resp =
        await _client.get(uri, headers: _headers).timeout(const Duration(seconds: 7));
    if (resp.statusCode != 200) return null;
    final raw = jsonDecode(resp.body);
    if (raw is! Map) return null;
    return _parseCandidate(raw, 'exact_${raw['id'] ?? 0}');
  }

  OnlineLyricsResult? _parseCandidate(Map<dynamic, dynamic> raw, String fallbackId) {
    final synced = (raw['syncedLyrics'] as String?)?.trim();
    final plain = (raw['plainLyrics'] as String?)?.trim();
    final instrumental = (raw['instrumental'] as bool?) ?? false;
    if ((synced == null || synced.isEmpty) &&
        (plain == null || plain.isEmpty) &&
        !instrumental) {
      return null;
    }
    final track = (raw['trackName'] as String?)?.trim() ?? '';
    if (track.isEmpty) return null;
    return OnlineLyricsResult(
      id: '${raw['id'] ?? fallbackId}',
      trackName: track,
      artistName: (raw['artistName'] as String?)?.trim().isNotEmpty == true
          ? (raw['artistName'] as String).trim()
          : 'Unknown Artist',
      albumName: (raw['albumName'] as String?)?.trim(),
      durationSec: (raw['duration'] as num?)?.round(),
      syncedLyrics: (synced != null && synced.isNotEmpty) ? synced : null,
      plainLyrics: (plain != null && plain.isNotEmpty) ? plain : null,
      isInstrumental: instrumental,
    );
  }

  Future<LyricsData?> saveSelectedResult(
    Song song,
    OnlineLyricsResult result,
  ) async {
    // Strictly prefer syncedLyrics when present (never overwrite with plainLyrics!).
    final parsed = LrcParser.parse(
      songId: song.id,
      syncedLyrics: result.hasSynced ? result.syncedLyrics : null,
      plainLyrics: result.plainLyrics,
      provider: result.provider,
    );
    if (parsed == null) return null;
    await database.saveCachedLyrics(
      songId: song.id,
      syncedLrc: result.hasSynced ? result.syncedLyrics : null,
      plainText: result.plainLyrics,
      provider: result.provider,
      isManual: true,
    );
    return parsed;
  }

  /// Parses & saves raw pasted or imported `.lrc` / plain lyrics straight into SQLite.
  Future<LyricsData?> saveRawLyrics(
    Song song,
    String rawText, {
    String provider = 'Local LRC',
  }) async {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return null;
    final hasTimestamps = RegExp(r'\[\d{1,2}:\d{2}').hasMatch(trimmed);
    final parsed = LrcParser.parse(
      songId: song.id,
      syncedLyrics: hasTimestamps ? trimmed : null,
      plainLyrics: hasTimestamps ? null : trimmed,
      provider: provider,
    );
    if (parsed == null) return null;
    await database.saveCachedLyrics(
      songId: song.id,
      syncedLrc: hasTimestamps ? trimmed : null,
      plainText: hasTimestamps ? null : trimmed,
      provider: provider,
      isManual: true,
    );
    return parsed;
  }

  /// Translates lyric lines to [targetLang] using Google's free unauthenticated
  /// translate endpoint, cached persistently in SQLite per `(songId, targetLang)`.
  Future<List<String>?> translateLines({
    required String songId,
    required List<String> lines,
    String targetLang = 'en',
  }) async {
    if (lines.isEmpty) return null;
    final cached =
        await database.getCachedLyricsTranslation(songId, targetLang);
    if (cached != null && cached.length == lines.length) {
      return cached;
    }

    try {
      final joined = lines.join('\n');
      final uri = Uri.https(
        'translate.googleapis.com',
        '/translate_a/single',
        {
          'client': 'gtx',
          'sl': 'auto',
          'tl': targetLang,
          'dt': 't',
          'q': joined,
        },
      );
      final resp = await _client.get(uri).timeout(const Duration(seconds: 7));
      if (resp.statusCode != 200) return null;
      final decoded = jsonDecode(resp.body);
      if (decoded is! List || decoded.isEmpty || decoded.first is! List) {
        return null;
      }
      final buf = StringBuffer();
      for (final seg in decoded.first as List) {
        if (seg is List && seg.isNotEmpty && seg.first is String) {
          buf.write(seg.first as String);
        }
      }
      final split = buf.toString().split('\n');
      if (split.length != lines.length) return null;
      await database.saveCachedLyricsTranslation(
        songId: songId,
        targetLang: targetLang,
        lines: split,
      );
      return split;
    } catch (_) {
      return null;
    }
  }

  /// Tier 3 Manual Search — queries LRCLIB with duration-aware sorting (best match first!).
  Future<List<OnlineLyricsResult>> searchOnline({
    required String title,
    required String artist,
    int songDurationMs = 0,
  }) async {
    final rawTitle = title.trim();
    if (rawTitle.isEmpty) return const [];
    final cleanArtist =
        artist.trim().toLowerCase() == 'unknown artist' ? '' : artist.trim();

    var results = await _fetchSearch({
      'track_name': rawTitle,
      if (cleanArtist.isNotEmpty) 'artist_name': cleanArtist,
    });

    if (results.isEmpty) {
      final cleaned = LyricsMatcher.cleanQueryTitle(rawTitle);
      if (cleaned != rawTitle) {
        results = await _fetchSearch({
          'track_name': cleaned,
          if (cleanArtist.isNotEmpty) 'artist_name': cleanArtist,
        });
      }
    }

    if (results.isEmpty) {
      final q = [LyricsMatcher.cleanQueryTitle(rawTitle), cleanArtist]
          .where((s) => s.isNotEmpty)
          .join(' ');
      results = await _fetchSearch({'q': q});
    }

    return LyricsMatcher.sortCandidates(results, songDurationMs);
  }

  Future<List<OnlineLyricsResult>> _fetchSearch(Map<String, String> query) async {
    final uri = Uri.https('lrclib.net', '/api/search', query);
    final resp =
        await _client.get(uri, headers: _headers).timeout(const Duration(seconds: 9));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('Lyrics service returned HTTP ${resp.statusCode}');
    }
    final decoded = jsonDecode(resp.body);
    if (decoded is! List) return const [];
    final results = <OnlineLyricsResult>[];
    for (final raw in decoded) {
      if (raw is! Map) continue;
      final parsed = _parseCandidate(raw, 'r_${results.length}');
      if (parsed != null) results.add(parsed);
    }
    return results;
  }
}

final lyricsRepositoryProvider = Provider<LyricsRepository>((ref) {
  return LyricsRepository(
    database: ref.watch(vyraDatabaseProvider),
    platformBridge: ref.watch(vyraPlatformBridgeProvider),
  );
});

/// Tracks song IDs currently running Tier 2 auto-online lyrics lookup.
class LyricsAutoFetchNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void setLoading(String songId, bool loading) {
    final next = Set<String>.of(state);
    if (loading) {
      next.add(songId);
    } else {
      next.remove(songId);
    }
    state = next;
  }
}

final lyricsAutoFetchIdsProvider =
    NotifierProvider<LyricsAutoFetchNotifier, Set<String>>(
  LyricsAutoFetchNotifier.new,
);

/// Loaded lyrics keyed by song ID, updated instantaneously when Tier 1, Tier 2,
/// or Tier 3 resolves lyrics.
class ActiveLyricsNotifier extends Notifier<Map<String, LyricsData?>> {
  final Set<String> _inFlight = {};

  @override
  Map<String, LyricsData?> build() => const {};

  Future<LyricsData?> ensureLoaded(Song song) async {
    if (state.containsKey(song.id)) return state[song.id];
    if (!_inFlight.add(song.id)) return null;

    try {
      final repo = ref.read(lyricsRepositoryProvider);
      // Tier 1: Offline first (instant, zero network)
      final offline = await repo.loadOfflineLyrics(song);
      if (offline != null) {
        state = {...state, song.id: offline};
        return offline;
      }

      // Tier 2: Automatic online fetch with smart duration matching
      final autoFetchEnabled =
          ref.read(vyraSettingsProvider).onlineLyricsSearchEnabled;
      if (!autoFetchEnabled) {
        state = {...state, song.id: null};
        return null;
      }

      ref.read(lyricsAutoFetchIdsProvider.notifier).setLoading(song.id, true);
      final online = await repo.autoFetchOnlineLyrics(song);
      ref.read(lyricsAutoFetchIdsProvider.notifier).setLoading(song.id, false);
      state = {...state, song.id: online};
      return online;
    } catch (_) {
      ref.read(lyricsAutoFetchIdsProvider.notifier).setLoading(song.id, false);
      state = {...state, song.id: null};
      return null;
    } finally {
      _inFlight.remove(song.id);
    }
  }

  Future<LyricsData?> applyOnlineResult(
    Song song,
    OnlineLyricsResult result,
  ) async {
    final saved = await ref
        .read(lyricsRepositoryProvider)
        .saveSelectedResult(song, result);
    if (saved != null) {
      state = {...state, song.id: saved};
    }
    return saved;
  }

  Future<LyricsData?> saveRawLyrics(
    Song song,
    String rawText, {
    String provider = 'Local LRC',
  }) async {
    final saved = await ref
        .read(lyricsRepositoryProvider)
        .saveRawLyrics(song, rawText, provider: provider);
    if (saved != null) {
      state = {...state, song.id: saved};
    }
    return saved;
  }
}

final activeLyricsProvider =
    NotifierProvider<ActiveLyricsNotifier, Map<String, LyricsData?>>(
  ActiveLyricsNotifier.new,
);
