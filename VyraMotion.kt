package com.vyra.music.theme

import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.Easing
import androidx.compose.animation.core.Spring

object VyraMotion {
    val tabSlideEnterDurationMs: Int = 220
    val tabSlideExitDurationMs: Int = 200
    val tabFadeDurationMs: Int = 200
    val tabSlideDistanceFraction: Float = 0.14f
    val tabExitDistanceFraction: Float = 0.10f
    val tabEasing: Easing = CubicBezierEasing(0.2f, 0f, 0f, 1f)

    val dockVisibilityEnterMs: Int = 220
    val dockVisibilityExitMs: Int = 180
    val dockVioraDurationMs: Int = 240
    val dockVioraEasing: Easing = CubicBezierEasing(0.2f, 0f, 0f, 1f)
    val dockPillDamping: Float = 0.78f
    val dockPillStiffness: Float = 380f
    val dockLabelFadeDurationMs: Int = 180
    val dockIndicatorDamping: Float = 0.84f
    val dockIndicatorStiffness: Float = 440f
    val dockIconScaleActive: Float = 1.08f
    val dockIconScaleDamping: Float = 0.50f
    val dockIconScaleStiffness: Float = 520f
    val dockIconColorDurationMs: Int = 180
    val dockScrollHideThresholdPx: Float = 26f
    val dockScrollShowThresholdPx: Float = 10f

    val playerExpandDamping: Float = 0.86f
    val playerExpandStiffness: Float = 360f
    val playerCollapseDamping: Float = 0.90f
    val playerCollapseStiffness: Float = 420f
    val playerArtworkCrossfadeMs: Int = 260
    val playerHeartBounceDamping: Float = 0.55f
    val playerHeartBounceStiffness: Float = 500f
    val playerControlPressedScale: Float = 0.90f
    val playerControlPressDurationMs: Int = 110
    val playerSeekTrackExpandMs: Int = 140
    val themeTransitionMs: Int = 260
    val staggerBaseDelayMs: Int = 45
    val staggerSlideDp: Float = 24f
    val staggerDurationMs: Int = 340
    val pressScaleCard: Float = 0.975f
    val pressScaleDamping: Float = 0.70f
    val pressScaleStiffness: Float = 500f
}
