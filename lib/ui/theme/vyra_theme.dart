import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';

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
    canvas: Color(0xFFFFFFFF),
    surface: Color(0xFFF6F6F9),
    secondarySurface: Color(0xFFEEEEF3),
    softPill: Color(0xFFEFEFF3),
    textPrimary: Color(0xFF111115),
    textSecondary: Color(0xFF565764),
    textMuted: Color(0xFF6E6E73),
    textDisabled: Color(0xFFA1A1AA),
    divider: Color(0x12000000),
    dashedDivider: Color(0x33000000),
    glassTint: Color(0xE6FFFFFF),
    glassBorder: Color(0x1A000000),
    accent: Color(0xFF18181C),
    onAccent: Color(0xFFFFFFFF),
    error: Color(0xFFD32F2F),
    success: Color(0xFF2E7D32),
    artistPlaceholderBg: Color(0xFFE9E9ED),
    artistPlaceholderIcon: Color(0xFF7B7B85),
    cardShadow: Color(0x16141418),
  );

  static const VyraColors dark = VyraColors(
    isDark: true,
    canvas: Color(0xFF0A0A0D),
    surface: Color(0xFF1A1A20),
    secondarySurface: Color(0xFF25252B),
    softPill: Color(0xFF1E1E24),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFA6A6B0),
    textMuted: Color(0xFF9A9AA2),
    textDisabled: Color(0xFF63636B),
    divider: Color(0x14FFFFFF),
    dashedDivider: Color(0x33FFFFFF),
    glassTint: Color(0xE01E1E24),
    glassBorder: Color(0x24FFFFFF),
    accent: Color(0xFFFFFFFF),
    onAccent: Color(0xFF0C0C0E),
    error: Color(0xFFFF4D4D),
    success: Color(0xFF34D399),
    artistPlaceholderBg: Color(0xFF202026),
    artistPlaceholderIcon: Color(0xFF8C8C96),
    cardShadow: Color(0x66000000),
  );

  VyraColors withAccentPreset(VyraAccentPreset preset) {
    final color = switch (preset) {
      VyraAccentPreset.neutral => isDark ? const Color(0xFFFFFFFF) : const Color(0xFF18181C),
      VyraAccentPreset.violet => isDark ? const Color(0xFFA78BFA) : const Color(0xFF5B45E0),
      VyraAccentPreset.blue => isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
      VyraAccentPreset.teal => isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0D9488),
      VyraAccentPreset.green => isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A),
      VyraAccentPreset.orange => isDark ? const Color(0xFFFB923C) : const Color(0xFFEA580C),
      VyraAccentPreset.rose => isDark ? const Color(0xFFFB7185) : const Color(0xFFE11D48),
    };
    return copyWith(
      accent: color,
      onAccent: isDark ? const Color(0xFF0B0B0F) : const Color(0xFFFFFFFF),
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
      extensions: [tokens],
    );
  }

  /// Derives a calm, pastel (Light) or tinted-obsidian (Dark) detail screen
  /// background from an artwork dominant color seed.
  static Color detailCanvasFromSeed({
    required Color? seed,
    required bool isDark,
    Color fallbackLight = const Color(0xFFEAECEF),
    Color fallbackDark = const Color(0xFF101114),
  }) {
    if (seed == null) return isDark ? fallbackDark : fallbackLight;
    final hsl = HSLColor.fromColor(seed);
    if (hsl.saturation < 0.08) {
      return isDark ? fallbackDark : fallbackLight;
    }
    final base = isDark ? const Color(0xFF0C0C10) : const Color(0xFFF4F6F4);
    final tuned = HSLColor.fromAHSL(
      1.0,
      hsl.hue,
      hsl.saturation.clamp(0.24, isDark ? 0.56 : 0.52),
      isDark ? 0.36 : 0.56,
    ).toColor();
    return Color.lerp(base, tuned, isDark ? 0.22 : 0.16)!;
  }
}
