import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/vyra_artwork_image.dart';
import '../../ui/components/vyra_dividers.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/theme/vyra_theme.dart';
import 'wrapped_analytics_calculator.dart';

/// Redesigned **Soundprint 2026** editorial poster carousel harmonizing with
/// VYRA's **Velvet Slate (Dark)** and **Satin Pearl (Light)** design system.
///
/// Features 3 export-identical `26px`-radius poster cards (`Overview`,
/// `Top Tracks`, `Top Artist`) driven strictly by real local listening stats,
/// plus direct `Save Card` and `Share` actions.
class YourYearReplayedScreen extends ConsumerStatefulWidget {
  const YourYearReplayedScreen({super.key});

  @override
  ConsumerState<YourYearReplayedScreen> createState() =>
      _YourYearReplayedScreenState();
}

class _YourYearReplayedScreenState
    extends ConsumerState<YourYearReplayedScreen> {
  final _pageController = PageController(viewportFraction: 0.88);
  final _posterKeys = List<GlobalKey>.generate(3, (_) => GlobalKey());

  int? _requestedYear;
  int _activePosterPage = 0;
  bool _isSaving = false;
  bool _isSharing = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  static String _formatInt(int value) {
    final s = value.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final posFromEnd = s.length - i;
      buf.write(s[i]);
      if (posFromEnd > 1 && posFromEnd % 3 == 1) {
        buf.write(',');
      }
    }
    return buf.toString();
  }

  static String _formatHeroDuration(int totalMs) {
    if (totalMs <= 0) return '0m';
    final totalMinutes = (totalMs / 60000).round();
    if (totalMinutes < 1) return '<1m';
    if (totalMinutes < 60) return '${totalMinutes}m';
    final hours = totalMinutes ~/ 60;
    final rem = totalMinutes % 60;
    if (rem == 0) return '${hours}h';
    return '${hours}h ${rem}m';
  }

  static String _heroDurationSubtitle(int totalMs) {
    if (totalMs < 3600000) return 'minutes listened';
    return 'time listened';
  }

  static String _formatHour(int hour) {
    final normalized = hour % 24;
    if (normalized == 0) return '12 AM';
    if (normalized < 12) return '$normalized AM';
    if (normalized == 12) return '12 PM';
    return '${normalized - 12} PM';
  }

  Future<ui.Image?> _captureCurrentPosterImage() async {
    final page = _activePosterPage.clamp(0, 2);
    final ctx = _posterKeys[page].currentContext;
    if (ctx == null || !mounted) return null;
    final renderObj = ctx.findRenderObject();
    if (renderObj is! RenderRepaintBoundary) return null;
    if (renderObj.debugNeedsPaint) {
      await SchedulerBinding.instance.endOfFrame;
      if (!mounted) return null;
    }
    return renderObj.toImage(pixelRatio: 3.0);
  }

  Future<void> _saveCurrentPoster(VyraWrappedReport report) async {
    if (_isSaving) return;
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;
    final toast = ref.read(vyraToastProvider.notifier);

    setState(() => _isSaving = true);
    ui.Image? image;
    try {
      image = await _captureCurrentPosterImage();
      if (image == null) {
        toast.show('Could not capture card — try again');
        return;
      }
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null || byteData.lengthInBytes == 0) {
        toast.show('Could not encode card image');
        return;
      }

      final page = _activePosterPage.clamp(0, 2);
      final slug = switch (page) {
        0 => 'overview',
        1 => 'top_tracks',
        _ => 'top_artist',
      };
      final ts = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'VYRA_Soundprint_${report.year}_${slug}_$ts.png';
      final bytes = byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );

      final result = await bridge.saveImageToGallery(
        bytes: bytes,
        fileName: fileName,
      );
      if (!mounted) return;
      if (result['status'] == 'saved') {
        bridge.triggerHaptic(type: 'click', enabled: haptics);
        toast.show('Saved to Pictures/VYRA');
      } else {
        final msg = (result['message'] as String?)?.trim();
        toast.show(
          (msg != null && msg.isNotEmpty)
              ? 'Save failed: $msg'
              : 'Could not save card to gallery',
        );
      }
    } catch (err) {
      debugPrint('[Soundprint] Save Card failed: $err');
      if (mounted) toast.show('Could not save card: $err');
    } finally {
      image?.dispose();
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _shareCurrentPoster(VyraWrappedReport report) async {
    if (_isSharing) return;
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;
    final toast = ref.read(vyraToastProvider.notifier);
    bridge.triggerHaptic(type: 'click', enabled: haptics);

    setState(() => _isSharing = true);
    ui.Image? image;
    try {
      image = await _captureCurrentPosterImage();
      if (image == null) {
        toast.show('Could not prepare share image');
        return;
      }
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null || byteData.lengthInBytes == 0) {
        toast.show('Could not prepare share image');
        return;
      }
      final page = _activePosterPage.clamp(0, 2);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/vyra_soundprint_${report.year}_$page.png');
      final bytes = byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: 'Soundprint ${report.year} · VYRA by Aashu',
        ),
      );
    } catch (err) {
      debugPrint('[Soundprint] Share failed: $err');
      if (mounted) toast.show('Could not prepare share image');
    } finally {
      image?.dispose();
      if (mounted) setState(() => _isSharing = false);
    }
  }

  Song? _resolveSongForTopTrack(
    WrappedTopSong item,
    Map<String, Song> songsById,
  ) {
    final existing = songsById[item.songId];
    if (existing != null) return existing;
    if (item.albumId.isEmpty &&
        item.contentUri.isEmpty &&
        item.filePath.isEmpty) {
      return null;
    }
    return Song(
      id: item.songId,
      title: item.title,
      artist: item.artist,
      album: item.album,
      albumId: item.albumId,
      durationMs: item.listenedMs,
      contentUri: item.contentUri,
      filePath: item.filePath,
    );
  }

  Song? _resolveSongForTopArtist(
    WrappedTopArtist artist,
    List<Song> librarySongs,
    List<WrappedTopSong> topSongs,
  ) {
    final artistLower = artist.artistName.trim().toLowerCase();
    for (final s in topSongs) {
      if (s.artist.trim().toLowerCase() == artistLower) {
        final match = librarySongs.where((l) => l.id == s.songId).firstOrNull;
        if (match != null) return match;
      }
    }
    for (final l in librarySongs) {
      if (l.artist.trim().toLowerCase() == artistLower) return l;
    }
    if (artist.albumId.isEmpty &&
        artist.contentUri.isEmpty &&
        artist.filePath.isEmpty) {
      return null;
    }
    return Song(
      id: artist.artistId.isNotEmpty ? artist.artistId : artist.artistName,
      title: artist.artistName,
      artist: artist.artistName,
      album: '',
      albumId: artist.albumId,
      durationMs: artist.listenedMs,
      contentUri: artist.contentUri,
      filePath: artist.filePath,
    );
  }

  String? _resolveTopTrackForArtist(
    WrappedTopArtist artist,
    VyraWrappedReport report,
  ) {
    final artistLower = artist.artistName.trim().toLowerCase();
    for (final s in report.topSongs) {
      if (s.artist.trim().toLowerCase() == artistLower && s.title.isNotEmpty) {
        return s.title;
      }
    }
    return report.mostRepeatedSong?.title.isNotEmpty == true
        ? report.mostRepeatedSong!.title
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? const Color(0xFF000000) : const Color(0xFFF3F1ED);
    final textPrimary =
        isDark ? const Color(0xFFF3F3F7) : const Color(0xFF141416);
    final textSecondary =
        isDark ? const Color(0xFF8E8E9C) : const Color(0xFF6C6B70);
    final coral = isDark ? const Color(0xFFFF5C6C) : const Color(0xFFE04B5A);

    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    final reportAsync = ref.watch(wrappedReportProvider(_requestedYear));
    final pulse = ref.watch(pulseSnapshotProvider(PulseRange.all)).value;
    final librarySongs = ref.watch(libraryProvider.select((s) => s.songs));
    final songsById = {for (final s in librarySongs) s.id: s};
    final activeReport = reportAsync.value;
    final displayYear = activeReport?.year ?? _requestedYear ?? DateTime.now().year;

    final hasData = activeReport?.hasData ?? false;
    final isCurrentYear = displayYear == DateTime.now().year;

    return Scaffold(
      backgroundColor: canvasBg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Stationary multi-stop radial ambient backdrop (zero runtime blur!)
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: _SoundprintAmbientBackdrop(isDark: isDark),
              ),
            ),
          ),

          SafeArea(
            top: false,
            bottom: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(0, topPad + 10, 0, bottomPad + 16),
              child: Column(
                children: [
                  // Minimal top header bar
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: SizedBox(
                      height: 42,
                      child: Row(
                        children: [
                        SizedBox(
                          width: 44,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: _FrostedCircleIconButton(
                              key: const ValueKey('soundprint_back_button'),
                              isDark: isDark,
                              icon: Icons.arrow_back_rounded,
                              onTap: () => Navigator.of(context).maybePop(),
                            ),
                          ),
                        ),
                          Expanded(
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Soundprint $displayYear',
                                      maxLines: 1,
                                      softWrap: false,
                                      style: TextStyle(
                                        color: textPrimary,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.2,
                                        decoration: TextDecoration.none,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: coral,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: coral.withValues(alpha: 0.55),
                                            blurRadius: 6,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 44,
                            child: hasData
                                ? Align(
                                    alignment: Alignment.centerRight,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        '${_activePosterPage + 1} / 3',
                                        maxLines: 1,
                                        softWrap: false,
                                        style: TextStyle(
                                          color: textSecondary,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          fontFeatures: VyraTheme.tabularFigures,
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Optional year selector pills (only when multiple years exist)
                  if (activeReport != null &&
                      activeReport.availableYears.length > 1) ...[
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: activeReport.availableYears.map((yr) {
                          final selected = yr == activeReport.year;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: VyraPressScale(
                              pressedScale: 0.94,
                              onTap: () {
                                setState(() {
                                  _requestedYear = yr;
                                  _activePosterPage = 0;
                                });
                                if (_pageController.hasClients) {
                                  _pageController.jumpToPage(0);
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? textPrimary
                                      : (isDark
                                          ? Colors.white.withValues(alpha: 0.08)
                                          : const Color(0xFFE7E4DD)),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '$yr',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: VyraTheme.tabularFigures,
                                    color: selected
                                        ? (isDark
                                            ? const Color(0xFF000000)
                                            : Colors.white)
                                        : textSecondary,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(growable: false),
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),

                  // Main content area: Loading / Empty State / 3-Poster Editorial Carousel
                  Expanded(
                    child: activeReport == null
                        ? Center(
                            child: CircularProgressIndicator(
                              color: coral,
                              strokeWidth: 2.4,
                            ),
                          )
                        : !activeReport.hasData
                            ? Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 22),
                                child: Center(
                                  child: _EmptySoundprintCard(
                                    year: activeReport.year,
                                    isDark: isDark,
                                  ),
                                ),
                              )
                            : LayoutBuilder(
                                builder: (context, constraints) {
                                  final maxCardHeight =
                                      constraints.maxHeight.clamp(380.0, 560.0);
                                  return PageView.builder(
                                    controller: _pageController,
                                    itemCount: 3,
                                    physics: const BouncingScrollPhysics(),
                                    onPageChanged: (idx) {
                                      setState(() => _activePosterPage = idx);
                                    },
                                    itemBuilder: (context, idx) {
                                      return AnimatedBuilder(
                                        animation: _pageController,
                                        builder: (context, child) {
                                          var scale = 1.0;
                                          if (_pageController.hasClients &&
                                              _pageController
                                                  .position.haveDimensions) {
                                            final page =
                                                _pageController.page ?? 0.0;
                                            final dist =
                                                (page - idx).abs().clamp(0.0, 1.0);
                                            scale = 1.0 - (dist * 0.055);
                                          } else {
                                            scale = idx == _activePosterPage
                                                ? 1.0
                                                : 0.945;
                                          }
                                          return Center(
                                            child: Transform.scale(
                                              scale: scale,
                                              child: child,
                                            ),
                                          );
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 6,
                                          ),
                                          child: ConstrainedBox(
                                            constraints: BoxConstraints(
                                              maxHeight: maxCardHeight,
                                            ),
                                            child: DecoratedBox(
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(26),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: Colors.black
                                                        .withValues(
                                                      alpha:
                                                          isDark ? 0.52 : 0.16,
                                                    ),
                                                    blurRadius: 28,
                                                    offset:
                                                        const Offset(0, 14),
                                                  ),
                                                ],
                                              ),
                                              child: RepaintBoundary(
                                                key: _posterKeys[idx],
                                                child: switch (idx) {
                                                  0 => _OverviewPosterCard(
                                                      key: const ValueKey(
                                                        'soundprint_card_overview',
                                                      ),
                                                      report: activeReport,
                                                      pulse: isCurrentYear
                                                          ? pulse
                                                          : null,
                                                      durationValue:
                                                          _formatHeroDuration(
                                                        activeReport
                                                            .totalListeningMs,
                                                      ),
                                                      durationSubtitle:
                                                          _heroDurationSubtitle(
                                                        activeReport
                                                            .totalListeningMs,
                                                      ),
                                                      formatInt: _formatInt,
                                                      formatHour: _formatHour,
                                                    ),
                                                  1 => _TopTracksPosterCard(
                                                      key: const ValueKey(
                                                        'soundprint_card_top_tracks',
                                                      ),
                                                      report: activeReport,
                                                      songsById: songsById,
                                                      resolveSong:
                                                          _resolveSongForTopTrack,
                                                      formatInt: _formatInt,
                                                    ),
                                                  _ => _TopArtistPosterCard(
                                                      key: const ValueKey(
                                                        'soundprint_card_top_artist',
                                                      ),
                                                      report: activeReport,
                                                      artistSong: activeReport
                                                                  .topArtists
                                                                  .isNotEmpty
                                                          ? _resolveSongForTopArtist(
                                                              activeReport
                                                                  .topArtists
                                                                  .first,
                                                              librarySongs,
                                                              activeReport
                                                                  .topSongs,
                                                            )
                                                          : null,
                                                      onRepeatTrackTitle:
                                                          activeReport
                                                                  .topArtists
                                                                  .isNotEmpty
                                                              ? _resolveTopTrackForArtist(
                                                                  activeReport
                                                                      .topArtists
                                                                      .first,
                                                                  activeReport,
                                                                )
                                                              : null,
                                                      formatInt: _formatInt,
                                                    ),
                                                },
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),
                  ),

                  // Bottom action dock (animated capsule page dots + Save Card / Share)
                  if (hasData) ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(3, (idx) {
                        final active = idx == _activePosterPage;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: active ? 22 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: active
                                ? coral
                                : (isDark
                                    ? Colors.white.withValues(alpha: 0.22)
                                    : const Color(0xFF141416)
                                        .withValues(alpha: 0.18)),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          // Primary: Save Card
                          Expanded(
                            child: VyraPressScale(
                              pressedScale: 0.96,
                              onTap: activeReport == null || _isSaving
                                  ? null
                                  : () => _saveCurrentPoster(activeReport),
                              child: Container(
                                key: const ValueKey('soundprint_save_button'),
                                height: 48,
                                decoration: BoxDecoration(
                                  color: textPrimary,
                                  borderRadius: BorderRadius.circular(999),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: isDark ? 0.30 : 0.12,
                                      ),
                                      blurRadius: 14,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (_isSaving)
                                            SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: isDark
                                                    ? const Color(0xFF000000)
                                                    : Colors.white,
                                              ),
                                            )
                                          else
                                            Icon(
                                              Icons.download_rounded,
                                              size: 18,
                                              color: isDark
                                                  ? const Color(0xFF000000)
                                                  : Colors.white,
                                            ),
                                          const SizedBox(width: 8),
                                          Text(
                                            'Save Card',
                                            maxLines: 1,
                                            softWrap: false,
                                            style: TextStyle(
                                              color: isDark
                                                  ? const Color(0xFF000000)
                                                  : Colors.white,
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w700,
                                              decoration: TextDecoration.none,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          // Secondary: Share
                          Expanded(
                            child: VyraPressScale(
                              pressedScale: 0.96,
                              onTap: activeReport == null || _isSharing
                                  ? null
                                  : () => _shareCurrentPoster(activeReport),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: BackdropFilter(
                                  filter: ui.ImageFilter.blur(
                                    sigmaX: 10,
                                    sigmaY: 10,
                                  ),
                                  child: Container(
                                    key: const ValueKey(
                                      'soundprint_share_button',
                                    ),
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0x8820222E)
                                          : const Color(0xB8FFFFFF),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: isDark
                                            ? const Color(0x2EFFFFFF)
                                            : const Color(0xD9FFFFFF),
                                        width: 1.0,
                                      ),
                                    ),
                                    child: Center(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (_isSharing)
                                                SizedBox(
                                                  width: 16,
                                                  height: 16,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color: textPrimary,
                                                  ),
                                                )
                                              else
                                                Icon(
                                                  Icons.share_rounded,
                                                  size: 17,
                                                  color: textPrimary,
                                                ),
                                              const SizedBox(width: 8),
                                              Text(
                                                'Share',
                                                maxLines: 1,
                                                softWrap: false,
                                                style: TextStyle(
                                                  color: textPrimary,
                                                  fontSize: 14.5,
                                                  fontWeight: FontWeight.w700,
                                                  decoration:
                                                      TextDecoration.none,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else
                    const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Stationary multi-stop radial ambient backdrop matching Home's Velvet Slate / Satin Pearl palette.
class _SoundprintAmbientBackdrop extends StatelessWidget {
  const _SoundprintAmbientBackdrop({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: const ValueKey('soundprint_ambient_backdrop'),
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-0.55, -0.72),
              radius: 1.0,
              colors: isDark
                  ? const [Color(0x6E6E2838), Color(0x00000000)]
                  : const [Color(0x70F6C8BF), Color(0x00F3F1ED)],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0.82, -0.10),
              radius: 1.05,
              colors: isDark
                  ? const [Color(0x751E3A63), Color(0x00000000)]
                  : const [Color(0x6BC5D8F5), Color(0x00F3F1ED)],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-0.68, 0.62),
              radius: 0.96,
              colors: isDark
                  ? const [Color(0x5C382257), Color(0x00000000)]
                  : const [Color(0x57DED4F0), Color(0x00F3F1ED)],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0.70, 0.88),
              radius: 0.92,
              colors: isDark
                  ? const [Color(0x471A3B42), Color(0x00000000)]
                  : const [Color(0x57F2E0C4), Color(0x00F3F1ED)],
            ),
          ),
        ),
      ],
    );
  }
}

class _FrostedCircleIconButton extends StatelessWidget {
  const _FrostedCircleIconButton({
    super.key,
    required this.isDark,
    required this.icon,
    required this.onTap,
  });

  final bool isDark;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return VyraPressScale(
      pressedScale: 0.92,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color:
                  isDark ? const Color(0x36000000) : const Color(0x10141416),
              blurRadius: 16,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: ClipOval(
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark
                    ? const Color(0x801F1F2B)
                    : const Color(0xA8FFFFFF),
                border: Border.all(
                  color: isDark
                      ? const Color(0x2EFFFFFF)
                      : const Color(0xD9FFFFFF),
                  width: 1.0,
                ),
              ),
              child: Icon(
                icon,
                size: 18,
                color: isDark
                    ? const Color(0xFFF3F3F7)
                    : const Color(0xFF141416),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptySoundprintCard extends StatelessWidget {
  const _EmptySoundprintCard({
    required this.year,
    required this.isDark,
  });

  final int year;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final textPrimary =
        isDark ? const Color(0xFFF3F3F7) : const Color(0xFF141416);
    final textSecondary =
        isDark ? const Color(0xFF8E8E9C) : const Color(0xFF6C6B70);
    final coral = isDark ? const Color(0xFFFF5C6C) : const Color(0xFFE04B5A);

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 340),
      padding: const EdgeInsets.fromLTRB(24, 34, 24, 24),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0B0B0E) : const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: isDark ? const Color(0x22FFFFFF) : const Color(0x16141416),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.08),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: coral.withValues(alpha: isDark ? 0.16 : 0.11),
              ),
              child: Icon(
                Icons.graphic_eq_rounded,
                size: 26,
                color: coral,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'No listening history yet for $year',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
                decoration: TextDecoration.none,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Play tracks locally in VYRA to unlock your real Overview, Top Tracks, and Top Artist posters.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: textSecondary,
                fontSize: 13.5,
                height: 1.45,
                decoration: TextDecoration.none,
              ),
            ),
            const SizedBox(height: 20),
            VyraDashedDivider(
              horizontalPadding: 0,
              color:
                  isDark ? const Color(0x22FFFFFF) : const Color(0x1F141416),
            ),
            const SizedBox(height: 6),
            _PosterWatermarkFooter(onLightPaper: !isDark),
          ],
        ),
      ),
    );
  }
}

/// Card 1 — **Overview**: Editorial Obsidian-Velvet Listening Pulse Poster.
class _OverviewPosterCard extends StatelessWidget {
  const _OverviewPosterCard({
    super.key,
    required this.report,
    required this.pulse,
    required this.durationValue,
    required this.durationSubtitle,
    required this.formatInt,
    required this.formatHour,
  });

  final VyraWrappedReport report;
  final PulseSnapshot? pulse;
  final String durationValue;
  final String durationSubtitle;
  final String Function(int) formatInt;
  final String Function(int) formatHour;

  @override
  Widget build(BuildContext context) {
    const coral = Color(0xFFFF5C6C);
    final artistCount = (pulse != null && pulse!.uniqueArtists > report.topArtists.length)
        ? pulse!.uniqueArtists
        : report.topArtists.length;
    final months = report.monthlyHighlights;
    final peakMs = months.fold<int>(
      0,
      (best, m) => m.listenedMs > best ? m.listenedMs : best,
    );
    final peakHour = pulse?.peakHour;
    final peakPhase = pulse?.peakPhaseLabel ?? '';

    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF08080C),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: const Color(0x24FFFFFF),
            width: 1.0,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Soft top-left coral-rose radial glow + subtle micro-rule lines
            const Positioned.fill(
              child: CustomPaint(
                painter: _OverviewBackdropPainter(),
              ),
            ),
            Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Eyebrow row
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: coral,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Color(0x99FF5C6C),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            'SOUNDPRINT // ${report.year}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFB5B6C4),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.4,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.12),
                              width: 0.8,
                            ),
                          ),
                          child: const Text(
                            'YOUR YEAR',
                            style: TextStyle(
                              color: Color(0xFFEAEAF2),
                              fontSize: 9.0,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const Spacer(flex: 2),

                    // Hero listening time
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        durationValue,
                        maxLines: 1,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 58,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -2.0,
                          height: 1.0,
                          fontFeatures: VyraTheme.tabularFigures,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      durationSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF9395A5),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        decoration: TextDecoration.none,
                      ),
                    ),

                    const SizedBox(height: 18),
                    const VyraDashedDivider(
                      horizontalPadding: 0,
                      color: Color(0x2BFFFFFF),
                    ),
                    const SizedBox(height: 16),

                    // 3-column mini stat strip
                    Row(
                      children: [
                        Expanded(
                          child: _OverviewMiniStat(
                            label: 'PLAYS',
                            value: formatInt(report.totalSongsPlayed),
                          ),
                        ),
                        Expanded(
                          child: _OverviewMiniStat(
                            label: 'ARTISTS',
                            value: formatInt(artistCount),
                          ),
                        ),
                        Expanded(
                          child: _OverviewMiniStat(
                            label: 'BEST STREAK',
                            value: '${report.longestStreakDays}d',
                          ),
                        ),
                      ],
                    ),

                    const Spacer(flex: 2),

                    // Optional real peak listening phase chip
                    if (peakHour != null && peakPhase.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: coral.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: coral.withValues(alpha: 0.28),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.schedule_rounded,
                              size: 12,
                              color: coral,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                '$peakPhase · Peak ${formatHour(peakHour)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFFFFD5D9),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: VyraTheme.tabularFigures,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Compact 12-month vertical capsule rhythm chart
                    SizedBox(
                      height: 62,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: List.generate(months.length, (i) {
                          final m = months[i];
                          final frac = peakMs > 0
                              ? (m.listenedMs / peakMs).clamp(0.0, 1.0)
                              : 0.0;
                          final isPeak = peakMs > 0 && m.listenedMs == peakMs;
                          final barH =
                              m.listenedMs > 0 ? (9.0 + frac * 31.0) : 5.0;
                          return Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Container(
                                  width: 7,
                                  height: barH,
                                  decoration: BoxDecoration(
                                    color: isPeak
                                        ? coral
                                        : (m.listenedMs > 0
                                            ? Colors.white
                                                .withValues(alpha: 0.34)
                                            : Colors.white
                                                .withValues(alpha: 0.10)),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  m.monthLabel.isNotEmpty
                                      ? m.monthLabel[0]
                                      : '',
                                  maxLines: 1,
                                  style: TextStyle(
                                    color: isPeak
                                        ? coral
                                        : const Color(0xFF6B6D7C),
                                    fontSize: 9,
                                    fontWeight: isPeak
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ),
                    ),

                    const Spacer(flex: 1),
                    const _PosterWatermarkFooter(onLightPaper: false),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewBackdropPainter extends CustomPainter {
  const _OverviewBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final coralGlow = Paint()
      ..shader = ui.Gradient.radial(
        Offset(size.width * 0.18, size.height * 0.08),
        size.width * 0.85,
        const [Color(0x47FF5C6C), Color(0x0011121A)],
      );
    canvas.drawRect(Offset.zero & size, coralGlow);

    final slateGlow = Paint()
      ..shader = ui.Gradient.radial(
        Offset(size.width * 0.92, size.height * 0.84),
        size.width * 0.72,
        const [Color(0x362C4270), Color(0x0011121A)],
      );
    canvas.drawRect(Offset.zero & size, slateGlow);

    // Faint editorial micro-rule accents
    final rulePaint = Paint()
      ..color = const Color(0x0AFFFFFF)
      ..strokeWidth = 0.75;
    for (var i = 1; i <= 3; i++) {
      final y = size.height * (0.20 * i);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), rulePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _OverviewMiniStat extends StatelessWidget {
  const _OverviewMiniStat({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              fontFeatures: VyraTheme.tabularFigures,
              decoration: TextDecoration.none,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFF7B7D8D),
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.9,
            decoration: TextDecoration.none,
          ),
        ),
      ],
    );
  }
}

/// Card 2 — **Top Tracks**: Warm Gallery Ivory Magazine Ranking Poster.
class _TopTracksPosterCard extends StatelessWidget {
  const _TopTracksPosterCard({
    super.key,
    required this.report,
    required this.songsById,
    required this.resolveSong,
    required this.formatInt,
  });

  final VyraWrappedReport report;
  final Map<String, Song> songsById;
  final Song? Function(WrappedTopSong, Map<String, Song>) resolveSong;
  final String Function(int) formatInt;

  @override
  Widget build(BuildContext context) {
    const paper = Color(0xFFF5F3EE);
    const ink = Color(0xFF141418);
    const muted = Color(0xFF6C6B70);
    const coral = Color(0xFFE04B5A);
    final tracks = report.topSongs.take(5).toList(growable: false);

    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: Container(
        decoration: BoxDecoration(
          color: paper,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: const Color(0x18141418),
            width: 1.0,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Magazine header
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'TOP TRACKS',
                            maxLines: 1,
                            style: TextStyle(
                              color: muted,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.6,
                              decoration: TextDecoration.none,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Heavy Rotation',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: ink,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${report.year}',
                      style: const TextStyle(
                        color: ink,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                        fontFeatures: VyraTheme.tabularFigures,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const VyraDashedDivider(
                  horizontalPadding: 0,
                  color: Color(0x28141418),
                ),

                // Ranked 01–05 list
                Expanded(
                  child: tracks.isEmpty
                      ? const Center(
                          child: Text(
                            'No ranked tracks yet',
                            style: TextStyle(
                              color: muted,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            for (var i = 0; i < tracks.length; i++) ...[
                              if (i > 0)
                                const VyraDashedDivider(
                                  horizontalPadding: 0,
                                  dashWidth: 4,
                                  dashGap: 4,
                                  color: Color(0x1E141418),
                                ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 24,
                                      child: Text(
                                        (i + 1).toString().padLeft(2, '0'),
                                        style: TextStyle(
                                          color: i == 0 ? coral : muted,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          fontFeatures:
                                              VyraTheme.tabularFigures,
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    _TopTrackArtworkThumb(
                                      song: resolveSong(tracks[i], songsById),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            tracks[i].title.isNotEmpty
                                                ? tracks[i].title
                                                : 'Unknown Track',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: ink,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              height: 1.18,
                                              decoration: TextDecoration.none,
                                            ),
                                          ),
                                          const SizedBox(height: 1.5),
                                          Text(
                                            tracks[i].artist.isNotEmpty
                                                ? tracks[i].artist
                                                : 'Unknown Artist',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: muted,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w500,
                                              height: 1.15,
                                              decoration: TextDecoration.none,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          formatInt(tracks[i].playCount),
                                          style: TextStyle(
                                            color: i == 0 ? coral : ink,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                            fontFeatures:
                                                VyraTheme.tabularFigures,
                                            height: 1.1,
                                            decoration: TextDecoration.none,
                                          ),
                                        ),
                                        const Text(
                                          'plays',
                                          style: TextStyle(
                                            color: muted,
                                            fontSize: 9,
                                            fontWeight: FontWeight.w600,
                                            height: 1.1,
                                            decoration: TextDecoration.none,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                ),

                const _PosterWatermarkFooter(onLightPaper: true),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopTrackArtworkThumb extends StatelessWidget {
  const _TopTrackArtworkThumb({required this.song});

  final Song? song;

  @override
  Widget build(BuildContext context) {
    if (song == null) {
      return Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: const Color(0xFFE4E1D9),
          borderRadius: BorderRadius.circular(9),
        ),
        child: const Icon(
          Icons.music_note_rounded,
          size: 18,
          color: Color(0xFF7B797E),
        ),
      );
    }
    return VyraArtworkImage.fromSong(
      song!,
      key: ValueKey('sp_track_art_${song!.id}'),
      sizePx: 140,
      width: 40,
      height: 40,
      borderRadius: BorderRadius.circular(9),
      showBorder: false,
      fit: BoxFit.cover,
      alignment: Alignment.center,
    );
  }
}

/// Card 3 — **Top Artist**: Dynamic Artwork-Tinted Spotlight Poster.
class _TopArtistPosterCard extends ConsumerWidget {
  const _TopArtistPosterCard({
    super.key,
    required this.report,
    required this.artistSong,
    required this.onRepeatTrackTitle,
    required this.formatInt,
  });

  final VyraWrappedReport report;
  final Song? artistSong;
  final String? onRepeatTrackTitle;
  final String Function(int) formatInt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topArtist = report.topArtists.firstOrNull;
    final palette = artistSong == null
        ? null
        : ref
            .watch(
              vyraPaletteProvider(
                ArtworkRequest.fromSong(artistSong!, sizePx: 128),
              ),
            )
            .value;

    // Luminance-clamped velvety tint derived from #1 artist cover art
    final Color baseTop;
    final Color baseBottom;
    final Color haloTint;
    if (palette != null) {
      final pHsl = HSLColor.fromColor(Color(palette.primaryArgb));
      final sHsl = HSLColor.fromColor(Color(palette.secondaryArgb));
      baseTop = HSLColor.fromAHSL(
        1.0,
        pHsl.hue,
        pHsl.saturation.clamp(0.28, 0.62),
        pHsl.lightness.clamp(0.20, 0.30),
      ).toColor();
      baseBottom = HSLColor.fromAHSL(
        1.0,
        sHsl.hue,
        sHsl.saturation.clamp(0.22, 0.50),
        sHsl.lightness.clamp(0.08, 0.14),
      ).toColor();
      haloTint = HSLColor.fromAHSL(
        1.0,
        pHsl.hue,
        pHsl.saturation.clamp(0.45, 0.85),
        pHsl.lightness.clamp(0.60, 0.76),
      ).toColor();
    } else {
      baseTop = const Color(0xFF222536);
      baseBottom = const Color(0xFF10121B);
      haloTint = const Color(0xFFFF5C6C);
    }

    final minutes =
        topArtist != null ? (topArtist.listenedMs / 60000).round() : 0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [baseTop, baseBottom],
          ),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.22),
            width: 1.0,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Soft centered ambient spotlight behind portrait
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.0, -0.22),
                    radius: 0.78,
                    colors: [
                      haloTint.withValues(alpha: 0.28),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Material(
              type: MaterialType.transparency,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxHeight < 500;
                  final portraitSize = compact ? 108.0 : 136.0;
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 14),
                    child: Column(
                      children: [
                        Text(
                          'MOST PLAYED ARTIST · ${report.year}',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.74),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.35,
                            decoration: TextDecoration.none,
                          ),
                        ),
                        const Spacer(flex: 2),

                        // Large centered circular portrait with halo ring & #01 badge
                        SizedBox(
                          width: portraitSize + 14,
                          height: portraitSize + 20,
                          child: Stack(
                            alignment: Alignment.topCenter,
                            children: [
                              Container(
                                width: portraitSize + 12,
                                height: portraitSize + 12,
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: haloTint.withValues(alpha: 0.55),
                                    width: 1.4,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: haloTint.withValues(alpha: 0.28),
                                      blurRadius: 24,
                                    ),
                                  ],
                                ),
                                child: artistSong == null
                                    ? Container(
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Colors.white
                                              .withValues(alpha: 0.12),
                                        ),
                                        child: const Icon(
                                          Icons.person_rounded,
                                          size: 52,
                                          color: Colors.white70,
                                        ),
                                      )
                                    : VyraArtworkImage.fromSong(
                                        artistSong!,
                                        key: ValueKey(
                                          'sp_artist_art_${artistSong!.id}',
                                        ),
                                        sizePx: 360,
                                        width: portraitSize,
                                        height: portraitSize,
                                        borderRadius: BorderRadius.circular(
                                          portraitSize / 2,
                                        ),
                                        showBorder: false,
                                        fit: BoxFit.cover,
                                        alignment: Alignment.center,
                                      ),
                              ),
                              Positioned(
                                bottom: 0,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0E0F16),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: haloTint.withValues(alpha: 0.72),
                                      width: 1.0,
                                    ),
                                  ),
                                  child: const Text(
                                    '#01',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.6,
                                      fontFeatures: VyraTheme.tabularFigures,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        SizedBox(height: compact ? 14 : 20),

                        // Artist name
                        Text(
                          topArtist?.artistName ?? 'Unknown Artist',
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: compact ? 22 : 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            height: 1.12,
                            decoration: TextDecoration.none,
                          ),
                        ),

                        SizedBox(height: compact ? 14 : 18),
                        VyraDashedDivider(
                          horizontalPadding: 12,
                          color: Colors.white.withValues(alpha: 0.24),
                        ),
                        SizedBox(height: compact ? 12 : 16),

                        // Balanced 2-stat row (MINUTES, PLAYS)
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    formatInt(minutes),
                                    maxLines: 1,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: VyraTheme.tabularFigures,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'MINUTES',
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.64),
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.1,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 30,
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    formatInt(topArtist?.playCount ?? 0),
                                    maxLines: 1,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: VyraTheme.tabularFigures,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'PLAYS',
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.64),
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.1,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        if (onRepeatTrackTitle != null &&
                            onRepeatTrackTitle!.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.18),
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              'On repeat · $onRepeatTrackTitle',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                        ],

                        const Spacer(flex: 2),
                        const _PosterWatermarkFooter(onLightPaper: false),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PosterWatermarkFooter extends StatelessWidget {
  const _PosterWatermarkFooter({this.onLightPaper = false});

  final bool onLightPaper;

  @override
  Widget build(BuildContext context) {
    final vyraColor = onLightPaper
        ? const Color(0xFF0D0D10)
        : Colors.white.withValues(alpha: 0.96);
    final byColor = onLightPaper
        ? const Color(0xFF606068)
        : Colors.white.withValues(alpha: 0.72);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        type: MaterialType.transparency,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(3.5),
                  child: Image.asset(
                    'assets/images/vyra_logo_default.png',
                    width: 13,
                    height: 13,
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                  ),
                ),
                const SizedBox(width: 5),
                Transform(
                  alignment: Alignment.centerLeft,
                  transform: Matrix4.skewX(-0.15),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        'VYRA',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.25,
                          color: vyraColor,
                          decoration: TextDecoration.none,
                        ),
                      ),
                      const SizedBox(width: 3.5),
                      Text(
                        'by Aashu',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.15,
                          color: byColor,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
