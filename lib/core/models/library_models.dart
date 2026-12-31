import 'package:flutter/foundation.dart';

import 'song.dart';

enum VyraRepeatMode { off, all, one }

enum VyraThemeMode { system, light, dark }

enum VyraAccentPreset {
  neutral,
  violet,
  blue,
  teal,
  green,
  orange,
  rose,
}

enum VyraArtworkStyle { rounded, immersive }

enum VyraPlayerUiStyle { classic, immersive }

enum ImmersiveThemeMode { matchApp, light, dark }

enum VyraAppIconOption {
  red('default', 'VYRA Red', 'Official crimson glass default icon'),
  white('alt1', 'VYRA White', 'Minimal white glass note variant');

  const VyraAppIconOption(this.id, this.title, this.subtitle);

  final String id;
  final String title;
  final String subtitle;

  static VyraAppIconOption fromId(String? value) =>
      value == white.id ? white : red;
}

enum VyraBarBackgroundStyle { fade, shadow, none }

enum VyraBlurStrength { low, medium, high, maximum }

enum LibrarySortOption {
  titleAsc('Title (A–Z)'),
  artistAsc('Artist (A–Z)'),
  albumAsc('Album (A–Z)'),
  dateAddedDesc('Date Added'),
  dateModifiedDesc('Date Modified'),
  durationDesc('Longest First'),
  mostPlayed('Most Played');

  const LibrarySortOption(this.label);

  final String label;
}

enum LibraryRowType {
  playlists('Playlists'),
  artists('Artists'),
  albums('Albums'),
  songs('Songs'),
  genres('Genres'),
  composers('Composers'),
  downloaded('Downloaded'),
  recentlyAdded('Recently Added'),
  favorites('Favorites');

  const LibraryRowType(this.defaultTitle);

  final String defaultTitle;
}

enum DeleteSongStatus { deleted, canceled, alreadyMissing, failed }

@immutable
class DeleteSongResult {
  const DeleteSongResult({
    required this.status,
    this.errorMessage,
  });

  final DeleteSongStatus status;
  final String? errorMessage;

  bool get shouldCleanLibrary =>
      status == DeleteSongStatus.deleted ||
      status == DeleteSongStatus.alreadyMissing;
}

@immutable
class EmbeddedLyricsResult {
  const EmbeddedLyricsResult({
    this.syncedLrc,
    this.plainText,
    this.provider = 'Embedded Tag',
  });

  final String? syncedLrc;
  final String? plainText;
  final String provider;

  bool get hasSynced => syncedLrc != null && syncedLrc!.trim().isNotEmpty;
  bool get hasPlain => plainText != null && plainText!.trim().isNotEmpty;
}

@immutable
class ArtworkPalette {
  const ArtworkPalette({
    required this.primaryArgb,
    required this.secondaryArgb,
    required this.tertiaryArgb,
    required this.useDarkForeground,
    this.topLuminance,
  });

  final int primaryArgb;
  final int secondaryArgb;
  final int tertiaryArgb;
  final bool useDarkForeground;
  final double? topLuminance;
}

@immutable
class Album {
  const Album({
    required this.id,
    required this.title,
    required this.artist,
    this.artistId = '',
    this.releaseYear = '',
    this.genre = '',
    this.artworkUri,
    this.tracks = const [],
    this.isSaved = false,
    this.hasCustomArtwork = false,
  });

  final String id;
  final String title;
  final String artist;
  final String artistId;
  final String releaseYear;
  final String genre;
  final String? artworkUri;
  final List<Song> tracks;
  final bool isSaved;
  final bool hasCustomArtwork;
}

@immutable
class ArtistSummary {
  const ArtistSummary({
    required this.id,
    required this.name,
    this.artworkUri,
  });

  final String id;
  final String name;
  final String? artworkUri;
}

@immutable
class Artist {
  const Artist({
    required this.id,
    required this.name,
    this.description = '',
    this.artworkUri,
    this.isFollowed = false,
    this.popularSongs = const [],
    this.albums = const [],
    this.otherSongs = const [],
    this.genre = '',
    this.country = '',
    this.hasCustomArtwork = false,
  });

  final String id;
  final String name;
  final String description;
  final String? artworkUri;
  final bool isFollowed;
  final List<Song> popularSongs;
  final List<Album> albums;
  final List<Song> otherSongs;
  final String genre;
  final String country;
  final bool hasCustomArtwork;
}

@immutable
class Playlist {
  const Playlist({
    required this.id,
    required this.title,
    this.subtitle = '',
    this.artworkUri,
    this.customCoverPath,
    this.songs = const [],
    this.isUserCreated = true,
    this.createdAtMs = 0,
    this.hasCustomArtwork = false,
  });

  final String id;
  final String title;
  final String subtitle;
  final String? artworkUri;
  final String? customCoverPath;
  final List<Song> songs;
  final bool isUserCreated;
  final int createdAtMs;
  final bool hasCustomArtwork;

  Playlist copyWith({
    String? title,
    String? subtitle,
    String? artworkUri,
    String? customCoverPath,
    bool clearCustomCoverPath = false,
    List<Song>? songs,
    bool? hasCustomArtwork,
  }) {
    final nextCustom =
        clearCustomCoverPath ? null : (customCoverPath ?? this.customCoverPath);
    return Playlist(
      id: id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      artworkUri: artworkUri ?? this.artworkUri,
      customCoverPath: nextCustom,
      songs: songs ?? this.songs,
      isUserCreated: isUserCreated,
      createdAtMs: createdAtMs,
      hasCustomArtwork: hasCustomArtwork ?? (nextCustom != null),
    );
  }
}

@immutable
class LyricWordTiming {
  const LyricWordTiming({
    required this.timestampMs,
    required this.text,
  });

  final int timestampMs;
  final String text;
}

@immutable
class LyricLine {
  const LyricLine({
    this.timestampMs,
    required this.text,
    this.words = const [],
  });

  final int? timestampMs;
  final String text;
  final List<LyricWordTiming> words;
}

@immutable
class LyricsData {
  const LyricsData({
    required this.songId,
    required this.isSynced,
    required this.lines,
    this.provider = 'Local',
  });

  final String songId;
  final bool isSynced;
  final List<LyricLine> lines;
  final String provider;
}

@immutable
class LibraryRowConfig {
  const LibraryRowConfig({
    required this.type,
    this.isVisible = true,
  });

  final LibraryRowType type;
  final bool isVisible;
}
