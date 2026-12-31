import 'dart:io';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../ui/components/vyra_artwork_image.dart';

/// Shared single-pass luminous blurred ambient backdrop for Classic & Immersive Players.
/// - Smooth 380ms crossfade between tracks
/// - ONE clean Impeller `ImageFilter.blur` pass + ~1.40 saturation boost & subtle lift
/// - Rich artwork-color-tinted ambient wash in BOTH Dark and Light modes
///   (NO dead dark bottom slab in Dark mode, NO chalky grey-white veil in Light mode!)
/// - Whisper-light legibility tint (0.08–0.18) ONLY on near-white/overexposed covers
class PlayerAmbientBackdrop extends ConsumerWidget {
  const PlayerAmbientBackdrop({
    super.key,
    required this.song,
    this.isLight = false,
  });

  final Song song;

  /// When true, lifts and brightens the real extracted artwork hues into a
  /// vivid, airy Apple Music Light-Mode wash while keeping `#000000` ink crisp.
  final bool isLight;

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

  /// Preserved Classic Dark-Mode wash helper.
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

  /// Shared vibrant artwork palette helper for BOTH Light Mode and Dark Mode.
  /// Guarantees rich album hues flow across 100% of the player canvas — never
  /// crushed flat `#000000` in Dark Mode and never washed into chalky grey in
  /// Light Mode.
  static (
    Color topWash,
    Color midWash,
    Color bottomWash,
    bool isOverexposed,
    bool isVibrantYellow,
  ) resolveRichPalette(
    ArtworkPalette? palette, {
    required bool isLight,
  }) {
    final seedColor = palette != null
        ? Color(palette.primaryArgb)
        : (isLight ? const Color(0xFFDCE5F5) : const Color(0xFF3E2D5A));
    final secondaryColor = palette != null
        ? Color(palette.secondaryArgb)
        : (isLight ? const Color(0xFFECDCE8) : const Color(0xFF211A33));

    final pHsl = HSLColor.fromColor(seedColor);
    final sHsl = HSLColor.fromColor(secondaryColor);
    final isVibrantYellow =
        pHsl.hue >= 36 && pHsl.hue <= 68 && pHsl.saturation > 0.30;
    final isOverexposed =
        seedColor.computeLuminance() > 0.72 && !isVibrantYellow;
    final isMono = pHsl.saturation < 0.06 && sHsl.saturation < 0.06;

    if (!isLight) {
      if (isMono) {
        return (
          const Color(0xFF282B34),
          const Color(0xFF1F222A),
          const Color(0xFF161820),
          false,
          false,
        );
      }
      final (richTop, deepBottom, over) = deriveWash(seedColor, secondaryColor);
      final mid = Color.lerp(richTop, deepBottom, 0.48)!;
      return (richTop, mid, deepBottom, over, isVibrantYellow);
    }

    // Light Mode: preserve genuine hue saturation (44%–74%) with luminous airy
    // lightness (70%–81%) so vivid covers (pink, blue, gold, crimson) actually
    // GLOW behind the lower controls instead of fading to pale grey!
    if (isMono) {
      return (
        const Color(0xFFEBEFF5),
        const Color(0xFFE0E5EE),
        const Color(0xFFD5DCE8),
        false,
        false,
      );
    }

    final primaryHue = pHsl.saturation >= sHsl.saturation ? pHsl.hue : sHsl.hue;
    final secondaryHue = sHsl.saturation >= 0.08
        ? sHsl.hue
        : ((primaryHue + 32.0) % 360.0);
    final pSat = isVibrantYellow
        ? pHsl.saturation.clamp(0.56, 0.78)
        : pHsl.saturation.clamp(0.46, 0.74);
    final sSat = sHsl.saturation.clamp(0.42, 0.72);
    final midHue = _lerpHue(primaryHue, secondaryHue, 0.5);

    final top = HSLColor.fromAHSL(1.0, primaryHue, pSat, 0.78).toColor();
    final mid = HSLColor.fromAHSL(
      1.0,
      midHue,
      ((pSat + sSat) * 0.5).clamp(0.44, 0.72),
      0.74,
    ).toColor();
    final bottom = HSLColor.fromAHSL(
      1.0,
      secondaryHue,
      sSat.clamp(0.42, 0.70),
      0.71,
    ).toColor();

    return (top, mid, bottom, isOverexposed, isVibrantYellow);
  }

  static double _lerpHue(double a, double b, double t) {
    var delta = ((b - a + 540.0) % 360.0) - 180.0;
    return (a + delta * t + 360.0) % 360.0;
  }

  static double mathMax(double a, double b) => a > b ? a : b;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artReq = ArtworkRequest.fromSong(song, sizePx: 160);
    final paletteReq = ArtworkRequest.fromSong(song, sizePx: 64);

    final artPath = ref.watch(vyraArtworkSizedProvider(artReq)).value;
    final palette = ref.watch(vyraPaletteProvider(paletteReq)).value;

    final (richTop, richMid, deepBottom, isOverexposed, isVibrantYellow) =
        resolveRichPalette(palette, isLight: isLight);

    return RepaintBoundary(
      key: ValueKey('player_backdrop_${song.albumId}_$isLight'),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Rich saturated artwork-tinted ambient base gradient (100% height)
          AnimatedContainer(
            duration: const Duration(milliseconds: 380),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                stops: const [0.0, 0.52, 1.0],
                colors: [richTop, richMid, deepBottom],
              ),
            ),
          ),

          // Single-pass Impeller blur of pre-downsampled artwork + saturation boost
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 380),
            child: (artPath != null && artPath.isNotEmpty)
                ? SizedBox.expand(
                    key: ValueKey('${artPath}_$isLight'),
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(
                        sigmaX: 54,
                        sigmaY: 54,
                        tileMode: TileMode.mirror,
                      ),
                      child: ColorFiltered(
                        colorFilter: ColorFilter.matrix(
                          _vibranceMatrix(
                            isLight ? 1.38 : 1.40,
                            lift: isLight
                                ? 0.16
                                : (isVibrantYellow ? 0.045 : 0.025),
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

          // Luminous artwork-color-tinted ambient wash (NO dead black slab, NO chalky white veil!)
          AnimatedContainer(
            duration: const Duration(milliseconds: 380),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.52, 1.0],
                colors: isLight
                    ? [
                        richTop.withValues(alpha: 0.22),
                        richMid.withValues(alpha: 0.28),
                        deepBottom.withValues(alpha: 0.36),
                      ]
                    : [
                        richTop.withValues(alpha: isVibrantYellow ? 0.24 : 0.16),
                        richTop.withValues(alpha: isVibrantYellow ? 0.34 : 0.26),
                        deepBottom.withValues(alpha: isVibrantYellow ? 0.54 : 0.48),
                      ],
              ),
            ),
          ),

          // Whisper-light legibility tint for Light Mode (strictly restrained so colors glow!)
          if (isLight)
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.50, 1.0],
                  colors: [
                    Colors.white.withValues(alpha: 0.18),
                    Colors.white.withValues(alpha: 0.24),
                    Colors.white.withValues(alpha: 0.30),
                  ],
                ),
              ),
            ),

          // Whisper-light legibility tint ONLY on near-white/overexposed covers in Dark Mode
          if (!isLight && isOverexposed)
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
