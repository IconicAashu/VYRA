import 'dart:async';
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/library_aggregator.dart';
import '../core/models/models.dart';
import '../data/album_bio_service.dart';
import '../data/db/vyra_database.dart';
import '../features/wrapped/wrapped_analytics_calculator.dart';
import 'vyra_providers.dart';

enum VyraMainTab { home, songs, library, search }

enum VyraSearchFilter { all, songs, albums, artists, folders }

class SelectedTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void select(int index) {
    final clamped = index.clamp(0, 3);
    if (state != clamped) state = clamped;
  }
}

final selectedTabProvider =
    NotifierProvider<SelectedTabNotifier, int>(SelectedTabNotifier.new);

class ScrollToTopTriggerNotifier extends Notifier<List<int>> {
  @override
  List<int> build() => const [0, 0, 0, 0];

  void trigger(int tabIndex) {
    final copy = List<int>.of(state);
    copy[tabIndex.clamp(0, 3)]++;
    state = copy;
  }
}

final scrollToTopTriggerProvider =
    NotifierProvider<ScrollToTopTriggerNotifier, List<int>>(
  ScrollToTopTriggerNotifier.new,
);

/// Tracks whether the active tab's content is scrolled > 24px (for pinned gear pill).
class ActiveTabScrolledNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setScrolled(bool value) {
    if (state != value) state = value;
  }
}

final activeTabScrolledProvider =
    NotifierProvider<ActiveTabScrolledNotifier, bool>(
  ActiveTabScrolledNotifier.new,
);

/// Tracks whether compact 3-island mode is engaged on the bottom dock.
class CompactDockNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setCompact(bool value) {
    if (state != value) state = value;
  }
}

final compactDockProvider =
    NotifierProvider<CompactDockNotifier, bool>(CompactDockNotifier.new);

/// Tracks whether the active tab's nested Navigator can pop (hides pinned gear
/// and lets hardware Back pop the nested sub-screen before exiting the app).
class NestedCanPopNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setCanPop(bool value) {
    if (state != value) state = value;
  }
}

final nestedCanPopProvider =
    NotifierProvider<NestedCanPopNotifier, bool>(NestedCanPopNotifier.new);

/// Trigger counter broadcast when the user taps the Left island in 3-island mode
/// while viewing a nested sub-screen.
class SubScreenScrollTopNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void trigger() => state++;
}

final subScreenScrollTopProvider =
    NotifierProvider<SubScreenScrollTopNotifier, int>(
  SubScreenScrollTopNotifier.new,
);

/// 3-Mode view switcher order matching reference strictly: `[ 2×2 | 3×3 | List ]`.
enum VyraViewMode { grid2, grid3, list }

/// Drives the spring entrance of the floating Mini-Player & Nav Dock
/// triggered cleanly as the launch splash ripple reveals Home (`0.0 -> 1.0`).
class SplashDockRevealNotifier extends Notifier<bool> {
  @override
  bool build() => true;

  void setRevealed(bool value) {
    if (state != value) state = value;
  }
}

final splashDockRevealProvider =
    NotifierProvider<SplashDockRevealNotifier, bool>(
  SplashDockRevealNotifier.new,
);

/// Persisted completion flag (`vyra_onboarding_done_v5`) gating the new
/// 3-page Welcome & Setup flow cleanly on fresh installs / reinstalls.
class OnboardingDoneNotifier extends Notifier<bool> {
  @override
  bool build() => ref.watch(vyraSettingsRepoProvider).isOnboardingDone();

  Future<void> markCompleted() async {
    state = true;
    await ref.read(vyraSettingsRepoProvider).markOnboardingDone();
  }
}

final onboardingDoneProvider =
    NotifierProvider<OnboardingDoneNotifier, bool>(OnboardingDoneNotifier.new);

/// Persisted UI view preferences (3-mode grids, Home customization, folder styling).
class VyraViewPrefs {
  const VyraViewPrefs({
    this.albumsViewMode = VyraViewMode.grid2,
    this.artistsViewMode = VyraViewMode.grid2,
    this.foldersViewMode = VyraViewMode.grid2,
    this.hiddenFolders = const {},
    this.folderColors = const {},
    this.homeSectionOrder = const [
      'listening',
      'made_for_you',
      'quick_access',
      'your_library',
    ],
    this.hiddenHomeSections = const {},
    this.homePlaylistsGridMode = true,
    this.showTopSongBanner = true,
  });

  final VyraViewMode albumsViewMode;
  final VyraViewMode artistsViewMode;
  final VyraViewMode foldersViewMode;
  final Set<String> hiddenFolders;
  final Map<String, int> folderColors;
  final List<String> homeSectionOrder;
  final Set<String> hiddenHomeSections;
  final bool homePlaylistsGridMode;
  final bool showTopSongBanner;

  bool get albumsGridMode => albumsViewMode != VyraViewMode.list;
  bool get artistsGridMode => artistsViewMode != VyraViewMode.list;

  VyraViewPrefs copyWith({
    VyraViewMode? albumsViewMode,
    VyraViewMode? artistsViewMode,
    VyraViewMode? foldersViewMode,
    Set<String>? hiddenFolders,
    Map<String, int>? folderColors,
    List<String>? homeSectionOrder,
    Set<String>? hiddenHomeSections,
    bool? homePlaylistsGridMode,
    bool? showTopSongBanner,
  }) {
    return VyraViewPrefs(
      albumsViewMode: albumsViewMode ?? this.albumsViewMode,
      artistsViewMode: artistsViewMode ?? this.artistsViewMode,
      foldersViewMode: foldersViewMode ?? this.foldersViewMode,
      hiddenFolders: hiddenFolders ?? this.hiddenFolders,
      folderColors: folderColors ?? this.folderColors,
      homeSectionOrder: homeSectionOrder ?? this.homeSectionOrder,
      hiddenHomeSections: hiddenHomeSections ?? this.hiddenHomeSections,
      homePlaylistsGridMode:
          homePlaylistsGridMode ?? this.homePlaylistsGridMode,
      showTopSongBanner: showTopSongBanner ?? this.showTopSongBanner,
    );
  }
}

class VyraViewPrefsNotifier extends Notifier<VyraViewPrefs> {
  @override
  VyraViewPrefs build() {
    final repo = ref.watch(vyraSettingsRepoProvider);
    return VyraViewPrefs(
      albumsViewMode: VyraViewMode.values[repo.loadAlbumsViewMode()],
      artistsViewMode: VyraViewMode.values[repo.loadArtistsViewMode()],
      foldersViewMode: VyraViewMode.values[repo.loadFoldersViewMode()],
      hiddenFolders: repo.loadHiddenFolders(),
      folderColors: repo.loadFolderColors(),
      homeSectionOrder: repo.loadHomeSectionOrder(),
      hiddenHomeSections: repo.loadHiddenHomeSections(),
      homePlaylistsGridMode: repo.loadHomePlaylistsGridMode(),
      showTopSongBanner: repo.loadShowTopSongBanner(),
    );
  }

  Future<void> setAlbumsViewMode(VyraViewMode mode) async {
    state = state.copyWith(albumsViewMode: mode);
    await ref.read(vyraSettingsRepoProvider).saveAlbumsViewMode(mode.index);
  }

  Future<void> setArtistsViewMode(VyraViewMode mode) async {
    state = state.copyWith(artistsViewMode: mode);
    await ref.read(vyraSettingsRepoProvider).saveArtistsViewMode(mode.index);
  }

  Future<void> setFoldersViewMode(VyraViewMode mode) async {
    state = state.copyWith(foldersViewMode: mode);
    await ref.read(vyraSettingsRepoProvider).saveFoldersViewMode(mode.index);
  }

  Future<void> setAlbumsGridMode(bool isGrid) =>
      setAlbumsViewMode(isGrid ? VyraViewMode.grid2 : VyraViewMode.list);

  Future<void> setArtistsGridMode(bool isGrid) =>
      setArtistsViewMode(isGrid ? VyraViewMode.grid2 : VyraViewMode.list);

  Future<void> toggleHiddenFolder(String folderPath) async {
    final next = Set<String>.of(state.hiddenFolders);
    if (!next.add(folderPath)) next.remove(folderPath);
    state = state.copyWith(hiddenFolders: next);
    await ref.read(vyraSettingsRepoProvider).saveHiddenFolders(next);
  }

  Future<void> setFolderColor(String folderPath, int colorArgb) async {
    final next = Map<String, int>.of(state.folderColors)
      ..[folderPath] = colorArgb;
    state = state.copyWith(folderColors: next);
    await ref.read(vyraSettingsRepoProvider).saveFolderColors(next);
  }

  Future<void> setHomeSectionOrder(List<String> order) async {
    state = state.copyWith(homeSectionOrder: order);
    await ref.read(vyraSettingsRepoProvider).saveHomeSectionOrder(order);
  }

  Future<void> toggleHomeSection(String key) async {
    final next = Set<String>.of(state.hiddenHomeSections);
    if (!next.add(key)) next.remove(key);
    state = state.copyWith(hiddenHomeSections: next);
    await ref.read(vyraSettingsRepoProvider).saveHiddenHomeSections(next);
  }

  Future<void> setHomePlaylistsGridMode(bool isGrid) async {
    state = state.copyWith(homePlaylistsGridMode: isGrid);
    await ref.read(vyraSettingsRepoProvider).saveHomePlaylistsGridMode(isGrid);
  }

  Future<void> setShowTopSongBanner(bool show) async {
    state = state.copyWith(showTopSongBanner: show);
    await ref.read(vyraSettingsRepoProvider).saveShowTopSongBanner(show);
  }
}

final vyraViewPrefsProvider =
    NotifierProvider<VyraViewPrefsNotifier, VyraViewPrefs>(
  VyraViewPrefsNotifier.new,
);

/// Derived albums, artists, genres, folders, codec format groups, smart mixes.
final aggregatedLibraryProvider = Provider<AggregatedLibrary>((ref) {
  final songs = ref.watch(libraryProvider.select((s) => s.songs));
  return LibraryAggregator.build(songs);
});

/// Favorites state synced with SQLite.
class FavoritesNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    unawaited(_load());
    return const {};
  }

  Future<void> _load() async {
    final ids = await ref.read(vyraDatabaseProvider).getFavoriteIds();
    state = ids;
  }

  Future<void> toggle(String songId) async {
    final nextFav = !state.contains(songId);
    final next = Set<String>.of(state);
    if (nextFav) {
      next.add(songId);
    } else {
      next.remove(songId);
    }
    state = next;
    await ref
        .read(vyraDatabaseProvider)
        .toggleFavorite(songId, isFavorite: nextFav);
  }

  Future<void> addBulk(List<String> songIds) async {
    if (songIds.isEmpty) return;
    state = {...state, ...songIds};
    await ref.read(vyraDatabaseProvider).addFavoritesBulk(songIds);
  }
}

final favoriteIdsProvider =
    NotifierProvider<FavoritesNotifier, Set<String>>(FavoritesNotifier.new);

final favoriteSongsProvider = Provider<List<Song>>((ref) {
  final songs = ref.watch(libraryProvider.select((s) => s.songs));
  final favIds = ref.watch(favoriteIdsProvider);
  return songs.where((s) => favIds.contains(s.id)).toList(growable: false);
});

/// Recent plays IDs.
class RecentPlaysNotifier extends Notifier<List<String>> {
  @override
  List<String> build() {
    unawaited(refresh());
    return const [];
  }

  Future<void> refresh() async {
    state = await ref.read(vyraDatabaseProvider).getRecentSongIds(limit: 40);
  }
}

final recentSongIdsProvider =
    NotifierProvider<RecentPlaysNotifier, List<String>>(RecentPlaysNotifier.new);

final recentSongsProvider = Provider<List<Song>>((ref) {
  final songs = ref.watch(libraryProvider.select((s) => s.songs));
  final ids = ref.watch(recentSongIdsProvider);
  final byId = {for (final s in songs) s.id: s};
  return ids.map((id) => byId[id]).whereType<Song>().toList(growable: false);
});

/// User Playlists synced with SQLite.
class PlaylistsNotifier extends Notifier<List<Playlist>> {
  static int _seq = 0;

  @override
  List<Playlist> build() {
    ref.watch(libraryProvider.select((s) => s.songs));
    unawaited(refresh());
    return const [];
  }

  Future<void> refresh() async {
    final songs = ref.read(libraryProvider).songs;
    final list = await ref.read(vyraDatabaseProvider).getAllPlaylists(songs);
    state = list;
  }

  Future<Playlist> createPlaylist({
    required String title,
    String subtitle = '',
  }) async {
    final id = 'pl_${DateTime.now().microsecondsSinceEpoch}_${_seq++}';
    await ref.read(vyraDatabaseProvider).createPlaylist(
          playlistId: id,
          title: title.trim(),
          subtitle: subtitle.trim(),
        );
    await refresh();
    return state.firstWhere(
      (p) => p.id == id,
      orElse: () => Playlist(id: id, title: title.trim(), subtitle: subtitle.trim()),
    );
  }

  Future<void> addSongs(String playlistId, List<String> songIds) async {
    await ref.read(vyraDatabaseProvider).addSongsToPlaylistBulk(
          playlistId: playlistId,
          songIds: songIds,
        );
    await refresh();
  }

  Future<void> removeSong(String playlistId, String songId) async {
    await ref.read(vyraDatabaseProvider).removeSongFromPlaylist(
          playlistId: playlistId,
          songId: songId,
        );
    await refresh();
  }

  Future<void> rename(String playlistId, String title, [String? subtitle]) async {
    await ref.read(vyraDatabaseProvider).renamePlaylist(
          playlistId: playlistId,
          title: title.trim(),
          subtitle: subtitle?.trim(),
        );
    await refresh();
  }

  Future<void> updateCustomCover(String playlistId, String? imagePath) async {
    final prev = state.where((p) => p.id == playlistId).firstOrNull;
    final oldPath = prev?.customCoverPath;
    await ref
        .read(vyraDatabaseProvider)
        .updatePlaylistCustomCover(playlistId, imagePath);
    if (oldPath != null && oldPath.isNotEmpty && oldPath != imagePath) {
      try {
        final f = File(oldPath);
        if (await f.exists()) {
          PaintingBinding.instance.imageCache.evict(FileImage(f));
          await f.delete();
        }
      } catch (_) {}
    }
    if (imagePath != null && imagePath.isNotEmpty) {
      try {
        PaintingBinding.instance.imageCache.evict(FileImage(File(imagePath)));
      } catch (_) {}
    }
    await refresh();
  }

  Future<void> delete(String playlistId) async {
    final prev = state.where((p) => p.id == playlistId).firstOrNull;
    final oldPath = prev?.customCoverPath;
    await ref.read(vyraDatabaseProvider).deletePlaylist(playlistId);
    if (oldPath != null && oldPath.isNotEmpty) {
      try {
        final f = File(oldPath);
        if (await f.exists()) {
          PaintingBinding.instance.imageCache.evict(FileImage(f));
          await f.delete();
        }
      } catch (_) {}
    }
    await refresh();
  }
}

final playlistsProvider =
    NotifierProvider<PlaylistsNotifier, List<Playlist>>(PlaylistsNotifier.new);

/// Reactive bump counter incremented whenever playback starts or a live listening
/// session flushes (>= 5s / pause / skip / stop) so `Your Listening` and
/// `Your Year, Replayed` refresh live with ZERO loading flash!
class ListeningStatsVersionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final listeningStatsVersionProvider =
    NotifierProvider<ListeningStatsVersionNotifier, int>(
  ListeningStatsVersionNotifier.new,
);

/// Chronological play history synced with `listening_sessions` in SQLite.
final listeningHistoryProvider =
    FutureProvider<List<ListeningHistoryEntry>>((ref) async {
  ref.watch(libraryProvider.select((s) => s.songs.length));
  ref.watch(listeningStatsVersionProvider);
  ref.watch(recentSongIdsProvider);
  final db = ref.watch(vyraDatabaseProvider);
  return db.getListeningHistory(limit: 250);
});

/// Listening dashboard data (Streak, This week, On repeat this week).
final listeningDashboardProvider =
    FutureProvider<ListeningDashboardData>((ref) async {
  ref.watch(libraryProvider.select((s) => s.songs.length));
  ref.watch(listeningStatsVersionProvider);
  final db = ref.watch(vyraDatabaseProvider);
  final daily = await db.getAllDailyStats();
  final songDaily = await db.getAllSongDailyStats();
  return LibraryAggregator.buildDashboard(
    dailyStats: daily,
    songDailyStats: songDaily,
  );
});

/// Full annual "Your Year, Replayed" analytics report matching Kotlin `WrappedAnalyticsCalculator.kt`.
final wrappedReportProvider =
    FutureProvider.family<VyraWrappedReport, int?>((ref, requestedYear) async {
  final songs = ref.watch(libraryProvider.select((s) => s.songs));
  ref.watch(listeningStatsVersionProvider);
  final db = ref.watch(vyraDatabaseProvider);
  final daily = await db.getAllDailyStats();
  final songDaily = await db.getAllSongDailyStats();
  return WrappedAnalyticsCalculator.buildReport(
    dailyStats: daily,
    songDailyStats: songDaily,
    librarySongs: songs,
    requestedYear: requestedYear,
  );
});

/// 24-hour play counts powering Home's "When you listen" spline area chart.
final hourlyPlaysProvider = FutureProvider<List<int>>((ref) async {
  ref.watch(recentSongIdsProvider);
  ref.watch(listeningStatsVersionProvider);
  final db = ref.watch(vyraDatabaseProvider);
  return db.getHourlyPlays();
});

/// Selected time range for the Home `Pulse` Listening Intelligence Dashboard.
class PulseRangeNotifier extends Notifier<PulseRange> {
  @override
  PulseRange build() => PulseRange.week;

  void select(PulseRange range) => state = range;
}

final pulseRangeProvider = NotifierProvider<PulseRangeNotifier, PulseRange>(
  PulseRangeNotifier.new,
);

/// Full real local Pulse analytics snapshot for the requested [PulseRange].
final pulseSnapshotProvider =
    FutureProvider.family<PulseSnapshot, PulseRange>((ref, range) async {
  final songs = ref.watch(libraryProvider.select((s) => s.songs));
  final dailyGoalMinutes = ref.watch(
    vyraSettingsProvider.select((s) => s.dailyGoalMinutes),
  );
  final persistedBest = ref.watch(
    vyraSettingsProvider.select((s) => s.bestStreakDays),
  );
  ref.watch(listeningStatsVersionProvider);
  ref.watch(recentSongIdsProvider);

  final db = ref.watch(vyraDatabaseProvider);
  final settingsRepo = ref.watch(vyraSettingsRepoProvider);
  final daily = await db.getAllDailyStats();
  final songDaily = await db.getAllSongDailyStats();
  final hourlyMs = await db.getHourlyListenedMs();
  final sessionTimestamps = await db.getListeningSessionTimestamps();

  final snapshot = PulseAnalyticsCalculator.buildSnapshot(
    range: range,
    dailyStats: daily,
    songDailyStats: songDaily,
    hourlyListenedMs: hourlyMs,
    sessionTimestampsMs: sessionTimestamps,
    librarySongs: songs,
    dailyGoalMinutes: dailyGoalMinutes,
    persistedBestStreakDays: persistedBest,
  );
  if (snapshot.bestStreakDays > persistedBest) {
    await settingsRepo.saveBestStreakDays(snapshot.bestStreakDays);
  }
  return snapshot;
});

/// Persisted recent search queries (max 8).
class RecentSearchesNotifier extends Notifier<List<String>> {
  @override
  List<String> build() =>
      ref.watch(vyraSettingsRepoProvider).loadRecentSearches();

  Future<void> add(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final next = [
      trimmed,
      ...state.where((q) => q.toLowerCase() != trimmed.toLowerCase()),
    ].take(8).toList(growable: false);
    state = next;
    await ref.read(vyraSettingsRepoProvider).saveRecentSearches(next);
  }

  Future<void> remove(String query) async {
    final next = state.where((q) => q != query).toList(growable: false);
    state = next;
    await ref.read(vyraSettingsRepoProvider).saveRecentSearches(next);
  }

  Future<void> clear() async {
    state = const [];
    await ref.read(vyraSettingsRepoProvider).saveRecentSearches(const []);
  }
}

final recentSearchesProvider =
    NotifierProvider<RecentSearchesNotifier, List<String>>(
  RecentSearchesNotifier.new,
);

/// Persisted recently tapped artist names (max 6).
class RecentArtistsNotifier extends Notifier<List<String>> {
  @override
  List<String> build() =>
      ref.watch(vyraSettingsRepoProvider).loadRecentArtists();

  Future<void> add(String artistName) async {
    final trimmed = artistName.trim();
    if (trimmed.isEmpty) return;
    final next = [
      trimmed,
      ...state.where((a) => a.toLowerCase() != trimmed.toLowerCase()),
    ].take(6).toList(growable: false);
    state = next;
    await ref.read(vyraSettingsRepoProvider).saveRecentArtists(next);
  }

  Future<void> clear() async {
    state = const [];
    await ref.read(vyraSettingsRepoProvider).saveRecentArtists(const []);
  }
}

final recentArtistsProvider =
    NotifierProvider<RecentArtistsNotifier, List<String>>(
  RecentArtistsNotifier.new,
);

/// Search state.
class SearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String value) => state = value;
  void clear() => state = '';
}

final searchQueryProvider =
    NotifierProvider<SearchQueryNotifier, String>(SearchQueryNotifier.new);

class SearchFilterNotifier extends Notifier<VyraSearchFilter> {
  @override
  VyraSearchFilter build() => VyraSearchFilter.all;

  void select(VyraSearchFilter filter) => state = filter;
}

final searchFilterProvider =
    NotifierProvider<SearchFilterNotifier, VyraSearchFilter>(
  SearchFilterNotifier.new,
);

class SearchResults {
  const SearchResults({
    this.songs = const [],
    this.albums = const [],
    this.artists = const [],
    this.folders = const [],
  });

  final List<Song> songs;
  final List<Album> albums;
  final List<ArtistListEntry> artists;
  final List<FolderGroup> folders;

  bool get isEmpty =>
      songs.isEmpty && albums.isEmpty && artists.isEmpty && folders.isEmpty;

  static SearchResults filter(AggregatedLibrary lib, String rawQuery) {
    final q = LibraryAggregator.normalize(rawQuery);
    if (q.isEmpty) return const SearchResults();

    final songs = lib.songs.where((s) {
      return LibraryAggregator.normalize(s.title).contains(q) ||
          LibraryAggregator.normalize(s.artist).contains(q) ||
          LibraryAggregator.normalize(s.album).contains(q);
    }).toList(growable: false);

    final albums = lib.albums.where((a) {
      return LibraryAggregator.normalize(a.title).contains(q) ||
          LibraryAggregator.normalize(a.artist).contains(q);
    }).toList(growable: false);

    final artists = lib.artists.where((entry) {
      return LibraryAggregator.normalize(entry.summary.name).contains(q);
    }).toList(growable: false);

    final folders = lib.folders.where((f) {
      return LibraryAggregator.normalize(f.name).contains(q) ||
          LibraryAggregator.normalize(f.path).contains(q);
    }).toList(growable: false);

    return SearchResults(
      songs: songs,
      albums: albums,
      artists: artists,
      folders: folders,
    );
  }
}

final searchResultsProvider = Provider<SearchResults>((ref) {
  final query = ref.watch(searchQueryProvider);
  final lib = ref.watch(aggregatedLibraryProvider);
  return SearchResults.filter(lib, query);
});

/// Per-album custom pastel canvas color overrides (`albumId -> ARGB int`).
class AlbumColorOverridesNotifier extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() =>
      ref.watch(vyraSettingsRepoProvider).loadAlbumColors();

  Future<void> setColor(String albumId, int? argb) async {
    final next = Map<String, int>.of(state);
    if (argb == null) {
      next.remove(albumId);
    } else {
      next[albumId] = argb;
    }
    state = next;
    await ref.read(vyraSettingsRepoProvider).saveAlbumColors(next);
  }
}

final albumColorOverridesProvider =
    NotifierProvider<AlbumColorOverridesNotifier, Map<String, int>>(
  AlbumColorOverridesNotifier.new,
);

/// Isolated per-album custom cover overrides (`albumId -> absolute local file path`).
/// NEVER mutates `artwork_cache_v2/` per-song embedded artwork files.
class AlbumCustomCoversNotifier extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() =>
      ref.watch(vyraSettingsRepoProvider).loadAlbumCustomCovers();

  Future<void> setCoverPath(String albumId, String? path) async {
    final prevPath = state[albumId];
    final next = Map<String, String>.of(state);
    if (path == null || path.trim().isEmpty) {
      next.remove(albumId);
    } else {
      next[albumId] = path.trim();
    }
    state = next;
    await ref.read(vyraSettingsRepoProvider).saveAlbumCustomCovers(next);
    if (prevPath != null && prevPath.isNotEmpty && prevPath != path) {
      try {
        final f = File(prevPath);
        PaintingBinding.instance.imageCache.evict(FileImage(f));
        if (await f.exists() && prevPath.contains('custom_album_photos')) {
          await f.delete();
        }
      } catch (_) {}
    }
  }
}

final albumCustomCoversProvider =
    NotifierProvider<AlbumCustomCoversNotifier, Map<String, String>>(
  AlbumCustomCoversNotifier.new,
);

/// Per-album subtle animated breathing hero cover toggle.
class AnimatedCoverAlbumsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() =>
      ref.watch(vyraSettingsRepoProvider).loadAnimatedCoverAlbums();

  Future<void> toggle(String albumId) async {
    final next = Set<String>.of(state);
    if (!next.add(albumId)) next.remove(albumId);
    state = next;
    await ref.read(vyraSettingsRepoProvider).saveAnimatedCoverAlbums(next);
  }

  Future<void> setEnabled(String albumId, bool enabled) async {
    final next = Set<String>.of(state);
    if (enabled) {
      next.add(albumId);
    } else {
      next.remove(albumId);
    }
    state = next;
    await ref.read(vyraSettingsRepoProvider).saveAnimatedCoverAlbums(next);
  }
}

final animatedCoverAlbumsProvider =
    NotifierProvider<AnimatedCoverAlbumsNotifier, Set<String>>(
  AnimatedCoverAlbumsNotifier.new,
);

/// Persisted custom Artist Picture & Transparent Logo PNG overrides (`artistKey`).
class ArtistCustomizationsNotifier
    extends Notifier<Map<String, ArtistCustomization>> {
  @override
  Map<String, ArtistCustomization> build() {
    unawaited(_load());
    return const {};
  }

  Future<void> _load() async {
    final map =
        await ref.read(vyraDatabaseProvider).getAllArtistCustomizations();
    state = map;
  }

  Future<void> setPicturePath(String artistName, String? path) async {
    final key = LibraryAggregator.normalize(artistName);
    await ref.read(vyraDatabaseProvider).saveArtistPicturePath(key, path);
    final prev = state[key];
    state = {
      ...state,
      key: ArtistCustomization(
        artistKey: key,
        picturePath: (path == null || path.isEmpty) ? null : path,
        logoPath: prev?.logoPath,
      ),
    };
  }

  Future<void> setLogoPath(String artistName, String? path) async {
    final key = LibraryAggregator.normalize(artistName);
    await ref.read(vyraDatabaseProvider).saveArtistLogoPath(key, path);
    final prev = state[key];
    state = {
      ...state,
      key: ArtistCustomization(
        artistKey: key,
        picturePath: prev?.picturePath,
        logoPath: (path == null || path.isEmpty) ? null : path,
      ),
    };
  }
}

final artistCustomizationsProvider = NotifierProvider<
    ArtistCustomizationsNotifier, Map<String, ArtistCustomization>>(
  ArtistCustomizationsNotifier.new,
);

/// Optional online Album bio metadata cached in SQLite (null cleanly offline).
final albumBioProvider =
    FutureProvider.family<AlbumBioMetadata?, Album>((ref, album) async {
  final db = ref.watch(vyraDatabaseProvider);
  const service = AlbumBioService();
  return service.fetchAndCache(db: db, album: album);
});
