import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/models/library_aggregator.dart';
import '../core/models/models.dart';
import 'db/vyra_database.dart';

class AlbumBioMetadata {
  const AlbumBioMetadata({
    required this.albumKey,
    this.bio = '',
    this.tags = const [],
    this.listenersText = '',
    this.playsText = '',
    this.source = '',
    this.updatedAtMs = 0,
  });

  final String albumKey;
  final String bio;
  final List<String> tags;
  final String listenersText;
  final String playsText;
  final String source;
  final int updatedAtMs;

  bool get hasOnlineBio => bio.trim().isNotEmpty;

  factory AlbumBioMetadata.fromDbRow(Map<String, Object?> row) {
    List<String> parsedTags = const [];
    final rawTags = row['tags_json'] as String?;
    if (rawTags != null && rawTags.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawTags);
        if (decoded is List) {
          parsedTags = decoded
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList(growable: false);
        }
      } catch (_) {}
    }
    return AlbumBioMetadata(
      albumKey: (row['album_key'] as String?) ?? '',
      bio: (row['bio'] as String?) ?? '',
      tags: parsedTags,
      listenersText: (row['listeners_text'] as String?) ?? '',
      playsText: (row['plays_text'] as String?) ?? '',
      source: (row['source'] as String?) ?? '',
      updatedAtMs: (row['updated_at_ms'] as int?) ?? 0,
    );
  }
}

class ArtistCustomization {
  const ArtistCustomization({
    required this.artistKey,
    this.picturePath,
    this.logoPath,
  });

  final String artistKey;
  final String? picturePath;
  final String? logoPath;

  factory ArtistCustomization.fromDbRow(Map<String, Object?> row) {
    final pic = (row['picture_path'] as String?)?.trim();
    final logo = (row['logo_path'] as String?)?.trim();
    return ArtistCustomization(
      artistKey: (row['artist_key'] as String?) ?? '',
      picturePath: (pic == null || pic.isEmpty) ? null : pic,
      logoPath: (logo == null || logo.isEmpty) ? null : logo,
    );
  }
}

/// Lightweight, zero-bloat online album bio fetcher with SQLite caching.
/// Uses the free unauthenticated Wikipedia REST summary endpoint and gracefully
/// falls back to local library metadata when offline (zero crashes, zero errors).
class AlbumBioService {
  const AlbumBioService({this._client});

  final http.Client? _client;

  static const int _cacheTtlMs = 14 * 24 * 60 * 60 * 1000; // 14 days

  static String keyForAlbum(Album album) {
    final normArtist = LibraryAggregator.normalize(album.artist);
    final normTitle = LibraryAggregator.normalize(album.title);
    return '$normArtist::$normTitle';
  }

  Future<AlbumBioMetadata?> fetchAndCache({
    required VyraDatabase db,
    required Album album,
  }) async {
    final key = keyForAlbum(album);
    final cached = await db.getAlbumMetadataCache(key);
    final now = DateTime.now().millisecondsSinceEpoch;
    if (cached != null &&
        cached.hasOnlineBio &&
        (now - cached.updatedAtMs) < _cacheTtlMs) {
      return cached;
    }

    final title = album.title.trim();
    final artist = album.artist.trim();
    if (title.isEmpty ||
        title.toLowerCase() == 'unknown album' ||
        artist.toLowerCase() == 'unknown artist') {
      return cached;
    }

    final client = _client ?? http.Client();
    final ownsClient = _client == null;
    try {
      // Try Wikipedia REST summary for "<Title> (album)" then "<Title>".
      final candidates = <String>[
        '${title.replaceAll(' ', '_')}_(album)',
        title.replaceAll(' ', '_'),
      ];
      for (final slug in candidates) {
        final uri = Uri.parse(
          'https://en.wikipedia.org/api/rest_v1/page/summary/${Uri.encodeComponent(slug)}',
        );
        final res = await client
            .get(uri, headers: const {'Accept': 'application/json'})
            .timeout(const Duration(seconds: 5));
        if (res.statusCode != 200) continue;
        final map = jsonDecode(res.body);
        if (map is! Map) continue;
        final extract = (map['extract'] as String?)?.trim() ?? '';
        final desc = (map['description'] as String?)?.toLowerCase() ?? '';
        if (extract.length < 40) continue;
        // Guard against unrelated Wikipedia pages.
        final matchesAlbum = desc.contains('album') ||
            desc.contains('single') ||
            desc.contains('ep') ||
            desc.contains('song') ||
            desc.contains('soundtrack') ||
            extract.toLowerCase().contains(artist.toLowerCase());
        if (!matchesAlbum) continue;

        final tags = {
          if (album.releaseYear.isNotEmpty) album.releaseYear,
          for (final t in album.tracks)
            if (t.genre.trim().isNotEmpty) t.genre.trim().toUpperCase(),
        }.take(6).toList(growable: false);

        final meta = AlbumBioMetadata(
          albumKey: key,
          bio: extract,
          tags: tags,
          source: 'Wikipedia',
          updatedAtMs: now,
        );
        await db.saveAlbumMetadataCache(meta);
        return meta;
      }
    } catch (_) {
      // Offline or rate-limited: fail silently to cached/local summary.
    } finally {
      if (ownsClient) client.close();
    }
    return cached;
  }
}
