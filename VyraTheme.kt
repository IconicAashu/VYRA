package com.vyra.music.theme

import android.app.Activity
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.os.Build
import android.provider.Settings
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.enableEdgeToEdge
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.core.view.WindowCompat

val LocalVyraTypography = staticCompositionLocalOf { VyraTypographyTokens() }
val LocalVyraShapes = staticCompositionLocalOf { VyraShapeTokens() }
val LocalVyraSpacing = staticCompositionLocalOf { VyraSpacingTokens() }
val LocalReduceMotion = staticCompositionLocalOf { false }

object VyraTheme {
    val colors: VyraColorPalette
        @Composable
        @ReadOnlyComposable
        get() = LocalVyraColors.current

    val typography: VyraTypographyTokens
        @Composable
        @ReadOnlyComposable
        get() = LocalVyraTypography.current

    val shapes: VyraShapeTokens
        @Composable
        @ReadOnlyComposable
        get() = LocalVyraShapes.current

    val spacing: VyraSpacingTokens
        @Composable
        @ReadOnlyComposable
        get() = LocalVyraSpacing.current

    val reduceMotion: Boolean
        @Composable
        @ReadOnlyComposable
        get() = LocalReduceMotion.current
}

@Composable
fun rememberSystemReduceMotion(): Boolean {
    val context = LocalContext.current
    return remember(context) {
        runCatching {
            Settings.Global.getFloat(
                context.contentResolver,
                Settings.Global.ANIMATOR_DURATION_SCALE,
                1f
            ) == 0f
        }.getOrDefault(false)
    }
}

@Composable
fun VyraTheme(
    themeMode: ThemeMode = ThemeMode.DARK,
    accentPreset: AccentColorPreset = AccentColorPreset.VIOLET,
    content: @Composable () -> Unit
) {
    val useDark = when (themeMode) {
        ThemeMode.LIGHT -> false
        ThemeMode.DARK -> true
        ThemeMode.SYSTEM -> isSystemInDarkTheme()
    }
    val reduceMotion = rememberSystemReduceMotion()
    val targetColors = (if (useDark) DarkVyraColors else LightVyraColors).withAccent(accentPreset)
    val animSpec = tween<androidx.compose.ui.graphics.Color>(
        durationMillis = if (reduceMotion) 0 else VyraMotion.themeTransitionMs
    )
    val animBackground by animateColorAsState(targetColors.background, animSpec, label = "themeBg")
    val animSurface by animateColorAsState(targetColors.surface, animSpec, label = "themeSurface")
    val animPanel by animateColorAsState(targetColors.panel, animSpec, label = "themePanel")
    val animPrimary by animateColorAsState(targetColors.primary, animSpec, label = "themePrimary")
    val animPrimaryTint by animateColorAsState(targetColors.primaryTint, animSpec, label = "themePrimaryTint")
    val animTextPrimary by animateColorAsState(targetColors.textPrimary, animSpec, label = "themeTextPrimary")
    val animTextSecondary by animateColorAsState(targetColors.textSecondary, animSpec, label = "themeTextSec")
    val animDivider by animateColorAsState(targetColors.divider, animSpec, label = "themeDivider")
    val animDockFallback by animateColorAsState(targetColors.dockFallbackSurface, animSpec, label = "themeDockFallback")
    val animDockPill by animateColorAsState(targetColors.dockActivePillLavender, animSpec, label = "themeDockPill")
    val animDockIcon by animateColorAsState(targetColors.dockActiveIconLavender, animSpec, label = "themeDockIcon")

    val vyraColors = targetColors.copy(
        background = animBackground,
        surface = animSurface,
        panel = animPanel,
        primary = animPrimary,
        primaryTint = animPrimaryTint,
        textPrimary = animTextPrimary,
        textSecondary = animTextSecondary,
        divider = animDivider,
        dockFallbackSurface = animDockFallback,
        dockActivePillLavender = animDockPill,
        dockActiveIconLavender = animDockIcon
    )
    val typographyTokens = VyraTypographyTokens()
    val shapeTokens = VyraShapeTokens()
    val spacingTokens = VyraSpacingTokens()

    val materialColorScheme = if (useDark) {
        darkColorScheme(
            primary = vyraColors.primary,
            onPrimary = vyraColors.onPrimary,
            secondary = vyraColors.softAccent,
            background = vyraColors.background,
            onBackground = vyraColors.textPrimary,
            surface = vyraColors.surface,
            onSurface = vyraColors.textPrimary,
            surfaceVariant = vyraColors.panel,
            onSurfaceVariant = vyraColors.textSecondary,
            error = vyraColors.error,
            outline = vyraColors.divider
        )
    } else {
        lightColorScheme(
            primary = vyraColors.primary,
            onPrimary = vyraColors.onPrimary,
            secondary = vyraColors.softAccent,
            background = vyraColors.background,
            onBackground = vyraColors.textPrimary,
            surface = vyraColors.surface,
            onSurface = vyraColors.textPrimary,
            surfaceVariant = vyraColors.panel,
            onSurfaceVariant = vyraColors.textSecondary,
            error = vyraColors.error,
            outline = vyraColors.divider
        )
    }

    val view = LocalView.current
    if (!view.isInEditMode) {
        DisposableEffect(view, useDark) {
            val activity = view.context as? Activity
            val window = activity?.window
            if (activity is ComponentActivity) {
                val barStyle = if (useDark) {
                    SystemBarStyle.dark(Color.TRANSPARENT)
                } else {
                    SystemBarStyle.light(Color.TRANSPARENT, Color.TRANSPARENT)
                }
                activity.enableEdgeToEdge(
                    statusBarStyle = barStyle,
                    navigationBarStyle = barStyle
                )
            }
            if (window != null) {
                window.setBackgroundDrawable(ColorDrawable(targetColors.background.toArgb()))
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    window.isNavigationBarContrastEnforced = false
                }
                WindowCompat.getInsetsController(window, view).apply {
                    isAppearanceLightStatusBars = !useDark
                    isAppearanceLightNavigationBars = !useDark
                }
            }
            onDispose {}
        }
    }

    CompositionLocalProvider(
        LocalVyraColors provides vyraColors,
        LocalVyraTypography provides typographyTokens,
        LocalVyraShapes provides shapeTokens,
        LocalVyraSpacing provides spacingTokens,
        LocalReduceMotion provides reduceMotion
    ) {
        MaterialTheme(
            colorScheme = materialColorScheme,
            typography = VyraMaterialTypography,
            shapes = VyraMaterialShapes,
            content = content
        )
    }
}
