import 'package:flutter/foundation.dart';

@immutable
class Song {
  const Song({
    required this.id,
    required this.title,
    required this.artist,
    this.artistId = '',
    this.albumArtist = '',
    this.album = 'Unknown Album',
    this.albumId = '',
    this.genre = '',
    this.composer = '',
    this.year = 0,
    this.folderName = '',
    this.folderPath = '',
    this.durationMs = 0,
    this.sizeBytes = 0,
    this.dateAdded = 0,
    this.dateModified = 0,
    this.trackNumber = 0,
    this.discNumber = 1,
    this.bitrate = 0,
    this.sampleRate = 0,
    this.mimeType = '',
    this.formatLabel = 'AUDIO',
    this.contentUri = '',
    this.filePath = '',
    this.artworkUri,
    this.isFavorite = false,
    this.playCount = 0,
  });

  final String id;
  final String title;
  final String artist;
  final String artistId;
  final String albumArtist;
  final String album;
  final String albumId;
  final String genre;
  final String composer;
  final int year;
  final String folderName;
  final String folderPath;
  final int durationMs;
  final int sizeBytes;
  final int dateAdded;
  final int dateModified;
  final int trackNumber;
  final int discNumber;
  final int bitrate;
  final int sampleRate;
  final String mimeType;
  final String formatLabel;
  final String contentUri;
  final String filePath;
  final String? artworkUri;
  final bool isFavorite;
  final int playCount;

  int get durationSeconds => durationMs ~/ 1000;
  int get bitrateKbps => bitrate > 0 ? bitrate ~/ 1000 : 0;

  String get formattedDuration {
    final totalSecs = durationSeconds < 0 ? 0 : durationSeconds;
    final mins = totalSecs ~/ 60;
    final secs = totalSecs % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  /// Prefer contentUri on Android scoped storage; fallback to filePath.
  String get playbackSource =>
      contentUri.isNotEmpty ? contentUri : filePath;

  Song copyWith({
    String? id,
    String? title,
    String? artist,
    String? artistId,
    String? albumArtist,
    String? album,
    String? albumId,
    String? genre,
    String? composer,
    int? year,
    String? folderName,
    String? folderPath,
    int? durationMs,
    int? sizeBytes,
    int? dateAdded,
    int? dateModified,
    int? trackNumber,
    int? discNumber,
    int? bitrate,
    int? sampleRate,
    String? mimeType,
    String? formatLabel,
    String? contentUri,
    String? filePath,
    String? artworkUri,
    bool? isFavorite,
    int? playCount,
  }) {
    return Song(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      artistId: artistId ?? this.artistId,
      albumArtist: albumArtist ?? this.albumArtist,
      album: album ?? this.album,
      albumId: albumId ?? this.albumId,
      genre: genre ?? this.genre,
      composer: composer ?? this.composer,
      year: year ?? this.year,
      folderName: folderName ?? this.folderName,
      folderPath: folderPath ?? this.folderPath,
      durationMs: durationMs ?? this.durationMs,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      dateAdded: dateAdded ?? this.dateAdded,
      dateModified: dateModified ?? this.dateModified,
      trackNumber: trackNumber ?? this.trackNumber,
      discNumber: discNumber ?? this.discNumber,
      bitrate: bitrate ?? this.bitrate,
      sampleRate: sampleRate ?? this.sampleRate,
      mimeType: mimeType ?? this.mimeType,
      formatLabel: formatLabel ?? this.formatLabel,
      contentUri: contentUri ?? this.contentUri,
      filePath: filePath ?? this.filePath,
      artworkUri: artworkUri ?? this.artworkUri,
      isFavorite: isFavorite ?? this.isFavorite,
      playCount: playCount ?? this.playCount,
    );
  }

  factory Song.fromNativeMap(Map<Object?, Object?> map) {
    final durationMsRaw = (map['durationMs'] as num?)?.toInt();
    final durationSecRaw = (map['durationSeconds'] as num?)?.toInt() ?? 0;
    final bitrateRaw = (map['bitrate'] as num?)?.toInt() ??
        ((map['bitrateKbps'] as num?)?.toInt() ?? 0) * 1000;
    return Song(
      id: (map['id'] as String?) ?? '',
      title: (map['title'] as String?) ?? 'Unknown Title',
      artist: (map['artist'] as String?) ?? 'Unknown Artist',
      artistId: (map['artistId'] as String?) ?? '',
      albumArtist: (map['albumArtist'] as String?) ?? '',
      album: (map['album'] as String?) ?? 'Unknown Album',
      albumId: (map['albumId'] as String?) ?? '',
      genre: (map['genre'] as String?) ?? '',
      composer: (map['composer'] as String?) ?? '',
      year: (map['year'] as num?)?.toInt() ?? 0,
      folderName: (map['folderName'] as String?) ?? '',
      folderPath: (map['folderPath'] as String?) ?? '',
      durationMs: durationMsRaw ?? durationSecRaw * 1000,
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      dateAdded: (map['dateAdded'] as num?)?.toInt() ?? 0,
      dateModified: (map['dateModified'] as num?)?.toInt() ??
          (map['dateAdded'] as num?)?.toInt() ??
          0,
      trackNumber: (map['trackNumber'] as num?)?.toInt() ?? 0,
      discNumber: (map['discNumber'] as num?)?.toInt() ?? 1,
      bitrate: bitrateRaw,
      sampleRate: (map['sampleRate'] as num?)?.toInt() ?? 0,
      mimeType: (map['mimeType'] as String?) ?? '',
      formatLabel: (map['formatLabel'] as String?) ?? 'AUDIO',
      contentUri: (map['contentUri'] as String?) ?? '',
      filePath: (map['filePath'] as String?) ?? '',
      artworkUri: map['artworkUri'] as String?,
    );
  }

  Map<String, Object?> toDbMap() => {
        'id': id,
        'title': title,
        'artist': artist,
        'artist_id': artistId,
        'album_artist': albumArtist,
        'album': album,
        'album_id': albumId,
        'genre': genre,
        'composer': composer,
        'year': year,
        'folder_name': folderName,
        'folder_path': folderPath,
        'duration_ms': durationMs,
        'size_bytes': sizeBytes,
        'date_added': dateAdded,
        'date_modified': dateModified,
        'track_number': trackNumber,
        'disc_number': discNumber,
        'bitrate': bitrate,
        'sample_rate': sampleRate,
        'mime_type': mimeType,
        'format_label': formatLabel,
        'content_uri': contentUri,
        'file_path': filePath,
        'artwork_uri': artworkUri,
      };

  factory Song.fromDbMap(
    Map<String, Object?> map, {
    bool isFavorite = false,
    int playCount = 0,
  }) {
    return Song(
      id: (map['id'] as String?) ?? '',
      title: (map['title'] as String?) ?? 'Unknown Title',
      artist: (map['artist'] as String?) ?? 'Unknown Artist',
      artistId: (map['artist_id'] as String?) ?? '',
      albumArtist: (map['album_artist'] as String?) ?? '',
      album: (map['album'] as String?) ?? 'Unknown Album',
      albumId: (map['album_id'] as String?) ?? '',
      genre: (map['genre'] as String?) ?? '',
      composer: (map['composer'] as String?) ?? '',
      year: (map['year'] as int?) ?? 0,
      folderName: (map['folder_name'] as String?) ?? '',
      folderPath: (map['folder_path'] as String?) ?? '',
      durationMs: (map['duration_ms'] as int?) ?? 0,
      sizeBytes: (map['size_bytes'] as int?) ?? 0,
      dateAdded: (map['date_added'] as int?) ?? 0,
      dateModified: (map['date_modified'] as int?) ??
          (map['date_added'] as int?) ??
          0,
      trackNumber: (map['track_number'] as int?) ?? 0,
      discNumber: (map['disc_number'] as int?) ?? 1,
      bitrate: (map['bitrate'] as int?) ?? 0,
      sampleRate: (map['sample_rate'] as int?) ?? 0,
      mimeType: (map['mime_type'] as String?) ?? '',
      formatLabel: (map['format_label'] as String?) ?? 'AUDIO',
      contentUri: (map['content_uri'] as String?) ?? '',
      filePath: (map['file_path'] as String?) ?? '',
      artworkUri: map['artwork_uri'] as String?,
      isFavorite: isFavorite,
      playCount: playCount,
    );
  }

  /// Serializes to v4.0.1-compatible backup JSON format.
  Map<String, Object?> toBackupJson() => {
        'songId': id,
        'title': title,
        'artist': artist,
        'artistId': artistId,
        'album': album,
        'albumId': albumId,
        'durationSeconds': durationSeconds,
        'artworkUrl': artworkUri ?? '',
        'contentUri': contentUri,
        'folderName': folderName,
        'genre': genre,
        'sizeBytes': sizeBytes,
      };

  factory Song.fromBackupJson(
    Map<String, Object?> json, {
    bool isFavorite = false,
    int playCount = 0,
  }) {
    final art = json['artworkUrl'] as String?;
    final secs = (json['durationSeconds'] as num?)?.toInt() ?? 0;
    return Song(
      id: (json['songId'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      artist: (json['artist'] as String?) ?? 'Unknown Artist',
      artistId: (json['artistId'] as String?) ?? '',
      album: (json['album'] as String?) ?? 'Unknown Album',
      albumId: (json['albumId'] as String?) ?? '',
      genre: (json['genre'] as String?) ?? '',
      folderName: (json['folderName'] as String?) ?? '',
      durationMs: secs * 1000,
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      contentUri: (json['contentUri'] as String?) ?? '',
      artworkUri: (art != null && art.isNotEmpty) ? art : null,
      isFavorite: isFavorite,
      playCount: playCount,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Song &&
          id == other.id &&
          title == other.title &&
          artist == other.artist &&
          album == other.album &&
          albumId == other.albumId &&
          durationMs == other.durationMs &&
          filePath == other.filePath &&
          contentUri == other.contentUri &&
          isFavorite == other.isFavorite &&
          playCount == other.playCount;

  @override
  int get hashCode => Object.hash(
        id,
        title,
        artist,
        album,
        albumId,
        durationMs,
        filePath,
        contentUri,
        isFavorite,
        playCount,
      );
}
