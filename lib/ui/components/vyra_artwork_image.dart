import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../providers/vyra_providers.dart';
import '../theme/vyra_theme.dart';

@immutable
class ArtworkRequest {
  const ArtworkRequest({
    required this.albumId,
    required this.sizePx,
    this.songId = '',
    this.albumName = '',
    this.contentUri = '',
    this.filePath = '',
    this.fileSize = 0,
    this.dateModified = 0,
    this.isAlbumEntity = false,
  });

  factory ArtworkRequest.fromSong(
    Song song, {
    required int sizePx,
  }) =>
      ArtworkRequest(
        songId: song.id,
        albumId: song.albumId,
        albumName: song.album,
        sizePx: sizePx,
        contentUri: song.contentUri,
        filePath: song.filePath,
        fileSize: song.sizeBytes,
        dateModified: song.dateModified,
        isAlbumEntity: false,
      );

  static const Set<String> _genericAlbumNames = {
    '',
    '<unknown>',
    'unknown',
    'unknown album',
    'download',
    'downloads',
    'snaptube',
    'snaptube audio',
    'vidmate',
    'music',
    'audio',
    'songs',
    'whatsapp audio',
    'telegram',
    'telegram audio',
    'recordings',
    'call recordings',
    'voice recorder',
  };

  /// Returns `true` when [albumName] is blank or a generic download/folder name
  /// that must NEVER trigger shared `MediaStore` album-art fallback.
  static bool isGenericAlbumName(String albumName) =>
      _genericAlbumNames.contains(albumName.trim().toLowerCase());

  /// Canonical per-song (or explicit real album) cache key preventing
  /// downloaded tracks in shared folders from colliding on `albumId`.
  static String cacheKeyFor({
    required String songId,
    required String albumId,
    required String albumName,
    required String contentUri,
    required String filePath,
    required int fileSize,
    required int dateModified,
    required bool isAlbumEntity,
  }) {
    if (isAlbumEntity &&
        albumId.isNotEmpty &&
        albumId != '0' &&
        !isGenericAlbumName(albumName)) {
      return 'album_${albumId}_${albumName.trim().toLowerCase().hashCode.toRadixString(16)}';
    }
    final idPart = songId.isNotEmpty ? songId : 'noid';
    final src = filePath.isNotEmpty ? filePath.toLowerCase() : contentUri;
    return 'song_${idPart}_${src.hashCode.toRadixString(16)}_${fileSize}_$dateModified';
  }

  /// Safe deduplication key for mosaic collages (`On Your Phone`, `FolderDetail`,
  /// `Your Listening` grid) so distinct downloaded songs sharing a generic
  /// `albumId` never collapse into one cover.
  static String dedupKeyForSong(Song song) {
    if (song.albumId.isNotEmpty &&
        song.albumId != '0' &&
        !isGenericAlbumName(song.album)) {
      return 'album_${song.albumId}_${song.album.trim().toLowerCase()}';
    }
    return 'song_${song.id}_${song.filePath.toLowerCase()}';
  }

  final String songId;
  final String albumId;
  final String albumName;
  final int sizePx;
  final String contentUri;
  final String filePath;
  final int fileSize;
  final int dateModified;
  final bool isAlbumEntity;

  String get cacheKey => cacheKeyFor(
        songId: songId,
        albumId: albumId,
        albumName: albumName,
        contentUri: contentUri,
        filePath: filePath,
        fileSize: fileSize,
        dateModified: dateModified,
        isAlbumEntity: isAlbumEntity,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ArtworkRequest &&
          songId == other.songId &&
          albumId == other.albumId &&
          albumName == other.albumName &&
          sizePx == other.sizePx &&
          contentUri == other.contentUri &&
          filePath == other.filePath &&
          fileSize == other.fileSize &&
          dateModified == other.dateModified &&
          isAlbumEntity == other.isAlbumEntity;

  @override
  int get hashCode => Object.hash(
        songId,
        albumId,
        albumName,
        sizePx,
        contentUri,
        filePath,
        fileSize,
        dateModified,
        isAlbumEntity,
      );
}

final vyraArtworkSizedProvider =
    FutureProvider.family<String?, ArtworkRequest>((ref, req) async {
  if (req.songId.isEmpty &&
      req.albumId.isEmpty &&
      req.contentUri.isEmpty &&
      req.filePath.isEmpty) {
    return null;
  }
  final bridge = ref.watch(vyraPlatformBridgeProvider);
  return bridge.getArtworkFile(
    songId: req.songId,
    albumId: req.albumId,
    albumName: req.albumName,
    sizePx: req.sizePx,
    contentUri: req.contentUri,
    filePath: req.filePath,
    fileSize: req.fileSize,
    dateModified: req.dateModified,
    isAlbumEntity: req.isAlbumEntity,
  );
});

final vyraPaletteProvider =
    FutureProvider.family<ArtworkPalette?, ArtworkRequest>((ref, req) async {
  if (req.songId.isEmpty &&
      req.albumId.isEmpty &&
      req.contentUri.isEmpty &&
      req.filePath.isEmpty) {
    return null;
  }
  final bridge = ref.watch(vyraPlatformBridgeProvider);
  return bridge.extractPalette(
    songId: req.songId,
    albumId: req.albumId,
    albumName: req.albumName,
    contentUri: req.contentUri,
    filePath: req.filePath,
    fileSize: req.fileSize,
    dateModified: req.dateModified,
    isAlbumEntity: req.isAlbumEntity,
  );
});

/// Disk-cached artwork loader with 180ms smooth fade-in, neutral skeleton
/// placeholder, subtle hairline rim, and optional live 4-bar equalizer overlay.
class VyraArtworkImage extends ConsumerWidget {
  const VyraArtworkImage({
    super.key,
    required this.albumId,
    this.songId = '',
    this.albumName = '',
    this.contentUri = '',
    this.filePath = '',
    this.fileSize = 0,
    this.dateModified = 0,
    this.isAlbumEntity = false,
    this.sizePx = 160,
    this.width,
    this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(10)),
    this.showPlayingEqualizer = false,
    this.showBorder = true,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.fallbackIcon = Icons.music_note_rounded,
  });

  factory VyraArtworkImage.fromSong(
    Song song, {
    Key? key,
    int sizePx = 160,
    double? width,
    double? height,
    BorderRadius borderRadius = const BorderRadius.all(Radius.circular(10)),
    bool showPlayingEqualizer = false,
    bool showBorder = true,
    BoxFit fit = BoxFit.cover,
    Alignment alignment = Alignment.center,
  }) {
    return VyraArtworkImage(
      key: key,
      songId: song.id,
      albumId: song.albumId,
      albumName: song.album,
      contentUri: song.contentUri,
      filePath: song.filePath,
      fileSize: song.sizeBytes,
      dateModified: song.dateModified,
      isAlbumEntity: false,
      sizePx: sizePx,
      width: width,
      height: height,
      borderRadius: borderRadius,
      showPlayingEqualizer: showPlayingEqualizer,
      showBorder: showBorder,
      fit: fit,
      alignment: alignment,
    );
  }

  final String songId;
  final String albumId;
  final String albumName;
  final String contentUri;
  final String filePath;
  final int fileSize;
  final int dateModified;
  final bool isAlbumEntity;
  final int sizePx;
  final double? width;
  final double? height;
  final BorderRadius borderRadius;
  final bool showPlayingEqualizer;
  final bool showBorder;
  final BoxFit fit;
  final Alignment alignment;
  final IconData fallbackIcon;

  /// Canonical aspect-ratio-preserving decode width so `VyraArtworkImage` and
  /// `precacheImage` always hit the exact same `ResizeImage(width: px)` key
  /// (ZERO blank `♪` flash and ZERO `ResizeImagePolicy.exact` stretching!).
  static int computeDecodePx({
    required int sizePx,
    required double dpr,
    double? width,
    double? height,
  }) {
    final isHero = sizePx > 200;
    final maxPx = isHero ? 900 : 360;
    final logicalMax =
        (width ?? height ?? (sizePx / dpr)).clamp(32.0, maxPx / dpr);
    return (logicalMax * dpr).round().clamp(96, maxPx);
  }

  /// Warms both the thumbnail (`160px`) and hero (`900px`) providers + GPU
  /// `ImageCache` entries for [song] before the player sheet opens.
  static Future<void> precacheForSong(
    BuildContext context,
    WidgetRef ref,
    Song song,
  ) async {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final thumbReq = ArtworkRequest.fromSong(song, sizePx: 160);
    final heroReq = ArtworkRequest.fromSong(song, sizePx: 900);
    try {
      final results = await Future.wait([
        ref.read(vyraArtworkSizedProvider(thumbReq).future),
        ref.read(vyraArtworkSizedProvider(heroReq).future),
      ]);
      if (!context.mounted) return;
      final thumbPath = results[0];
      if (thumbPath != null && thumbPath.isNotEmpty) {
        final px = computeDecodePx(sizePx: 160, dpr: dpr);
        unawaited(
          precacheImage(
            ResizeImage(FileImage(File(thumbPath)), width: px),
            context,
          ),
        );
      }
      final heroPath = results[1];
      if (heroPath != null && heroPath.isNotEmpty) {
        final px = computeDecodePx(sizePx: 900, dpr: dpr);
        unawaited(
          precacheImage(
            ResizeImage(FileImage(File(heroPath)), width: px),
            context,
          ),
        );
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = VyraTheme.of(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final req = ArtworkRequest(
      songId: songId,
      albumId: albumId,
      albumName: albumName,
      sizePx: sizePx,
      contentUri: contentUri,
      filePath: filePath,
      fileSize: fileSize,
      dateModified: dateModified,
      isAlbumEntity: isAlbumEntity,
    );
    final pathAsync = ref.watch(vyraArtworkSizedProvider(req));
    final thumbAsync = sizePx > 200
        ? ref.watch(
            vyraArtworkSizedProvider(
              ArtworkRequest(
                songId: songId,
                albumId: albumId,
                albumName: albumName,
                sizePx: 160,
                contentUri: contentUri,
                filePath: filePath,
                fileSize: fileSize,
                dateModified: dateModified,
                isAlbumEntity: isAlbumEntity,
              ),
            ),
          )
        : null;
    final artKey = req.cacheKey;
    final borderColor = tokens.isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.09);

    final content = Stack(
      fit: StackFit.expand,
      children: [
        _SkeletonArt(color: tokens.secondarySurface, icon: fallbackIcon),
        // Warm cached thumbnail underneath hero covers so opening Player never flashes blank `♪`!
        if (thumbAsync != null)
          thumbAsync.maybeWhen(
            data: (thumbPath) {
              if (thumbPath == null || thumbPath.isEmpty) {
                return const SizedBox.shrink();
              }
              final thumbPx = computeDecodePx(sizePx: 160, dpr: dpr);
              return Image.file(
                File(thumbPath),
                key: ValueKey('art_thumb_$artKey'),
                fit: fit,
                alignment: alignment,
                gaplessPlayback: true,
                cacheWidth: thumbPx,
                filterQuality: FilterQuality.low,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
        pathAsync.when(
          data: (path) {
            if (path == null || path.isEmpty) return const SizedBox.shrink();
            final decodePx = computeDecodePx(
              sizePx: sizePx,
              dpr: dpr,
              width: width,
              height: height,
            );
            return Image.file(
              File(path),
              key: ValueKey('art_img_${artKey}_$sizePx'),
              fit: fit,
              alignment: alignment,
              gaplessPlayback: true,
              cacheWidth: decodePx,
              filterQuality:
                  sizePx <= 200 ? FilterQuality.low : FilterQuality.medium,
              frameBuilder: (context, child, frame, wasSync) {
                if (wasSync) return child;
                return AnimatedOpacity(
                  opacity: frame == null ? 0.0 : 1.0,
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOut,
                  child: child,
                );
              },
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            );
          },
          loading: () => const SizedBox.shrink(),
          error: (_, _) => const SizedBox.shrink(),
        ),
        if (showPlayingEqualizer)
          ColoredBox(
            color: Colors.black.withValues(alpha: 0.36),
            child: const Center(child: VyraMiniEqualizerBars()),
          ),
      ],
    );

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        border: showBorder ? Border.all(color: borderColor, width: 0.8) : null,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: content,
      ),
    );
  }
}

class _SkeletonArt extends StatelessWidget {
  const _SkeletonArt({required this.color, required this.icon});

  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final iconColor = VyraTheme.of(context).textDisabled;
    return ColoredBox(
      color: color,
      child: Center(
        child: Icon(icon, color: iconColor, size: 22),
      ),
    );
  }
}

/// Lifecycle-gated animated 4-bar white equalizer overlay.
class VyraMiniEqualizerBars extends StatefulWidget {
  const VyraMiniEqualizerBars({
    super.key,
    this.color = Colors.white,
    this.size = 18,
  });

  final Color color;
  final double size;

  @override
  State<VyraMiniEqualizerBars> createState() => _VyraMiniEqualizerBarsState();
}

class _VyraMiniEqualizerBarsState extends State<VyraMiniEqualizerBars>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_controller.isAnimating) unawaited(_controller.repeat());
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            painter: _EqBarsPainter(
              progress: _controller.value,
              color: widget.color,
            ),
          );
        },
      ),
    );
  }
}

class _EqBarsPainter extends CustomPainter {
  const _EqBarsPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    const count = 4;
    final gap = size.width * 0.12;
    final barW = (size.width - gap * (count - 1)) / count;
    final phases = [0.0, 0.32, 0.61, 0.18];

    for (var i = 0; i < count; i++) {
      final t = (progress + phases[i]) % 1.0;
      final wave = t < 0.5 ? t * 2.0 : (1.0 - t) * 2.0;
      final h = size.height * (0.28 + 0.68 * wave);
      final left = i * (barW + gap);
      final top = size.height - h;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, barW, h),
          Radius.circular(barW / 2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _EqBarsPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
