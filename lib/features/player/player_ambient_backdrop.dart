import 'dart:io';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../ui/components/vyra_artwork_image.dart';

/// Shared single-pass luminous blurred ambient backdrop for Classic & Immersive Players.
/// - Smooth 380ms crossfade between tracks
/// - ONE clean Impeller `ImageFilter.blur` pass + ~1.40 saturation boost & subtle lift
/// - Rich artwork-color-tinted ambient wash (NO heavy dark bottom scrim!)
/// - Whisper-light legibility tint (0.08–0.18) ONLY on near-white/overexposed covers
class PlayerAmbientBackdrop extends ConsumerWidget {
  const PlayerAmbientBackdrop({
    super.key,
    required this.song,
  });

  final Song song;

  /// Saturation + gentle brightness-lift matrix so yellows stay luminous golden-amber
  /// rather than drifting muddy olive-brown.
  static List<double> _vibranceMatrix(double s, {double lift = 0.0}) {
    const lr = 0.2126;
    const lg = 0.7152;
    const lb = 0.0722;
    final inv = 1.0 - s;
    final r = lr * inv;
    final g = lg * inv;
    final b = lb * inv;
    final t = lift * 255.0;
    return [
      r + s, g, b, 0, t,
      r, g + s, b, 0, t,
      r, g, b + s, 0, t,
      0, 0, 0, 1, 0,
    ];
  }

  static (Color richTop, Color deepBottom, bool isOverexposed) deriveWash(
    Color seedColor,
    Color secondaryColor,
  ) {
    final hsl = HSLColor.fromColor(seedColor);
    final isVibrantYellow =
        hsl.hue >= 36 && hsl.hue <= 68 && hsl.saturation > 0.30;
    final isOverexposed =
        seedColor.computeLuminance() > 0.72 && !isVibrantYellow;

    if (isVibrantYellow) {
      // Keep sunny golden-amber luminous from top to bottom!
      final top = HSLColor.fromAHSL(
        1.0,
        hsl.hue.clamp(42.0, 56.0),
        (hsl.saturation * 1.12).clamp(0.70, 0.88),
        0.46,
      ).toColor();
      final bottom = HSLColor.fromAHSL(
        1.0,
        (hsl.hue - 4.0).clamp(38.0, 52.0),
        (hsl.saturation * 1.14).clamp(0.76, 0.92),
        0.29,
      ).toColor();
      return (top, bottom, false);
    }

    final richTop = HSLColor.fromAHSL(
      1.0,
      hsl.hue,
      (hsl.saturation * 1.15).clamp(0.0, 0.85),
      hsl.lightness.clamp(0.22, 0.48),
    ).toColor();

    final secHsl = HSLColor.fromColor(secondaryColor);
    final deepBottom = HSLColor.fromAHSL(
      1.0,
      secHsl.saturation > 0.08 ? secHsl.hue : hsl.hue,
      (mathMax(secHsl.saturation, hsl.saturation) * 1.10).clamp(0.0, 0.82),
      secHsl.lightness.clamp(0.14, 0.30),
    ).toColor();

    return (richTop, deepBottom, isOverexposed);
  }

  static double mathMax(double a, double b) => a > b ? a : b;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artReq = ArtworkRequest.fromSong(song, sizePx: 160);
    final paletteReq = ArtworkRequest.fromSong(song, sizePx: 64);

    final artPath = ref.watch(vyraArtworkSizedProvider(artReq)).value;
    final palette = ref.watch(vyraPaletteProvider(paletteReq)).value;

    final seedColor = palette != null
        ? Color(palette.primaryArgb)
        : const Color(0xFF3E2D5A);
    final secondaryColor = palette != null
        ? Color(palette.secondaryArgb)
        : const Color(0xFF211A33);

    final (richTop, deepBottom, isOverexposed) = deriveWash(
      seedColor,
      secondaryColor,
    );
    final seedHsl = HSLColor.fromColor(seedColor);
    final isVibrantYellow =
        seedHsl.hue >= 36 && seedHsl.hue <= 68 && seedHsl.saturation > 0.30;

    return RepaintBoundary(
      key: ValueKey('player_backdrop_${song.albumId}'),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Rich saturated artwork-tinted ambient base gradient
          AnimatedContainer(
            duration: const Duration(milliseconds: 380),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [richTop, deepBottom],
              ),
            ),
          ),

          // Single-pass Impeller blur of pre-downsampled artwork + ~1.40 saturation boost
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 380),
            child: (artPath != null && artPath.isNotEmpty)
                ? SizedBox.expand(
                    key: ValueKey(artPath),
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(
                        sigmaX: 54,
                        sigmaY: 54,
                        tileMode: TileMode.mirror,
                      ),
                      child: ColorFiltered(
                        colorFilter: ColorFilter.matrix(
                          _vibranceMatrix(
                            1.40,
                            lift: isVibrantYellow ? 0.045 : 0.025,
                          ),
                        ),
                        child: Transform.scale(
                          scale: 1.18,
                          child: Image.file(
                            File(artPath),
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(key: ValueKey('no_art')),
          ),

          // Luminous artwork-color-tinted ambient wash (NO muddy black bottom scrim!)
          AnimatedContainer(
            duration: const Duration(milliseconds: 380),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.52, 1.0],
                colors: [
                  richTop.withValues(alpha: isVibrantYellow ? 0.24 : 0.16),
                  richTop.withValues(alpha: isVibrantYellow ? 0.34 : 0.26),
                  deepBottom.withValues(alpha: isVibrantYellow ? 0.54 : 0.48),
                ],
              ),
            ),
          ),

          // Whisper-light legibility tint ONLY on near-white/overexposed covers
          if (isOverexposed)
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.08),
                    Colors.black.withValues(alpha: 0.18),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Format helper for player timestamps (`m:ss`).
String formatPlayerTimeMs(int ms) {
  final totalSecs = (ms < 0 ? 0 : ms) ~/ 1000;
  final mins = totalSecs ~/ 60;
  final secs = totalSecs % 60;
  return '$mins:${secs.toString().padLeft(2, '0')}';
}

/// Derives the warm translucent codec pill label (`LOSSY · AAC`, `LOSSLESS · FLAC`, etc.).
String formatAudioQualityBadge(Song song) {
  final fmt = song.formatLabel.toUpperCase();
  if (fmt == 'FLAC' || fmt == 'WAV' || fmt == 'ALAC' || fmt == 'AIFF') {
    return 'LOSSLESS · $fmt';
  }
  return 'LOSSY · ${fmt.isEmpty ? 'AAC' : fmt}';
}
