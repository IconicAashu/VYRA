package com.vyra.music.navigation

import androidx.compose.animation.AnimatedVisibilityScope
import androidx.compose.animation.ExperimentalSharedTransitionApi
import androidx.compose.animation.SharedTransitionScope
import androidx.compose.animation.core.spring
import androidx.compose.runtime.Composable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.ui.Modifier
import com.vyra.music.theme.VyraMotion
import com.vyra.music.theme.VyraTheme

@OptIn(ExperimentalSharedTransitionApi::class)
val LocalSharedTransitionScope = compositionLocalOf<SharedTransitionScope?> { null }
val LocalAnimatedVisibilityScope = compositionLocalOf<AnimatedVisibilityScope?> { null }

@OptIn(ExperimentalSharedTransitionApi::class)
@Composable
fun Modifier.vyraSharedElement(key: String): Modifier {
    if (VyraTheme.reduceMotion) return this
    val sharedScope = LocalSharedTransitionScope.current ?: return this
    val animScope = LocalAnimatedVisibilityScope.current ?: return this
    return with(sharedScope) {
        this@vyraSharedElement.sharedElement(
            state = rememberSharedContentState(key = key),
            animatedVisibilityScope = animScope,
            boundsTransform = { _, _ ->
                spring(
                    dampingRatio = VyraMotion.playerExpandDamping,
                    stiffness = VyraMotion.playerExpandStiffness
                )
            }
        )
    }
}
