package com.vyra.music.theme

import androidx.compose.material3.Typography
import androidx.compose.runtime.Immutable
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp

val MusicalFontFamily = FontFamily.SansSerif

@Immutable
data class VyraTypographyTokens(
    val heroTitle: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.Bold,
        fontSize = 32.sp,
        lineHeight = 38.sp,
        letterSpacing = (-0.5).sp
    ),
    val screenTitle: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.SemiBold,
        fontSize = 17.sp,
        lineHeight = 22.sp
    ),
    val sectionTitle: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.Bold,
        fontSize = 20.sp,
        lineHeight = 26.sp,
        letterSpacing = (-0.2).sp
    ),
    val nowPlayingTitle: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.Bold,
        fontSize = 26.sp,
        lineHeight = 32.sp
    ),
    val nowPlayingArtist: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.Normal,
        fontSize = 18.sp,
        lineHeight = 24.sp
    ),
    val songTitle: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.SemiBold,
        fontSize = 15.sp,
        lineHeight = 20.sp
    ),
    val libraryRowTitle: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.Normal,
        fontSize = 20.sp,
        lineHeight = 25.sp
    ),
    val songSubtitle: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.Normal,
        fontSize = 13.sp,
        lineHeight = 18.sp
    ),
    val body: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.Normal,
        fontSize = 15.sp,
        lineHeight = 21.sp
    ),
    val artistDescription: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.Normal,
        fontSize = 14.sp,
        lineHeight = 19.sp
    ),
    val miniPlayerTitle: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.Medium,
        fontSize = 15.sp,
        lineHeight = 19.sp
    ),
    val miniPlayerSubtitle: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.Normal,
        fontSize = 13.sp,
        lineHeight = 17.sp
    ),
    val homeCardTitle: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.Medium,
        fontSize = 14.sp,
        lineHeight = 19.sp
    ),
    val homeCardSubtitle: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.Normal,
        fontSize = 13.sp,
        lineHeight = 18.sp
    ),
    val caption: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.Normal,
        fontSize = 12.sp,
        lineHeight = 16.sp
    ),
    val dockLabel: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.Medium,
        fontSize = 10.sp,
        lineHeight = 12.sp
    ),
    val dockPillLabel: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.SemiBold,
        fontSize = 13.sp,
        lineHeight = 16.sp
    ),
    val labelUppercase: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.SemiBold,
        fontSize = 11.sp,
        lineHeight = 14.sp,
        letterSpacing = 0.8.sp
    ),
    val button: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.SemiBold,
        fontSize = 15.sp,
        lineHeight = 20.sp
    ),
    val lyricsActive: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.Bold,
        fontSize = 30.sp,
        lineHeight = 38.sp
    ),
    val lyricsNear: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.Bold,
        fontSize = 26.sp,
        lineHeight = 34.sp
    ),
    val lyricsFar: TextStyle = TextStyle(
        fontFamily = MusicalFontFamily,
        fontWeight = FontWeight.SemiBold,
        fontSize = 24.sp,
        lineHeight = 32.sp
    )
)

private val DefaultTokens = VyraTypographyTokens()

val VyraMaterialTypography = Typography(
    displayLarge = DefaultTokens.heroTitle,
    headlineMedium = DefaultTokens.screenTitle,
    titleLarge = DefaultTokens.sectionTitle,
    titleMedium = DefaultTokens.songTitle,
    bodyLarge = DefaultTokens.body,
    bodyMedium = DefaultTokens.songSubtitle,
    labelLarge = DefaultTokens.button,
    bodySmall = DefaultTokens.caption
)
