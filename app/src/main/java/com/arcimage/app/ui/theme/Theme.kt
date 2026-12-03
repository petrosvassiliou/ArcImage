package com.arcimage.app.ui.theme

import android.os.Build
import androidx.compose.animation.core.FiniteAnimationSpec
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Shapes
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.dynamicDarkColorScheme
import androidx.compose.material3.dynamicLightColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.arcimage.app.model.ThemePreference

/**
 * Material 3 Expressive spring physics tokens (matching ExpressiveMotionTokens):
 * bouncy under-damped spatial springs for morphing shapes/layout, and crisp critically-damped springs for color/opacity.
 */
object ArcExpressiveMotion {
    fun <T> fastSpatialSpec(): FiniteAnimationSpec<T> = spring(dampingRatio = 0.62f, stiffness = 800f)
    fun <T> defaultSpatialSpec(): FiniteAnimationSpec<T> = spring(dampingRatio = 0.78f, stiffness = 380f)
    fun <T> fastEffectsSpec(): FiniteAnimationSpec<T> = spring(dampingRatio = 1.0f, stiffness = 3800f)
    fun <T> defaultEffectsSpec(): FiniteAnimationSpec<T> = spring(dampingRatio = 1.0f, stiffness = 1600f)
}

private val LightColorScheme = lightColorScheme(
    primary = ArcPrimaryLight,
    onPrimary = ArcOnPrimaryLight,
    primaryContainer = ArcPrimaryContainerLight,
    onPrimaryContainer = ArcOnPrimaryContainerLight,
    secondary = ArcSecondaryLight,
    onSecondary = ArcOnSecondaryLight,
    secondaryContainer = ArcSecondaryContainerLight,
    onSecondaryContainer = ArcOnSecondaryContainerLight,
    tertiary = ArcTertiaryLight,
    onTertiary = ArcOnTertiaryLight,
    tertiaryContainer = ArcTertiaryContainerLight,
    onTertiaryContainer = ArcOnTertiaryContainerLight,
    error = ArcErrorLight,
    onError = ArcOnErrorLight,
    errorContainer = ArcErrorContainerLight,
    onErrorContainer = ArcOnErrorContainerLight,
    background = ArcBackgroundLight,
    onBackground = ArcOnBackgroundLight,
    surface = ArcSurfaceLight,
    onSurface = ArcOnSurfaceLight,
    surfaceVariant = ArcSurfaceVariantLight,
    onSurfaceVariant = ArcOnSurfaceVariantLight,
    outline = ArcOutlineLight,
    outlineVariant = ArcOutlineVariantLight,
    surfaceContainerLowest = ArcSurfaceContainerLowestLight,
    surfaceContainerLow = ArcSurfaceContainerLowLight,
    surfaceContainer = ArcSurfaceContainerLight,
    surfaceContainerHigh = ArcSurfaceContainerHighLight,
    surfaceContainerHighest = ArcSurfaceContainerHighestLight
)

private val DarkColorScheme = darkColorScheme(
    primary = ArcPrimaryDark,
    onPrimary = ArcOnPrimaryDark,
    primaryContainer = ArcPrimaryContainerDark,
    onPrimaryContainer = ArcOnPrimaryContainerDark,
    secondary = ArcSecondaryDark,
    onSecondary = ArcOnSecondaryDark,
    secondaryContainer = ArcSecondaryContainerDark,
    onSecondaryContainer = ArcOnSecondaryContainerDark,
    tertiary = ArcTertiaryDark,
    onTertiary = ArcOnTertiaryDark,
    tertiaryContainer = ArcTertiaryContainerDark,
    onTertiaryContainer = ArcOnTertiaryContainerDark,
    error = ArcErrorDark,
    onError = ArcOnErrorDark,
    errorContainer = ArcErrorContainerDark,
    onErrorContainer = ArcOnErrorContainerDark,
    background = ArcBackgroundDark,
    onBackground = ArcOnBackgroundDark,
    surface = ArcSurfaceDark,
    onSurface = ArcOnSurfaceDark,
    surfaceVariant = ArcSurfaceVariantDark,
    onSurfaceVariant = ArcOnSurfaceVariantDark,
    outline = ArcOutlineDark,
    outlineVariant = ArcOutlineVariantDark,
    surfaceContainerLowest = ArcSurfaceContainerLowestDark,
    surfaceContainerLow = ArcSurfaceContainerLowDark,
    surfaceContainer = ArcSurfaceContainerDark,
    surfaceContainerHigh = ArcSurfaceContainerHighDark,
    surfaceContainerHighest = ArcSurfaceContainerHighestDark
)

/** Material 3 Expressive corner radii: sculpted squircles, expressive pills, and generous sheets. */
val ArcImageShapes = Shapes(
    extraSmall = RoundedCornerShape(10.dp),
    small = RoundedCornerShape(14.dp),
    medium = RoundedCornerShape(20.dp),
    large = RoundedCornerShape(28.dp),
    extraLarge = RoundedCornerShape(36.dp)
)

/**
 * Animates a corner radius using Material 3 Expressive spatial spring physics —
 * morphing cards, tiles, and toggle buttons smoothly between active/pressed and resting states.
 */
@Composable
fun rememberExpressiveMorphShape(
    selected: Boolean,
    pressed: Boolean = false,
    restingRadius: Dp = 20.dp,
    selectedRadius: Dp = 28.dp,
    pressedRadius: Dp = 12.dp
): Shape {
    val target = when {
        pressed -> pressedRadius
        selected -> selectedRadius
        else -> restingRadius
    }
    val animatedRadius by animateDpAsState(
        targetValue = target,
        animationSpec = ArcExpressiveMotion.fastSpatialSpec(),
        label = "expressiveCornerMorph"
    )
    return RoundedCornerShape(animatedRadius)
}

@Composable
fun ArcImageTheme(
    themePreference: ThemePreference = ThemePreference.SYSTEM,
    dynamicColor: Boolean = true,
    content: @Composable () -> Unit
) {
    val darkTheme = when (themePreference) {
        ThemePreference.SYSTEM -> isSystemInDarkTheme()
        ThemePreference.LIGHT -> false
        ThemePreference.DARK -> true
    }

    val colorScheme = when {
        dynamicColor && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S -> {
            val context = LocalContext.current
            if (darkTheme) dynamicDarkColorScheme(context) else dynamicLightColorScheme(context)
        }
        darkTheme -> DarkColorScheme
        else -> LightColorScheme
    }

    MaterialTheme(
        colorScheme = colorScheme,
        shapes = ArcImageShapes,
        typography = ArcImageTypography,
        content = content
    )
}
