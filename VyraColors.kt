package com.vyra.music.theme

import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color

enum class ThemeMode {
    SYSTEM, LIGHT, DARK
}

enum class AccentColorPreset(
    val label: String,
    val lightAccent: Color,
    val darkAccent: Color,
    val lightPillFill: Color,
    val darkPillFill: Color
) {
    VIOLET("Violet", Color(0xFF5B45E0), Color(0xFFA78BFA), Color(0xFFE9E4FC), Color(0x47A78BFA)),
    BLUE("Blue", Color(0xFF2563EB), Color(0xFF60A5FA), Color(0xFFDBEAFE), Color(0x4760A5FA)),
    TEAL("Teal", Color(0xFF0D9488), Color(0xFF2DD4BF), Color(0xFFCCFBF1), Color(0x472DD4BF)),
    GREEN("Green", Color(0xFF16A34A), Color(0xFF4ADE80), Color(0xFFDCFCE7), Color(0x474ADE80)),
    ORANGE("Orange", Color(0xFFEA580C), Color(0xFFFB923C), Color(0xFFFFEDD5), Color(0x47FB923C)),
    ROSE("Rose", Color(0xFFE11D48), Color(0xFFFB7185), Color(0xFFFFE4E6), Color(0x47FB7185))
}

fun VyraColorPalette.withAccent(preset: AccentColorPreset): VyraColorPalette {
    val accent = if (isDark) preset.darkAccent else preset.lightAccent
    val pill = if (isDark) preset.darkPillFill else preset.lightPillFill
    return copy(
        primary = accent,
        softAccent = accent.copy(alpha = 0.85f),
        primaryTint = accent.copy(alpha = if (isDark) 0.16f else 0.12f),
        primaryGlow = accent.copy(alpha = 0.25f),
        dockActivePillFill = pill,
        dockActivePillLavender = pill,
        dockActiveIconLavender = accent,
        onPrimary = if (isDark) Color(0xFF0B0B0F) else Color(0xFFFFFFFF)
    )
}

@Immutable
data class VyraColorPalette(
    val background: Color,
    val surface: Color,
    val panel: Color,
    val primary: Color,
    val softAccent: Color,
    val primaryTint: Color,
    val textPrimary: Color,
    val textSecondary: Color,
    val textDisabled: Color,
    val divider: Color,
    val cardShadow: Color,
    val primaryGlow: Color,
    val frostedTintTop: Color,
    val frostedTintBottom: Color,
    val dockGlassTint: Color,
    val dockBorder: Color,
    val dockFallbackSurface: Color,
    val dockActivePillFill: Color,
    val dockActivePillLavender: Color,
    val dockActiveIconLavender: Color,
    val onPrimary: Color,
    val error: Color,
    val success: Color,
    val playerDarkForeground: Color,
    val categoryPalette: List<Color>,
    val isDark: Boolean
)

val DefaultCategoryPalette = listOf(
    Color(0xFFFA2D48),
    Color(0xFF5856D6),
    Color(0xFF007AFF),
    Color(0xFF34C759),
    Color(0xFFFF9500),
    Color(0xFFAF52DE),
    Color(0xFFFF2D55),
    Color(0xFF30B0C7),
    Color(0xFFE056FD),
    Color(0xFF20BF6B)
)

val LightVyraColors = VyraColorPalette(
    background = Color(0xFFFAFAFC),
    surface = Color(0xFFFFFFFF),
    panel = Color(0xFFF2F2F7),
    primary = Color(0xFF5B45E0),
    softAccent = Color(0xFF7B68EE),
    primaryTint = Color(0x1A5B45E0),
    textPrimary = Color(0xFF0E0E12),
    textSecondary = Color(0xFF6E6E78),
    textDisabled = Color(0xFFC7C7CC),
    divider = Color(0x1A000000),
    cardShadow = Color(0x0F000000),
    primaryGlow = Color(0x335B45E0),
    frostedTintTop = Color(0xB8FFFFFF),
    frostedTintBottom = Color(0xEBFFFFFF),
    dockGlassTint = Color(0x1AFFFFFF),
    dockBorder = Color(0x14000000),
    dockFallbackSurface = Color(0xFFF5F5FA),
    dockActivePillFill = Color(0x1F5B45E0),
    dockActivePillLavender = Color(0xFFE9E4FC),
    dockActiveIconLavender = Color(0xFF5B45E0),
    onPrimary = Color(0xFFFFFFFF),
    error = Color(0xFFE53935),
    success = Color(0xFF2E9E5B),
    playerDarkForeground = Color(0xFF111111),
    categoryPalette = DefaultCategoryPalette,
    isDark = false
)

val DarkVyraColors = VyraColorPalette(
    background = Color(0xFF0B0B0F),
    surface = Color(0xFF15151C),
    panel = Color(0xFF1F1F29),
    primary = Color(0xFFA78BFA),
    softAccent = Color(0xFFC4B5FD),
    primaryTint = Color(0x24A78BFA),
    textPrimary = Color(0xFFF5F5F8),
    textSecondary = Color(0xFF9898A6),
    textDisabled = Color(0xFF484854),
    divider = Color(0x1FFFFFFF),
    cardShadow = Color(0x33000000),
    primaryGlow = Color(0x40A78BFA),
    frostedTintTop = Color(0xB8141416),
    frostedTintBottom = Color(0xEB1C1C1E),
    dockGlassTint = Color(0x1AFFFFFF),
    dockBorder = Color(0x14FFFFFF),
    dockFallbackSurface = Color(0xFF15151C),
    dockActivePillFill = Color(0x47A78BFA),
    dockActivePillLavender = Color(0x47A78BFA),
    dockActiveIconLavender = Color(0xFFD8CCFF),
    onPrimary = Color(0xFF0B0B0F),
    error = Color(0xFFFF5A52),
    success = Color(0xFF34D399),
    playerDarkForeground = Color(0xFF111111),
    categoryPalette = DefaultCategoryPalette,
    isDark = true
)

val LocalVyraColors = staticCompositionLocalOf { DarkVyraColors }
