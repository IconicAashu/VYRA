import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/models/models.dart';

/// Clean SharedPreferences-backed settings repository matching VYRA v4.0.1's
/// post-cleanup preference surface (zero legacy bloat keys).
class VyraSettingsRepository {
  VyraSettingsRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _kThemeMode = 'vyra_theme_mode';
  static const _kAccentPreset = 'vyra_accent_preset';
  static const _kArtworkStyle = 'vyra_artwork_style';
  static const _kPlayerUiStyle = 'vyra_player_ui_style';
  static const _kImmersiveThemeMode = 'vyra_immersive_theme_mode';
  static const _kImmersiveWaveProgressEnabled =
      'vyra_immersive_wave_progress_enabled';
  static const _kAppIcon = 'vyra_app_icon';
  static const _kFontFamilyTag = 'vyra_font_family_tag';
  static const _kHapticsEnabled = 'vyra_haptics_enabled';
  static const _kShowDuration = 'vyra_show_song_duration';
  static const _kShowDurationMigratedV2 = 'vyra_show_song_duration_migrated_v2';
  static const _kLibrarySort = 'vyra_library_sort';
  static const _kMinDurationSec = 'vyra_min_track_duration_sec';
  static const _kSkipRecordings = 'vyra_skip_recordings';
  static const _kExcludedFolders = 'vyra_excluded_folders';
  static const _kPlaybackSpeed = 'vyra_playback_speed';
  static const _kPlaybackPitch = 'vyra_playback_pitch';
  static const _kAutoplay = 'vyra_autoplay';
  static const _kCrossfadeSec = 'vyra_crossfade_seconds';
  static const _kFadeIn = 'vyra_fade_in';
  static const _kFadeOut = 'vyra_fade_out';
  static const _kVolumeNorm = 'vyra_volume_normalization';
  static const _kSleepTimerFadeOut = 'vyra_sleep_timer_fade_out';
  static const _kLyricsSync = 'vyra_lyrics_sync';
  static const _kOnlineLyrics = 'vyra_online_lyrics';
  static const _kBarBgStyle = 'vyra_bar_bg_style';
  static const _kBlurStrength = 'vyra_blur_strength';
  static const _kFullScreenMode = 'vyra_full_screen_mode';
  static const _kEqualizerJson = 'vyra_equalizer_json';

  static const _kLastSongId = 'vyra_last_song_id';
  static const _kLastPositionMs = 'vyra_last_position_ms';
  static const _kLastQueueIds = 'vyra_last_queue_ids';

  static const _kAlbumsGridMode = 'vyra_albums_grid_mode';
  static const _kArtistsGridMode = 'vyra_artists_grid_mode';
  static const _kAlbumsViewMode = 'vyra_albums_view_mode';
  static const _kArtistsViewMode = 'vyra_artists_view_mode';
  static const _kFoldersViewMode = 'vyra_folders_view_mode';
  static const _kHiddenFolders = 'vyra_hidden_folders';
  static const _kFolderColorsJson = 'vyra_folder_colors_json';
  static const _kRecentSearches = 'vyra_recent_searches';
  static const _kRecentArtists = 'vyra_recent_artists';
  static const _kHomeSectionOrder = 'vyra_home_section_order';
  static const _kHiddenHomeSections = 'vyra_hidden_home_sections';
  static const _kHomePlaylistsGridMode = 'vyra_home_playlists_grid_mode';
  static const _kShowTopSongBanner = 'vyra_show_top_song_banner';
  static const _kAlbumColorsJson = 'vyra_album_colors_json';
  static const _kAlbumCustomCovers = 'vyra_album_custom_covers_v1';
  static const _kAnimatedCoverAlbums = 'vyra_animated_cover_albums';
  static const _kStatsBackfillV1 = 'vyra_stats_backfill_v1';
  static const _kOnboardingDoneV5 = 'vyra_onboarding_done_v5';
  static const _kDailyGoalMinutes = 'vyra_daily_goal_minutes';
  static const _kBestStreakDays = 'vyra_best_streak_days';

  int loadDailyGoalMinutes() =>
      (_prefs.getInt(_kDailyGoalMinutes) ?? 30).clamp(5, 240);
  Future<void> saveDailyGoalMinutes(int minutes) =>
      _prefs.setInt(_kDailyGoalMinutes, minutes.clamp(5, 240));

  int loadBestStreakDays() {
    final v = _prefs.getInt(_kBestStreakDays) ?? 0;
    return v < 0 ? 0 : v;
  }

  Future<void> saveBestStreakDays(int days) {
    final safe = days < 0 ? 0 : days;
    final current = loadBestStreakDays();
    return _prefs.setInt(_kBestStreakDays, safe > current ? safe : current);
  }

  bool isOnboardingDone() => _prefs.getBool(_kOnboardingDoneV5) ?? false;
  Future<void> markOnboardingDone() =>
      _prefs.setBool(_kOnboardingDoneV5, true);

  bool hasStatsBackfillV1() => _prefs.getBool(_kStatsBackfillV1) ?? false;
  Future<void> markStatsBackfillV1Done() =>
      _prefs.setBool(_kStatsBackfillV1, true);

  bool loadAlbumsGridMode() => _prefs.getBool(_kAlbumsGridMode) ?? true;
  Future<void> saveAlbumsGridMode(bool isGrid) =>
      _prefs.setBool(_kAlbumsGridMode, isGrid);

  bool loadArtistsGridMode() => _prefs.getBool(_kArtistsGridMode) ?? true;
  Future<void> saveArtistsGridMode(bool isGrid) =>
      _prefs.setBool(_kArtistsGridMode, isGrid);

  /// 0 = 2-col large grid, 1 = 3-col compact grid, 2 = clean list.
  /// Defaults to 0 (2-col large grid) matching the reference Albums screen.
  int loadAlbumsViewMode() {
    final v = _prefs.getInt(_kAlbumsViewMode);
    if (v != null) return v.clamp(0, 2);
    return loadAlbumsGridMode() ? 0 : 2;
  }

  Future<void> saveAlbumsViewMode(int mode) async {
    final clamped = mode.clamp(0, 2);
    await _prefs.setInt(_kAlbumsViewMode, clamped);
    await _prefs.setBool(_kAlbumsGridMode, clamped != 2);
  }

  /// 0 = 2-col large grid, 1 = 3-col compact grid, 2 = clean list.
  int loadArtistsViewMode() {
    final v = _prefs.getInt(_kArtistsViewMode);
    if (v != null) return v.clamp(0, 2);
    return loadArtistsGridMode() ? 0 : 2;
  }

  Future<void> saveArtistsViewMode(int mode) async {
    final clamped = mode.clamp(0, 2);
    await _prefs.setInt(_kArtistsViewMode, clamped);
    await _prefs.setBool(_kArtistsGridMode, clamped != 2);
  }

  /// 0 = 2-col large grid, 1 = 3-col compact grid, 2 = clean list.
  int loadFoldersViewMode() => (_prefs.getInt(_kFoldersViewMode) ?? 0).clamp(0, 2);
  Future<void> saveFoldersViewMode(int mode) =>
      _prefs.setInt(_kFoldersViewMode, mode.clamp(0, 2));

  Set<String> loadHiddenFolders() =>
      (_prefs.getStringList(_kHiddenFolders) ?? const []).toSet();
  Future<void> saveHiddenFolders(Set<String> paths) =>
      _prefs.setStringList(_kHiddenFolders, paths.toList(growable: false));

  Map<String, int> loadFolderColors() {
    final raw = _prefs.getString(_kFolderColorsJson);
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map(
          (k, v) => MapEntry(k.toString(), (v as num).toInt()),
        );
      }
    } catch (_) {}
    return const {};
  }

  Future<void> saveFolderColors(Map<String, int> colors) =>
      _prefs.setString(_kFolderColorsJson, jsonEncode(colors));

  List<String> loadRecentSearches() =>
      _prefs.getStringList(_kRecentSearches) ?? const [];
  Future<void> saveRecentSearches(List<String> queries) =>
      _prefs.setStringList(_kRecentSearches, queries.take(8).toList(growable: false));

  List<String> loadRecentArtists() =>
      _prefs.getStringList(_kRecentArtists) ?? const [];
  Future<void> saveRecentArtists(List<String> names) =>
      _prefs.setStringList(_kRecentArtists, names.take(6).toList(growable: false));

  List<String> loadHomeSectionOrder() {
    const defaults = [
      'listening',
      'made_for_you',
      'quick_access',
      'your_library',
    ];
    final stored = _prefs.getStringList(_kHomeSectionOrder);
    if (stored == null || stored.isEmpty) return defaults;
    final merged = [
      ...stored.where(defaults.contains),
      ...defaults.where((k) => !stored.contains(k)),
    ];
    return merged;
  }

  Future<void> saveHomeSectionOrder(List<String> order) =>
      _prefs.setStringList(_kHomeSectionOrder, order);

  Set<String> loadHiddenHomeSections() =>
      (_prefs.getStringList(_kHiddenHomeSections) ?? const []).toSet();
  Future<void> saveHiddenHomeSections(Set<String> hidden) =>
      _prefs.setStringList(_kHiddenHomeSections, hidden.toList(growable: false));

  bool loadHomePlaylistsGridMode() =>
      _prefs.getBool(_kHomePlaylistsGridMode) ?? true;
  Future<void> saveHomePlaylistsGridMode(bool isGrid) =>
      _prefs.setBool(_kHomePlaylistsGridMode, isGrid);

  bool loadShowTopSongBanner() => _prefs.getBool(_kShowTopSongBanner) ?? true;
  Future<void> saveShowTopSongBanner(bool show) =>
      _prefs.setBool(_kShowTopSongBanner, show);

  Map<String, int> loadAlbumColors() {
    final raw = _prefs.getString(_kAlbumColorsJson);
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map(
          (k, v) => MapEntry(k.toString(), (v as num).toInt()),
        );
      }
    } catch (_) {}
    return const {};
  }

  Future<void> saveAlbumColors(Map<String, int> colors) =>
      _prefs.setString(_kAlbumColorsJson, jsonEncode(colors));

  Set<String> loadAnimatedCoverAlbums() =>
      (_prefs.getStringList(_kAnimatedCoverAlbums) ?? const []).toSet();
  Future<void> saveAnimatedCoverAlbums(Set<String> albumIds) =>
      _prefs.setStringList(
        _kAnimatedCoverAlbums,
        albumIds.toList(growable: false),
      );

  T _enumByName<T extends Enum>(List<T> values, String? name, T fallback) {
    if (name == null) return fallback;
    for (final v in values) {
      if (v.name == name) return v;
    }
    return fallback;
  }

  VyraSettings loadSettings() {
    return VyraSettings(
      themeMode: _enumByName(
        VyraThemeMode.values,
        _prefs.getString(_kThemeMode),
        VyraThemeMode.dark,
      ),
      accentPreset: _enumByName(
        VyraAccentPreset.values,
        _prefs.getString(_kAccentPreset),
        VyraAccentPreset.neutral,
      ),
      artworkStyle: _enumByName(
        VyraArtworkStyle.values,
        _prefs.getString(_kArtworkStyle),
        VyraArtworkStyle.rounded,
      ),
      playerUiStyle: _enumByName(
        VyraPlayerUiStyle.values,
        _prefs.getString(_kPlayerUiStyle),
        VyraPlayerUiStyle.classic,
      ),
      immersiveThemeMode: _enumByName(
        ImmersiveThemeMode.values,
        _prefs.getString(_kImmersiveThemeMode),
        ImmersiveThemeMode.matchApp,
      ),
      immersiveWaveProgressEnabled:
          _prefs.getBool(_kImmersiveWaveProgressEnabled) ?? true,
      appIcon: VyraAppIconOption.fromId(_prefs.getString(_kAppIcon)),
      fontFamilyTag: _prefs.getString(_kFontFamilyTag) ?? 'SYSTEM_DEFAULT',
      hapticFeedbackEnabled: _prefs.getBool(_kHapticsEnabled) ?? true,
      showSongDurationInLists:
          (_prefs.getBool(_kShowDurationMigratedV2) ?? false)
              ? (_prefs.getBool(_kShowDuration) ?? false)
              : false,
      librarySort: _enumByName(
        LibrarySortOption.values,
        _prefs.getString(_kLibrarySort),
        LibrarySortOption.titleAsc,
      ),
      minTrackDurationSec: _prefs.getInt(_kMinDurationSec) ?? 15,
      skipRecordings: _prefs.getBool(_kSkipRecordings) ?? true,
      excludedFolders: (_prefs.getStringList(_kExcludedFolders) ?? const []).toSet(),
      playbackSpeed: _prefs.getDouble(_kPlaybackSpeed) ?? 1.0,
      playbackPitch: _prefs.getDouble(_kPlaybackPitch) ?? 1.0,
      autoplayEnabled: _prefs.getBool(_kAutoplay) ?? true,
      crossfadeSeconds: _prefs.getInt(_kCrossfadeSec) ?? 0,
      fadeInEnabled: _prefs.getBool(_kFadeIn) ?? false,
      fadeOutEnabled: _prefs.getBool(_kFadeOut) ?? false,
      volumeNormalizationEnabled: _prefs.getBool(_kVolumeNorm) ?? false,
      sleepTimerFadeOutEnabled: _prefs.getBool(_kSleepTimerFadeOut) ?? true,
      lyricsSyncEnabled: _prefs.getBool(_kLyricsSync) ?? true,
      onlineLyricsSearchEnabled: _prefs.getBool(_kOnlineLyrics) ?? true,
      barBackgroundStyle: _enumByName(
        VyraBarBackgroundStyle.values,
        _prefs.getString(_kBarBgStyle),
        VyraBarBackgroundStyle.fade,
      ),
      blurStrength: _enumByName(
        VyraBlurStrength.values,
        _prefs.getString(_kBlurStrength),
        VyraBlurStrength.medium,
      ),
      fullScreenMode: _prefs.getBool(_kFullScreenMode) ?? false,
      dailyGoalMinutes: loadDailyGoalMinutes(),
      bestStreakDays: loadBestStreakDays(),
    );
  }

  Future<void> saveSettings(VyraSettings settings) async {
    await Future.wait([
      _prefs.setString(_kThemeMode, settings.themeMode.name),
      _prefs.setString(_kAccentPreset, settings.accentPreset.name),
      _prefs.setString(_kArtworkStyle, settings.artworkStyle.name),
      _prefs.setString(_kPlayerUiStyle, settings.playerUiStyle.name),
      _prefs.setString(_kImmersiveThemeMode, settings.immersiveThemeMode.name),
      _prefs.setBool(
        _kImmersiveWaveProgressEnabled,
        settings.immersiveWaveProgressEnabled,
      ),
      _prefs.setString(_kAppIcon, settings.appIcon.id),
      _prefs.setString(_kFontFamilyTag, settings.fontFamilyTag),
      _prefs.setBool(_kHapticsEnabled, settings.hapticFeedbackEnabled),
      _prefs.setBool(_kShowDuration, settings.showSongDurationInLists),
      _prefs.setBool(_kShowDurationMigratedV2, true),
      _prefs.setString(_kLibrarySort, settings.librarySort.name),
      _prefs.setInt(_kMinDurationSec, settings.minTrackDurationSec),
      _prefs.setBool(_kSkipRecordings, settings.skipRecordings),
      _prefs.setStringList(
        _kExcludedFolders,
        settings.excludedFolders.toList(growable: false),
      ),
      _prefs.setDouble(_kPlaybackSpeed, settings.playbackSpeed),
      _prefs.setDouble(_kPlaybackPitch, settings.playbackPitch),
      _prefs.setBool(_kAutoplay, settings.autoplayEnabled),
      _prefs.setInt(_kCrossfadeSec, settings.crossfadeSeconds),
      _prefs.setBool(_kFadeIn, settings.fadeInEnabled),
      _prefs.setBool(_kFadeOut, settings.fadeOutEnabled),
      _prefs.setBool(_kVolumeNorm, settings.volumeNormalizationEnabled),
      _prefs.setBool(_kSleepTimerFadeOut, settings.sleepTimerFadeOutEnabled),
      _prefs.setBool(_kLyricsSync, settings.lyricsSyncEnabled),
      _prefs.setBool(_kOnlineLyrics, settings.onlineLyricsSearchEnabled),
      _prefs.setString(_kBarBgStyle, settings.barBackgroundStyle.name),
      _prefs.setString(_kBlurStrength, settings.blurStrength.name),
      _prefs.setBool(_kFullScreenMode, settings.fullScreenMode),
      _prefs.setInt(
        _kDailyGoalMinutes,
        settings.dailyGoalMinutes.clamp(5, 240),
      ),
      _prefs.setInt(
        _kBestStreakDays,
        settings.bestStreakDays > loadBestStreakDays()
            ? settings.bestStreakDays
            : loadBestStreakDays(),
      ),
    ]);
  }

  EqualizerState loadEqualizer() {
    final raw = _prefs.getString(_kEqualizerJson);
    if (raw == null || raw.isEmpty) return const EqualizerState();
    try {
      final map = jsonDecode(raw);
      if (map is Map<String, Object?>) {
        return EqualizerState.fromJson(map);
      }
      if (map is Map) {
        return EqualizerState.fromJson(
          map.map((k, v) => MapEntry(k.toString(), v)),
        );
      }
    } catch (_) {
      // Fallback to defaults if corrupted.
    }
    return const EqualizerState();
  }

  Future<void> saveEqualizer(EqualizerState state) async {
    await _prefs.setString(_kEqualizerJson, jsonEncode(state.toJson()));
  }

  LastPlaybackSnapshot loadLastPlaybackSnapshot() {
    return LastPlaybackSnapshot(
      songId: _prefs.getString(_kLastSongId),
      positionMs: _prefs.getInt(_kLastPositionMs) ?? 0,
      queueIds: _prefs.getStringList(_kLastQueueIds) ?? const [],
    );
  }

  Future<void> saveLastPlaybackSnapshot(LastPlaybackSnapshot snapshot) async {
    if (snapshot.songId == null || snapshot.songId!.isEmpty) {
      await _prefs.remove(_kLastSongId);
    } else {
      await _prefs.setString(_kLastSongId, snapshot.songId!);
    }
    await _prefs.setInt(
      _kLastPositionMs,
      snapshot.positionMs < 0 ? 0 : snapshot.positionMs,
    );
    await _prefs.setStringList(_kLastQueueIds, snapshot.queueIds);
  }

  /// Exports all user-facing app & view preferences into a plain JSON map for Backup v2.
  Map<String, Object?> exportPreferencesJson() {
    final s = loadSettings();
    return {
      'themeMode': s.themeMode.name,
      'accentPreset': s.accentPreset.name,
      'artworkStyle': s.artworkStyle.name,
      'playerUiStyle': s.playerUiStyle.name,
      'immersiveThemeMode': s.immersiveThemeMode.name,
      'immersiveWaveProgressEnabled': s.immersiveWaveProgressEnabled,
      'appIcon': s.appIcon.id,
      'fontFamilyTag': s.fontFamilyTag,
      'hapticFeedbackEnabled': s.hapticFeedbackEnabled,
      'showSongDurationInLists': s.showSongDurationInLists,
      'librarySort': s.librarySort.name,
      'minTrackDurationSec': s.minTrackDurationSec,
      'skipRecordings': s.skipRecordings,
      'excludedFolders': s.excludedFolders.toList(growable: false),
      'playbackSpeed': s.playbackSpeed,
      'playbackPitch': s.playbackPitch,
      'autoplayEnabled': s.autoplayEnabled,
      'crossfadeSeconds': s.crossfadeSeconds,
      'fadeInEnabled': s.fadeInEnabled,
      'fadeOutEnabled': s.fadeOutEnabled,
      'volumeNormalizationEnabled': s.volumeNormalizationEnabled,
      'sleepTimerFadeOutEnabled': s.sleepTimerFadeOutEnabled,
      'lyricsSyncEnabled': s.lyricsSyncEnabled,
      'onlineLyricsSearchEnabled': s.onlineLyricsSearchEnabled,
      'barBackgroundStyle': s.barBackgroundStyle.name,
      'blurStrength': s.blurStrength.name,
      'fullScreenMode': s.fullScreenMode,
      'albumsViewMode': loadAlbumsViewMode(),
      'artistsViewMode': loadArtistsViewMode(),
      'foldersViewMode': loadFoldersViewMode(),
      'hiddenFolders': loadHiddenFolders().toList(growable: false),
      'folderColors': loadFolderColors(),
      'albumColors': loadAlbumColors(),
      'homeSectionOrder': loadHomeSectionOrder(),
      'hiddenHomeSections': loadHiddenHomeSections().toList(growable: false),
      'homePlaylistsGridMode': loadHomePlaylistsGridMode(),
      'showTopSongBanner': loadShowTopSongBanner(),
      'recentSearches': loadRecentSearches(),
      'recentArtists': loadRecentArtists(),
      'dailyGoalMinutes': loadDailyGoalMinutes(),
      'bestStreakDays': loadBestStreakDays(),
    };
  }

  /// Applies validated preferences from a Backup v2 `settings` map cleanly.
  Future<void> applyImportedPreferencesJson(Map<String, Object?> map) async {
    final cur = loadSettings();
    List<String> strList(Object? raw, List<String> fallback) {
      if (raw is! List) return fallback;
      return raw.whereType<String>().toList(growable: false);
    }

    Map<String, int> intMap(Object? raw) {
      if (raw is! Map) return const {};
      final out = <String, int>{};
      raw.forEach((k, v) {
        if (v is num) out[k.toString()] = v.toInt();
      });
      return out;
    }

    final next = cur.copyWith(
      themeMode: _enumByName(
        VyraThemeMode.values,
        (map['themeMode'] as String?)?.toLowerCase(),
        cur.themeMode,
      ),
      accentPreset: _enumByName(
        VyraAccentPreset.values,
        map['accentPreset'] as String?,
        cur.accentPreset,
      ),
      artworkStyle: _enumByName(
        VyraArtworkStyle.values,
        (map['artworkStyle'] as String?)?.toLowerCase(),
        cur.artworkStyle,
      ),
      playerUiStyle: _enumByName(
        VyraPlayerUiStyle.values,
        map['playerUiStyle'] as String?,
        cur.playerUiStyle,
      ),
      immersiveThemeMode: _enumByName(
        ImmersiveThemeMode.values,
        map['immersiveThemeMode'] as String?,
        ImmersiveThemeMode.matchApp,
      ),
      immersiveWaveProgressEnabled:
          (map['immersiveWaveProgressEnabled'] as bool?) ?? true,
      appIcon: map['appIcon'] is String
          ? VyraAppIconOption.fromId(map['appIcon'] as String?)
          : cur.appIcon,
      fontFamilyTag: (map['fontFamilyTag'] as String?) ?? cur.fontFamilyTag,
      hapticFeedbackEnabled:
          (map['hapticFeedbackEnabled'] as bool?) ?? cur.hapticFeedbackEnabled,
      showSongDurationInLists: (map['showSongDurationInLists'] as bool?) ??
          cur.showSongDurationInLists,
      librarySort: _enumByName(
        LibrarySortOption.values,
        map['librarySort'] as String?,
        cur.librarySort,
      ),
      minTrackDurationSec:
          (map['minTrackDurationSec'] as num?)?.toInt() ??
              cur.minTrackDurationSec,
      skipRecordings: (map['skipRecordings'] as bool?) ?? cur.skipRecordings,
      excludedFolders: map['excludedFolders'] is List
          ? strList(map['excludedFolders'], const []).toSet()
          : cur.excludedFolders,
      playbackSpeed:
          (map['playbackSpeed'] as num?)?.toDouble() ?? cur.playbackSpeed,
      playbackPitch:
          (map['playbackPitch'] as num?)?.toDouble() ?? cur.playbackPitch,
      autoplayEnabled:
          (map['autoplayEnabled'] as bool?) ?? cur.autoplayEnabled,
      crossfadeSeconds:
          (map['crossfadeSeconds'] as num?)?.toInt() ?? cur.crossfadeSeconds,
      fadeInEnabled: (map['fadeInEnabled'] as bool?) ?? cur.fadeInEnabled,
      fadeOutEnabled: (map['fadeOutEnabled'] as bool?) ?? cur.fadeOutEnabled,
      volumeNormalizationEnabled:
          (map['volumeNormalizationEnabled'] as bool?) ??
              cur.volumeNormalizationEnabled,
      sleepTimerFadeOutEnabled: (map['sleepTimerFadeOutEnabled'] as bool?) ??
          cur.sleepTimerFadeOutEnabled,
      lyricsSyncEnabled:
          (map['lyricsSyncEnabled'] as bool?) ?? cur.lyricsSyncEnabled,
      onlineLyricsSearchEnabled: (map['onlineLyricsSearchEnabled'] as bool?) ??
          cur.onlineLyricsSearchEnabled,
      barBackgroundStyle: _enumByName(
        VyraBarBackgroundStyle.values,
        map['barBackgroundStyle'] as String?,
        cur.barBackgroundStyle,
      ),
      blurStrength: _enumByName(
        VyraBlurStrength.values,
        map['blurStrength'] as String?,
        cur.blurStrength,
      ),
      fullScreenMode: (map['fullScreenMode'] as bool?) ?? cur.fullScreenMode,
      dailyGoalMinutes: map['dailyGoalMinutes'] is num
          ? (map['dailyGoalMinutes'] as num).toInt().clamp(5, 240)
          : cur.dailyGoalMinutes,
      bestStreakDays: map['bestStreakDays'] is num
          ? ((map['bestStreakDays'] as num).toInt() > cur.bestStreakDays
              ? (map['bestStreakDays'] as num).toInt()
              : cur.bestStreakDays)
          : cur.bestStreakDays,
    );
    await saveSettings(next);

    if (map['albumsViewMode'] is num) {
      await saveAlbumsViewMode((map['albumsViewMode'] as num).toInt());
    }
    if (map['artistsViewMode'] is num) {
      await saveArtistsViewMode((map['artistsViewMode'] as num).toInt());
    }
    if (map['foldersViewMode'] is num) {
      await saveFoldersViewMode((map['foldersViewMode'] as num).toInt());
    }
    if (map['hiddenFolders'] is List) {
      await saveHiddenFolders(strList(map['hiddenFolders'], const []).toSet());
    }
    if (map['folderColors'] is Map) {
      await saveFolderColors(intMap(map['folderColors']));
    }
    if (map['albumColors'] is Map) {
      await saveAlbumColors(intMap(map['albumColors']));
    }
    if (map['homeSectionOrder'] is List) {
      const valid = {
        'listening',
        'made_for_you',
        'quick_access',
        'your_library',
      };
      final rawOrder = strList(map['homeSectionOrder'], const []);
      final merged = [
        ...rawOrder.where(valid.contains),
        ...valid.where((k) => !rawOrder.contains(k)),
      ];
      await saveHomeSectionOrder(merged);
    }
    if (map['hiddenHomeSections'] is List) {
      await saveHiddenHomeSections(
        strList(map['hiddenHomeSections'], const []).toSet(),
      );
    }
    if (map['homePlaylistsGridMode'] is bool) {
      await saveHomePlaylistsGridMode(map['homePlaylistsGridMode'] as bool);
    }
    if (map['showTopSongBanner'] is bool) {
      await saveShowTopSongBanner(map['showTopSongBanner'] as bool);
    }
    if (map['recentSearches'] is List) {
      await saveRecentSearches(strList(map['recentSearches'], const []));
    }
    if (map['recentArtists'] is List) {
      await saveRecentArtists(strList(map['recentArtists'], const []));
    }
  }

  /// Isolated per-album custom cover file paths (`albumId -> local file path`).
  /// Strictly separate from `artwork_cache_v2/` embedded per-song artwork.
  Map<String, String> loadAlbumCustomCovers() {
    final raw = _prefs.getString(_kAlbumCustomCovers);
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return {
          for (final entry in decoded.entries)
            if (entry.key is String &&
                entry.value is String &&
                (entry.value as String).isNotEmpty)
              entry.key as String: entry.value as String,
        };
      }
    } catch (_) {}
    return const {};
  }

  Future<void> saveAlbumCustomCovers(Map<String, String> map) async {
    await _prefs.setString(_kAlbumCustomCovers, jsonEncode(map));
  }
}
