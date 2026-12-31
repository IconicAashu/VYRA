import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';

/// Unified smooth elastic rubber-band scroll physics across all VYRA tabs &
/// sub-screens (matches `ArtistsScreen` feel even when content fits viewport).
const ScrollPhysics vyraScrollPhysics = BouncingScrollPhysics(
  parent: AlwaysScrollableScrollPhysics(),
);

@immutable
class VyraColors extends ThemeExtension<VyraColors> {
  const VyraColors({
    required this.isDark,
    required this.canvas,
    required this.surface,
    required this.secondarySurface,
    required this.softPill,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.textDisabled,
    required this.divider,
    required this.dashedDivider,
    required this.glassTint,
    required this.glassBorder,
    required this.accent,
    required this.onAccent,
    required this.error,
    required this.success,
    required this.artistPlaceholderBg,
    required this.artistPlaceholderIcon,
    required this.cardShadow,
  });

  final bool isDark;
  final Color canvas;
  final Color surface;
  final Color secondarySurface;
  final Color softPill;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color textDisabled;
  final Color divider;
  final Color dashedDivider;
  final Color glassTint;
  final Color glassBorder;
  final Color accent;
  final Color onAccent;
  final Color error;
  final Color success;
  final Color artistPlaceholderBg;
  final Color artistPlaceholderIcon;
  final Color cardShadow;

  static const VyraColors light = VyraColors(
    isDark: false,
    canvas: Color(0xFFF4F3F0),
    surface: Color(0xFFFFFFFF),
    secondarySurface: Color(0xFFEAE9E4),
    softPill: Color(0xFFEAE9E4),
    textPrimary: Color(0xFF141416),
    textSecondary: Color(0xFF6C6B70),
    textMuted: Color(0xFF9A989E),
    textDisabled: Color(0xFFC1BFC5),
    divider: Color(0x0F141416),
    dashedDivider: Color(0x16141416),
    glassTint: Color(0xE8FFFFFF),
    glassBorder: Color(0x0C141416),
    accent: Color(0xFF141416),
    onAccent: Color(0xFFFFFFFF),
    error: Color(0xFFE04B5A),
    success: Color(0xFF22A055),
    artistPlaceholderBg: Color(0xFFEAE9E4),
    artistPlaceholderIcon: Color(0xFF9A989E),
    cardShadow: Color(0x0A141416),
  );

  static const VyraColors dark = VyraColors(
    isDark: true,
    canvas: Color(0xFF000000),
    surface: Color(0xFF0B0B0E),
    secondarySurface: Color(0xFF141419),
    softPill: Color(0xFF141419),
    textPrimary: Color(0xFFF5F5F7),
    textSecondary: Color(0xFF8E8E98),
    textMuted: Color(0xFF5E5E68),
    textDisabled: Color(0xFF3E3E46),
    divider: Color(0x1CFFFFFF),
    dashedDivider: Color(0x1EFFFFFF),
    glassTint: Color(0xEB0B0B0F),
    glassBorder: Color(0x1CFFFFFF),
    accent: Color(0xFFFFFFFF),
    onAccent: Color(0xFF000000),
    error: Color(0xFFFF5C6C),
    success: Color(0xFF34D399),
    artistPlaceholderBg: Color(0xFF141419),
    artistPlaceholderIcon: Color(0xFF5E5E68),
    cardShadow: Color(0x52000000),
  );

  /// Ultra-faint divider hairline.
  Color get hairlineBorder => divider;

  /// Soft tonal fill (`#23232C` Dark / `#EAE9E4` Light).
  Color get elevatedSurface => secondarySurface;

  /// Restrained coral-rose micro accent (`#FF5C6C` Dark / `#E04B5A` Light).
  Color get microAccent => error;

  /// Active row blush tint (`10%` / `12%` coral-rose).
  Color get activeRowBlush =>
      isDark ? const Color(0x1FFF5C6C) : const Color(0x14E04B5A);

  /// Lossless / active output indicator dot.
  Color get statusGreen => success;

  /// Whisper-soft warm card shadow for borderless Satin Pearl cards.
  List<BoxShadow> get softCardShadow => isDark
      ? const [
          BoxShadow(
            color: Color(0x36000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x0A141416),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ];

  VyraColors withAccentPreset(VyraAccentPreset preset) {
    final color = switch (preset) {
      VyraAccentPreset.neutral => isDark ? const Color(0xFFFFFFFF) : const Color(0xFF141416),
      VyraAccentPreset.violet => isDark ? const Color(0xFFA78BFA) : const Color(0xFF5B45E0),
      VyraAccentPreset.blue => isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
      VyraAccentPreset.teal => isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0D9488),
      VyraAccentPreset.green => isDark ? const Color(0xFF34D399) : const Color(0xFF22A055),
      VyraAccentPreset.orange => isDark ? const Color(0xFFFB923C) : const Color(0xFFEA580C),
      VyraAccentPreset.rose => isDark ? const Color(0xFFFF5C6C) : const Color(0xFFE04B5A),
    };
    return copyWith(
      accent: color,
      onAccent: isDark ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
    );
  }

  @override
  VyraColors copyWith({
    bool? isDark,
    Color? canvas,
    Color? surface,
    Color? secondarySurface,
    Color? softPill,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? textDisabled,
    Color? divider,
    Color? dashedDivider,
    Color? glassTint,
    Color? glassBorder,
    Color? accent,
    Color? onAccent,
    Color? error,
    Color? success,
    Color? artistPlaceholderBg,
    Color? artistPlaceholderIcon,
    Color? cardShadow,
  }) {
    return VyraColors(
      isDark: isDark ?? this.isDark,
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      secondarySurface: secondarySurface ?? this.secondarySurface,
      softPill: softPill ?? this.softPill,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      textDisabled: textDisabled ?? this.textDisabled,
      divider: divider ?? this.divider,
      dashedDivider: dashedDivider ?? this.dashedDivider,
      glassTint: glassTint ?? this.glassTint,
      glassBorder: glassBorder ?? this.glassBorder,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      error: error ?? this.error,
      success: success ?? this.success,
      artistPlaceholderBg: artistPlaceholderBg ?? this.artistPlaceholderBg,
      artistPlaceholderIcon:
          artistPlaceholderIcon ?? this.artistPlaceholderIcon,
      cardShadow: cardShadow ?? this.cardShadow,
    );
  }

  @override
  VyraColors lerp(ThemeExtension<VyraColors>? other, double t) {
    if (other is! VyraColors) return this;
    return VyraColors(
      isDark: t < 0.5 ? isDark : other.isDark,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      secondarySurface: Color.lerp(secondarySurface, other.secondarySurface, t)!,
      softPill: Color.lerp(softPill, other.softPill, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      textDisabled: Color.lerp(textDisabled, other.textDisabled, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      dashedDivider: Color.lerp(dashedDivider, other.dashedDivider, t)!,
      glassTint: Color.lerp(glassTint, other.glassTint, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      error: Color.lerp(error, other.error, t)!,
      success: Color.lerp(success, other.success, t)!,
      artistPlaceholderBg:
          Color.lerp(artistPlaceholderBg, other.artistPlaceholderBg, t)!,
      artistPlaceholderIcon:
          Color.lerp(artistPlaceholderIcon, other.artistPlaceholderIcon, t)!,
      cardShadow: Color.lerp(cardShadow, other.cardShadow, t)!,
    );
  }
}

class VyraTheme {
  const VyraTheme._();

  static const Curve tabCurve = Cubic(0.22, 0.0, 0.0, 1.0);
  static const Duration tabCrossfade = Duration(milliseconds: 170);
  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  static VyraColors of(BuildContext context) {
    return Theme.of(context).extension<VyraColors>() ?? VyraColors.dark;
  }

  static TextStyle? _stripUnderline(TextStyle? style) =>
      style?.copyWith(decoration: TextDecoration.none);

  static TextTheme _sanitizeTextTheme(TextTheme theme, Color primary) {
    final colored = theme.apply(
      bodyColor: primary,
      displayColor: primary,
      decoration: TextDecoration.none,
    );
    return TextTheme(
      displayLarge: _stripUnderline(colored.displayLarge),
      displayMedium: _stripUnderline(colored.displayMedium),
      displaySmall: _stripUnderline(colored.displaySmall),
      headlineLarge: _stripUnderline(colored.headlineLarge),
      headlineMedium: _stripUnderline(colored.headlineMedium),
      headlineSmall: _stripUnderline(colored.headlineSmall),
      titleLarge: _stripUnderline(colored.titleLarge),
      titleMedium: _stripUnderline(colored.titleMedium),
      titleSmall: _stripUnderline(colored.titleSmall),
      bodyLarge: _stripUnderline(colored.bodyLarge),
      bodyMedium: _stripUnderline(colored.bodyMedium),
      bodySmall: _stripUnderline(colored.bodySmall),
      labelLarge: _stripUnderline(colored.labelLarge),
      labelMedium: _stripUnderline(colored.labelMedium),
      labelSmall: _stripUnderline(colored.labelSmall),
    );
  }

  static ThemeData buildTheme({
    required Brightness brightness,
    VyraAccentPreset accentPreset = VyraAccentPreset.neutral,
  }) {
    final isDark = brightness == Brightness.dark;
    final tokens = (isDark ? VyraColors.dark : VyraColors.light)
        .withAccentPreset(accentPreset);

    final base = isDark
        ? ThemeData.dark(useMaterial3: true)
        : ThemeData.light(useMaterial3: true);

    return base.copyWith(
      brightness: brightness,
      scaffoldBackgroundColor: tokens.canvas,
      canvasColor: tokens.canvas,
      splashColor: Colors.transparent,
      highlightColor: isDark
          ? Colors.white.withValues(alpha: 0.06)
          : Colors.black.withValues(alpha: 0.04),
      colorScheme: (isDark
              ? const ColorScheme.dark()
              : const ColorScheme.light())
          .copyWith(
        primary: tokens.accent,
        onPrimary: tokens.onAccent,
        surface: tokens.surface,
        onSurface: tokens.textPrimary,
        error: tokens.error,
      ),
      textTheme: _sanitizeTextTheme(base.textTheme, tokens.textPrimary),
      dividerTheme: DividerThemeData(
        color: tokens.divider,
        thickness: 0.5,
        space: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isDark ? const Color(0xFF0C0C10) : const Color(0xFFFFFFFF),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        titleTextStyle: TextStyle(
          color: tokens.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          decoration: TextDecoration.none,
        ),
        contentTextStyle: TextStyle(
          color: tokens.textSecondary,
          fontSize: 14,
          height: 1.45,
          decoration: TextDecoration.none,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isDark ? const Color(0xFF0C0C10) : const Color(0xFFFFFFFF),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: isDark ? const Color(0xFF0E0E12) : const Color(0xFFFFFFFF),
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: isDark ? 0.56 : 0.10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        textStyle: TextStyle(
          color: tokens.textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          decoration: TextDecoration.none,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF0E0E12) : const Color(0xFFEEEEF2),
        hintStyle: TextStyle(color: tokens.textMuted, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide.none,
        ),
      ),
      extensions: [tokens],
    );
  }

  /// Derives a calm, pastel (Light) or tinted-obsidian (Dark) detail screen
  /// background from an artwork dominant color seed.
  static Color detailCanvasFromSeed({
    required Color? seed,
    required bool isDark,
    Color fallbackLight = const Color(0xFFEAECEF),
    Color fallbackDark = const Color(0xFF000000),
  }) {
    if (seed == null) return isDark ? fallbackDark : fallbackLight;
    final hsl = HSLColor.fromColor(seed);
    if (hsl.saturation < 0.08) {
      return isDark ? fallbackDark : fallbackLight;
    }
    final base = isDark ? const Color(0xFF000000) : const Color(0xFFF4F6F4);
    final tuned = HSLColor.fromAHSL(
      1.0,
      hsl.hue,
      hsl.saturation.clamp(0.24, isDark ? 0.56 : 0.52),
      isDark ? 0.30 : 0.56,
    ).toColor();
    return Color.lerp(base, tuned, isDark ? 0.18 : 0.16)!;
  }
}
